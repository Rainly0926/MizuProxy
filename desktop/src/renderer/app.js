let expandedGroup = 'PROXY';
let showLogs = false;
let trafficAbort = null;

const el = (id) => document.getElementById(id);

function formatRate(bytes) {
  if (bytes < 1024) return `${bytes} B/s`;
  const kb = bytes / 1024;
  if (kb < 1024) return `${kb.toFixed(0)} KB/s`;
  return `${(kb / 1024).toFixed(1)} MB/s`;
}

function render(state) {
  el('statusDot').className = `dot ${state.isCoreRunning ? 'on' : ''}`;
  el('statusText').textContent = state.isCoreRunning ? '核心運行中' : '已停止';

  el('coreBtn').className = `toggle-card ${state.isCoreRunning ? 'active' : ''}`;
  el('coreSub').textContent = state.isCoreRunning ? 'Mihomo 運行中' : '點擊啟動';

  el('proxyBtn').className = `toggle-card ${state.isSystemProxyEnabled ? 'active' : ''}`;
  el('proxySub').textContent = state.isSystemProxyEnabled ? '已接管系統代理' : '未接管';

  if (state.isCoreRunning) {
    el('onlineSection').classList.remove('hidden');
    el('offlineBox').classList.add('hidden');
    startTrafficStream();
  } else {
    el('onlineSection').classList.add('hidden');
    el('offlineBox').classList.remove('hidden');
    stopTrafficStream();
    el('offlineBox').textContent = state.hasBinary
      ? '點擊上方「代理核心」啟動 Mihomo，即可在系統匣切換節點與查看即時網速。'
      : '尚未偵測到 mihomo 核心，請先安裝 mihomo（Windows 請放 mihomo.exe 到 ~/.config/mizuproxy/ 或加入 PATH），再點擊右上角重新整理。';
  }

  document.querySelectorAll('.seg-btn').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.mode === state.currentMode);
  });

  if (state.statusMessage) {
    el('errorBox').textContent = state.statusMessage;
    el('errorBox').classList.remove('hidden');
  } else {
    el('errorBox').classList.add('hidden');
  }

  el('logsBox').classList.toggle('hidden', !showLogs);
  el('logsBox').textContent = (state.logs || []).join('\n');

  const list = el('groupsList');
  list.innerHTML = '';
  for (const g of state.groups || []) {
    const card = document.createElement('div');
    card.className = 'group-card';

    const header = document.createElement('div');
    header.className = 'group-header';
    header.innerHTML = `<span>${g.name}</span><span class="group-now">${g.now}</span>`;

    const pingBtn = document.createElement('button');
    pingBtn.className = 'ping-btn';
    pingBtn.textContent = '⚡';
    pingBtn.title = '測速';
    pingBtn.onclick = async (e) => {
      e.stopPropagation();
      render(await window.mizu.testGroupDelay(g.name));
    };
    header.appendChild(pingBtn);

    header.onclick = () => {
      expandedGroup = expandedGroup === g.name ? null : g.name;
      render(state);
    };
    card.appendChild(header);

    if (expandedGroup === g.name) {
      const nodes = document.createElement('div');
      nodes.className = 'node-list';
      for (const n of g.nodes) {
        const btn = document.createElement('button');
        btn.className = `node-btn ${n.name === g.now ? 'selected' : ''}`;
        const delayText = n.delay ? `${n.delay} ms` : '';
        btn.innerHTML = `<span>${n.name}</span><span>${delayText}</span>`;
        btn.onclick = async () => render(await window.mizu.selectNode(g.name, n.name));
        nodes.appendChild(btn);
      }
      card.appendChild(nodes);
    }

    list.appendChild(card);
  }
}

async function startTrafficStream() {
  if (trafficAbort) return;
  trafficAbort = new AbortController();
  try {
    const res = await fetch('http://127.0.0.1:9090/traffic', { signal: trafficAbort.signal });
    const reader = res.body.getReader();
    const decoder = new TextDecoder();
    let buffer = '';
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      buffer += decoder.decode(value, { stream: true });
      const lines = buffer.split('\n');
      buffer = lines.pop() || '';
      for (const line of lines) {
        if (!line.trim()) continue;
        try {
          const sample = JSON.parse(line);
          el('upSpeed').textContent = `↑ ${formatRate(sample.up || 0)}`;
          el('downSpeed').textContent = `↓ ${formatRate(sample.down || 0)}`;
        } catch {}
      }
    }
  } catch {
    trafficAbort = null;
  }
}

function stopTrafficStream() {
  if (trafficAbort) {
    trafficAbort.abort();
    trafficAbort = null;
  }
  el('upSpeed').textContent = '↑ 0 B/s';
  el('downSpeed').textContent = '↓ 0 B/s';
}

el('refreshBtn').onclick = async () => render(await window.mizu.getState());
el('coreBtn').onclick = async () => render(await window.mizu.toggleCore());
el('proxyBtn').onclick = async () => render(await window.mizu.toggleSystemProxy());
el('configBtn').onclick = () => window.mizu.openConfigFolder();
el('logsBtn').onclick = async () => {
  showLogs = !showLogs;
  render(await window.mizu.getState());
};
el('quitBtn').onclick = () => window.mizu.quitApp();
document.querySelectorAll('.seg-btn').forEach((btn) => {
  btn.onclick = async () => render(await window.mizu.setMode(btn.dataset.mode));
});

window.mizu.getState().then(render);
