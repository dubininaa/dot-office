'use strict'
const { DatabaseSync } = require('node:sqlite')
const { mkdirSync, readFileSync } = require('node:fs')
const { join } = require('node:path')
const { randomUUID } = require('node:crypto')
const now = () => new Date().toISOString()
const home = () =>
  process.env.DOT_HOME || join(process.env.LOCALAPPDATA || require('node:os').homedir(), 'DotOffice')
const usage = readFileSync(join(__dirname, 'help.txt'), 'utf8')
const commands = {
  'employee add': 'name department role',
  'employee update': 'name department role',
  'project add': 'name employee',
  'project assign': 'employee',
  'project unassign': 'employee',
  'project context': '',
  'project context-set': 'source summary decisions next links',
  'project note': 'notes',
  'task add': 'title project employee status note',
  'task update': 'title project employee status note',
  'task history': '',
  'task show': '',
  'task plan': 'priority due scheduled',
  'checklist add': 'task group title due note',
  'checklist update': 'group title done due note',
  'checklist archive': '',
  'checklist restore': '',
  'checklist list': '',
  'checklist archived': '',
  'report save': 'employee project date title summary items',
  'report list': '',
  'report show': '',
  'university add': 'employee project name program place duration summary funding deadline sources',
  'university list': '',
  'university show': '',
  'university link': 'item requirement',
}
function check(ok, msg) {
  if (!ok) throw Error(msg)
}
function field(value, label, max = 140, optional = false, multi = false) {
  check(typeof value === 'string', 'Укажите ' + label)
  const s = value.trim().normalize()
  check(
    (optional || s) && [...s].length <= max && !(multi ? /\0/ : /[\x00-\x1f\x7f-\x9f]/).test(s),
    'Проверьте поле «' + label + '» (до ' + max + ' символов)',
  )
  return s
}
const memo = (v, k, max = 16000) => field(v, k, max, true, true)
function date(s) {
  if (s === '') return ''
  const d = new Date(s + 'T00:00:00Z')
  check(
    /^\d{4}-\d\d-\d\d$/.test(s) && Number.isFinite(+d) && d.toISOString().slice(0, 10) === s,
    'Проверьте дату (ГГГГ-ММ-ДД)',
  )
  return s
}
function array(raw, max = 40) {
  const a = JSON.parse(raw)
  check(
    Array.isArray(a) && a.length <= max && a.every((i) => i && typeof i === 'object'),
    'Нужен массив до ' + max + ' объектов',
  )
  return a
}
function url(s) {
  const u = new URL(field(s, 'URL', 2048))
  check(
    u.protocol === 'https:' && u.hostname && !u.username && !u.password,
    'Допустимы только HTTPS-ссылки',
  )
  return s.trim()
}
function links(raw, max) {
  const list = array(raw, max).map((i) => ({ label: field(i.label, 'Подпись', 500), url: url(i.url) }))
  check(new Set(list.map((i) => i.url)).size === list.length, 'Повтор ссылки')
  return JSON.stringify(list)
}
const latest =
  'SELECT task AS id,title,project,employee,status,confirmedAt,note,seq AS revision, ' +
  "CASE WHEN status='done' THEN (SELECT confirmedAt FROM events c WHERE c.task=t.id AND c.status='done' AND " +
  "c.seq>COALESCE((SELECT MAX(n.seq) FROM events n WHERE n.task=t.id AND n.status<>'done'),0) ORDER BY c.seq LIMIT 1) END AS completedAt " +
  'FROM tasks t JOIN events ON seq=(SELECT seq FROM events e WHERE e.task=t.id ORDER BY seq DESC LIMIT 1)'
function decode(row) {
  for (const k of ['items', 'links']) if (k in row) row[k] = JSON.parse(row[k])
  if ('done' in row) row.done = !!row.done
  if (!row.completedAt) delete row.completedAt
  if (!row.scheduled) delete row.scheduled
  return row
}
const universities =
  'SELECT id,employee,project,name,program,place,duration,summary,funding,deadline,sources AS links FROM university_pages'
const reports = 'SELECT * FROM work_reports'
const sorted = ' ORDER BY date DESC,id DESC'
const checklist = 'SELECT * FROM checklist_items WHERE id NOT IN (SELECT id FROM checklist_archive)'
class Office {
  constructor(dir = home()) {
    mkdirSync(dir, { recursive: true })
    this.db = new DatabaseSync(join(dir, 'office.sqlite3'))
    this.db.exec('PRAGMA busy_timeout=5000; PRAGMA foreign_keys=ON')
    const version = this.one('PRAGMA user_version').user_version
    check(version === 0 || version === 1, 'Неизвестная версия базы')
    if (!version)
      this.transaction(() => this.db.exec(readFileSync(join(__dirname, 'schema.sql'), 'utf8')))
  }
  close() {
    this.db.close()
  }
  all(sql, ...args) {
    return this.db
      .prepare(sql)
      .all(...args)
      .map(decode)
  }
  one(sql, ...args) {
    const r = this.db.prepare(sql).get(...args)
    return r && decode(r)
  }
  run(sql, ...args) {
    return this.db.prepare(sql).run(...args)
  }
  transaction(fn, write = true) {
    this.db.exec(write ? 'BEGIN IMMEDIATE' : 'BEGIN')
    try {
      const result = fn()
      this.db.exec('COMMIT')
      return result
    } catch (e) {
      this.db.exec('ROLLBACK')
      throw e
    }
  }
  snapshot() {
    const data = {
      employees: this.all('SELECT * FROM employees ORDER BY rowid'),
      projects: this.all('SELECT * FROM projects ORDER BY rowid'),
      assignments: this.all('SELECT * FROM project_assignments'),
      projectContexts: this.all('SELECT * FROM project_contexts'),
      tasks: this.all(latest + ' ORDER BY seq DESC'),
      plans: this.all('SELECT * FROM task_plans'),
      checklist: this.all(checklist + ' ORDER BY rowid'),
      universities: this.all(universities),
      universityRequirements: this.all('SELECT * FROM university_requirements'),
      reports: this.all(reports + sorted),
    }
    const probe = this.one('SELECT * FROM probes ORDER BY rowid DESC LIMIT 1')
    if (probe) data.probe = probe
    return data
  }
  // The renderer requests a refresh even while a modal is open.
  refresh() {
    if (
      this.one(
        "SELECT 1 FROM probes WHERE receivedAt='' AND sentAt>=?",
        new Date(Date.now() - 30000).toISOString(),
      )
    )
      this.run(
        "UPDATE probes SET receivedAt=? WHERE receivedAt='' AND sentAt>=?",
        now(),
        new Date(Date.now() - 30000).toISOString(),
      )
    const version = this.one('PRAGMA data_version').data_version
    if (this.version === version) return null
    const data = this.transaction(() => this.snapshot(), false)
    this.version = version
    return data
  }
  async ping() {
    const nonce = randomUUID()
    this.run('DELETE FROM probes WHERE sentAt<?', new Date(Date.now() - 86400000).toISOString())
    this.run('INSERT INTO probes(nonce,sentAt) VALUES(?,?)', nonce, now())
    for (let i = 0; i < 50; i++) {
      await new Promise((resolve) => setTimeout(resolve, 100))
      const p = this.one('SELECT * FROM probes WHERE nonce=?', nonce)
      if (p?.receivedAt) return p
    }
    throw Error('Окно не ответило за 5 секунд. Откройте Дот с той же базой.')
  }
  execute(args) {
    if (args.length === 1 && args[0] === 'list') return this.transaction(() => this.snapshot(), false)
    return this.batch([args])[0]
  }
  batch(calls, expected) {
    this.version = null
    return this.transaction(() => {
      if (expected !== undefined)
        check(
          this.one('PRAGMA data_version').data_version === expected,
          'Данные изменились. Откройте карточку заново.',
        )
      return calls.map((args) => this.command(args))
    })
  }
  command(args) {
    check(
      Array.isArray(args) &&
        args.every((s) => typeof s === 'string') &&
        args.length >= 3 &&
        args.length % 2 === 1,
      'Проверьте аргументы команды',
    )
    const [entity, action, key, ...rest] = args,
      cmd = entity + ' ' + action
    check(Object.hasOwn(commands, cmd), 'Неизвестная команда. См. --help')
    const id = field(key, 'ID', 80),
      f = Object.create(null)
    check(!/^-|\s/.test(id), 'ID должен быть без пробелов и не начинаться с дефиса')
    for (let i = 0; i < rest.length; i += 2) {
      const flag = rest[i],
        name = flag.slice(2)
      check(
        /^--\w+$/.test(flag) && commands[cmd].split(' ').includes(name) && !(name in f),
        'Недопустимый или повторный аргумент ' + flag,
      )
      f[name] = rest[i + 1].trim().normalize()
    }
    if (['update', 'plan'].includes(action)) check(rest.length, 'Нет изменений')
    const need = (x) => {
      check(x, 'Запись не найдена. Проверьте ID')
      return x
    }
    const person = (e) => need(this.one('SELECT * FROM employees WHERE id=?', e ?? ''))
    const project = (p) => need(this.one('SELECT * FROM projects WHERE id=?', p ?? ''))
    const job = (t) => need(this.one(latest + ' WHERE t.id=?', t ?? ''))
    const item = (c) => need(this.one('SELECT * FROM checklist_items WHERE id=?', c ?? ''))
    const context = () =>
      this.one('SELECT * FROM project_contexts WHERE project=?', id) || {
        project: id,
        sourceName: '',
        summary: '',
        decisions: '',
        next: '',
        links: [],
        notes: '',
        importedAt: '',
        notesUpdatedAt: '',
      }
    const school = () => need(this.one(universities + ' WHERE id=?', id))
    const report = () => need(this.one(reports + ' WHERE id=?', id))
    switch (cmd) {
      case 'employee add':
      case 'employee update': {
        const e = { ...(action === 'update' ? person(id) : {}), ...f }
        const fields = [
          field(e.name, 'Имя'),
          field(e.department, 'Отдел'),
          field(e.role ?? '', 'Роль', 140, true),
          id,
        ]
        this.run(
          action === 'add'
            ? 'INSERT INTO employees(name,department,role,id) VALUES(?,?,?,?)'
            : 'UPDATE employees SET name=?,department=?,role=? WHERE id=?',
          ...fields,
        )
        return person(id)
      }
      case 'project add':
        this.run('INSERT INTO projects VALUES(?,?)', id, field(f.name, 'Название'))
        if (f.employee)
          this.run('INSERT INTO project_assignments VALUES(?,?)', id, person(f.employee).id)
        return project(id)
      case 'project assign':
      case 'project unassign':
        this.run(
          action === 'assign'
            ? 'INSERT OR IGNORE INTO project_assignments VALUES(?,?)'
            : 'DELETE FROM project_assignments WHERE project=? AND employee=?',
          project(id).id,
          person(f.employee).id,
        )
        return { project: id, employee: f.employee }
      case 'project context':
        project(id)
        return context()
      case 'project context-set':
      case 'project note':
        this.run('INSERT OR IGNORE INTO project_contexts(project) VALUES(?)', project(id).id)
        if (action === 'note')
          this.run(
            'UPDATE project_contexts SET notes=?, notesUpdatedAt=? WHERE project=?',
            memo(f.notes, 'Заметки'),
            now(),
            id,
          )
        else
          this.run(
            'UPDATE project_contexts SET sourceName=?,summary=?,decisions=?,next=?,links=?,importedAt=? WHERE project=?',
            field(f.source ?? '', 'Источник', 200, true),
            memo(f.summary, 'Описание'),
            memo(f.decisions ?? '', 'Решения'),
            memo(f.next ?? '', 'Далее'),
            links(f.links ?? '[]'),
            now(),
            id,
          )
        return context()
      case 'task show':
        return job(id)
      case 'task history':
        job(id)
        return this.all(
          'SELECT seq AS id,task,title,employee,project,status,confirmedAt,note FROM events WHERE task=? ORDER BY seq',
          id,
        )
      case 'task add':
      case 'task update': {
        const e = { ...(action === 'update' ? job(id) : { status: 'todo' }), ...f }
        if (action === 'add') this.run('INSERT INTO tasks VALUES(?)', id)
        else check(Object.keys(f).length > 1 || f.note || !('note' in f), 'Введите комментарий')
        check(['todo', 'doing', 'done', 'blocked'].includes(e.status), 'Проверьте статус')
        this.run(
          'INSERT INTO events(task,title,project,employee,status,confirmedAt,note) VALUES(?,?,?,?,?,?,?)',
          id,
          field(e.title, 'Задача', 300),
          project(e.project).id,
          person(e.employee).id,
          e.status,
          now(),
          field(f.note ?? '', 'Комментарий', 1200, true),
        )
        return job(id)
      }
      case 'task plan': {
        job(id)
        const p = {
          priority: 'normal',
          due: '',
          scheduled: '',
          ...this.one('SELECT * FROM task_plans WHERE task=?', id),
          ...f,
        }
        check(['normal', 'low', 'high'].includes(p.priority), 'Проверьте приоритет')
        this.run(
          'INSERT OR REPLACE INTO task_plans VALUES(?,?,?,?)',
          id,
          p.priority,
          date(p.due),
          date(p.scheduled),
        )
        return this.one('SELECT * FROM task_plans WHERE task=?', id)
      }
      case 'checklist list':
      case 'checklist archived':
        job(id)
        return this.all(
          (action === 'list' ? checklist : checklist.replace('NOT IN', 'IN')) +
            ' AND task=? ORDER BY rowid',
          id,
        )
      case 'checklist archive':
      case 'checklist restore': {
        const c = item(id)
        if (action === 'archive')
          this.run('INSERT OR IGNORE INTO checklist_archive VALUES(?,?)', id, now())
        else this.run('DELETE FROM checklist_archive WHERE id=?', id)
        return c
      }
      case 'checklist add':
      case 'checklist update': {
        const c =
          action === 'update' ? need(this.one(checklist + ' AND id=?', id)) : { task: job(f.task).id }
        check(f.done === undefined || ['true', 'false'].includes(f.done), 'Нужен true или false')
        const values = [
          field(f.group ?? c.groupName, 'Группа'),
          field(f.title ?? c.title, 'Пункт', 300),
          Number(f.done === undefined ? !!c.done : f.done === 'true'),
          date(f.due ?? c.due ?? ''),
          field(f.note ?? c.note ?? '', 'Комментарий', 1200, true),
          now(),
          id,
        ]
        if (action === 'add')
          this.run(
            'INSERT INTO checklist_items(groupName,title,done,due,note,updatedAt,id,task) VALUES(?,?,?,?,?,?,?,?)',
            ...values,
            c.task,
          )
        else
          this.run(
            'UPDATE checklist_items SET groupName=?,title=?,done=?,due=?,note=?,updatedAt=? WHERE id=?',
            ...values,
          )
        return item(id)
      }
      case 'university list':
        return this.all(universities + ' WHERE employee=?', id)
      case 'university show':
        return school()
      case 'university add':
        this.run(
          'INSERT INTO university_pages VALUES(?,?,?,?,?,?,?,?,?,?,?)',
          id,
          person(f.employee).id,
          project(f.project).id,
          ...Object.entries({
            name: 200,
            program: 200,
            place: 200,
            duration: 100,
            summary: 1500,
            funding: 1500,
            deadline: 600,
          }).map(([k, n]) => field(f[k], k, n)),
          links(f.sources, 10),
        )
        return school()
      case 'university link': {
        const u = school(),
          t = job(need(this.one(checklist + ' AND id=?', f.item ?? '')).task)
        check(u.project === t.project && u.employee === t.employee, 'Проверьте сотрудника и проект')
        this.run(
          'INSERT OR REPLACE INTO university_requirements VALUES(?,?,?)',
          id,
          f.item,
          field(f.requirement, 'Требование', 1000, true),
        )
        return this.one(
          'SELECT * FROM university_requirements WHERE university=? AND item=?',
          id,
          f.item,
        )
      }
      case 'report list':
        return this.all(reports + ' WHERE employee=?' + sorted, id)
      case 'report show':
        return report()
      case 'report save': {
        const old = this.one(reports + ' WHERE id=?', id)
        check(
          !old || ['employee', 'project', 'date'].every((k) => old[k] === f[k]),
          'ID занят другим выпуском',
        )
        const items = array(f.items).map((i) => ({
          title: field(i.title, 'Название', 500),
          source: field(i.source, 'Источник', 350, true),
          kind: field(i.kind, 'Тип', 100, true),
          insight: memo(i.insight, 'Суть', 4000),
          angle: memo(i.angle, 'Идея', 4000),
          date: date(i.date),
          url: i.url === '' ? '' : url(i.url),
        }))
        check(f.date, 'Укажите дату выпуска')
        this.run(
          'INSERT OR REPLACE INTO work_reports VALUES(?,?,?,?,?,?,?,?)',
          id,
          person(f.employee).id,
          project(f.project).id,
          date(f.date),
          field(f.title, 'Название', 500),
          memo(f.summary, 'Описание'),
          JSON.stringify(items),
          now(),
        )
        return report()
      }
    }
  }
}
module.exports = { Office, usage, home, url }
