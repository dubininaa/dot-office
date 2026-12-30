CREATE TABLE IF NOT EXISTS projects(id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS employees(id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, department TEXT NOT NULL, role TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS tasks(id TEXT PRIMARY KEY NOT NULL);
CREATE TABLE IF NOT EXISTS events(
  seq INTEGER PRIMARY KEY AUTOINCREMENT, task TEXT NOT NULL REFERENCES tasks(id),
  title TEXT NOT NULL, project TEXT NOT NULL REFERENCES projects(id),
  employee TEXT NOT NULL REFERENCES employees(id),
  status TEXT NOT NULL CHECK(status IN ('todo','doing','blocked','done')),
  confirmedAt TEXT NOT NULL, note TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS by_task ON events(task,seq DESC);
CREATE TABLE IF NOT EXISTS probes(nonce TEXT PRIMARY KEY NOT NULL, sentAt TEXT NOT NULL, receivedAt TEXT NOT NULL DEFAULT '');
CREATE TABLE IF NOT EXISTS checklist_items(
  id TEXT PRIMARY KEY NOT NULL, task TEXT NOT NULL REFERENCES tasks(id),
  groupName TEXT NOT NULL, title TEXT NOT NULL, done INTEGER NOT NULL CHECK(done IN (0,1)),
  due TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '', updatedAt TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS checklist_by_task ON checklist_items(task);
CREATE TABLE IF NOT EXISTS checklist_archive(id TEXT PRIMARY KEY NOT NULL REFERENCES checklist_items(id), archivedAt TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS university_pages(
  id TEXT PRIMARY KEY NOT NULL, employee TEXT NOT NULL REFERENCES employees(id),
  project TEXT NOT NULL REFERENCES projects(id), name TEXT NOT NULL, program TEXT NOT NULL,
  place TEXT NOT NULL, duration TEXT NOT NULL, summary TEXT NOT NULL, funding TEXT NOT NULL,
  deadline TEXT NOT NULL, sources TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS university_requirements(
  university TEXT NOT NULL REFERENCES university_pages(id),
  item TEXT NOT NULL REFERENCES checklist_items(id), requirement TEXT NOT NULL,
  PRIMARY KEY(university,item));
CREATE TABLE IF NOT EXISTS project_assignments(project TEXT NOT NULL REFERENCES projects(id), employee TEXT NOT NULL REFERENCES employees(id), PRIMARY KEY(project,employee));
CREATE TABLE IF NOT EXISTS task_plans(task TEXT PRIMARY KEY NOT NULL REFERENCES tasks(id), priority TEXT NOT NULL CHECK(priority IN ('high','normal','low')), due TEXT NOT NULL DEFAULT '', scheduled TEXT NOT NULL DEFAULT '');
CREATE TABLE IF NOT EXISTS work_reports(
  id TEXT PRIMARY KEY NOT NULL, employee TEXT NOT NULL REFERENCES employees(id),
  project TEXT NOT NULL REFERENCES projects(id), date TEXT NOT NULL,
  title TEXT NOT NULL, summary TEXT NOT NULL, items TEXT NOT NULL, updatedAt TEXT NOT NULL
  );
CREATE INDEX IF NOT EXISTS reports_by_employee ON work_reports(employee,date DESC,id);
CREATE TABLE IF NOT EXISTS project_contexts(
  project TEXT PRIMARY KEY NOT NULL REFERENCES projects(id), sourceName TEXT NOT NULL DEFAULT '',
  summary TEXT NOT NULL DEFAULT '', decisions TEXT NOT NULL DEFAULT '', next TEXT NOT NULL DEFAULT '',
  links TEXT NOT NULL DEFAULT '[]', importedAt TEXT NOT NULL DEFAULT '',
  notes TEXT NOT NULL DEFAULT '', notesUpdatedAt TEXT NOT NULL DEFAULT '');
PRAGMA user_version=1;
