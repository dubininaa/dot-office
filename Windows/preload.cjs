const { contextBridge, ipcRenderer } = require('electron')
contextBridge.exposeInMainWorld('office', {
  refresh: () => ipcRenderer.invoke('refresh'),
  batch: (calls, version) => ipcRenderer.invoke('batch', calls, version),
  read: (args) => ipcRenderer.invoke('read', args),
  open: (url) => ipcRenderer.invoke('open', url),
})
