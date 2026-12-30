import { house } from './house.mjs'
import { day, date, statuses, priorities, rooms, deadlines, demo } from './model.mjs'
const $ = (s) => document.querySelector(s),
  api = window.office
const detail = $('#detail'),
  edit = $('#edit'),
  stage = $('#stage'),
  page = $('#page')
const tabs = ['Офис', 'Команда', 'Проекты', 'Задачи', 'Результаты']
const esc = (v) =>
  String(v ?? '').replace(
    /[&<>"']/g,
    (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c],
  )
const attr = (key, value) => ' data-' + key + '="' + esc(value) + '"'
const btn = (action, id, text, cls = '') =>
  '<button class="' + cls + '"' + attr('act', action) + attr('id', id) + '>' + text + '</button>'
const close = btn('close', '', '×', 'close')
const small = (s) => '<small>' + esc(s) + '</small>'
const line = (key, v) => (v ? '<h4>' + esc(key) + '</h4><p>' + esc(v) + '</p>' : '')
const options = (list, id) =>
  list
    .map(
      ([k, label]) =>
        '<option value="' +
        esc(k) +
        '" ' +
        (id === k ? 'selected' : '') +
        '>' +
        esc(label) +
        '</option>',
    )
    .join('')
const byId = (a, id) => a.find((i) => i.id === id)
const emp = (id) => byId(data.employees, id)
const project = (id) => byId(data.projects, id)
const task = (id) => byId(data.tasks, id)
const context = (id) => data.projectContexts.find((c) => c.project === id) || {}
const plan = (id) => data.plans.find((p) => p.task === id) || {}
const links = (items) =>
  (items || []).map((i) => btn('link', i.url, esc(i.label) + ' ↗', 'link')).join('')
const jobsFor = (e) => data.tasks.filter((t) => e === 'chief' || t.employee === e)
const has = (e, p) =>
  data.assignments.some((a) => a.employee === e && a.project === p) ||
  data.tasks.some((t) => t.employee === e && t.project === p)
let real,
  data,
  version,
  example = false,
  tab = 'Офис',
  mode = 'department',
  filter = '',
  search = '',
  status = '',
  owner = '',
  current = null,
  formVersion
let flags,
  layout = [],
  lastDay = day(),
  busy = false,
  view,
  errTimer
const alert = $('[role=alert]')
function error(e) {
  ;(edit.open ? edit : detail.open ? detail : document.body).append(alert)
  alert.hidden = false
  alert.textContent = e.message.includes('UNIQUE constraint')
    ? 'Этот ID уже занят.'
    : e.message.replace(/^.*?Error: /, '')
  clearTimeout(errTimer)
  errTimer = setTimeout(() => (alert.hidden = true), 5500)
}
window.addEventListener('unhandledrejection', (e) => error(e.reason))
try {
  view = house(stage, open)
} catch (e) {
  console.warn(e)
  stage.classList.add('fallback')
}
async function refresh(force = false) {
  if (busy) return
  busy = true
  try {
    const result = await api.refresh()
    const firstPerson = result && !real?.employees.length && result.data.employees.length
    if (result) {
      real = result.data
      version = result.version
    }
    if (!real) return
    if (example && firstPerson) {
      example = false
      detail.close()
      current = null
      filter = ''
    }
    if (force || result || day() !== lastDay) {
      lastDay = day()
      if (!example) data = real
      render()
      if (current && detail.open && !edit.open) await show()
    }
  } finally {
    busy = false
  }
}
function switchDemo(on) {
  example = on
  data = on ? demo() : real
  detail.close()
  edit.close()
  go('Офис')
}
function go(name) {
  tab = name
  search = status = owner = filter = ''
  mode = 'department'
  view?.reset()
  render()
}
function render() {
  flags = deadlines(data, day())
  $('nav').innerHTML = tabs.map((t) => btn('tab', t, t, t === tab ? 'active' : '')).join('')
  $('#create').hidden = example
  $('#banner').innerHTML = example
    ? '<span>Пример 3D · Все записи вымышлены</span>' + btn('exit', '', 'Вернуться в свой офис')
    : ''
  $('#house').hidden = tab !== 'Офис'
  page.hidden = tab === 'Офис'
  if (tab === 'Офис') {
    $('#modes').innerHTML =
      btn('department', '', 'По отделам', mode === 'department' ? 'active' : '') +
      btn('projects', '', 'По проектам', mode === 'project' ? 'active' : '') +
      (mode === 'project'
        ? '<select id="filter" aria-label="Проект">' +
          options([['', 'Все проекты'], ...data.projects.map((p) => [p.id, p.name])], filter) +
          '</select>'
        : '') +
      (!example && data.employees.length ? btn('demo', '', 'Пример 3D') : '')
    layout = rooms(data, mode, filter, day())
    $('#stage .empty')?.remove()
    if (view) view.build(layout)
    if (!layout.length) {
      const el = document.createElement('div')
      el.className = 'empty'
      el.innerHTML = filter
        ? '<h1>Пока нет участников</h1>' + btn('openProject', filter, 'Открыть проект', 'primary')
        : '<img src="mark.png" alt="" width="68"><h1>Ваш первый кабинет</h1><p>Добавьте сотрудника и укажите отдел.<br>Для каждого отдела появится свой кабинет.</p>' +
          btn('employee', '', 'Добавить сотрудника', 'primary') +
          btn('demo', '', 'Пример 3D', 'ghost')
      stage.append(el)
    }
    if (!view)
      $('#labels').innerHTML = layout
        .map(
          (r) =>
            '<article><h3>' +
            esc(r.name) +
            '</h3>' +
            r.people.map((e) => personRow(e) + small(e.badge?.text)).join('') +
            '</article>',
        )
        .join('')
    return
  }
  const query = page.querySelector('input') === document.activeElement,
    caret = $('#search')?.selectionStart,
    scroll = page.scrollTop
  const filterPeople = ['Задачи', 'Результаты'].includes(tab)
  page.innerHTML =
    '<div class="top"><h1>' +
    tab +
    '</h1><input placeholder="Поиск" id="search" value="' +
    esc(search) +
    '">' +
    (filterPeople
      ? '<select id="owner">' +
        options([['', 'Вся команда'], ...data.employees.map((e) => [e.id, e.name])], owner) +
        '</select>'
      : '') +
    (tab === 'Задачи'
      ? '<select id="status">' +
        options([['', 'Все статусы'], ...Object.entries(statuses), ['urgent', 'Срочные']], status) +
        '</select>'
      : '') +
    '</div><div id="rows"></div>'
  list()
  page.scrollTop = scroll
  if (query) {
    $('#search').focus()
    $('#search').setSelectionRange(caret, caret)
  }
}
function personRow(e) {
  return btn(
    'person',
    e.id,
    '<span class="avatar">' +
      esc(e.name.slice(0, 1)) +
      '</span><span>' +
      esc(e.name) +
      small([e.department, e.role].filter(Boolean).join(' · ')) +
      '</span><em>' +
      jobsFor(e.id).filter((j) => j.status !== 'done').length +
      ' в плане и работе</em>',
    'row',
  )
}
function jobRow(j) {
  const p = plan(j.id)
  const info = [
    emp(j.employee)?.name,
    project(j.project)?.name,
    p.scheduled && 'План ' + date(p.scheduled),
    p.due && 'Срок ' + date(p.due),
    p.priority === 'high' && 'Высокий приоритет',
  ]
  return btn(
    'task',
    j.id,
    '<span>' +
      (flags.has(j.id) ? '<b>!</b> ' : '') +
      esc(j.title) +
      small(info.filter(Boolean).join(' · ')) +
      '</span><em class="' +
      j.status +
      '">' +
      statuses[j.status] +
      '</em>',
    'row',
  )
}
function issue(r) {
  return btn(
    'report',
    r.id,
    '<span>' +
      esc(r.title) +
      small(emp(r.employee)?.name + ' · ' + project(r.project)?.name) +
      '</span><em>' +
      date(r.date) +
      '</em>',
    'row',
  )
}
function ordered(tasks) {
  const order = Object.keys(priorities)
  return [...tasks].sort((a, b) => {
    const x = plan(a.id),
      y = plan(b.id)
    return (
      order.indexOf(x.priority || 'normal') - order.indexOf(y.priority || 'normal') ||
      (x.due || '9999').localeCompare(y.due || '9999') ||
      b.revision - a.revision
    )
  })
}
const jobs = (arr) => ordered(arr).map(jobRow).join('') || small('Задач пока нет')
function list() {
  const includes = (o) =>
    JSON.stringify(o).toLocaleLowerCase().includes(search.trim().toLocaleLowerCase())
  let html = ''
  if (tab === 'Команда') html = data.employees.filter(includes).map(personRow).join('')
  if (tab === 'Проекты')
    html = data.projects
      .filter((p) => includes([p, context(p.id)]))
      .map((p) =>
        btn(
          'openProject',
          p.id,
          '<span>' +
            esc(p.name) +
            small(
              data.employees
                .filter((e) => has(e.id, p.id))
                .map((e) => e.name)
                .join(' · '),
            ) +
            '</span><em>Открыть →</em>',
          'row',
        ),
      )
      .join('')
  if (tab === 'Задачи')
    html = ordered(data.tasks)
      .filter(
        (j) =>
          (!owner || j.employee === owner) &&
          (!status || j.status === status || (status === 'urgent' && flags.has(j.id))) &&
          includes([j, emp(j.employee), project(j.project), plan(j.id)]),
      )
      .map(jobRow)
      .join('')
  if (tab === 'Результаты')
    html = data.reports
      .filter(
        (r) => (!owner || r.employee === owner) && includes([r, emp(r.employee), project(r.project)]),
      )
      .map(issue)
      .join('')
  $('#rows').innerHTML =
    html ||
    '<p class="muted">' +
      (search || status || owner
        ? 'По этим условиям ничего нет'
        : tab === 'Результаты'
          ? 'Здесь появятся выпуски, которые ассистент сохранит командой report save.'
          : 'Записей пока нет. Нажмите «Создать».') +
      '</p>'
}
function open(action) {
  current = action
  if (!detail.open) detail.showModal()
  detail.scrollTop = 0
  return show()
}
const modify = (action, id, title) => (example ? '' : btn(action, id, title, 'soft'))
async function show() {
  const entry = current,
    { type, id } = entry
  let title = '',
    html = '',
    sub = ''
  if (type === 'department' || (type === 'project' && !id)) {
    title = id || 'Без проекта'
    html = layout
      .filter((r) => r.action.id === id)
      .flatMap((r) => r.people)
      .map(personRow)
      .join('')
  }
  if (type === 'person') {
    const e = emp(id)
    title = e.name
    sub = [e.department, e.role, e.id].filter(Boolean).join(' · ')
    html =
      modify('employee', id, 'Изменить') +
      modify('newTask', id, '＋ Задача') +
      '<h3>Проекты</h3>' +
      data.projects
        .filter((p) => has(id, p.id) || id === 'chief')
        .map((p) => btn('openProject', p.id, esc(p.name), 'soft'))
        .join('') +
      '<h3>' +
      (id === 'chief' ? 'Все задачи' : 'Задачи') +
      '</h3>' +
      jobs(jobsFor(id)) +
      '<h3>Результаты</h3>' +
      (data.reports
        .filter((r) => r.employee === id)
        .map(issue)
        .join('') || small('Пока нет выпусков'))
    html += data.universities
      .filter((u) => u.employee === id)
      .map((u) => btn('school', u.id, esc(u.name), 'row'))
      .join('')
  }
  if (type === 'project' && id) {
    const p = project(id),
      c = context(id)
    title = p.name
    sub = p.id
    html =
      modify('context', id, 'Контекст') +
      modify('notes', id, 'Личные заметки') +
      modify('assign', id, 'Участники') +
      modify('projectTask', id, '＋ Задача') +
      line('Источник', c.sourceName) +
      line('Описание', c.summary) +
      line('Решения', c.decisions) +
      line('Следующий шаг', c.next) +
      links(c.links) +
      line('Мои заметки', c.notes) +
      '<h3>Участники</h3>' +
      data.employees
        .filter((e) => has(e.id, id))
        .map(personRow)
        .join('') +
      '<h3>Задачи</h3>' +
      jobs(data.tasks.filter((j) => j.project === id)) +
      data.reports
        .filter((r) => r.project === id)
        .map(issue)
        .join('')
  }
  if (type === 'school') {
    const u = byId(data.universities, id)
    title = u.name
    sub = u.program
    html =
      line('Место', u.place) +
      line('Длительность', u.duration) +
      line('Программа', u.summary) +
      line('Финансирование', u.funding) +
      line('Сроки', u.deadline) +
      links(u.links)
    for (const r of data.universityRequirements.filter((r) => r.university === id)) {
      const c = byId(data.checklist, r.item)
      if (c)
        html += btn('task', c.task, (c.done ? '✓ ' : '') + esc(c.title) + small(r.requirement), 'row')
    }
  }
  if (type === 'report') {
    const r = byId(data.reports, id)
    title = r.title
    sub = [date(r.date), emp(r.employee).name, project(r.project).name].join(' · ')
    html =
      '<p>' +
      esc(r.summary) +
      '</p>' +
      r.items
        .map(
          (i) =>
            '<article>' +
            small([i.kind, i.source, date(i.date)].filter(Boolean).join(' · ')) +
            '<h3>' +
            esc(i.title) +
            '</h3><p>' +
            esc(i.insight) +
            '</p>' +
            line('Идея', i.angle) +
            (i.url ? links([{ url: i.url, label: 'Открыть источник' }]) : '') +
            '</article>',
        )
        .join('')
  }
  if (type === 'task') {
    const j = task(id),
      p = plan(id)
    title = j.title
    sub = emp(j.employee).name + ' · ' + project(j.project).name + ' · ' + id
    html =
      '<em class="' +
      j.status +
      '">' +
      statuses[j.status] +
      '</em> ' +
      modify('change', id, 'Изменить задачу') +
      line('Комментарий', j.note) +
      line('Приоритет', priorities[p.priority || 'normal']) +
      line('План', date(p.scheduled)) +
      line('Срок', date(p.due)) +
      '<h3>Чек-лист</h3>' +
      modify('item', '', '＋ Пункт')
    for (const c of data.checklist.filter((c) => c.task === id)) {
      html +=
        '<article>' +
        small(c.groupName + '  ' + date(c.due)) +
        '<label><input type="checkbox"' +
        attr('check', c.id) +
        (c.done ? ' checked' : '') +
        (example ? ' disabled' : '') +
        '> ' +
        esc(c.title) +
        '</label>' +
        small(c.note) +
        modify('item', c.id, 'Изменить') +
        modify('archive', c.id, 'В архив') +
        '</article>'
    }
    if (!example) {
      const archived = await api.read(['checklist', 'archived', id])
      if (archived.length)
        html +=
          '<h4>Архив</h4>' +
          archived.map((c) => modify('restore', c.id, 'Вернуть · ' + esc(c.title))).join('')
      const history = await api.read(['task', 'history', id])
      html +=
        '<h3>История</h3>' +
        history
          .reverse()
          .map(
            (h) =>
              '<article>' +
              small(new Date(h.confirmedAt).toLocaleString('ru') + ' · ' + emp(h.employee).name) +
              '<strong>' +
              statuses[h.status] +
              ' · ' +
              esc(h.title) +
              '</strong>' +
              small(h.note) +
              '</article>',
          )
          .join('')
    }
  }
  if (current === entry) detail.innerHTML = close + '<h2>' + esc(title) + '</h2>' + small(sub) + html
}
function form(action, id) {
  if (example) return
  formVersion = version
  let title,
    body = '',
    commands
  const field = (k, l, v = '', kind = 'text', required = false) =>
    '<label>' +
    l +
    (Array.isArray(kind)
      ? '<select name="' + k + '">' + options(kind, v) + '</select>'
      : kind === 'memo'
        ? '<textarea rows="3" name="' + k + '">' + esc(v) + '</textarea>'
        : '<input type="' +
          kind +
          '" name="' +
          k +
          '" value="' +
          esc(v) +
          '"' +
          (required ? ' required' : '') +
          '>') +
    '</label>'
  const ids = (items) => items.map((i) => [i.id, i.name + ' · ' + i.id])
  const uid = (prefix) => prefix + '-' + crypto.randomUUID().slice(0, 12)
  const exec = (cmd, key, fields) => [
    ...cmd.split(' '),
    key,
    ...Object.entries(fields).flatMap(([k, v]) => ['--' + k, String(v)]),
  ]
  const name = (v = '') => field('name', 'Название', v, 'text', true)
  const people = ids(data.employees)
  const projects = ids(data.projects)
  if (action === 'create') {
    title = 'Создать'
    body =
      btn('employee', '', 'Сотрудника', 'row') +
      btn('project', '', 'Проект', 'row') +
      btn('newTask', '', 'Задачу', 'row')
  } else if (action === 'employee') {
    const e = emp(id) || {}
    title = id ? 'Изменить сотрудника' : 'Новый сотрудник'
    body =
      field('name', 'Имя', e.name, 'text', true) +
      field('department', 'Отдел', e.department || (!people.length ? 'Управление' : ''), 'text', true) +
      field('role', 'Роль', e.role)
    if (!id && !emp('chief'))
      body +=
        '<label><input type="checkbox" name="chief" ' +
        (!people.length ? 'checked' : '') +
        '> Руководитель · обзор всех задач</label>'
    commands = ({ chief, ...f }) => [
      exec(id ? 'employee update' : 'employee add', id || (chief ? 'chief' : uid('person')), f),
    ]
  } else if (action === 'project') {
    title = 'Новый проект'
    body = name() + field('employee', 'Ответственный', '', [['', 'Пока не назначен'], ...people])
    commands = (f) => [exec('project add', uid('project'), f)]
  } else if (action === 'assign') {
    title = 'Участники проекта'
    if (!people.length) body = btn('employee', '', 'Сначала добавьте сотрудника', 'row')
    else {
      body =
        field('employee', 'Сотрудник', '', people) +
        field('action', 'Действие', 'assign', [
          ['assign', 'Назначить'],
          ['unassign', 'Снять назначение'],
        ]) +
        small('Сотрудники с задачами этого проекта останутся видны в нём.')
      commands = (f) => [exec('project ' + f.action, id, { employee: f.employee })]
    }
  } else if (action === 'context' || action === 'notes') {
    const c = context(id)
    title = action === 'notes' ? 'Мои заметки' : 'Контекст проекта'
    body =
      action === 'notes'
        ? field('notes', 'Личная запись', c.notes, 'memo')
        : field('source', 'Источник', c.sourceName) +
          field('summary', 'Описание', c.summary, 'memo') +
          field('decisions', 'Решения', c.decisions, 'memo') +
          field('next', 'Следующий шаг', c.next, 'memo') +
          field(
            'links',
            'Источники · по одному в строке, название | https://…',
            (c.links || []).map((l) => l.label + ' | ' + l.url).join('\n'),
            'memo',
          )
    commands = (f) => {
      if (action === 'notes') return [exec('project note', id, f)]
      f.links = JSON.stringify(
        f.links
          .split('\n')
          .filter((l) => l.trim())
          .map((l) => {
            const sep = l.lastIndexOf('|')
            if (sep < 1) throw Error('Разделите название и URL символом |')
            return { label: l.slice(0, sep).trim(), url: l.slice(sep + 1).trim() }
          }),
      )
      return [exec('project context-set', id, f)]
    }
  } else if (action === 'item') {
    const c = byId(data.checklist, id) || {}
    title = id ? 'Изменить пункт' : 'Новый пункт'
    body =
      field('title', 'Пункт', c.title, 'text', true) +
      field('group', 'Группа', c.groupName || 'Общее', 'text', true) +
      field('due', 'Срок', c.due, 'date') +
      field('note', 'Комментарий', c.note)
    commands = (f) => [
      exec(
        id ? 'checklist update' : 'checklist add',
        id || uid('check'),
        id ? f : { ...f, task: current.id },
      ),
    ]
  } else {
    const change = action === 'change',
      j = change ? task(id) : {},
      p = change ? plan(id) : {}
    title = change ? 'Изменить задачу' : 'Новая задача'
    if (!people.length || !projects.length)
      body =
        '<p>Для задачи нужны сотрудник и проект.</p>' +
        (!people.length
          ? btn('employee', '', 'Добавить сотрудника', 'row')
          : btn('project', '', 'Добавить проект', 'row'))
    else {
      body =
        field('title', 'Задача', j.title, 'text', true) +
        '<div class="pair">' +
        field('employee', 'Сотрудник', j.employee || (action === 'newTask' ? id : ''), people) +
        field('project', 'Проект', j.project || (action === 'projectTask' ? id : ''), projects) +
        field('status', 'Статус', j.status, Object.entries(statuses)) +
        field('priority', 'Приоритет', p.priority || 'normal', Object.entries(priorities)) +
        field('scheduled', 'Дата работы', p.scheduled, 'date') +
        field('due', 'Крайний срок', p.due, 'date') +
        '</div>' +
        field('note', 'Комментарий', j.note)
      commands = ({ priority, scheduled, due, ...f }) => {
        const key = change ? id : uid('task'),
          calls = []
        if (!change || Object.keys(f).some((k) => f[k] !== j[k]))
          calls.push(exec(change ? 'task update' : 'task add', key, f))
        calls.push(exec('task plan', key, { priority, scheduled, due }))
        return calls
      }
    }
  }
  alert.hidden = true
  edit.innerHTML =
    close +
    '<h2>' +
    title +
    '</h2>' +
    (commands
      ? '<form>' + body + '<button class="primary" type="submit">Сохранить</button></form>'
      : body)
  if (!edit.open) edit.showModal()
  edit.querySelector('input')?.focus()
  if (commands)
    edit.querySelector('form').onsubmit = async (e) => {
      e.preventDefault()
      const b = e.target.querySelector('button')
      b.disabled = true
      try {
        await write(commands(Object.fromEntries(new FormData(e.target))), formVersion)
      } catch (err) {
        error(err)
      } finally {
        b.disabled = false
      }
    }
}
async function write(calls, expected = version) {
  if (example) return
  await api.batch(calls, expected)
  edit.close()
  while (busy) await new Promise((r) => setTimeout(r, 15))
  await refresh(true)
}
detail.onclose = () => (current = null)
document.onclick = (e) => {
  const b = e.target.closest('button')
  if (!b || !data) return
  const { act: a, id } = b.dataset
  if (b.id === 'logo') return go('Офис')
  if (b.id === 'create') return form('create', '')
  if (!a) return
  if (a === 'close') return b.closest('dialog').close()
  if (a === 'tab') return go(id)
  if (a === 'demo' || a === 'exit') return switchDemo(a === 'demo')
  if (a === 'department' || a === 'projects') {
    mode = a === 'projects' ? 'project' : 'department'
    filter = ''
    view?.reset()
    return render()
  }
  if (a === 'link') return api.open(id)
  if (['archive', 'restore'].includes(a)) return write([['checklist', a, id]])
  if (['person', 'openProject', 'report', 'task', 'school'].includes(a))
    return open({ type: a === 'openProject' ? 'project' : a, id })
  form(a, id)
}
document.oninput = (e) => {
  if (e.target.id === 'search') {
    search = e.target.value
    list()
  }
}
document.onchange = (e) => {
  const t = e.target
  if (t.id === 'status') {
    status = t.value
    list()
  }
  if (t.id === 'owner') {
    owner = t.value
    list()
  }
  if (t.id === 'filter') {
    filter = t.value
    view?.reset()
    render()
  }
  if (t.dataset.check)
    write([['checklist', 'update', t.dataset.check, '--done', String(t.checked)]]).catch((err) => {
      t.checked = !t.checked
      error(err)
    })
}
for (const dlg of [detail, edit])
  dlg.addEventListener('click', (e) => {
    if (e.target === dlg && !dlg.matches(':hover')) dlg.close()
  })
refresh(true).catch(error)
setInterval(() => refresh().catch(error), 900)
