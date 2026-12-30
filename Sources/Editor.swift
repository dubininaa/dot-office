import SwiftUI

struct Editor: View {
    @EnvironmentObject var model: Model
    @Environment(\.dismiss) var dismiss
    let panel: Panel
    @State private var key = ""
    @State private var name = ""
    @State private var department = ""
    @State private var role = ""
    @State private var project = ""
    @State private var employee = ""
    @State private var stage = Stage.todo
    @State private var note = ""
    @State private var base: Job?
    @State private var events: [Event] = []
    @State private var issue: String?
    @State private var showHistory = false
    var existing: Job? {
        if case .job(let original) = panel { return model.data.tasks.first { $0.id == original.id } ?? original }
        return nil
    }
    var taskForm: Bool {
        switch panel { case .job,.task: return true; default: return false }
    }
    var missing: Bool { taskForm && (model.data.projects.isEmpty || model.data.employees.isEmpty) }
    var stale: Bool { existing?.revision != base?.revision }
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Text(panel.id).font(.system(size:22,weight:.bold,design:.rounded)).lineLimit(1).textSelection(.enabled)
                Spacer()
                Button { dismiss() } label: { Image(systemName:"xmark.circle.fill").font(.title2).foregroundStyle(muted) }.buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
            }
            if case .console = panel { Console() }
            else {
                if missing {
                    let p = model.data.projects.isEmpty
                    Text(p ? "Для задачи сначала создайте проект." : "Для задачи добавьте первого сотрудника.")
                    Button(p ? "Создать проект" : "Добавить сотрудника") {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline:.now()+0.3) { model.panel = p ? .project : .employee }
                    }.buttonStyle(ActionStyle(main:true))
                } else {
                    Grid(alignment:.leading,horizontalSpacing:12,verticalSpacing:10) {
                        if existing == nil { field("ID",text:$key) }
                        switch panel {
                        case .project:
                            field("Название",text:$name)
                            GridRow {
                                Text("Ответственный").foregroundStyle(muted)
                                Picker("Ответственный",selection:$employee) {
                                    Text("Не назначен").tag("")
                                    ForEach(model.data.employees) { e in Text(e.name+" · "+e.department).tag(e.id) }
                                }.labelsHidden()
                            }
                        case .employee:
                            field("Имя",text:$name)
                            GridRow {
                                Text("Отдел").foregroundStyle(muted)
                                HStack {
                                    TextField("Название отдела",text:$department)
                                    if !model.data.departments.isEmpty {
                                        Menu("Выбрать") {
                                            ForEach(model.data.departments,id:\.self) { dep in Button(dep) { department = dep } }
                                        }.fixedSize()
                                    }
                                }
                            }
                            field("Должность",text:$role,hint:"Необязательно")
                        default: taskFields
                        }
                    }.controlSize(.large).textFieldStyle(.roundedBorder)
                    if let item = existing {
                        TaskPlanFields(task:item.id)
                        ChecklistPanel(task:item.id)
                        DisclosureGroup("История статусов",isExpanded:$showHistory) { history }
                    }
                    if stale {
                        HStack {
                            Text("Задача изменилась в другом окне или CLI.").foregroundStyle(.orange)
                            Spacer()
                            Button("Загрузить изменения") { fill() }
                        }
                    }
                    if let issue = issue ?? model.problem { Text(issue).foregroundStyle(.red).fixedSize(horizontal:false,vertical:true) }
                    HStack {
                        Spacer()
                        Button("Отмена") { dismiss() }.buttonStyle(ActionStyle())
                        Button(existing == nil ? "Создать" : "Подтвердить обновление") { save() }
                            .buttonStyle(ActionStyle(main:true)).keyboardShortcut(.defaultAction).disabled(stale || model.problem != nil)
                    }
                }
            }
        }.frame(width:existing == nil ? 530 : 650).padding(25).foregroundStyle(ink).tint(accent).background(.white)
            .onAppear { fill() }
            .onChange(of: existing?.revision) { _,_ in loadHistory() }
    }
    func field(_ label: String, text: Binding<String>, hint: String = "") -> some View {
        GridRow {
            Text(label).foregroundStyle(muted)
            TextField(hint,text:text).accessibilityLabel(label)
        }
    }
    @ViewBuilder var taskFields: some View {
        field("Задача",text:$name)
        GridRow {
            Text("Проект").foregroundStyle(muted)
            Picker("Проект",selection:$project) {
                ForEach(model.data.projects) { p in Text(p.name + "  ·  " + p.id).tag(p.id) }
            }.labelsHidden().frame(maxWidth:.infinity)
        }
        GridRow {
            Text("Исполнитель").foregroundStyle(muted)
            Picker("Исполнитель",selection:$employee) {
                ForEach(model.data.employees) { p in Text(p.name + "  ·  " + p.id).tag(p.id) }
            }.labelsHidden().frame(maxWidth:.infinity)
        }
        GridRow {
            Text("Статус").foregroundStyle(muted)
            Picker("Статус",selection:$stage) {
                ForEach(Stage.allCases) { s in Text(s.title).tag(s) }
            }.labelsHidden()
        }
        field("Комментарий",text:$note,hint:"Необязательно")
    }
    var history: some View {
        VStack(alignment:.leading,spacing:10) {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:10) {
                    ForEach(events.reversed()) { event in
                        VStack(alignment:.leading,spacing:5) {
                            HStack {
                                Badge(stage:event.status)
                                Spacer()
                                Text(dateLabel(event.confirmedAt)).foregroundStyle(muted).monospacedDigit()
                            }
                            Text(event.title + "  ·  " + event.project + "  ·  " + event.employee).foregroundStyle(muted).font(.caption)
                            if !event.note.isEmpty { Text(event.note) }
                        }.textSelection(.enabled)
                        Divider()
                    }
                }
            }.frame(height:155)
        }
    }
    func loadHistory() {
        guard let job = existing else { return }
        do { events = try model.db?.history(job.id) ?? [] } catch { issue = error.localizedDescription }
    }
    func fill() {
        issue = nil
        if let item = existing {
            base = item
            key = item.id
            name = item.title
            project = item.project
            employee = item.employee
            stage = item.status
            loadHistory()
            return
        }
        let suffix = UUID().uuidString.prefix(8).uppercased()
        switch panel {
        case .employee:
            key = "E-" + suffix
            if model.page == .departments { department = model.group ?? "" }
        case .project:
            key = "P-" + suffix
            if model.page == .people {employee=model.group ?? ""}
            else if model.page == .departments {employee=model.data.employees.first{$0.department==model.group}?.id ?? ""}
        case .task:
            key = "T-" + suffix
            project = model.data.projects.first?.id ?? ""
            employee = model.data.employees.first?.id ?? ""
            if let group = model.group {
                switch model.page {
                case .projects:
                    project = group
                    employee = model.data.employees.first{model.data.hasProject($0.id,group)}?.id ?? employee
                case .people:
                    employee = group
                    project = model.data.projectsFor(group).first?.id ?? project
                case .departments: employee = model.data.employees.first { $0.department == group }?.id ?? employee
                default: break
                }
            }
        default: break
        }
    }
    func save() {
        guard let db = model.db else { issue = model.problem; return }
        do {
            switch panel {
            case .project: _ = try db.addProject(id:key,name:name,owner:employee)
            case .employee: _ = try db.addEmployee(id:key,name:name,department:department,role:role)
            case .job,.task:
                _ = try db.save(id:key,create:base == nil,title:name,project:project,employee:employee,status:stage,note:note,expected:base?.revision)
            default: break
            }
            model.refresh(true)
            dismiss()
        } catch { issue = error.localizedDescription; model.refresh(true) }
    }
}
struct TaskPlanFields: View {
    @EnvironmentObject var model:Model
    let task:String
    @State private var priority=Priority.normal
    @State private var due=""
    @State private var scheduled=""
    @State private var error:String?
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            HStack(spacing:10) {
                Text("План").font(.subheadline.bold())
                Picker("Приоритет",selection:$priority) {ForEach(Priority.allCases){Text($0.title).tag($0)}}.frame(width:170)
                TextField("Срок ДД.ММ.ГГГГ",text:$due).textFieldStyle(.roundedBorder).frame(width:145)
                Spacer(minLength:0)
            }
            HStack(spacing:10) {
                Text("Дата работы").font(.caption).foregroundStyle(muted)
                TextField("ДД.ММ.ГГГГ",text:$scheduled).textFieldStyle(.roundedBorder).frame(width:145)
                Spacer(minLength:0)
                Button("Сохранить план") {
                    do { _=try model.db?.updatePlan(task,priority:priority,due:try inputDue(due),scheduled:try inputDue(scheduled));error=nil;model.refresh(true) }
                    catch {self.error=error.localizedDescription}
                }.buttonStyle(ActionStyle()).disabled(model.problem != nil)
            }
            Text("Дата работы показывает запланированную задачу; срок — отдельный дедлайн.").font(.caption).foregroundStyle(muted)
            if let error {Text(error).font(.caption).foregroundStyle(.red)}
        }.padding(9).background(sidebar,in:RoundedRectangle(cornerRadius:9))
        .onAppear {let p=model.data.plan(task);priority=p.priority;due=displayDue(p.due);scheduled=displayDue(p.scheduled ?? "")}
    }
}
struct PlanEditor:View {
    @EnvironmentObject var model:Model
    @Environment(\.dismiss) var dismiss
    let id:String
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Text(model.data.tasks.first{$0.id==id}?.title ?? id).font(.title2.bold())
            TaskPlanFields(task:id)
            HStack {Spacer();Button("Закрыть"){dismiss()}.buttonStyle(ActionStyle())}
        }.padding(24).frame(width:600).background(.white).foregroundStyle(ink)
    }
}
// Interactive checklist rows are committed independently of the parent task status.
struct ChecklistPanel: View {
    @EnvironmentObject var model: Model
    let task: String
    @State private var editing: String?
    @State private var showForm = false
    @State private var group = ""
    @State private var title = ""
    @State private var due = ""
    @State private var note = ""
    @State private var issue: String?
    var items: [ChecklistItem] {model.data.checklist.filter { $0.task == task }}
    var groups: [String] {
        var seen=Set<String>()
        return items.compactMap { seen.insert($0.groupName).inserted ? $0.groupName : nil }
    }
    var finished: Int {items.filter { $0.done }.count}
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text("Чек-лист").font(.headline)
                Text("\(finished) из \(items.count) готово").font(.caption).foregroundStyle(muted).monospacedDigit()
                Spacer()
                Button { start(nil) } label: { Label("Добавить пункт",systemImage:"plus.circle") }
                    .buttonStyle(ActionStyle()).disabled(model.problem != nil)
            }
            if !items.isEmpty {
                ProgressView(value:Double(finished),total:Double(items.count)).tint(Stage.done.color)
                ScrollView {
                    VStack(alignment:.leading,spacing:7) {
                        ForEach(groups,id:\.self) { name in
                            CheckGroup(name:name,items:items.filter{$0.groupName==name},initiallyOpen:name==groups.first,
                                       toggle:toggle,edit:start)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.frame(height:235)
            } else {
                Text("Добавьте шаги или документы, которые нужно подготовить.").foregroundStyle(muted)
            }
            if showForm {
                Grid(alignment:.leading,horizontalSpacing:12,verticalSpacing:6) {
                    GridRow {Text("Группа");TextField("Например, Общие документы",text:$group)}
                    GridRow {Text("Пункт");TextField("Что нужно сделать",text:$title)}
                    GridRow {Text("Срок");TextField("ДД.ММ.ГГГГ, необязательно",text:$due)}
                    GridRow {Text("Комментарий");TextField("Необязательно",text:$note)}
                }.textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Отмена") {showForm=false; issue=nil}.buttonStyle(ActionStyle())
                    Button(editing==nil ? "Добавить" : "Сохранить") {save()}.buttonStyle(ActionStyle(main:true))
                        .disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || group.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || model.problem != nil)
                }
            }
            if let issue {Text(issue).foregroundStyle(.red).font(.caption)}
        }.padding(12).background(sidebar,in:RoundedRectangle(cornerRadius:12))
    }
    func start(_ item: ChecklistItem?) {
        editing=item?.id; group=item?.groupName ?? groups.first ?? "Общие"
        title=item?.title ?? ""; due=displayDue(item?.due ?? ""); note=item?.note ?? ""
        issue=nil; showForm=true
    }
    func toggle(_ item: ChecklistItem) {
        guard let db=model.db,model.problem==nil else{return}
        do { _=try db.updateChecklist(id:item.id,done:!item.done); model.refresh(true); issue=nil }
        catch {issue=error.localizedDescription;model.refresh(true)}
    }
    func save() {
        guard let db=model.db,model.problem==nil else{return}
        do {
            if let editing {_=try db.updateChecklist(id:editing,group:group,title:title,due:try inputDue(due),note:note)}
            else {_=try db.addChecklist(id:"C-"+UUID().uuidString,task:task,group:group,title:title,due:try inputDue(due),note:note)}
            model.refresh(true); showForm=false; issue=nil
        } catch {issue=error.localizedDescription;model.refresh(true)}
    }
}
private struct CheckGroup: View {
    let name: String
    let items: [ChecklistItem]
    let toggle: (ChecklistItem)->Void
    let edit: (ChecklistItem?)->Void
    @State private var expanded: Bool
    init(name:String,items:[ChecklistItem],initiallyOpen:Bool,toggle:@escaping(ChecklistItem)->Void,edit:@escaping(ChecklistItem?)->Void) {
        self.name=name;self.items=items;self.toggle=toggle;self.edit=edit;_expanded=State(initialValue:initiallyOpen)
    }
    var body: some View {
        DisclosureGroup(isExpanded:$expanded) {
            VStack(alignment:.leading,spacing:8) {
                ForEach(items) { item in
                    HStack(alignment:.top,spacing:9) {
                        Button {toggle(item)} label: {
                            Image(systemName:item.done ? "checkmark.square.fill":"square").font(.system(size:18))
                                .foregroundStyle(item.done ? Stage.done.color:muted)
                        }.buttonStyle(.plain)
                         .accessibilityLabel((item.done ? "Снять отметку: ":"Отметить: ")+item.title)
                        VStack(alignment:.leading,spacing:4) {
                            Text(item.title).strikethrough(item.done).fixedSize(horizontal:false,vertical:true)
                            if !item.due.isEmpty {Text("До "+displayDue(item.due)).font(.caption).foregroundStyle(muted)}
                            if !item.note.isEmpty {Text(item.note).font(.caption).foregroundStyle(muted).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)}
                        }.frame(maxWidth:.infinity,alignment:.leading)
                        Button {edit(item)} label: {Image(systemName:"pencil")}.buttonStyle(.plain).foregroundStyle(muted).help("Изменить пункт")
                    }
                    Divider()
                }
            }.padding(.top,8)
        } label: {
            HStack {Text(name).font(.subheadline.bold());Spacer();Text("\(items.filter{$0.done}.count)/\(items.count)").font(.caption).monospacedDigit().foregroundStyle(muted)}
        }.padding(9).background(.white,in:RoundedRectangle(cornerRadius:9))
    }
}
struct UniversityDetail: View {
    @EnvironmentObject var model:Model
    @Environment(\.dismiss) var dismiss
    let id:String
    @State private var issue:String?
    @State private var tab = 0
    var page:UniversityPage? {model.data.universities.first{$0.id==id}}
    var requirements:[UniversityRequirement] {model.data.universityRequirements.filter{$0.university==id}}
    var docs:[ChecklistItem] { requirements.compactMap{r in model.data.checklist.first{$0.id==r.item}} }
    var shared:[ChecklistItem] { docs.filter{$0.groupName=="Общие документы"} }
    var extra:[ChecklistItem] { docs.filter{$0.groupName != "Общие документы"} }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(alignment:.top) {
                VStack(alignment:.leading,spacing:6) {
                    Text("МАГИСТРАТУРА 2027").font(.caption.weight(.semibold)).tracking(1.2).foregroundStyle(accent)
                    Text(page?.name ?? "Университет").font(.system(size:26,weight:.bold,design:.rounded))
                    if let p=page {
                        Text(p.program).font(.system(size:17,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                        Text(p.place+" · "+p.duration).font(.subheadline).foregroundStyle(muted)
                    }
                }
                Spacer()
                Button { dismiss() } label: {Image(systemName:"xmark.circle.fill").font(.title2).foregroundStyle(muted)}.buttonStyle(.plain).keyboardShortcut(.cancelAction)
            }
            if let p=page {
                Picker("Раздел",selection:$tab) {
                    Text("Поступление и гранты").tag(0)
                    Text("Документы · \(docs.filter{$0.done}.count)/\(docs.count)").tag(1)
                    Text("Источники").tag(2)
                }.pickerStyle(.segmented).labelsHidden().controlSize(.large)
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        if tab==0 {
                            section("Сроки для твоего поступления",icon:"calendar",content:p.deadline,highlight:true)
                            section("Финансирование",icon:"graduationcap",content:p.funding)
                            section("Университет и программа",icon:"building.columns",content:p.summary)
                        } else if tab==1 {
                            HStack {
                                Text("Пакет документов").font(.title2.bold())
                                Spacer()
                                Text("\(docs.filter{$0.done}.count) из \(docs.count) готово").font(.subheadline).monospacedDigit().foregroundStyle(muted)
                            }
                            if !docs.isEmpty {ProgressView(value:Double(docs.filter{$0.done}.count),total:Double(docs.count)).tint(Stage.done.color)}
                            Text("Отметки общих документов синхронизируются с задачей Эда и другими вузами. Смотри требования конкретного вуза к форме документа перед подачей. Пункты для резервного гранта помечены отдельно в описании.").font(.subheadline).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                            docGroup("Общие документы",items:shared)
                            docGroup("Дополнительно для этого вуза",items:extra)
                        } else {
                            Text("Официальные источники").font(.title2.bold())
                            Text("Правила проверены 28 декабря 2026 г. Там, где нет условий 2027 года или ответа вуза, это отмечено прямо на странице.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                            ForEach(p.links) {source in
                                if let url=URL(string:source.url) {
                                    Link(destination:url) {
                                        HStack {
                                            Image(systemName:"arrow.up.right.square").foregroundStyle(accent)
                                            VStack(alignment:.leading,spacing:3) {
                                                Text(source.label).font(.headline).foregroundStyle(ink)
                                                Text(url.host ?? source.url).font(.caption).foregroundStyle(muted)
                                            }
                                            Spacer()
                                            Image(systemName:"chevron.right").foregroundStyle(muted)
                                        }.padding(13).frame(maxWidth:.infinity,alignment:.leading).background(sidebar,in:RoundedRectangle(cornerRadius:10))
                                    }
                                }
                            }
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(.trailing,8)
                }.id(tab)
                if let issue=issue ?? model.problem {Text(issue).foregroundStyle(.red).font(.caption)}
                HStack {
                    Text("Проверено 28.12.2026 · детали в источниках").font(.caption).foregroundStyle(muted)
                    Spacer()
                    Button("Закрыть") {dismiss()}.buttonStyle(ActionStyle(main:true))
                }
            } else {Text("Страница не найдена.").foregroundStyle(muted)}
        }.padding(25).frame(width:800,height:720).foregroundStyle(ink).tint(accent).background(.white)
    }
    private func section(_ title:String,icon:String,content:String,highlight:Bool=false) -> some View {
        VStack(alignment:.leading,spacing:12) {
            Label(title,systemImage:icon).font(.system(size:18,weight:.bold)).foregroundStyle(highlight ? accent : ink)
            ForEach(Array(content.split(separator:"\n").enumerated()),id:\.offset) { _,line in
                let parts=line.split(separator:"|",maxSplits:1).map(String.init)
                VStack(alignment:.leading,spacing:5) {
                    if parts.count==2 {
                        Text(parts[0]).font(.system(size:highlight ? 17 : 14,weight:.semibold)).foregroundStyle(highlight ? accent : ink)
                        Text(parts[1]).font(.system(size:14)).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
                    } else { Text(String(line)).font(.system(size:14)).fixedSize(horizontal:false,vertical:true).textSelection(.enabled) }
                }.frame(maxWidth:.infinity,alignment:.leading)
                if line != content.split(separator:"\n").last { Divider() }
            }
        }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
         .background(highlight ? accent.opacity(0.06) : sidebar,in:RoundedRectangle(cornerRadius:13))
    }
    @ViewBuilder func docGroup(_ title:String,items:[ChecklistItem]) -> some View {
        Text(title+" · \(items.filter{$0.done}.count)/\(items.count)").font(.subheadline.bold()).foregroundStyle(muted)
        if items.isEmpty {Text("Нет пунктов").font(.caption).foregroundStyle(muted)}
        ForEach(items) { item in
            VStack(alignment:.leading,spacing:4) {
                HStack(alignment:.top,spacing:10) {
                    Button {toggle(item)} label: {Image(systemName:item.done ? "checkmark.square.fill":"square").font(.system(size:18)).foregroundStyle(item.done ? Stage.done.color:muted)}
                        .buttonStyle(.plain).disabled(model.problem != nil).accessibilityLabel((item.done ? "Снять отметку: ":"Отметить: ")+item.title)
                    VStack(alignment:.leading,spacing:4) {
                        Text(item.title).font(.system(size:14,weight:.semibold)).strikethrough(item.done).fixedSize(horizontal:false,vertical:true)
                        if let r=requirements.first(where:{$0.item==item.id}),!r.requirement.isEmpty {Text(r.requirement).font(.system(size:13)).foregroundStyle(ink).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)}
                        if !item.due.isEmpty {Text("До "+displayDue(item.due)).font(.caption).foregroundStyle(muted)}
                    }
                    Spacer(minLength:0)
                }
            }.padding(9).frame(maxWidth:.infinity,alignment:.leading).background(sidebar,in:RoundedRectangle(cornerRadius:8))
        }
    }
    func toggle(_ item:ChecklistItem) {
        guard let db=model.db,model.problem==nil else{return}
        do {_=try db.updateChecklist(id:item.id,done:!item.done);model.refresh(true);issue=nil}
        catch {issue=error.localizedDescription;model.refresh(true)}
    }
}
struct Console: View {
    @EnvironmentObject var model: Model
    @State private var copied = ""
    var command: String {
        let path = (Bundle.main.resourceURL!.appendingPathComponent("dotctl").path).replacingOccurrences(of:"'",with:"'\\''")
        let executable = "'" + path + "'"
        if ProcessInfo.processInfo.environment["DOT_HOME"] != nil {
            let home = OfficeStore.directory.path.replacingOccurrences(of:"'",with:"'\\''")
            return "DOT_HOME='" + home + "' " + executable
        }
        return executable
    }
    func sample(_ line: String) -> some View {
        HStack {
            Text(line).font(.system(size:12,design:.monospaced)).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
            Spacer()
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(line,forType:.string)
                copied = line
            } label: {
                Image(systemName:copied == line ? "checkmark" : "doc.on.doc").foregroundStyle(accent)
            }.buttonStyle(.plain).help("Скопировать")
        }.padding(12).background(sidebar,in:RoundedRectangle(cornerRadius:9))
    }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Выполните в Терминале, пока Дот открыт. Окно подтвердит получение команды. Задачи останутся без изменений.").fixedSize(horizontal:false,vertical:true)
            sample(command + " ping")
            if let p = model.data.probe, !p.receivedAt.isEmpty {
                Label("Последний ответ   " + dateLabel(p.receivedAt),systemImage:"checkmark.circle.fill").foregroundStyle(Stage.done.color)
            }
            Text("Список команд").font(.headline)
            sample(command + " --help")
            Text("Данные на этом Mac").font(.headline)
            Text(OfficeStore.directory.path).foregroundStyle(muted).textSelection(.enabled)
            Button("Показать в Finder") { NSWorkspace.shared.open(OfficeStore.directory) }.buttonStyle(ActionStyle())
        }
    }
}

