'use strict'
const fs = require('node:fs'),
  path = require('node:path')
const { execFileSync } = require('node:child_process')
if (process.platform !== 'win32' || process.arch !== 'x64') throw Error('Use Windows x64')
const dir = path.resolve('out/Dot-office'),
  app = path.join(dir, 'resources/app')
if (fs.existsSync(dir)) throw Error('Use a clean output directory')
fs.mkdirSync(dir, { recursive: true })
fs.cpSync(path.dirname(require('electron')), dir, { recursive: true })
fs.renameSync(path.join(dir, 'electron.exe'), path.join(dir, 'Dot.exe'))
fs.unlinkSync(path.join(dir, 'resources/default_app.asar'))
for (const f of [
  'package.json',
  'store.cjs',
  'schema.sql',
  'main.cjs',
  'preload.cjs',
  'cli.cjs',
  'help.txt',
  'mark.png',
  'index.html',
  'ui.mjs',
  'style.css',
  'house.mjs',
  'model.mjs',
  'node_modules/three/LICENSE',
  'node_modules/three/build/three.module.js',
  'node_modules/three/build/three.core.js',
]) {
  const to = path.join(app, f)
  fs.mkdirSync(path.dirname(to), { recursive: true })
  fs.copyFileSync(f, to)
}
for (const f of ['START_HERE.md', 'AGENTS.md', 'PRIVACY.md', 'GUIDE.html', 'README.md'])
  fs.copyFileSync('../' + f, path.join(dir, f))
fs.cpSync('../docs', path.join(dir, 'docs'), {
  recursive: true,
  filter: (f) =>
    fs.statSync(f).isDirectory() ||
    ['office-demo.png', 'windows.png', 'report-demo.png'].includes(path.basename(f)),
})
const csc = path.join(process.env.WINDIR, 'Microsoft.NET/Framework64/v4.0.30319/csc.exe')
execFileSync(
  csc,
  ['/nologo', '/target:exe', '/platform:x64', '/out:' + path.join(dir, 'dotctl.exe'), 'Launcher.cs'],
  { stdio: 'inherit' },
)
