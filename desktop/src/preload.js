const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('mizu', {
  getState: () => ipcRenderer.invoke('get-state'),
  toggleCore: () => ipcRenderer.invoke('toggle-core'),
  toggleSystemProxy: () => ipcRenderer.invoke('toggle-system-proxy'),
  setMode: (mode) => ipcRenderer.invoke('set-mode', mode),
  selectNode: (group, node) => ipcRenderer.invoke('select-node', group, node),
  testGroupDelay: (group) => ipcRenderer.invoke('test-group-delay', group),
  openConfigFolder: () => ipcRenderer.invoke('open-config-folder'),
  quitApp: () => ipcRenderer.invoke('quit-app')
});
