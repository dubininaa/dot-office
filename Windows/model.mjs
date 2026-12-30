export const day = (d = new Date()) =>
  [
    d.getFullYear(),
    String(d.getMonth() + 1).padStart(2, '0'),
    String(d.getDate()).padStart(2, '0'),
  ].join('-')
export const date = (s) => s?.split('-').reverse().join('.') || ''
export const statuses = { todo: 'К выполнению', doing: 'В работе', blocked: 'Ожидание', done: 'Готово' }
export const priorities = { high: 'Высокий', normal: 'Обычный', low: 'Низкий' }
export function badge(jobs, plans, today) {
  const recent = [...jobs].sort((a, b) => b.revision - a.revision)
  const scheduled = (j) => plans.get(j.id)?.scheduled
  const finished = (j) => day(new Date(j.completedAt || j.confirmedAt))
  const planned = recent
    .filter(
      (j) =>
        scheduled(j) && (j.status === 'todo' || (j.status === 'done' && scheduled(j) > finished(j))),
    )
    .sort((a, b) => scheduled(a).localeCompare(scheduled(b)))
  const working = recent.find((j) => j.status === 'doing'),
    due = planned.find((j) => j.status === 'todo' && scheduled(j) <= today)
  const done = recent.find((j) => j.status === 'done' && finished(j) === today)
  const j = working || due || done || planned[0] || recent.find((j) => j.status === 'blocked')
  if (!j) return
  const type = working ? 'doing' : due ? 'todo' : done ? 'done' : planned.length ? 'todo' : 'blocked'
  const text =
    { doing: '✍️ ', todo: '📅 ', done: '✅ ', blocked: '⏸ ' }[type] +
    ((type === 'doing' && j.note.match(/(?:^|\|)\s*этап:\s*([^|]+)/i)?.[1]?.trim()) || j.title)
  return { type, text, full: type === 'todo' ? date(scheduled(j)) + ' · ' + j.title : text }
}
export function deadlines(data, today) {
  const flags = new Set()
  for (const i of [...data.plans, ...data.checklist])
    if (!i.done && i.due && i.due <= today) flags.add(i.task)
  for (const j of data.tasks) if (j.status === 'done') flags.delete(j.id)
  return flags
}
export function rooms(data, mode, filter, today) {
  const plans = new Map(data.plans.map((p) => [p.task, p])),
    urgent = deadlines(data, today)
  const groups = new Map()
  for (const [look, e] of data.employees.entries()) {
    const jobs = data.tasks.filter((j) => j.employee === e.id && (!filter || j.project === filter))
    const assigned = data.assignments.filter(
      (a) => a.employee === e.id && (!filter || a.project === filter),
    )
    if (filter && !jobs.length && !assigned.length) continue
    const project =
      filter ||
      ['doing', 'blocked', 'todo', 'done'].map((s) => jobs.find((j) => j.status === s)).find(Boolean)
        ?.project ||
      assigned[0]?.project
    const key = mode === 'project' ? project : e.department
    if (!groups.has(key))
      groups.set(key, {
        name:
          mode === 'project' ? data.projects.find((p) => p.id === project)?.name || 'Без проекта' : key,
        action: { type: mode, id: key },
        people: [],
      })
    groups
      .get(key)
      .people.push({
        ...e,
        look,
        urgent: jobs.some((j) => urgent.has(j.id)),
        badge: badge(jobs, plans, today),
      })
  }
  const list = [...groups.values()]
  if (mode === 'department')
    list.sort(
      (a, b) =>
        Number(b.people.some((e) => e.id === 'chief')) - Number(a.people.some((e) => e.id === 'chief')),
    )
  return list.flatMap((r) =>
    Array.from({ length: Math.ceil(r.people.length / 3) }, (_, i) => ({
      ...r,
      name: r.name + (i ? ' · ' + (i + 1) : ''),
      people: r.people.slice(i * 3, i * 3 + 3),
    })),
  )
}
export function demo() {
  const employees = [
    ['Руководитель', 'Управление', 'Общий обзор'],
    ['Лира', 'Исследования', 'Анализ материалов'],
    ['Мята', 'Дизайн', 'Иллюстрации'],
    ['Кедр', 'Дизайн', 'Интерфейсы'],
    ['Плюш', 'Редакция', 'Тексты'],
    ['Сова', 'Обучение', 'Курсы'],
    ['Лиса', 'Обучение', 'Планы'],
    ['Луна', 'Обучение', 'Практика'],
  ].map(([name, department, role], i) => ({ id: i ? 'demo-' + i : 'chief', name, department, role }))
  const projects = ['Книга', 'Сайт', 'Курс'].map((name, i) => ({ name, id: 'p' + i }))
  const tasks = [
    'Собрать статьи',
    'Обложка',
    'Макет сайта',
    'Черновик',
    'План курса',
    'План готов',
    'Упражнения',
  ].map((title, i) => ({
    id: 't' + i,
    title,
    status: ['doing', 'todo', 'blocked', 'todo', 'todo', 'done', 'todo'][i],
    employee: employees[i + 1].id,
    project: projects[[0, 0, 1, 1, 2, 2, 2][i]].id,
    confirmedAt: new Date().toISOString(),
    note: 'Пример',
    revision: i + 1,
  }))
  return {
    employees,
    projects,
    tasks,
    checklist: [
      { id: 'sample', task: 't0', groupName: 'Материалы', title: 'Проверить даты', done: false },
    ],
    projectContexts: [],
    universities: [],
    universityRequirements: [],
    assignments: [],
    plans: [
      { task: 't1', due: day(), priority: 'high' },
      { task: 't4', scheduled: day(), priority: 'normal' },
    ],
    reports: [
      {
        id: 'example',
        title: 'Подборка недели',
        date: day(),
        employee: 'demo-1',
        project: 'p0',
        summary: 'Демонстрационный выпуск',
        items: [
          {
            title: 'Как учиться на примерах',
            source: 'Редакция',
            kind: 'Обзор',
            insight: 'Читателю легче понять правило, когда он видит его в действии.',
            angle: 'Начать главу с короткой истории.',
          },
        ],
      },
    ],
  }
}
