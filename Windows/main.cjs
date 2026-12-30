'use strict'
const { app, BrowserWindow, ipcMain, shell, dialog } = require('electron')
const { join } = require('node:path')
const { Office, home, url } = require('./store.cjs')
const { mkdirSync } = require('node:fs')
const profile = join(home(), 'profile')
mkdirSync(profile, { recursive: true })
app.setPath('userData', profile)
app.setAppUserModelId('DotOffice.Desktop')
let db, win
app
  .whenReady()
  .then(() => {
    db = new Office()
    win = new BrowserWindow({
      width: 1320,
      height: 875,
      minWidth: 880,
      minHeight: 600,
      backgroundColor: '#202037',
      title: 'Дот',
      icon: join(__dirname, 'mark.png'),
      webPreferences: {
        preload: join(__dirname, 'preload.cjs'),
        sandbox: true,
        contextIsolation: true,
        nodeIntegration: false,
        backgroundThrottling: false,
      },
    })
    win.removeMenu()
    const wc = win.webContents
    wc.setWindowOpenHandler(() => ({ action: 'deny' }))
    wc.on('will-navigate', (e) => e.preventDefault())
    wc.session.setPermissionRequestHandler((_, __, cb) => cb(false))
    wc.session.setPermissionCheckHandler(() => false)
    function handle(name, callback) {
      ipcMain.handle(name, (e, ...args) => {
        if (e.sender !== wc || e.senderFrame !== wc.mainFrame) throw Error('Неизвестный источник')
        return callback(...args)
      })
    }
    handle('refresh', () => {
      const data = db.refresh()
      return data && { data, version: db.version }
    })
    handle('batch', (calls, version) => {
      if (!Array.isArray(calls) || calls.length > 20 || !Number.isInteger(version))
        throw Error('Проверьте команду')
      return db.batch(calls, version)
    })
    handle('read', (args) => {
      if (
        !Array.isArray(args) ||
        args.length !== 3 ||
        !['task history', 'checklist archived'].includes(args[0] + ' ' + args[1])
      )
        throw Error('Проверьте команду')
      return db.transaction(() => db.command(args), false)
    })
    handle('open', async (link) => {
      const safe = new URL(url(link)).href
      const response = await dialog.showMessageBox(win, {
        message: 'Открыть ссылку в браузере?',
        detail: safe,
        buttons: ['Отмена', 'Открыть'],
        cancelId: 0,
        defaultId: 0,
      })
      if (response.response === 1) await shell.openExternal(safe)
    })
    return win.loadFile(join(__dirname, 'index.html'))
  })
  .catch((e) => {
    dialog.showErrorBox('Дот', e.message)
    app.quit()
  })
app.on('window-all-closed', () => app.quit())
app.on('will-quit', () => db?.close())
