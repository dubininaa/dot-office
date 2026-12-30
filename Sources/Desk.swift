import SwiftUI

private let dusk=Color(hex:0x26263f), amber=Color(hex:0xffcb82)
private let chip=Color(hex:0x393951)
private enum LayoutMode:String,CaseIterable {
    case department="По отделам", project="По проектам"
}
private struct FloorPlan {
    let rooms:[Bay]
    var floors:Int {max(1,(rooms.count+1)/2)}
    func floor(_ index:Int) -> [Bay] {
        Array(rooms.dropFirst(2*min(floors-1,max(0,index))).prefix(2))
    }
    func level(_ id:String) -> Int {
        (rooms.firstIndex { $0.seats.contains { $0.key==id } } ?? 0)/2
    }
    // A person is seated once. A selected project restricts jobs before choosing one.
    static func mainJob(_ jobs:[Job]) -> Job? {
        jobs.first { $0.status == .doing } ?? jobs.first { $0.status == .blocked } ?? jobs.first { $0.status == .todo } ?? jobs.first
    }
    init(_ data:Snapshot,mode:LayoutMode,project:String?,online:Bool,today:String) {
        let deadlines=data.deadlineFlags(on:today)
        let tasks=Dictionary(grouping:data.tasks.filter {project==nil || $0.project==project},by:\.employee)
        var buckets=[String:[Seat]](),order=[String](),titles=[String:String]()
        for (i,person) in data.employees.enumerated() {
            let job=Self.mainJob(tasks[person.id] ?? [])
            if let project, !data.hasProject(person.id,project) { continue }
            let key=mode == .department ? person.department : (project ?? job?.project ?? data.projectsFor(person.id).first?.id ?? "")
            if buckets[key]==nil {
                order.append(key)
                titles[key]=mode == .department ? key : (data.project(key)?.name ?? "Без проекта")
            }
            let status=job?.status
            let signal=online && status != .done ? status.flatMap { Stage.allCases.firstIndex(of:$0) } : nil
            let urgent=online && (tasks[person.id] ?? []).contains{deadlines[$0.id] != nil}
            buckets[key,default:[]].append(Seat(key:person.id,name:person.name,look:i,signal:signal,urgent:urgent,activity:online ? data.workBadge(for:tasks[person.id] ?? [],on:today):nil))
        }
        if mode == .department {
            if let chief=data.person("chief")?.department, buckets[chief] != nil {
                order=[chief]+order.filter{$0 != chief}
            }
        }
        rooms=order.map { Bay(title:titles[$0] ?? $0,seats:buckets[$0] ?? []) }
    }
}
private let sampleOffice: Snapshot = {
    var data=Snapshot()
    let demo = [
        ("chief","Руководитель","Управление","Общий обзор"),
        ("demo-research","Лира","Исследования","Анализ материалов"),
        ("demo-design","Мята","Дизайн","Визуальные решения"),
        ("demo-ux","Кедр","Дизайн","Интерфейсы"),
        ("demo-editor","Плюш","Редакция","Тексты"),
        ("demo-learning","Сова","Обучение","Курсы"),
        ("demo-planner","Лиса","Обучение","Планы"),
        ("demo-tutor","Луна","Обучение","Практика")
    ]
    data.projects=[Project(id:"book",name:"Книга"),Project(id:"site",name:"Сайт"),Project(id:"course",name:"Курс")]
    for (i,e) in demo.enumerated() {
        data.employees.append(Employee(id:e.0,name:e.1,department:e.2,role:e.3))
        if i>0 {
            let job=Job(id:"DEMO-"+String(i),title:["Подготовить черновик","Собрать источники","Проверить структуру"][i%3],project:["book","site","course"][i%3],employee:e.0,status:Stage.allCases[i%4],confirmedAt:"2026-01-15T10:00:00.000Z",note:"Демонстрационная задача",revision:i)
            data.tasks.append(job)
        }
    }
    if let job=data.tasks.first(where:{$0.status != .done}) {
        data.plans=[TaskPlan(task:job.id,priority:.high,due:officeDay())]
    }
    return data
}()

private struct ToolButton:View {
    let icon:String
    let label:String
    let action:()->Void
    @State private var over=false
    init(_ icon:String,_ label:String,_ action:@escaping ()->Void) { self.icon=icon;self.label=label;self.action=action }
    var body:some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:15,weight:.medium))
                .frame(width:36,height:36).foregroundStyle(over ? amber:.white)
                .background(over ? .white.opacity(0.09) : .clear,in:RoundedRectangle(cornerRadius:10)).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover {over=$0}.help(label).accessibilityLabel(label)
    }
}
private struct Popup<Content:View>:View {
    let label:String,icon:String
    var plus=false
    @ViewBuilder let content:()->Content
    var body:some View {
        Menu {content()} label: {Text(label)}
            .menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width:plus ? 38:162,height:38)
            .overlay {
                HStack(spacing:7) {
                    Image(systemName:icon)
                    if !plus {
                        Text(label).lineLimit(1)
                        Image(systemName:"chevron.down").font(.caption2)
                    }
                }.font(.system(size:13,weight:.semibold)).foregroundStyle(plus ? dusk:.white)
                    .padding(.horizontal,7).frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(plus ? amber:chip,in:RoundedRectangle(cornerRadius:12)).allowsHitTesting(false)
                    .accessibilityHidden(true)
            }.help(label)
    }
}

struct Root:View {
    @EnvironmentObject var model:Model
    @StateObject private var rig=Rig()
    @State private var selected:String?
    @State private var mode=LayoutMode.department
    @State private var project:String?
    @State private var floor=0
    @State private var today=officeDay()
    @State private var settings=false
    @State private var example=false
    @AppStorage("showSceneNames") private var showNames=true
    @State private var lastProbe=""
    @State private var reply:Probe?
    private let updates=Timer.publish(every:0.6,on:.main,in:.common).autoconnect()
    private var data:Snapshot {example ? sampleOffice:model.data}
    private var plan:FloorPlan {FloorPlan(data,mode:mode,project:project,online:model.problem==nil,today:today)}
    private var open:Bool {model.page != .office || settings}
    private var level:Int {selected.map {plan.level($0)} ?? min(floor,plan.floors-1)}
    private var stamp:String {model.data.tasks.first.map {dateLabel($0.confirmedAt)} ?? "нет подтверждений"}
    private func overview() {selected=nil;rig.reset()}
    private func switchMode(_ value:LayoutMode,_ id:String?=nil) {
        overview();mode=value;project=id;floor=0
    }
    private func choose(_ id:String) {
        if let project, !data.hasProject(id,project) {self.project=nil}
        floor=plan.level(id)
        selected=id
        settings=false;model.navigate(.office)
    }
    private func chooseRoom(_ title:String) {
        if example {return}
        if mode == .department {
            if title==data.person("chief")?.department,data.person("chief") != nil {choose("chief");return}
            overview();settings=false;model.navigate(.departments,group:title)
        } else if let p=data.projects.first(where:{$0.name==title}) {
            overview();settings=false;model.navigate(.projects,group:p.id)
        }
    }
    private func panel(_ page:Page) {
        overview();settings=false
        model.navigate(page)
    }
    private func toggleSample() {
        switchMode(.department)
        settings=false;model.navigate(.office);example.toggle()
    }
    var body:some View {
        ZStack {
            dusk
            OfficeCanvas(rig:rig,zones:plan.rooms,selected:selected,names:showNames) { key in
                if let key {
                    if key.isEmpty {if !example {model.panel = .employee}}
                    else if key.hasPrefix("room/") {chooseRoom(String(key.dropFirst(5)))}
                    else {choose(key)}
                } else if selected != nil {overview()}
            }.padding(.top,49).padding(.bottom,37)
            VStack(spacing:0) {
                LinearGradient(stops:[.init(color:dusk,location:0.45),.init(color:dusk.opacity(0.82),location:0.6),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom).frame(height:105)
                Spacer()
                LinearGradient(stops:[.init(color:.clear,location:0),.init(color:dusk.opacity(0.86),location:0.55),.init(color:dusk,location:0.68)],startPoint:.top,endPoint:.bottom).frame(height:76)
            }.allowsHitTesting(false)
            VStack(spacing:8) {
                bar
                if model.problem != nil || example || reply != nil || (project != nil && plan.rooms.isEmpty) {
                    notices.padding(.horizontal,12).padding(.vertical,6).background(dusk.opacity(0.91),in:Capsule())
                }
                Spacer()
                controls
            }.padding(.horizontal,22).padding(.top,34).padding(.bottom,19)
            if let selected, let person=data.person(selected), !open {
                HStack {
                    Spacer()
                    InfoCard(person:person,data:data,project:project,today:today,example:example,close:overview)
                        .id(selected).padding(.trailing,22)
                }.transition(.move(edge:.trailing).combined(with:.opacity))
            }
            if open {
                Color.black.opacity(0.21).onTapGesture {panel(.office)}
                HStack(spacing:0) {
                    Spacer(minLength:0)
                    drawer.transition(.move(edge:.trailing))
                }.transition(.move(edge:.trailing))
            }
        }
        .animation(.easeOut(duration:0.23),value:open)
        .animation(.easeOut(duration:0.18),value:selected)
        .foregroundStyle(ink).tint(accent).ignoresSafeArea().frame(minWidth:940,minHeight:660)
        .preferredColorScheme(.light)
        .onAppear {lastProbe=model.data.probe?.nonce ?? ""}
        .onReceive(updates) { _ in
            model.refresh()
            let day=officeDay();if today != day {today=day}
            if let p=model.data.probe,p.nonce != lastProbe,!p.receivedAt.isEmpty {
                lastProbe=p.nonce;reply=p
                DispatchQueue.main.asyncAfter(deadline:.now()+5) {if reply?.nonce==p.nonce {reply=nil}}
            }
        }
        .onChange(of:model.data.employees.count) { _,n in if n>0 && example {toggleSample()} }
        .onChange(of:model.data.tasks.first?.revision) { _,_ in
            if let selected, let project, !example,
               !model.data.hasProject(selected,project) {
                overview()
            }
        }
        .onChange(of:model.page) { _,p in if p != .office {selected=nil} }
        .onExitCommand { if open {panel(.office)} else {overview()} }
        .sheet(item:$model.panel) { panel in
            if case .university(let id)=panel { UniversityDetail(id:id).environmentObject(model) }
            else if case .plan(let id)=panel { PlanEditor(id:id).environmentObject(model) }
            else if case .reports(let person,let issue)=panel { ReportArchive(employee:person,initial:issue).environmentObject(model) }
            else { Editor(panel:panel).environmentObject(model) }
        }
    }
    private static let mark = Bundle.main.url(forResource:"mark",withExtension:"png").flatMap {NSImage(contentsOf:$0)}
    private var bar:some View {
        HStack(spacing:10) {
            if let mark = Self.mark { Image(nsImage:mark).resizable().frame(width:38,height:38) }
            Text("Мой офис").font(.system(size:24,weight:.bold,design:.rounded)).foregroundStyle(.white)
            if example {
                Button("Выйти из примера") {toggleSample()}.buttonStyle(.plain).foregroundStyle(amber)
            } else {
                Text(data.person("chief")?.name ?? "Мой помощник").foregroundStyle(amber).padding(.leading,4)
            }
            Spacer()
            Popup(label:project.flatMap {data.project($0)?.name} ?? mode.rawValue,icon:mode == .department ? "square.grid.2x2":"folder") {
                ForEach(LayoutMode.allCases,id:\.self) { m in Button(m.rawValue) {switchMode(m)} }
                if !data.projects.isEmpty {
                    Divider()
                    ForEach(data.projects) { p in Button(p.name+" · "+p.id) {switchMode(.project,p.id)} }
                }
            }
            if !data.employees.isEmpty {
                Popup(label:"Кабинеты",icon:"building.2") {
                    ForEach(plan.rooms,id:\.title) { room in Button(room.title) {chooseRoom(room.title)} }
                    Divider()
                    Button("Все кабинеты") {overview();switchMode(.department)}
                }
                Popup(label:"К сотруднику",icon:"person.crop.circle") {
                    ForEach(data.employees) { e in Button(e.name+" · "+e.department+" · "+e.id) {choose(e.id)} }
                }
            }
            if !example {
                Popup(label:"Создать",icon:"plus",plus:true) {
                    Button("Задачу") {model.panel = .task}
                    Button("Проект") {model.panel = .project}
                    Button("Сотрудника") {model.panel = .employee}
                }
            }
        }
    }
    @ViewBuilder private var notices:some View {
        if let issue=model.problem {
            Text("Нет связи с базой. Последнее обновление: "+stamp).foregroundStyle(amber).help(issue)
        } else if example {
            Text("Тестовые данные · без записи в базу").foregroundStyle(amber)
        } else if let reply {
            Text("Связь с CLI подтверждена   "+dateLabel(reply.receivedAt)).foregroundStyle(amber)
        } else if project != nil && plan.rooms.isEmpty {
            Text("В проекте ещё нет назначенных задач").foregroundStyle(amber)
        }
    }
    private var controls:some View {
        HStack(spacing:12) {
            if !example {
                HStack(spacing:2) {
                    ForEach(Page.allCases.filter { $0 != .office }) { p in
                        ToolButton(p.symbol,p.rawValue) {panel(p)}
                    }
                    ToolButton("gearshape","Настройки и CLI") { overview();settings=true }
                }.padding(4).background(chip,in:RoundedRectangle(cornerRadius:14))
            }
            Spacer()
            if data.employees.isEmpty && model.problem==nil {
                Button("Пример 3D") {toggleSample()}.buttonStyle(.plain).foregroundStyle(.white)
                Button("Добавить сотрудника") {model.panel = .employee}.buttonStyle(.plain).foregroundStyle(amber)
            } else if !plan.rooms.isEmpty {
                Text("\(plan.rooms.count) кабинетов  ·  \(plan.rooms.reduce(0){$0+$1.seats.count}) сотрудников")
                    .font(.system(size:12,weight:.medium)).foregroundStyle(.white.opacity(0.78))
                    .padding(9).background(chip,in:RoundedRectangle(cornerRadius:12))
            } else if !example,model.problem==nil,model.data.tasks.first != nil {
                Text("Подтверждено  "+stamp).font(.system(size:12)).monospacedDigit().foregroundStyle(.white.opacity(0.73))
            }
            Spacer()
            HStack(spacing:2) {
                ToolButton("arrow.counterclockwise","Повернуть влево") {rig.orbit(-0.4)}
                ToolButton("arrow.clockwise","Повернуть вправо") {rig.orbit(0.4)}
                ToolButton("minus","Отдалить") {rig.zoom(0.8)}
                ToolButton("plus","Приблизить") {rig.zoom(1.25)}
                ToolButton("viewfinder","Общий план") {overview()}
            }.padding(4).background(chip,in:RoundedRectangle(cornerRadius:14))
        }
    }
    private var drawer:some View {
        VStack(alignment:.leading,spacing:22) {
            HStack {
                Button {panel(.office)} label: {Label("В офис",systemImage:"chevron.left")}.buttonStyle(.plain).foregroundStyle(accent)
                Spacer()
                Button {panel(.office)} label: {Image(systemName:"xmark.circle.fill").font(.title2).foregroundStyle(muted)}.buttonStyle(.plain)
            }
            if model.problem != nil {Text("База недоступна · "+stamp).foregroundStyle(Stage.blocked.color)}
            if settings {
                Text("Настройки").font(.system(size:25,weight:.bold,design:.rounded))
                ScrollView {
                    VStack(alignment:.leading,spacing:17) {
                        Toggle("Имена над рабочими местами",isOn:$showNames).toggleStyle(.switch)
                        Text("Потяните мышью, чтобы повернуть офис. Колесо и жест сведения пальцев меняют масштаб. Shift и перетаскивание смещают камеру.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                        Divider()
                        Text("Команды CLI").font(.title2.bold())
                        Console()
                    }
                }
            } else {
                Header()
                if model.page == .people,let id=model.group {
                    HStack { Button("Показать в офисе") {choose(id)}.buttonStyle(ActionStyle()); Button("Результаты"){model.panel = .reports(id,nil)}.buttonStyle(ActionStyle()) }
                } else if model.page == .projects,let id=model.group {
                    Button("Открыть зону проекта") {panel(.office);switchMode(.project,id)}.buttonStyle(ActionStyle())
                } else if model.page == .departments,let dep=model.group,let e=model.data.employees.first(where:{$0.department==dep}) {
                    Button("Показать в офисе") {panel(.office);switchMode(.department);choose(e.id)}.buttonStyle(ActionStyle())
                }
                ScrollView {
                    VStack(alignment:.leading,spacing:22) {
                        if model.group==nil && model.page != .tasks {Groups()}
                        else if model.page == .projects,let id=model.group {
                            ProjectWorkspace(project:id).id(id)
                        } else {
                            if model.page == .departments,let dep=model.group {Members(department:dep);RoomProjects(department:dep)}
                            Jobs()
                        }
                    }
                }
            }
        }.padding(26).padding(.top,16).frame(width:settings ? 484:744).frame(maxHeight:.infinity)
            .background(Color.white).shadow(color:.black.opacity(0.2),radius:24)
    }
}
private struct InfoCard:View {
    @EnvironmentObject var model:Model
    let person:Employee
    let data:Snapshot
    let project:String?
    let today:String
    let example:Bool
    let close:()->Void
    private var job:Job? {
        FloorPlan.mainJob(data.tasks.filter { $0.employee==person.id && (project==nil || $0.project==project) })
    }
    private func fields(_ j:Job) -> (String,String) {
        var step="",result=""
        let parts = j.note.components(separatedBy:"|")
        let tagged = parts.contains { raw in
            let text = raw.trimmingCharacters(in:.whitespaces).lowercased()
            return text.hasPrefix("этап:") || text.hasPrefix("результат:")
        }
        for raw in tagged ? parts : [j.note] {
            let item=raw.trimmingCharacters(in:.whitespaces)
            if item.lowercased().hasPrefix("результат:") {result=String(item.dropFirst(10)).trimmingCharacters(in:.whitespaces)}
            else if item.lowercased().hasPrefix("этап:") {step=String(item.dropFirst(5)).trimmingCharacters(in:.whitespaces)}
            else if tagged { continue }
            else if j.status == .done {result=item}
            else {step=item}
        }
        return (step.isEmpty ? j.status.title:step,result.isEmpty ? "Не указан":result)
    }
    func info(_ label:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.caption).foregroundStyle(muted)
            Text(value).lineLimit(3).help(value).fixedSize(horizontal:false,vertical:true)
        }
    }
    @State private var section=0
    @State private var showProjects=false
    private func chiefMetric(_ label:String,_ count:Int) -> some View {
        VStack(alignment:.leading,spacing:2) {
            Text("\(count)").font(.system(size:21,weight:.bold,design:.rounded))
            Text(label).font(.caption).foregroundStyle(muted)
        }.frame(maxWidth:.infinity,alignment:.leading).padding(8).background(sidebar,in:RoundedRectangle(cornerRadius:8))
    }
    private var reports:[WorkReport] {data.reportsFor(person.id,project:project)}
    private var universities:[UniversityPage] { data.universities.filter{$0.employee==person.id} }
    private var chief:Bool {person.id=="chief"}
    private var jobs: [Job] { data.ordered(data.tasks.filter { chief || $0.employee == person.id }) }
    private var projects:[Project] { chief ? data.projects : data.projectsFor(person.id) }
    private var priorities:[Job] {jobs.filter{$0.status != .done && data.plan($0.id).priority == .high}}
    private var planned:[Job] {jobs.filter{$0.status != .done && !data.plan($0.id).due.isEmpty}}
    private func universityRow(_ page:UniversityPage) -> some View {
        let ids=Set(data.universityRequirements.filter{$0.university==page.id}.map(\.item))
        let items=data.checklist.filter{ids.contains($0.id)}
        let done=items.filter{$0.done}.count
        return Button {
            model.panel = .university(page.id)
        } label: {
            VStack(alignment:.leading,spacing:7) {
                HStack {Text(page.name).font(.system(size:15,weight:.semibold));Spacer();Image(systemName:"chevron.right").foregroundStyle(muted)}
                Text(page.program).font(.caption).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                if let first=page.deadline.split(separator:"\n").first {
                    Text(String(first.split(separator:"|",maxSplits:1).first ?? first)).font(.system(size:12,weight:.semibold)).foregroundStyle(accent).fixedSize(horizontal:false,vertical:true)
                }
                HStack {Text(page.place).font(.caption).foregroundStyle(muted);Spacer();Text("\(done) из \(items.count)").font(.caption).monospacedDigit().foregroundStyle(muted)}
                if !items.isEmpty {ProgressView(value:Double(done),total:Double(items.count)).tint(Stage.done.color)}
            }.padding(11).background(sidebar,in:RoundedRectangle(cornerRadius:10))
        }.buttonStyle(.plain)
    }
    private var opened: [Job] { jobs.filter { $0.status != .done } }
    private var done: [Job] { jobs.filter { $0.status == .done } }
    @ViewBuilder private func jobList(_ label:String,_ values:[Job]) -> some View {
        Text(label+"  \(values.count)").font(.subheadline.bold()).foregroundStyle(muted)
        if values.isEmpty {Text("Пока нет задач").font(.caption).foregroundStyle(muted)}
        ForEach(values) { j in
            let checks=data.checklist.filter{$0.task==j.id}
            Button {
                if !example {model.panel = .job(j)}
            } label: {
                VStack(alignment:.leading,spacing:6) {
                    HStack(alignment:.top) {
                        Text(j.title).font(.system(size:14,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                        Spacer(minLength:5)
                        Image(systemName:"chevron.right").foregroundStyle(muted).font(.caption)
                    }
                    Text([data.project(j.project)?.name ?? j.project,chief ? (data.person(j.employee)?.name ?? j.employee):""].filter{!$0.isEmpty}.joined(separator:" · ")).font(.caption).foregroundStyle(muted)
                    let plan=data.plan(j.id)
                    if let urgent=data.deadlineFlags(on:today)[j.id] {
                        Label(urgent.title,systemImage:"exclamationmark.circle.fill")
                            .font(.caption.weight(.semibold)).foregroundStyle(Color(hex:0xd43a3a))
                    }
                    if plan.priority != .normal || !plan.due.isEmpty || plan.scheduled != nil {
                        HStack(spacing:6) {
                            if plan.priority != .normal {Label(plan.priority.title,systemImage:plan.priority == .high ? "flag.fill":"flag").foregroundStyle(plan.priority == .high ? Color.orange:muted)}
                            if !plan.due.isEmpty {Label("Срок: "+displayDue(plan.due),systemImage:"calendar").foregroundStyle(muted)}
                        }.font(.caption)
                        if let day=plan.scheduled {Label("План: "+displayDue(day),systemImage:"calendar").font(.caption).foregroundStyle(muted)}
                    }
                    HStack {
                        Badge(stage:j.status)
                        Spacer()
                        if !checks.isEmpty {Text("\(checks.filter{$0.done}.count) из \(checks.count)").font(.caption).monospacedDigit().foregroundStyle(muted)}
                    }
                    if !checks.isEmpty {ProgressView(value:Double(checks.filter{$0.done}.count),total:Double(checks.count)).tint(Stage.done.color)}
                }.padding(10).background(sidebar,in:RoundedRectangle(cornerRadius:10)).frame(maxWidth:.infinity,alignment:.leading)
            }.buttonStyle(.plain).disabled(example)
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(alignment:.top) {
                VStack(alignment:.leading,spacing:4) {
                    Text(person.name).font(.system(size:20,weight:.bold,design:.rounded)).lineLimit(1)
                    Text([person.department,person.role].filter{!$0.isEmpty}.joined(separator:" · ")).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                }
                Spacer()
                Button(action:close) {Image(systemName:"xmark.circle.fill").font(.title2).foregroundStyle(muted)}.buttonStyle(.plain)
            }
            if let badge=data.workBadge(for:data.tasks.filter{$0.employee==person.id && (project==nil || $0.project==project)},on:today) {
                VStack(alignment:.leading,spacing:4) {
                    Label(badge.kind.title,systemImage:badge.kind.symbol).font(.caption.weight(.semibold)).foregroundStyle(accent)
                    Text(badge.text).font(.system(size:14,weight:.medium)).fixedSize(horizontal:false,vertical:true)
                    if badge.detail != badge.text {Text(badge.detail).font(.caption).foregroundStyle(muted)}
                    if badge.kind == .working,let job=data.tasks.first(where:{$0.id==badge.task}) {Text(dateLabel(job.confirmedAt)).font(.caption).foregroundStyle(muted)}
                }.padding(9).frame(maxWidth:.infinity,alignment:.leading).background(accent.opacity(0.06),in:RoundedRectangle(cornerRadius:9))
            }
            Picker("Раздел",selection:$section) {
                Text("Задачи \(jobs.count)").tag(0)
                if !universities.isEmpty {Text("Вузы \(universities.count)").tag(1)}
                Text("Результаты \(reports.count)").tag(2)
            }.pickerStyle(.segmented).labelsHidden()
            if chief {
                HStack(spacing:8) {
                    chiefMetric("Открытые",opened.count);chiefMetric("Приоритеты",priorities.count);chiefMetric("Готово",done.count)
                }
            }
            Text(section == 2 ? "Архив результатов" : section == 1 && !universities.isEmpty ? "Университеты" : chief ? "Приоритеты и планы" : "Все задачи · \(jobs.count)").font(.headline)
            Divider()
            ScrollView {
                VStack(alignment:.leading,spacing:9) {
                    if section == 2 {
                        if reports.isEmpty {
                            VStack(alignment:.leading,spacing:9) {
                                Image(systemName:"tray").font(.title2).foregroundStyle(muted)
                                Text("Пока нет выпусков").font(.subheadline.bold())
                                Text("Здесь сохраняются готовые подборки, идеи и отчёты по датам.").font(.caption).foregroundStyle(muted)
                            }.frame(maxWidth:.infinity,alignment:.leading).padding(14).background(sidebar,in:RoundedRectangle(cornerRadius:10))
                        }
                        ForEach(reports) {issue in
                            Button {model.panel = .reports(person.id,issue.id)} label:{
                                VStack(alignment:.leading,spacing:7) {
                                    HStack {Text(issue.date==today ? "Сегодня · "+displayDue(issue.date) : displayDue(issue.date)).font(.caption.weight(.semibold)).foregroundStyle(accent);Spacer();Text("\(issue.items.count)").font(.caption.monospacedDigit()).foregroundStyle(muted)}
                                    HStack {Text(issue.title).font(.system(size:15,weight:.semibold)).fixedSize(horizontal:false,vertical:true);Spacer();Image(systemName:"chevron.right").foregroundStyle(muted)}
                                    Text(issue.summary).font(.caption).foregroundStyle(muted).lineLimit(2)
                                }.padding(12).frame(maxWidth:.infinity,alignment:.leading).background(sidebar,in:RoundedRectangle(cornerRadius:10))
                            }.buttonStyle(.plain)
                        }
                    } else if section == 1 && !universities.isEmpty {
                        ForEach(universities) {page in universityRow(page)}
                    } else {
                        if !projects.isEmpty {
                            DisclosureGroup(chief ? "Все проекты · \(projects.count)" : "Проекты · \(projects.count)",isExpanded:$showProjects) {
                                VStack(alignment:.leading,spacing:4) {
                                    ForEach(projects) { p in
                                        Button { model.navigate(.projects,group:p.id) } label: {
                                            HStack {Image(systemName:"folder");Text(p.name).lineLimit(2);Spacer();Image(systemName:"chevron.right").font(.caption)}
                                            .font(.subheadline).foregroundStyle(accent).padding(5)
                                        }.buttonStyle(.plain)
                                    }
                                }.padding(.top,5)
                            }.font(.subheadline.bold()).padding(8).background(sidebar,in:RoundedRectangle(cornerRadius:8))
                        }
                        if chief {
                            jobList("Высокий приоритет",priorities)
                            jobList("Другие сроки",planned.filter{j in !priorities.contains{$0.id==j.id}})
                            Divider()
                            jobList("Остальные открытые",opened.filter{j in !priorities.contains{$0.id==j.id} && !planned.contains{$0.id==j.id}})
                            Divider()
                            jobList("Выполненные",done)
                        } else {
                            jobList("Открытые",opened)
                            Divider()
                            jobList("Выполненные",done)
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(maxHeight:435)
            if !example && section == 0 {
                Button(chief ? "Все задачи офиса" : "Управление задачами") {if chief {model.navigate(.tasks)} else {model.navigate(.people,group:person.id)}}.buttonStyle(.plain).foregroundStyle(accent)
            } else if !example && section == 2 {
                Button("Открыть архив"){model.panel = .reports(person.id,nil)}.buttonStyle(ActionStyle(main:true))
            }
        }.padding(20).frame(width:370,alignment:.leading).background(.white,in:RoundedRectangle(cornerRadius:20))
            .shadow(color:.black.opacity(0.23),radius:20,y:9)
            .onAppear {showProjects = !chief}
    }
}
