import Foundation
import SQLite3

struct OfficeError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

enum Stage: String, Codable, CaseIterable, Identifiable {
    case todo, doing, blocked, done
    var id: String { rawValue }
    var title: String {
        switch self {
        case .todo: return "К выполнению"
        case .doing: return "В работе"
        case .blocked: return "Заблокировано"
        case .done: return "Готово"
        }
    }
}

struct Project: Codable, Identifiable { let id, name: String }
struct ProjectContext: Codable, Identifiable {
    let project, sourceName, summary, decisions, next, importedAt, notes, notesUpdatedAt: String
    let links: [UniversitySource]
    var id: String { project }
}
struct ProjectAssignment: Codable, Identifiable {
    let project, employee: String
    var id: String { project + ":" + employee }
}
enum Priority: String, Codable, CaseIterable, Identifiable {
    case high, normal, low
    var id: String { rawValue }
    var title: String { switch self { case .high: return "Высокий"; case .normal: return "Обычный"; case .low: return "Низкий" } }
    var order: Int { Self.allCases.firstIndex(of:self) ?? 1 }
}
struct TaskPlan: Codable, Identifiable {
    let task: String
    let priority: Priority
    let due: String
    var scheduled: String? = nil
    var id: String { task }
}
struct Employee: Codable, Identifiable { let id, name, department, role: String }
struct Event: Codable, Identifiable {
    let id: Int
    let task: String
    let status: Stage
    let confirmedAt, note, employee, project, title: String
}
struct Job: Codable, Identifiable {
    let id, title, project, employee: String
    let status: Stage
    let confirmedAt, note: String
    let revision: Int
    var completedAt: String? = nil
}
extension Job {
    // Activity is a confirmed task update, not invented real-time telemetry.
    var currentActivity:String? {
        guard status == .doing else {return nil}
        for part in note.components(separatedBy:"|") {
            let item=part.trimmingCharacters(in:.whitespacesAndNewlines)
            if item.lowercased().hasPrefix("этап:") {
                let value=String(item.dropFirst(5)).trimmingCharacters(in:.whitespacesAndNewlines)
                if !value.isEmpty {return value}
            }
        }
        return title
    }
}
// A bubble represents recorded state, never simulated execution.
enum WorkBadgeKind: String, Equatable {
    case planned, working, finished, waiting
    var title: String {
        switch self {
        case .planned: return "Запланировано"
        case .working: return "В работе"
        case .finished: return "Выполнено сегодня"
        case .waiting: return "Ожидание"
        }
    }
    var symbol: String {
        switch self {
        case .planned: return "calendar"
        case .working: return "pencil.line"
        case .finished: return "checkmark.circle.fill"
        case .waiting: return "pause.circle.fill"
        }
    }
}
struct WorkBadge: Equatable {
    let kind: WorkBadgeKind
    let task, text, detail: String
}
func eventDay(_ stamp: String, zone: TimeZone = .current) -> String? {
    let f=ISO8601DateFormatter()
    f.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
    guard let date=f.date(from:stamp) ?? ISO8601DateFormatter().date(from:stamp) else {return nil}
    return officeDay(date,zone:zone)
}
struct ChecklistItem: Codable, Identifiable {
    let id, task, groupName, title, due, note, updatedAt: String
    let done: Bool
}
struct UniversityPage: Codable, Identifiable {
    let id, employee, project, name, program, place, duration, summary, funding, deadline: String
    let links: [UniversitySource]
}
struct UniversitySource: Codable, Identifiable {
    let label, url: String
    var id: String { url }
}
struct UniversityRequirement: Codable, Identifiable {
    let university, item, requirement: String
    var id: String { university + ":" + item }
}
struct Probe: Codable { let nonce, sentAt, receivedAt: String }
enum DeadlineFlag: String {
    case today, overdue
    var title:String {self == .today ? "Срок сегодня" : "Просрочено"}
}
func officeDay(_ date:Date=Date(), zone:TimeZone = .current) -> String {
    var cal=Calendar(identifier:.gregorian);cal.timeZone=zone
    let parts=cal.dateComponents([.year,.month,.day],from:date)
    return String(format:"%04d-%02d-%02d",parts.year ?? 0,parts.month ?? 0,parts.day ?? 0)
}
// Keep sortable ISO dates in SQLite/CLI, use Russian calendar dates in all task UI.
func displayDue(_ iso:String)->String {
    if iso.isEmpty {return ""}
    let p=iso.split(separator:"-",omittingEmptySubsequences:false)
    return p.count==3 ? p.reversed().joined(separator:".") : iso
}
func inputDue(_ raw:String) throws -> String {
    let value=raw.trimmingCharacters(in:.whitespacesAndNewlines)
    if value.isEmpty {return ""}
    let f=DateFormatter()
    f.locale=Locale(identifier:"en_US_POSIX")
    f.calendar=Calendar(identifier:.gregorian)
    f.timeZone=TimeZone(secondsFromGMT:0)
    f.isLenient=false
    f.dateFormat=value.contains(".") ? "dd.MM.yyyy" : "yyyy-MM-dd"
    guard let date=f.date(from:value), f.string(from:date)==value else {
        throw OfficeError("Введи действительную дату в формате ДД.ММ.ГГГГ или оставь поле пустым.")
    }
    f.dateFormat="yyyy-MM-dd"
    return f.string(from:date)
}
// A durable issue, separate from the task's current status and its short note.
struct ReportItem: Codable, Equatable {
    let title, source, date, kind, insight, angle, url: String
}
struct WorkReport: Codable, Identifiable, Equatable {
    let id, employee, project, date, title, summary, updatedAt: String
    let items:[ReportItem]
}
struct Snapshot: Codable {
    var projects: [Project] = []
    var employees: [Employee] = []
    var tasks: [Job] = []
    var probe: Probe?
    var checklist: [ChecklistItem] = []
    var universities: [UniversityPage] = []
    var universityRequirements: [UniversityRequirement] = []
    var assignments: [ProjectAssignment] = []
    var plans: [TaskPlan] = []
    var projectContexts: [ProjectContext] = []
    var reports: [WorkReport] = []
    // Only explicit task/checklist due dates count, not a high priority with no date.
    func deadlineFlags(on day:String) -> [String:DeadlineFlag] {
        let open=Set(tasks.filter{$0.status != .done}.map(\.id))
        var flags:[String:DeadlineFlag]=[:]
        func consider(_ task:String,_ due:String) {
            guard open.contains(task),!due.isEmpty,due<=day else {return}
            let flag:DeadlineFlag=due<day ? .overdue:.today
            if flags[task] != .overdue {flags[task]=flag}
        }
        for item in plans {consider(item.task,item.due)}
        for item in checklist where !item.done {consider(item.task,item.due)}
        return flags
    }
    func workBadge(for jobs: [Job], on today: String, zone: TimeZone = .current) -> WorkBadge? {
        let recent=jobs.sorted{$0.revision > $1.revision}
        func badge(_ job:Job,_ kind:WorkBadgeKind,_ label:String,_ detail:String)->WorkBadge {
            WorkBadge(kind:kind,task:job.id,text:label,detail:detail)
        }
        if let j=recent.first(where:{$0.status == .doing}) {
            return badge(j,.working,j.currentActivity ?? j.title,j.title)
        }
        let planned=recent.filter { j in
            guard let day=plan(j.id).scheduled,!day.isEmpty else {return false}
            if j.status == .todo {return true}
            if j.status == .done,let finished=eventDay(j.completedAt ?? j.confirmedAt,zone:zone) {
                return day > finished
            }
            return false
        }.sorted {
            let a=plan($0.id).scheduled ?? "", b=plan($1.id).scheduled ?? ""
            return a == b ? $0.revision > $1.revision : a < b
        }
        if let j=planned.first(where:{(plan($0.id).scheduled ?? "") <= today && $0.status == .todo}) {
            let d=plan(j.id).scheduled ?? ""
            return badge(j,.planned,j.title,d == today ? "Сегодня" : "План: "+displayDue(d))
        }
        if let j=recent.first(where:{$0.status == .done && eventDay($0.completedAt ?? $0.confirmedAt,zone:zone) == today}) {
            return badge(j,.finished,j.title,"Сегодня")
        }
        if let j=planned.first {
            return badge(j,.planned,j.title,"План: "+displayDue(plan(j.id).scheduled ?? ""))
        }
        if let j=recent.first(where:{$0.status == .blocked}) {
            return badge(j,.waiting,j.title,"Ожидание")
        }
        // Unscheduled backlog is not work planned for today.
        return nil
    }
    func reportsFor(_ employee:String, project:String?=nil) -> [WorkReport] { reports.filter{$0.employee==employee && (project==nil || $0.project==project)}.sorted{ $0.date == $1.date ? $0.id > $1.id : $0.date > $1.date } }
    func context(_ project:String) -> ProjectContext? {projectContexts.first{$0.project==project}}
    func hasProject(_ employee:String, _ project:String) -> Bool {
        assignments.contains { $0.employee == employee && $0.project == project } ||
        tasks.contains { $0.employee == employee && $0.project == project }
    }
    func projectsFor(_ employee:String) -> [Project] { projects.filter { hasProject(employee,$0.id) } }
    func plan(_ task:String) -> TaskPlan { plans.first { $0.task == task } ?? TaskPlan(task:task,priority:.normal,due:"") }
    func ordered(_ jobs:[Job]) -> [Job] {
        jobs.sorted { a,b in
            let x=plan(a.id),y=plan(b.id)
            if x.priority != y.priority { return x.priority.order < y.priority.order }
            if x.due != y.due { return (x.due.isEmpty ? "9999" : x.due) < (y.due.isEmpty ? "9999" : y.due) }
            return a.revision > b.revision
        }
    }
    var departments: [String] {
        Set(employees.map(\.department)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
    func person(_ id: String) -> Employee? { employees.first { $0.id == id } }
    func project(_ id: String) -> Project? { projects.first { $0.id == id } }
}
func timestamp() -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.string(from: Date())
}

final class OfficeStore {
    static var directory: URL {
        if let path = ProcessInfo.processInfo.environment["DOT_HOME"], !path.isEmpty {
            return URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ru.local.dot-office.public", isDirectory: true)
    }
    let file: URL
    private var db: OpaquePointer?
    init() throws {
        let directory = Self.directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        file = directory.appendingPathComponent("office.sqlite3")
        guard sqlite3_open_v2(file.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK else {
            throw OfficeError("Не удалось открыть базу: " + file.path)
        }
        sqlite3_busy_timeout(db, 4000)
        try run("PRAGMA foreign_keys=ON")
        let schema = try rows("PRAGMA user_version")[0][0]
        if schema == "0" {
            try transaction {
                try run("CREATE TABLE IF NOT EXISTS projects(id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL)")
                try run("CREATE TABLE IF NOT EXISTS employees(id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, department TEXT NOT NULL, role TEXT NOT NULL)")
                try run("CREATE TABLE IF NOT EXISTS tasks(id TEXT PRIMARY KEY NOT NULL)")
                try run("""
                CREATE TABLE IF NOT EXISTS events(
                    seq INTEGER PRIMARY KEY AUTOINCREMENT, task TEXT NOT NULL REFERENCES tasks(id),
                    title TEXT NOT NULL, project TEXT NOT NULL REFERENCES projects(id),
                    employee TEXT NOT NULL REFERENCES employees(id),
                    status TEXT NOT NULL CHECK(status IN ('todo','doing','blocked','done')),
                    confirmedAt TEXT NOT NULL, note TEXT NOT NULL)
                """)
                try run("CREATE INDEX IF NOT EXISTS by_task ON events(task,seq DESC)")
                try run("CREATE TABLE IF NOT EXISTS probes(nonce TEXT PRIMARY KEY NOT NULL, sentAt TEXT NOT NULL, receivedAt TEXT NOT NULL DEFAULT '')")
                try run("PRAGMA user_version=1")
            }
        } else if schema != "1" { throw OfficeError("Неизвестная версия базы: " + schema) }
        // Additive schema keeps version 1 readable by the previous app.
        if try rows("SELECT 1 FROM sqlite_master WHERE type='table' AND name='checklist_items'").isEmpty {
            try transaction {
                try run("""
                CREATE TABLE IF NOT EXISTS checklist_items(
                    id TEXT PRIMARY KEY NOT NULL, task TEXT NOT NULL REFERENCES tasks(id),
                    groupName TEXT NOT NULL, title TEXT NOT NULL, done INTEGER NOT NULL CHECK(done IN (0,1)),
                    due TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '', updatedAt TEXT NOT NULL)
                """)
                try run("CREATE INDEX IF NOT EXISTS checklist_by_task ON checklist_items(task)")
            }
        }
        if try rows("SELECT 1 FROM sqlite_master WHERE type='table' AND name='university_pages'").isEmpty {
            try transaction {
                try run("CREATE TABLE IF NOT EXISTS checklist_archive(id TEXT PRIMARY KEY NOT NULL REFERENCES checklist_items(id), archivedAt TEXT NOT NULL)")
                try run("""
                CREATE TABLE IF NOT EXISTS university_pages(
                    id TEXT PRIMARY KEY NOT NULL, employee TEXT NOT NULL REFERENCES employees(id),
                    project TEXT NOT NULL REFERENCES projects(id), name TEXT NOT NULL, program TEXT NOT NULL,
                    place TEXT NOT NULL, duration TEXT NOT NULL, summary TEXT NOT NULL, funding TEXT NOT NULL,
                    deadline TEXT NOT NULL, sources TEXT NOT NULL)
                """)
                try run("""
                CREATE TABLE IF NOT EXISTS university_requirements(
                    university TEXT NOT NULL REFERENCES university_pages(id),
                    item TEXT NOT NULL REFERENCES checklist_items(id), requirement TEXT NOT NULL,
                    PRIMARY KEY(university,item))
                """)
            }
        }
        if try rows("SELECT 1 FROM sqlite_master WHERE type='table' AND name='project_assignments'").isEmpty {
            try transaction {
                try run("CREATE TABLE IF NOT EXISTS project_assignments(project TEXT NOT NULL REFERENCES projects(id), employee TEXT NOT NULL REFERENCES employees(id), PRIMARY KEY(project,employee))")
                try run("CREATE TABLE IF NOT EXISTS task_plans(task TEXT PRIMARY KEY NOT NULL REFERENCES tasks(id), priority TEXT NOT NULL CHECK(priority IN ('high','normal','low')), due TEXT NOT NULL DEFAULT '')")
            }
        }
        if try !rows("SELECT name FROM pragma_table_info('task_plans')").contains(where:{$0[0]=="scheduled"}) {
            try transaction {
                if try !rows("SELECT name FROM pragma_table_info('task_plans')").contains(where:{$0[0]=="scheduled"}) {
                    try run("ALTER TABLE task_plans ADD COLUMN scheduled TEXT NOT NULL DEFAULT ''")
                }
            }
        }
        try run("""
        CREATE TABLE IF NOT EXISTS work_reports(
          id TEXT PRIMARY KEY NOT NULL, employee TEXT NOT NULL REFERENCES employees(id),
          project TEXT NOT NULL REFERENCES projects(id), date TEXT NOT NULL,
          title TEXT NOT NULL, summary TEXT NOT NULL, items TEXT NOT NULL, updatedAt TEXT NOT NULL
        )
        """)
        try run("CREATE INDEX IF NOT EXISTS reports_by_employee ON work_reports(employee,date DESC,id)")
        try run("""
        CREATE TABLE IF NOT EXISTS project_contexts(
          project TEXT PRIMARY KEY NOT NULL REFERENCES projects(id), sourceName TEXT NOT NULL DEFAULT '',
          summary TEXT NOT NULL DEFAULT '', decisions TEXT NOT NULL DEFAULT '', next TEXT NOT NULL DEFAULT '',
          links TEXT NOT NULL DEFAULT '[]', importedAt TEXT NOT NULL DEFAULT '',
          notes TEXT NOT NULL DEFAULT '', notesUpdatedAt TEXT NOT NULL DEFAULT '')
        """)
    }
    deinit { sqlite3_close(db) }

    private func failure() -> OfficeError { OfficeError(String(cString: sqlite3_errmsg(db))) }
    private func rows(_ sql: String, _ args: [String] = []) throws -> [[String]] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(statement) }
        for (i, arg) in args.enumerated() {
            guard sqlite3_bind_text(statement, Int32(i+1), arg.precomposedStringWithCanonicalMapping, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) == SQLITE_OK else { throw failure() }
        }
        var result: [[String]] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_DONE: return result
            case SQLITE_ROW:
                result.append((0..<sqlite3_column_count(statement)).map { String(cString: sqlite3_column_text(statement, $0)) })
            default: throw failure()
            }
        }
    }
    private func run(_ sql: String, _ args: [String] = []) throws { _ = try rows(sql, args) }
    private func transaction<T>(_ begin: String = "BEGIN IMMEDIATE", _ body: () throws -> T) throws -> T {
        try run(begin)
        do {
            let value = try body()
            try run("COMMIT")
            return value
        } catch { try? run("ROLLBACK"); throw error }
    }
    private func field(_ raw: String, _ label: String, max: Int = 140, optional: Bool = false) throws -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        guard (optional || !s.isEmpty), s.count <= max, !s.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
            throw OfficeError("Проверьте поле «\(label)». Допускается одна строка до \(max) символов.")
        }
        return s
    }
    private func newID(_ raw: String, _ table: String) throws -> String {
        let id = try field(raw, "ID", max: 80)
        guard !id.hasPrefix("-"), !id.contains(where: \.isWhitespace) else { throw OfficeError("ID должен быть без пробелов и не начинаться с дефиса.") }
        guard try rows("SELECT 1 FROM \(table) WHERE id=?", [id]).isEmpty else { throw OfficeError("ID «\(id)» уже занят. Для изменения задачи используйте task update.") }
        return id
    }
    func addProject(id: String, name: String, owner: String? = nil) throws -> Project {
        try transaction {
            let p = Project(id: try newID(id, "projects"), name: try field(name, "Название"))
            try run("INSERT INTO projects VALUES(?,?)", [p.id, p.name])
            if let owner, !owner.isEmpty {
                guard try !rows("SELECT 1 FROM employees WHERE id=?",[owner]).isEmpty else {throw OfficeError("Сотрудник не найден.")}
                try run("INSERT INTO project_assignments VALUES(?,?)",[p.id,owner])
            }
            return p
        }
    }
    func addEmployee(id: String, name: String, department: String, role: String = "") throws -> Employee {
        try transaction {
            let person = Employee(id: try newID(id, "employees"), name: try field(name, "Имя"), department: try field(department, "Отдел"), role: try field(role, "Должность", optional: true))
            try run("INSERT INTO employees VALUES(?,?,?,?)", [person.id, person.name, person.department, person.role])
            return person
        }
    }
    private func multiline(_ raw:String, _ label:String, max:Int=16000) throws -> String {
        let s=raw.trimmingCharacters(in:.whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        guard s.count<=max, !s.unicodeScalars.contains(where:{$0.value==0}) else {throw OfficeError("Проверьте поле «"+label+"».")}
        return s
    }
    func projectContext(_ id:String) throws -> ProjectContext {
        guard try !rows("SELECT 1 FROM projects WHERE id=?",[id]).isEmpty else {throw OfficeError("Проект не найден.")}
        if let r=try rows("SELECT project,sourceName,summary,decisions,next,links,importedAt,notes,notesUpdatedAt FROM project_contexts WHERE project=?",[id]).first {
            return try decodeProjectContext(r)
        }
        return ProjectContext(project:id,sourceName:"",summary:"",decisions:"",next:"",importedAt:"",notes:"",notesUpdatedAt:"",links:[])
    }
    private func decodeProjectContext(_ r:[String]) throws -> ProjectContext {
        let links=try JSONDecoder().decode([UniversitySource].self,from:Data(r[5].utf8))
        return ProjectContext(project:r[0],sourceName:r[1],summary:r[2],decisions:r[3],next:r[4],importedAt:r[6],notes:r[7],notesUpdatedAt:r[8],links:links)
    }
    func projectContexts() throws -> [ProjectContext] {
        try rows("SELECT project,sourceName,summary,decisions,next,links,importedAt,notes,notesUpdatedAt FROM project_contexts ORDER BY rowid").map(decodeProjectContext)
    }
    func updateProjectContext(_ id:String,sourceName:String,summary:String,decisions:String,next:String,links:String) throws -> ProjectContext {
        try transaction {
            _=try projectContext(id)
            let refs=try JSONDecoder().decode([UniversitySource].self,from:Data(links.utf8))
            guard refs.count<=40, Set(refs.map(\.url)).count==refs.count,refs.allSatisfy({URL(string:$0.url)?.scheme=="https" && URL(string:$0.url)?.host != nil && !$0.label.isEmpty}) else {throw OfficeError("Источники: уникальные HTTPS-ссылки, до 40.")}
            try run("""
            INSERT INTO project_contexts(project,sourceName,summary,decisions,next,links,importedAt) VALUES(?,?,?,?,?,?,?)
            ON CONFLICT(project) DO UPDATE SET sourceName=excluded.sourceName,summary=excluded.summary,decisions=excluded.decisions,next=excluded.next,links=excluded.links,importedAt=excluded.importedAt
            """,[id,try field(sourceName,"Проект ChatGPT",max:200,optional:true),try multiline(summary,"Контекст"),try multiline(decisions,"Решения"),try multiline(next,"Следующие шаги"),links,timestamp()])
            return try projectContext(id)
        }
    }
    func updateProjectNotes(_ id:String,notes:String,expected:String?=nil) throws -> ProjectContext {
        try transaction {
            let old=try projectContext(id)
            if let expected,old.notesUpdatedAt != expected {throw OfficeError("Заметки изменились. Загрузите актуальную версию.")}
            try run("""
            INSERT INTO project_contexts(project,notes,notesUpdatedAt) VALUES(?,?,?)
            ON CONFLICT(project) DO UPDATE SET notes=excluded.notes,notesUpdatedAt=excluded.notesUpdatedAt
            """,[id,try multiline(notes,"Заметки"),timestamp()])
            return try projectContext(id)
        }
    }
    func assignProject(_ project:String, employee:String, assign:Bool=true) throws -> ProjectAssignment {
        try transaction {
            guard try !rows("SELECT 1 FROM projects WHERE id=?",[project]).isEmpty,
                  try !rows("SELECT 1 FROM employees WHERE id=?",[employee]).isEmpty else { throw OfficeError("Проект или сотрудник не найден.") }
            if assign { try run("INSERT OR IGNORE INTO project_assignments VALUES(?,?)",[project,employee]) }
            else { try run("DELETE FROM project_assignments WHERE project=? AND employee=?",[project,employee]) }
            return ProjectAssignment(project:project,employee:employee)
        }
    }
    func updateEmployee(_ id:String,name:String?=nil,department:String?=nil,role:String?=nil) throws -> Employee {
        try transaction {
            guard let r=try rows("SELECT id,name,department,role FROM employees WHERE id=?",[id]).first else {throw OfficeError("Сотрудник не найден.")}
            let e=Employee(id:id,name:try field(name ?? r[1],"Имя"),department:try field(department ?? r[2],"Отдел"),role:try field(role ?? r[3],"Должность",optional:true))
            try run("UPDATE employees SET name=?,department=?,role=? WHERE id=?",[e.name,e.department,e.role,id])
            return e
        }
    }
    func updatePlan(_ id:String, priority:Priority?=nil, due:String?=nil, scheduled:String?=nil) throws -> TaskPlan {
        try transaction {
            _=try job(id)
            let r=try rows("SELECT priority,due,scheduled FROM task_plans WHERE task=?",[id]).first
            let p=priority ?? r.flatMap {Priority(rawValue:$0[0])} ?? .normal
            let d=try validateDue(due ?? r?[1] ?? "")
            let day=try validateDue(scheduled ?? r?[2] ?? "")
            try run("INSERT INTO task_plans(task,priority,due,scheduled) VALUES(?,?,?,?) ON CONFLICT(task) DO UPDATE SET priority=excluded.priority,due=excluded.due,scheduled=excluded.scheduled",[id,p.rawValue,d,day])
            return TaskPlan(task:id,priority:p,due:d,scheduled:day.isEmpty ? nil : day)
        }
    }
    // A task has one permanent key. Its current state is always its last committed event.
    private let latest = """
    SELECT task,title,project,employee,status,confirmedAt,note,seq,
    CASE WHEN status='done' THEN COALESCE((SELECT confirmedAt FROM events c
      WHERE c.task=tasks.id AND c.status='done' AND c.seq > COALESCE((SELECT MAX(n.seq) FROM events n WHERE n.task=tasks.id AND n.status<>'done'),0)
      ORDER BY c.seq LIMIT 1),'') ELSE '' END FROM tasks JOIN events
    ON seq=(SELECT seq FROM events e WHERE e.task=tasks.id ORDER BY seq DESC LIMIT 1)
    """
    private func decode(_ r: [String]) throws -> Job {
        guard let stage = Stage(rawValue: r[4]), let seq = Int(r[7]) else { throw OfficeError("Повреждённая запись задачи.") }
        return Job(id: r[0], title: r[1], project: r[2], employee: r[3], status: stage, confirmedAt: r[5], note: r[6], revision: seq, completedAt:r.count > 8 && !r[8].isEmpty ? r[8] : nil)
    }
    func job(_ id: String) throws -> Job {
        guard let r = try rows(latest + " WHERE tasks.id=?", [id]).first else { throw OfficeError("Задача «\(id)» не найдена.") }
        return try decode(r)
    }
    func history(_ id: String) throws -> [Event] {
        let list = try rows("SELECT task,title,project,employee,status,confirmedAt,note,seq FROM events WHERE task=? ORDER BY seq", [id])
        guard !list.isEmpty else { throw OfficeError("Задача «\(id)» не найдена.") }
        return try list.map {
            let item = try decode($0)
            return Event(id: item.revision, task: item.id, status: item.status, confirmedAt: item.confirmedAt, note: item.note, employee: item.employee, project: item.project, title: item.title)
        }
    }
    func save(id: String, create: Bool, title: String? = nil, project: String? = nil, employee: String? = nil, status: Stage? = nil, note: String = "", expected: Int? = nil) throws -> Job {
        try transaction {
            let key = create ? try newID(id, "tasks") : id
            let old = create ? nil : try job(key)
            if let expected, old?.revision != expected { throw OfficeError("Задача изменилась. Откройте её заново и проверьте новый статус.") }
            let name = try field(title ?? old?.title ?? "", "Задача", max: 300)
            let pid = project ?? old?.project ?? ""
            let eid = employee ?? old?.employee ?? ""
            guard try !rows("SELECT 1 FROM projects WHERE id=?", [pid]).isEmpty else { throw OfficeError("Проект «\(pid)» не найден.") }
            guard try !rows("SELECT 1 FROM employees WHERE id=?", [eid]).isEmpty else { throw OfficeError("Сотрудник «\(eid)» не найден.") }
            let comment = try field(note, "Комментарий", max: 1200, optional: true)
            if create { try run("INSERT INTO tasks VALUES(?)", [key]) }
            else if title == nil && project == nil && employee == nil && status == nil && comment.isEmpty { throw OfficeError("Укажите статус, комментарий или новое значение поля.") }
            try run("INSERT INTO events(task,title,project,employee,status,confirmedAt,note) VALUES(?,?,?,?,?,?,?)",
                    [key, name, pid, eid, (status ?? old?.status ?? .todo).rawValue, timestamp(), comment])
            return try job(key)
        }
    }
    private func decodeChecklist(_ r: [String]) -> ChecklistItem {
        ChecklistItem(id:r[0], task:r[1], groupName:r[2], title:r[3], due:r[5], note:r[6], updatedAt:r[7], done:r[4]=="1")
    }
    private func validateDue(_ raw: String) throws -> String {
        let value = try field(raw,"Срок",max:10,optional:true)
        if value.isEmpty { return value }
        let f = DateFormatter(); f.locale=Locale(identifier:"en_US_POSIX"); f.timeZone=TimeZone(secondsFromGMT:0)
        f.dateFormat="yyyy-MM-dd"; f.isLenient=false
        guard let date=f.date(from:value), f.string(from:date)==value else {throw OfficeError("Срок: YYYY-MM-DD либо пусто")}
        return value
    }
    func checklistItems(task: String? = nil, archived: Bool = false) throws -> [ChecklistItem] {
        let sql = "SELECT id,task,groupName,title,done,due,note,updatedAt FROM checklist_items WHERE "
        let condition = archived ? "id IN (SELECT id FROM checklist_archive)" : "id NOT IN (SELECT id FROM checklist_archive)"
        return try rows(sql + condition + (task == nil ? "" : " AND task=?") + " ORDER BY rowid", task.map{[$0]} ?? []).map(decodeChecklist)
    }
    func archiveChecklist(_ id: String, archive: Bool) throws -> ChecklistItem {
        try transaction {
            let item=try checklistItem(id)
            if archive {
                guard try rows("SELECT 1 FROM university_requirements WHERE item=?", [id]).isEmpty else {throw OfficeError("Пункт связан с университетом. Сначала измените связи.")}
                try run("INSERT OR IGNORE INTO checklist_archive VALUES(?,?)",[id,timestamp()])
            } else {try run("DELETE FROM checklist_archive WHERE id=?",[id])}
            return item
        }
    }
    private func decodeUniversity(_ r:[String]) throws -> UniversityPage {
        let links=try JSONDecoder().decode([UniversitySource].self,from:Data(r[10].utf8))
        return UniversityPage(id:r[0],employee:r[1],project:r[2],name:r[3],program:r[4],place:r[5],duration:r[6],summary:r[7],funding:r[8],deadline:r[9],links:links)
    }
    func universities(employee: String? = nil) throws -> [UniversityPage] {
        let sql="SELECT id,employee,project,name,program,place,duration,summary,funding,deadline,sources FROM university_pages"
        return try rows(sql+(employee == nil ? "" : " WHERE employee=?")+" ORDER BY rowid",employee.map{[$0]} ?? []).map(decodeUniversity)
    }
    func university(_ id:String) throws -> UniversityPage {
        guard let r=try rows("SELECT id,employee,project,name,program,place,duration,summary,funding,deadline,sources FROM university_pages WHERE id=?",[id]).first else {throw OfficeError("Страница университета не найдена.")}
        return try decodeUniversity(r)
    }
    func universityRequirements(university: String? = nil) throws -> [UniversityRequirement] {
        let sql="SELECT university,item,requirement FROM university_requirements"
        return try rows(sql+(university == nil ? "" : " WHERE university=?")+" ORDER BY rowid",university.map{[$0]} ?? []).map{UniversityRequirement(university:$0[0],item:$0[1],requirement:$0[2])}
    }
    func addUniversity(id:String,employee:String,project:String,name:String,program:String,place:String,duration:String,summary:String,funding:String,deadline:String,sources:String) throws -> UniversityPage {
        try transaction {
            let key=try newID(id,"university_pages")
            guard try !rows("SELECT 1 FROM employees WHERE id=?",[employee]).isEmpty, try !rows("SELECT 1 FROM projects WHERE id=?",[project]).isEmpty else {throw OfficeError("Не найден проект или сотрудник.")}
            let links=try JSONDecoder().decode([UniversitySource].self,from:Data(sources.utf8))
            guard links.count<=10, links.allSatisfy({ URL(string:$0.url)?.scheme=="https" && URL(string:$0.url)?.host != nil && !$0.label.isEmpty }) else {throw OfficeError("Ссылки должны быть HTTPS, до 10 источников.")}
            let values=[key,employee,project,try field(name,"Название",max:200),try field(program,"Программа",max:200),try field(place,"Место",max:200),try field(duration,"Длительность",max:100),try field(summary,"Описание",max:1500),try field(funding,"Финансирование",max:1500),try field(deadline,"Сроки",max:600),sources]
            try run("INSERT INTO university_pages VALUES(?,?,?,?,?,?,?,?,?,?,?)",values)
            return try university(key)
        }
    }
    func linkUniversity(_ id:String,item:String,requirement:String) throws -> UniversityRequirement {
        try transaction {
            let page=try university(id), doc=try checklistItem(item), task=try job(doc.task)
            guard task.project==page.project,task.employee==page.employee,try rows("SELECT 1 FROM checklist_archive WHERE id=?",[item]).isEmpty else {throw OfficeError("Пункт должен относиться к тому же проекту и сотруднику и быть активным.")}
            let detail=try field(requirement,"Требование",max:1000,optional:true)
            try run("INSERT INTO university_requirements VALUES(?,?,?) ON CONFLICT(university,item) DO UPDATE SET requirement=excluded.requirement",[id,item,detail])
            return UniversityRequirement(university:id,item:item,requirement:detail)
        }
    }
    private func checklistItem(_ id: String) throws -> ChecklistItem {
        guard let r = try rows("SELECT id,task,groupName,title,done,due,note,updatedAt FROM checklist_items WHERE id=?", [id]).first else {throw OfficeError("Пункт чек-листа не найден.")}
        return decodeChecklist(r)
    }
    func addChecklist(id: String, task: String, group: String, title: String, due: String = "", note: String = "") throws -> ChecklistItem {
        try transaction {
            let key=try newID(id,"checklist_items"); _=try job(task)
            let g=try field(group,"Группа",max:140), t=try field(title,"Пункт",max:300)
            let d=try validateDue(due), n=try field(note,"Комментарий",max:1200,optional:true)
            try run("INSERT INTO checklist_items(id,task,groupName,title,done,due,note,updatedAt) VALUES(?,?,?,?,0,?,?,?)",[key,task,g,t,d,n,timestamp()])
            return try checklistItem(key)
        }
    }
    func updateChecklist(id: String, group: String? = nil, title: String? = nil, done: Bool? = nil, due: String? = nil, note: String? = nil) throws -> ChecklistItem {
        try transaction {
            let old=try checklistItem(id)
            guard try rows("SELECT 1 FROM checklist_archive WHERE id=?",[id]).isEmpty else {throw OfficeError("Пункт в архиве. Сначала восстановите его.")}
            let g=try field(group ?? old.groupName,"Группа",max:140), t=try field(title ?? old.title,"Пункт",max:300)
            let d=try validateDue(due ?? old.due), n=try field(note ?? old.note,"Комментарий",max:1200,optional:true)
            try run("UPDATE checklist_items SET groupName=?,title=?,done=?,due=?,note=?,updatedAt=? WHERE id=?",[g,t,(done ?? old.done) ? "1":"0",d,n,timestamp(),id])
            return try checklistItem(id)
        }
    }
    private func decodeReport(_ r:[String]) throws -> WorkReport {
        let items=try JSONDecoder().decode([ReportItem].self,from:Data(r[6].utf8))
        return WorkReport(id:r[0],employee:r[1],project:r[2],date:r[3],title:r[4],summary:r[5],updatedAt:r[7],items:items)
    }
    private let reportSelect="SELECT id,employee,project,date,title,summary,items,updatedAt FROM work_reports"
    func reports(employee:String?=nil) throws -> [WorkReport] {
        try rows(reportSelect+(employee==nil ? "" : " WHERE employee=?")+" ORDER BY date DESC,id DESC",employee.map{[$0]} ?? []).map(decodeReport)
    }
    func report(_ id:String) throws -> WorkReport {
        guard let r=try rows(reportSelect+" WHERE id=?",[id]).first else {throw OfficeError("Выпуск не найден.")}
        return try decodeReport(r)
    }
    func saveReport(id:String,employee:String,project:String,date:String,title:String,summary:String,itemsJSON:String) throws -> WorkReport {
        try transaction {
            let key=try field(id,"ID",max:80)
            guard !key.hasPrefix("-"),!key.contains(where:\.isWhitespace) else {throw OfficeError("ID выпуска должен быть без пробелов.")}
            guard try !rows("SELECT 1 FROM employees WHERE id=?",[employee]).isEmpty,
                  try !rows("SELECT 1 FROM projects WHERE id=?",[project]).isEmpty else {throw OfficeError("Сотрудник или проект не найден.")}
            let day=try validateDue(date)
            guard !day.isEmpty else {throw OfficeError("Нужна дата выпуска.")}
            if let r=try rows("SELECT employee,project,date FROM work_reports WHERE id=?",[key]).first {
                guard r==[employee,project,day] else {throw OfficeError("Этот ID относится к другому выпуску.")}
            }
            let parsed=try JSONDecoder().decode([ReportItem].self,from:Data(itemsJSON.utf8))
            guard parsed.count<=40 else {throw OfficeError("До 40 материалов в одном выпуске.")}
            let items=try parsed.map { item -> ReportItem in
                let url=try field(item.url,"Ссылка",max:2048,optional:true)
                if !url.isEmpty {
                    guard let u=URL(string:url),u.scheme?.lowercased()=="https",u.host != nil else {throw OfficeError("Допустимы только HTTPS-ссылки.")}
                }
                return ReportItem(title:try field(item.title,"Название материала",max:500),source:try field(item.source,"Источник",max:350,optional:true),date:try validateDue(item.date),kind:try field(item.kind,"Тип",max:100,optional:true),insight:try multiline(item.insight,"Суть",max:4000),angle:try multiline(item.angle,"Идея",max:4000),url:url)
            }
            let encoded=String(decoding:try JSONEncoder().encode(items),as:UTF8.self)
            try run("""
            INSERT INTO work_reports(id,employee,project,date,title,summary,items,updatedAt) VALUES(?,?,?,?,?,?,?,?)
            ON CONFLICT(id) DO UPDATE SET title=excluded.title,summary=excluded.summary,items=excluded.items,updatedAt=excluded.updatedAt
            """,[key,employee,project,day,try field(title,"Название выпуска",max:300),try multiline(summary,"Итог",max:5000),encoded,timestamp()])
            return try report(key)
        }
    }
    func version() throws -> String { try rows("PRAGMA data_version")[0][0] }
    func snapshot() throws -> Snapshot {
        try transaction("BEGIN") {
            let projects = try rows("SELECT id,name FROM projects ORDER BY rowid").map { Project(id: $0[0], name: $0[1]) }
            let employees = try rows("SELECT id,name,department,role FROM employees ORDER BY rowid").map { Employee(id: $0[0], name: $0[1], department: $0[2], role: $0[3]) }
            let tasks = try rows(latest + " ORDER BY seq DESC").map(decode)
            let probe = try rows("SELECT nonce,sentAt,receivedAt FROM probes ORDER BY rowid DESC LIMIT 1").first.map { Probe(nonce: $0[0], sentAt: $0[1], receivedAt: $0[2]) }
            return Snapshot(projects: projects, employees: employees, tasks: tasks, probe: probe, checklist: try checklistItems(), universities: try universities(), universityRequirements: try universityRequirements(),
                assignments: try rows("SELECT project,employee FROM project_assignments ORDER BY rowid").map{ProjectAssignment(project:$0[0],employee:$0[1])},
                plans: try rows("SELECT task,priority,due,scheduled FROM task_plans ORDER BY rowid").map{TaskPlan(task:$0[0],priority:Priority(rawValue:$0[1]) ?? .normal,due:$0[2],scheduled:$0[3].isEmpty ? nil : $0[3])},projectContexts:try projectContexts(),reports:try reports())
        }
    }
    func ping() throws -> String {
        try transaction {
            let nonce = UUID().uuidString
            try run("DELETE FROM probes WHERE sentAt < strftime('%Y-%m-%dT%H:%M:%fZ','now','-1 day')")
            try run("INSERT INTO probes(nonce,sentAt) VALUES(?,?)", [nonce, timestamp()])
            return nonce
        }
    }
    func acknowledge() throws {
        try run("UPDATE probes SET receivedAt=? WHERE receivedAt='' AND sentAt >= strftime('%Y-%m-%dT%H:%M:%fZ','now','-30 seconds')", [timestamp()])
    }
    func receipt(_ nonce: String) throws -> Probe? {
        try rows("SELECT nonce,sentAt,receivedAt FROM probes WHERE nonce=? AND receivedAt<>''", [nonce]).first.map { Probe(nonce: $0[0], sentAt: $0[1], receivedAt: $0[2]) }
    }
}
