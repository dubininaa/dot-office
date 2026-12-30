const { _electron } = require('playwright-core')
const fs = require('node:fs'),
  path = require('node:path'),
  os = require('node:os')
const { promisify } = require('node:util'),
  assert = require('node:assert/strict')
const exec = promisify(require('node:child_process').execFile)
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'dot-test-'))
const env = { ...process.env, DOT_HOME: path.join(tmp, 'Тест офиса') }
const packaged = process.argv[2]
async function cli(...args) {
  const command = packaged ? path.resolve(packaged, 'dotctl.exe') : process.execPath
  const { stdout } = await exec(command, packaged ? args : ['cli.cjs', ...args], { env, timeout: 14000 })
  return JSON.parse(stdout)
}
async function test() {
  fs.mkdirSync('test-output', { recursive: true })
  const electron = await _electron.launch({
    executablePath: packaged ? path.resolve(packaged, 'Dot.exe') : require('electron'),
    args: packaged ? [] : ['.'],
    env,
    timeout: 30000,
  })
  try {
    const w = await electron.firstWindow()
    w.setDefaultTimeout(9000)
    const errors = []
    w.on('pageerror', (e) => {
      errors.push(e.message)
      console.log(e)
    })
    w.on('console', (m) => {
      if (['warning', 'error'].includes(m.type())) console.log(m.text().slice(0, 250))
    })
    const click = (s) => w.locator(s).first().click()
    const text = (s) => w.getByText(s, { exact: true }).first().click()
    const fill = (k, v) => w.locator('form [name=' + k + ']').fill(v)
    const shot = async (n) => {
      await w.waitForTimeout(600)
      await w.screenshot({ path: 'test-output/' + n + '.png' })
    }
    try {
      await text('Пример 3D')
      await shot('office')
      await click('[data-act=projects]')
      await w.selectOption('#filter', 'p1')
      await w.locator('.person').first().waitFor()
      assert.equal(await w.locator('.person').count(), 1)
      await click('[data-act=department]')
      await click('.person')
      await click('#detail .close')
      assert.equal((await cli('list')).employees.length, 0)
      if (packaged) {
        const result = require('node:child_process').execFileSync(
          path.resolve(packaged, 'dotctl.exe'),
          ['--json'],
          { input: '["list"]', encoding: 'utf8', env, timeout: 10000 },
        )
        assert.deepEqual(JSON.parse(result).tasks, [])
      }
      await click('[data-act=exit]')
      await text('Добавить сотрудника')
      await fill('name', 'Руководитель')
      await text('Сохранить')
      await w.locator('#edit').waitFor({ state: 'hidden' })
      assert.equal((await cli('list')).employees[0].id, 'chief')
      assert.ok((await cli('ping')).receivedAt)
      await cli('employee', 'add', 'editor', '--name', 'Редактор', '--department', 'Редакция')
      await cli('project', 'add', 'book', '--name', 'Книга', '--employee', 'editor')
      await cli(
        'task',
        'add',
        'post',
        '--title',
        'План главы',
        '--employee',
        'editor',
        '--project',
        'book',
        '--status',
        'doing',
      )
      await w.locator('.badge.doing').waitFor()
      await text('Задачи')
      await click('[data-act=task]')
      await text('Изменить задачу')
      await w.selectOption('[name=status]', 'done')
      await text('Сохранить')
      await w.locator('#detail em.done').waitFor()
      assert.equal((await cli('task', 'show', 'post')).status, 'done')
      await text('＋ Пункт')
      await fill('title', 'Текст')
      await text('Сохранить')
      await click('[data-check]')
      await w.waitForFunction(() => document.querySelector('[data-check]')?.checked)
      await shot('card')
      assert.equal((await cli('checklist', 'list', 'post'))[0].done, true)
      await click('#detail .close')
      await text('Проекты')
      await click('[data-act=openProject]')
      await text('Личные заметки')
      await fill('notes', 'Запись')
      await text('Сохранить')
      await w.locator('#detail p').waitFor()
      assert.equal((await cli('project', 'context', 'book')).notes, 'Запись')
      await click('#detail .close')
      await cli(
        'report',
        'save',
        'r1',
        '--employee',
        'editor',
        '--project',
        'book',
        '--date',
        '2026-12-29',
        '--title',
        'Выпуск',
        '--summary',
        'Итог',
        '--items',
        '[]',
      )
      await text('Результаты')
      await click('[data-act=report]')
      await w.getByText('Итог', { exact: true }).waitFor()
      assert.deepEqual(errors, [])
      console.log('PASS: demo, desktop, CLI, ping, live updates, task edits, checklist, notes, reports')
    } catch (e) {
      await shot('failed')
      console.log((await w.locator('body').innerText()).slice(-800))
      throw e
    }
  } finally {
    await electron.close()
  }
}
test().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
