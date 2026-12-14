const { app, BrowserWindow, Tray, Menu, ipcMain, nativeImage, shell } = require('electron');
const http = require('http');
const path = require('path');
const { MihomoManager } = require('./mihomoManager');
const { SystemProxyManager } = require('./systemProxy');

const API_BASE = 'http://127.0.0.1:9090';

let tray = null;
let win = null;
const mihomo = new MihomoManager();
const sysProxy = new SystemProxyManager();

function createTrayIcon() {
  const svg = `
    <svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24">
      <path fill="#0EA5E9" d="M12 2.5C12 2.5 5.5 10.2 5.5 14.8a6.5 6.5 0 0 0 13 0C18.5 10.2 12 2.5 12 2.5z"/>
    </svg>
  `.trim();
  const dataUrl = `data:image/svg+xml;base64,${Buffer.from(svg).toString('base64')}`;
  return nativeImage.createFromDataURL(dataUrl).resize({ width: 18, height: 18 });
}

function createPopoverWindow() {
  win = new BrowserWindow({
    width: 340,
    height: 490,
    show: false,
    frame: false,
    resizable: false,
    alwaysOnTop: true,
    skipTaskbar: true,
    backgroundColor: '#eff8ff',
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      contextIsolation: true,
      nodeIntegration: false
    }
  });

  win.loadFile(path.join(__dirname, 'renderer', 'index.html'));
  win.on('blur', () => {
    if (win && win.isVisible()) win.hide();
  });
}

function toggleWindow() {
  if (!win) return;
  if (win.isVisible()) {
    win.hide();
    return;
  }
  const trayBounds = tray.getBounds();
  const winBounds = win.getBounds();
  const x = Math.round(trayBounds.x + trayBounds.width / 2 - winBounds.width / 2);
  const y = process.platform === 'win32'
    ? Math.max(12, trayBounds.y - winBounds.height - 6)
    : Math.round(trayBounds.y + trayBounds.height + 6);
  win.setPosition(Math.max(12, x), y, false);
  win.show();
  win.focus();
}

async function apiRequest(pathname, method = 'GET', body = null) {
  const res = await fetch(`${API_BASE}${pathname}`, {
    method,
    headers: body ? { 'Content-Type': 'application/json' } : undefined,
    body: body ? JSON.stringify(body) : undefined
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  const text = await res.text();
  return text ? JSON.parse(text) : null;
}

async function buildState() {
  const hasBinary = Boolean(mihomo.findBinary());
  const isSystemProxyEnabled = await sysProxy.isEnabled();
  let isCoreRunning = mihomo.isRunning;
  let currentMode = 'rule';
  let groups = [];
  let statusMessage = null;

  try {
    const cfg = await apiRequest('/configs');
    isCoreRunning = true;
    if (cfg && cfg.mode) currentMode = String(cfg.mode).toLowerCase();

    const raw = await apiRequest('/proxies');
    const proxies = (raw && raw.proxies) || {};
    const groupTypes = new Set(['Selector', 'URLTest', 'Fallback', 'LoadBalance']);
    groups = Object.entries(proxies)
      .filter(([, item]) => groupTypes.has(item.type) && Array.isArray(item.all))
      .map(([name, item]) => ({
        name,
        type: item.type,
        now: item.now || item.all[0] || 'DIRECT',
        nodes: item.all.map((nodeName) => {
          const node = proxies[nodeName];
          const hist = node && Array.isArray(node.history) ? node.history : [];
          const lastDelay = hist.length ? hist[hist.length - 1].delay : null;
          return {
            name: nodeName,
            type: node ? node.type : 'Unknown',
            delay: lastDelay > 0 ? lastDelay : null
          };
        })
      }))
      .sort((a, b) => (a.name === 'PROXY' ? -1 : b.name === 'PROXY' ? 1 : a.name.localeCompare(b.name)));
  } catch {
    if (!mihomo.isRunning) isCoreRunning = false;
  }

  return {
    platform: process.platform,
    hasBinary,
    isCoreRunning,
    isSystemProxyEnabled,
    currentMode,
    groups,
    logs: mihomo.logs,
    statusMessage
  };
}

app.whenReady().then(() => {
  if (process.platform === 'darwin' && app.dock) app.dock.hide();
  tray = new Tray(createTrayIcon());
  tray.setToolTip('MizuProxy');
  tray.on('click', toggleWindow);
  tray.on('right-click', () => {
    tray.popUpContextMenu(Menu.buildFromTemplate([
      { label: '打開 MizuProxy', click: toggleWindow },
      { type: 'separator' },
      { label: '結束', click: () => { mihomo.stop(); app.quit(); } }
    ]));
  });

  createPopoverWindow();

  ipcMain.handle('get-state', () => buildState());
  ipcMain.handle('toggle-core', async () => {
    try {
      if (mihomo.isRunning) {
        mihomo.stop();
        if (await sysProxy.isEnabled()) await sysProxy.setProxy(false);
      } else {
        mihomo.start();
        await new Promise((r) => setTimeout(r, 450));
      }
      return await buildState();
    } catch (err) {
      const state = await buildState();
      return { ...state, statusMessage: err.message };
    }
  });
  ipcMain.handle('toggle-system-proxy', async () => {
    try {
      const next = !(await sysProxy.isEnabled());
      await sysProxy.setProxy(next);
      return await buildState();
    } catch (err) {
      const state = await buildState();
      return { ...state, statusMessage: `系統代理切換失敗：${err.message}` };
    }
  });
  ipcMain.handle('set-mode', async (_e, mode) => {
    await apiRequest('/configs', 'PATCH', { mode });
    return await buildState();
  });
  ipcMain.handle('select-node', async (_e, group, node) => {
    await apiRequest(`/proxies/${encodeURIComponent(group)}`, 'PUT', { name: node });
    return await buildState();
  });
  ipcMain.handle('test-group-delay', async (_e, groupName) => {
    const state = await buildState();
    const group = state.groups.find((g) => g.name === groupName);
    if (!group) return state;
    await Promise.all(
      group.nodes
        .filter((n) => n.name !== 'DIRECT' && n.name !== 'REJECT')
        .map((n) =>
          apiRequest(`/proxies/${encodeURIComponent(n.name)}/delay?url=${encodeURIComponent('https://www.gstatic.com/generate_204')}&timeout=5000`)
            .catch(() => null)
        )
    );
    return await buildState();
  });
  ipcMain.handle('open-config-folder', async () => {
    mihomo.ensureDefaultConfig();
    await shell.openPath(mihomo.configDir);
  });
  ipcMain.handle('quit-app', () => {
    mihomo.stop();
    app.quit();
  });
});

app.on('before-quit', () => {
  mihomo.stop();
});
