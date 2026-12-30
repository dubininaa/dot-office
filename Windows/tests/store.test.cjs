const { test } = require('node:test')
const assert = require('node:assert/strict')
const { Office } = require('../store.cjs')
const fs = require('node:fs'),
  path = require('node:path'),
  os = require('node:os')
test('SQLite: atomic updates, history and notes, archived requirements, validated URLs', (t) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'office-'))
  const db = new Office(dir),
    second = new Office(dir)
  t.after(() => {
    db.close()
    second.close()
  })
  const call = (cmd, ...args) => db.execute([...cmd.split(' '), ...args])
  assert.ok(Object.values(call('list')).every((a) => a.length === 0))
  call('employee add e', '--name', 'Редактор', '--department', 'Редакция')
  call('project add p', '--name', 'Книга', '--employee', 'e')
  call('project note p', '--notes', 'Оставить')
  call('project context-set p', '--summary', 'Описание')
  assert.equal(call('project context p').notes, 'Оставить')
  assert.throws(() =>
    db.batch([
      ['task', 'add', 'a', '--title', 'План', '--project', 'p', '--employee', 'e'],
      ['task', 'plan', 'a', '--due', '2027-02-29'],
    ]),
  )
  assert.equal(call('list').tasks.length, 0)
  call('task add a', '--title', 'План', '--project', 'p', '--employee', 'e')
  db.refresh()
  const old = db.version
  second.execute(['task', 'update', 'a', '--status', 'doing'])
  assert.throws(() => db.batch([['task', 'update', 'a', '--status', 'done']], old))
  call('task plan a', '--due', '2028-02-29')
  assert.equal(call('task history a').length, 2)
  call('checklist add c', '--task', 'a', '--title', 'Пункт', '--group', 'Группа')
  call('checklist archive c')
  assert.equal(call('checklist list a').length, 0)
  assert.throws(() => call('checklist update c', '--done', 'true'))
  call('checklist restore c')
  const uni = [
    'employee',
    'e',
    'project',
    'p',
    'name',
    'Вуз',
    'program',
    'Курс',
    'place',
    'Город',
    'duration',
    'Год',
    'summary',
    'Текст',
    'funding',
    'Грант',
    'deadline',
    'Осень',
    'sources',
    '[]',
  ].map((s, i) => (i % 2 ? s : '--' + s))
  call('university add u', ...uni)
  call('university link u', '--item', 'c', '--requirement', 'Текст')
  assert.equal(call('list').universityRequirements.length, 1)
  const report = (url, day = '2026-12-01') =>
    call(
      'report save r',
      '--date',
      day,
      '--project',
      'p',
      '--employee',
      'e',
      '--title',
      'Выпуск',
      '--summary',
      'Описание',
      '--items',
      JSON.stringify([{ title: 'Пример', insight: '', angle: '', date: '', kind: '', source: '', url }]),
    )
  report('https://example.com')
  assert.throws(() => report('javascript:void(0)'))
  assert.throws(() => report('', '2026-12-02'))
  assert.equal(call('report show r').items[0].url, 'https://example.com')
  assert.equal(db.one('PRAGMA integrity_check').integrity_check, 'ok')
})
test('Badge order, overdue checks, demo grouping', async () => {
  const { badge, deadlines, rooms, demo, day } = await import('../model.mjs')
  const d = demo(),
    today = day()
  assert.equal(rooms(d, 'department', '', today).length, 5)
  assert.equal(deadlines(d, today).size, 1)
  assert.equal(badge(d.tasks, new Map(), today).type, 'doing')
  const j = { id: 'a', status: 'done', confirmedAt: new Date().toISOString() }
  const plans = new Map([['a', { scheduled: '2099-12-31' }]])
  assert.equal(badge([j], plans, today).type, 'done')
  assert.equal(badge([j], plans, '2098-01-01').type, 'todo')
})
