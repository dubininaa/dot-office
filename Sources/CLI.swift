import Foundation

private let usage = """
Дот · локальный офис
  dotctl project add ID --name НАЗВАНИЕ [--employee ID]
  dotctl project assign ID --employee ID
  dotctl project unassign ID --employee ID
  dotctl project context ID
  dotctl project context-set ID --source НАЗВАНИЕ --summary ТЕКСТ --decisions ТЕКСТ --next ТЕКСТ --links JSON
  dotctl project note ID --notes ТЕКСТ
  dotctl employee update ID [--name ИМЯ] [--department ОТДЕЛ] [--role ДОЛЖНОСТЬ]
  dotctl task plan ID [--priority high|normal|low] [--due YYYY-MM-DD|пусто] [--scheduled YYYY-MM-DD|пусто]
  dotctl employee add ID --name ИМЯ --department ОТДЕЛ [--role ДОЛЖНОСТЬ]
  dotctl task add ID --title ЗАДАЧА --project ID --employee ID [--status СТАТУС] [--note ТЕКСТ]
  dotctl task update ID [--status СТАТУС] [--note ТЕКСТ] [--employee ID] [--project ID] [--title ЗАДАЧА]
  dotctl task show ID
  dotctl task history ID
  dotctl checklist list TASK_ID
  dotctl checklist add ID --task TASK_ID --group ГРУППА --title ПУНКТ [--due YYYY-MM-DD] [--note ТЕКСТ]
  dotctl checklist update ID [--done true|false] [--group ГРУППА] [--title ПУНКТ] [--due YYYY-MM-DD|пусто] [--note ТЕКСТ]
  dotctl checklist archived TASK_ID
  dotctl checklist archive ID
  dotctl checklist restore ID
  dotctl university list EMPLOYEE_ID
  dotctl university show ID
  dotctl university add ID --employee ID --project ID --name НАЗВАНИЕ --program ПРОГРАММА --place ГОРОД --duration СРОК --summary ОПИСАНИЕ --funding ФИНАНСИРОВАНИЕ --deadline ДЕДЛАЙН --sources JSON
  dotctl university link ID --item CHECKLIST_ID --requirement ТЕКСТ
  dotctl report list EMPLOYEE_ID
  dotctl report show ISSUE_ID
  dotctl report save ISSUE_ID --employee ID --project ID --date YYYY-MM-DD --title НАЗВАНИЕ --summary ТЕКСТ --items JSON
  dotctl list
  dotctl ping
Статусы: todo, doing, blocked, done. Вывод в JSON. Для ping откройте приложение.
"""
func output<T: Encodable>(_ value: T) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    print(String(decoding: try encoder.encode(value), as: UTF8.self))
}
@main
struct DotCLI {
    static func main() {
        do { try execute() }
        catch { FileHandle.standardError.write(Data(("Ошибка: " + error.localizedDescription + "\n").utf8)); exit(1) }
    }
    static func execute() throws {
        let args = Array(CommandLine.arguments.dropFirst())
        if args.isEmpty || ["-h","--help","help"].contains(args[0]) { print(usage); return }
        let store = try OfficeStore()
        if args == ["ping"] {
            let key = try store.ping()
            let deadline = ProcessInfo.processInfo.systemUptime + 5
            repeat {
                if let reply = try store.receipt(key) { try output(reply); return }
                Thread.sleep(forTimeInterval: 0.1)
            } while ProcessInfo.processInfo.systemUptime < deadline
            throw OfficeError("База доступна, но окно Дот не ответило за 5 секунд. Откройте приложение с той же базой: " + store.file.path)
        }
        if args == ["list"] { try output(store.snapshot()); return }
        guard args.count >= 3, args.count % 2 == 1 else { throw OfficeError(usage) }
        let command = args[0] + " " + args[1], id = args[2]
        let allowed: [String]
        switch command {
        case "project add": allowed = ["--name","--employee"]
        case "project assign","project unassign": allowed = ["--employee"]
        case "project context": allowed = []
        case "project context-set": allowed = ["--source","--summary","--decisions","--next","--links"]
        case "project note": allowed = ["--notes"]
        case "task plan": allowed = ["--priority","--due","--scheduled"]
        case "employee add","employee update": allowed = ["--name","--department","--role"]
        case "task add","task update": allowed = ["--title","--project","--employee","--status","--note"]
        case "task show","task history","checklist list","checklist archived","checklist archive","checklist restore","university list","university show": allowed = []
        case "university add": allowed = ["--employee","--project","--name","--program","--place","--duration","--summary","--funding","--deadline","--sources"]
        case "report list","report show": allowed = []
        case "report save": allowed = ["--employee","--project","--date","--title","--summary","--items"]
        case "university link": allowed = ["--item","--requirement"]
        case "checklist add": allowed = ["--task","--group","--title","--due","--note"]
        case "checklist update": allowed = ["--group","--title","--done","--due","--note"]
        default: throw OfficeError(usage)
        }
        var flags: [String:String] = [:]
        for k in stride(from: 3, to: args.count, by: 2) {
            let flag = args[k]
            guard allowed.contains(flag), flags[flag] == nil else { throw OfficeError("Неизвестный или повторный аргумент " + flag) }
            flags[flag] = args[k+1]
        }
        func required(_ key: String) throws -> String {
            guard let value = flags[key] else { throw OfficeError("Нужен аргумент " + key) }
            return value
        }
        switch command {
        case "project add": try output(store.addProject(id:id,name:required("--name"),owner:flags["--employee"]))
        case "project assign","project unassign": try output(store.assignProject(id,employee:required("--employee"),assign:command=="project assign"))
        case "project context": try output(store.projectContext(id))
        case "project context-set": try output(store.updateProjectContext(id,sourceName:flags["--source"] ?? "",summary:required("--summary"),decisions:flags["--decisions"] ?? "",next:flags["--next"] ?? "",links:flags["--links"] ?? "[]"))
        case "project note": try output(store.updateProjectNotes(id,notes:required("--notes")))
        case "employee update":
            guard !flags.isEmpty else {throw OfficeError("Укажите изменяемое поле.")}
            try output(store.updateEmployee(id,name:flags["--name"],department:flags["--department"],role:flags["--role"]))
        case "task plan":
            guard !flags.isEmpty else {throw OfficeError("Укажите приоритет или срок.")}
            var priority: Priority?
            if let raw=flags["--priority"] {guard let value=Priority(rawValue:raw) else {throw OfficeError("Приоритет: high, normal или low.")};priority=value}
            try output(store.updatePlan(id,priority:priority,due:flags["--due"],scheduled:flags["--scheduled"]))
        case "employee add": try output(store.addEmployee(id: id, name: required("--name"), department: required("--department"), role: flags["--role"] ?? ""))
        case "task show": try output(store.job(id))
        case "task history": try output(store.history(id))
        case "checklist list": _=try store.job(id); try output(store.checklistItems(task:id))
        case "checklist archived": _=try store.job(id); try output(store.checklistItems(task:id,archived:true))
        case "checklist archive","checklist restore": try output(store.archiveChecklist(id,archive:command=="checklist archive"))
        case "report list": try output(store.reports(employee:id))
        case "report show": try output(store.report(id))
        case "report save": try output(store.saveReport(id:id,employee:required("--employee"),project:required("--project"),date:required("--date"),title:required("--title"),summary:required("--summary"),itemsJSON:required("--items")))
        case "university list": try output(store.universities(employee:id))
        case "university show": try output(store.university(id))
        case "university add": try output(store.addUniversity(id:id,employee:required("--employee"),project:required("--project"),name:required("--name"),program:required("--program"),place:required("--place"),duration:required("--duration"),summary:required("--summary"),funding:required("--funding"),deadline:required("--deadline"),sources:required("--sources")))
        case "university link": try output(store.linkUniversity(id,item:required("--item"),requirement:flags["--requirement"] ?? ""))
        case "checklist add": try output(store.addChecklist(id:id,task:required("--task"),group:required("--group"),title:required("--title"),due:flags["--due"] ?? "",note:flags["--note"] ?? ""))
        case "checklist update":
            guard !flags.isEmpty else {throw OfficeError("Укажите изменяемое поле.")}
            var done: Bool?
            if let raw=flags["--done"] {guard let value=Bool(raw) else {throw OfficeError("--done true или false")}; done=value}
            try output(store.updateChecklist(id:id,group:flags["--group"],title:flags["--title"],done:done,due:flags["--due"],note:flags["--note"]))
        default:
            let create = command == "task add"
            if create { for key in ["--title","--employee","--project"] { _ = try required(key) } }
            var status: Stage?
            if let raw = flags["--status"] {
                guard let parsed = Stage(rawValue: raw) else { throw OfficeError("Статус должен быть todo, doing, blocked или done.") }
                status = parsed
            }
            try output(store.save(id: id, create: create, title: flags["--title"], project: flags["--project"], employee: flags["--employee"], status: status, note: flags["--note"] ?? ""))
        }
    }
}
