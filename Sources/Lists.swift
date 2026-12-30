import SwiftUI

struct Members: View {
    @EnvironmentObject var model: Model
    let department: String
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Сотрудники").font(.system(size:20,weight:.semibold,design:.rounded))
            LazyVGrid(columns:[GridItem(.adaptive(minimum:190),spacing:12)],alignment:.leading) {
                ForEach(model.data.employees.filter { $0.department == department }) { person in
                    Button { model.navigate(.people,group:person.id) } label: {
                        HStack {
                            Image(systemName:"person.crop.circle").foregroundStyle(accent)
                            VStack(alignment:.leading,spacing:4){Text(person.name).fontWeight(.semibold).lineLimit(1);Text(person.role).font(.caption).foregroundStyle(muted).lineLimit(2)}
                            Spacer()
                        }.padding(12).background(sidebar,in:RoundedRectangle(cornerRadius:10)).modifier(Hover())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}
struct RoomProjects:View {
    @EnvironmentObject var model:Model
    let department:String
    var people:[Employee] {model.data.employees.filter{$0.department==department}}
    var projects:[Project] {model.data.projects.filter{p in people.contains{model.data.hasProject($0.id,p.id)}}}
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Проекты кабинета").font(.system(size:20,weight:.semibold,design:.rounded))
            if projects.isEmpty {Text("Пока нет проектов").foregroundStyle(muted)}
            ForEach(projects) {p in
                Button {model.navigate(.projects,group:p.id)} label:{
                    HStack {Image(systemName:"folder").foregroundStyle(accent)
                        VStack(alignment:.leading,spacing:4) {Text(p.name).fontWeight(.semibold);Text(people.filter{model.data.hasProject($0.id,p.id)}.map(\.name).joined(separator:" · ")).font(.caption).foregroundStyle(muted)}
                        Spacer();Image(systemName:"chevron.right").foregroundStyle(muted)
                    }.padding(12).background(sidebar,in:RoundedRectangle(cornerRadius:9))
                }.buttonStyle(.plain)
            }
        }
    }
}
struct ProjectMembers:View {
    @EnvironmentObject var model:Model
    let project:String
    @State private var selected=""
    @State private var error:String?
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Команда проекта").font(.system(size:20,weight:.semibold,design:.rounded))
            ForEach(model.data.employees.filter{model.data.hasProject($0.id,project)}){e in
                HStack {
                    Button {model.navigate(.people,group:e.id)} label:{Label(e.name+" · "+e.role,systemImage:"person.crop.circle").foregroundStyle(accent)}.buttonStyle(.plain)
                    Spacer()
                    if model.data.assignments.contains(where:{$0.employee==e.id && $0.project==project}) && !model.data.tasks.contains(where:{$0.employee==e.id && $0.project==project}) {
                        Button {change(e.id,false)} label:{Image(systemName:"minus.circle").foregroundStyle(muted)}.buttonStyle(.plain).help("Убрать из команды")
                    }
                }
            }
            HStack {
                Picker("Добавить сотрудника",selection:$selected) {
                    Text("Выбрать").tag("")
                    ForEach(model.data.employees.filter{!model.data.hasProject($0.id,project)}){e in Text(e.name+" · "+e.department).tag(e.id)}
                }
                Button("Добавить"){change(selected,true);selected=""}.buttonStyle(ActionStyle()).disabled(selected.isEmpty)
            }
            if let error {Text(error).foregroundStyle(.red)}
        }
    }
    private func change(_ employee:String,_ assign:Bool) {
        do {_=try model.db?.assignProject(project,employee:employee,assign:assign);error=nil;model.refresh(true)}catch{self.error=error.localizedDescription}
    }
}
struct ProjectWorkspace:View {
    @EnvironmentObject var model:Model
    let project:String
    @State private var section=0
    @State private var notes=""
    @State private var base=""
    @State private var error:String?
    @State private var saved=false
    private var context:ProjectContext? {model.data.context(project)}
    private var count:Int {model.data.tasks.filter{$0.project==project}.count}
    private var stale:Bool { (context?.notesUpdatedAt ?? "") != base }
    private func reload() {notes=context?.notes ?? "";base=context?.notesUpdatedAt ?? "";error=nil;saved=false}
    var body:some View {
        VStack(alignment:.leading,spacing:17) {
            Picker("Раздел проекта",selection:$section){
                Text("Контекст и материалы").tag(0)
                Text("Задачи \(count)").tag(1)
            }.pickerStyle(.segmented).labelsHidden()
            if section==1 {ProjectMembers(project:project);Jobs()}
            else {
                if let ctx=context, !ctx.importedAt.isEmpty {
                    VStack(alignment:.leading,spacing:8) {
                        Label(ctx.sourceName.isEmpty ? "Локальный проект" : "Проект ChatGPT: "+ctx.sourceName,systemImage:ctx.sourceName.isEmpty ? "folder":"link")
                            .font(.system(size:15,weight:.semibold)).foregroundStyle(accent)
                        Text("Контекст обновлён "+dateLabel(ctx.importedAt)+". Снимок по источникам, не прямая синхронизация.")
                            .font(.caption).foregroundStyle(muted)
                        if !ctx.summary.isEmpty {Text(ctx.summary).font(.system(size:15)).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)}
                    }.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(sidebar,in:RoundedRectangle(cornerRadius:12))
                    if !ctx.decisions.isEmpty {sectionText("Решения и рабочие правила",ctx.decisions)}
                    if !ctx.next.isEmpty {sectionText("Что уточнить и продолжить",ctx.next)}
                    if !ctx.links.isEmpty {
                        Text("Материалы и исходные чаты").font(.system(size:19,weight:.semibold,design:.rounded))
                        ForEach(ctx.links){item in
                            if let url=URL(string:item.url) {
                                Link(destination:url) {
                                    HStack {
                                        Image(systemName:item.url.contains("chatgpt.com") ? "bubble.left.and.bubble.right":"doc.text").foregroundStyle(accent)
                                        Text(item.label).lineLimit(2)
                                        Spacer()
                                        Image(systemName:"arrow.up.right").font(.caption).foregroundStyle(muted)
                                    }.padding(11).background(sidebar,in:RoundedRectangle(cornerRadius:8))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                } else {
                    Text("Контекст пока не импортирован").font(.headline)
                    Text("Сохрани материалы и рабочие заметки. Ассистент может дополнять карточку по твоему запросу.").foregroundStyle(muted)
                }
                Divider()
                HStack {Text("Заметки проекта").font(.system(size:19,weight:.semibold,design:.rounded));Spacer();if saved{Label("Сохранено",systemImage:"checkmark.circle.fill").foregroundStyle(Stage.done.color).font(.caption)}}
                TextEditor(text:$notes).font(.system(size:14)).frame(minHeight:120).padding(6).overlay(RoundedRectangle(cornerRadius:9).stroke(stroke)).onChange(of:notes){_,_ in saved=false}
                if stale {
                    HStack {Text("Заметки изменились.").foregroundStyle(.orange);Spacer();Button("Загрузить актуальные"){reload()}.buttonStyle(ActionStyle())}
                }
                if let error{Text(error).foregroundStyle(.red)}
                HStack {Spacer();Button("Сохранить заметки") {
                    do {guard let db=model.db else {return};let value=try db.updateProjectNotes(project,notes:notes,expected:base);base=value.notesUpdatedAt;notes=value.notes;model.refresh(true);saved=true;error=nil}
                    catch {self.error=error.localizedDescription}
                }.buttonStyle(ActionStyle(main:true)).disabled(stale || model.problem != nil)}
                ProjectMembers(project:project)
            }
        }.onAppear {reload()}
    }
    private func sectionText(_ title:String,_ text:String)->some View {
        VStack(alignment:.leading,spacing:8){Text(title).font(.system(size:19,weight:.semibold,design:.rounded));Text(text).font(.system(size:14)).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)}
            .padding(14).frame(maxWidth:.infinity,alignment:.leading).background(sidebar.opacity(0.55),in:RoundedRectangle(cornerRadius:10))
    }
}
struct GroupEntry: Identifiable {
    let id, title, caption: String
    let jobs: [Job]
}
struct Groups: View {
    @EnvironmentObject var model: Model
    var entries: [GroupEntry] {
        let d = model.data
        switch model.page {
        case .projects:
            return d.projects.map { p in
                GroupEntry(id:p.id,title:p.name,caption:([d.context(p.id)?.sourceName ?? ""]+d.employees.filter{d.hasProject($0.id,p.id)}.map(\.name)).filter{!$0.isEmpty}.joined(separator:" · "),jobs:d.tasks.filter { $0.project == p.id })
            }
        case .departments:
            return d.departments.map { dep in
                let members = Set(d.employees.filter { $0.department == dep }.map(\.id))
                return GroupEntry(id:dep,title:dep,caption:"Сотрудники  \(members.count)",jobs:d.tasks.filter { members.contains($0.employee) })
            }
        default:
            return d.employees.map { p in
                let caption = [p.department,p.role,p.id].filter { !$0.isEmpty }.joined(separator:"   ·   ")
                return GroupEntry(id:p.id,title:p.name,caption:caption,jobs:d.tasks.filter { $0.employee == p.id })
            }
        }
    }
    var body: some View {
        let groups = entries
        if groups.isEmpty {
            let project = model.page == .projects
            Empty(symbol:model.page.symbol, title:project ? "Создайте первый проект" : "Добавьте сотрудника",
                  hint:project ? "Здесь будут собраны задачи каждого проекта." : "Отдел появится в списке, когда вы укажете его в карточке сотрудника.",
                  action:project ? "Создать проект" : "Добавить сотрудника") { model.panel = project ? .project : .employee }
        } else {
            VStack(spacing:0) {
                HStack {
                    Text(model.page.rawValue)
                    Spacer()
                    headers
                }.font(.system(size:12,weight:.medium)).foregroundStyle(muted)
                .padding(.horizontal,14).frame(height:38).background(sidebar,in:RoundedRectangle(cornerRadius:9))
                ForEach(groups) { entry in
                    Button { model.navigate(model.page,group:entry.id) } label: {
                        HStack(spacing:12) {
                            Image(systemName:model.page.symbol).font(.system(size:19)).foregroundStyle(accent)
                                .frame(width:40,height:40).background(sidebar,in:RoundedRectangle(cornerRadius:10))
                            VStack(alignment:.leading,spacing:5) {
                                Text(entry.title).font(.system(size:15,weight:.semibold))
                                Text(entry.caption).foregroundStyle(muted)
                            }.lineLimit(1)
                            Spacer()
                            HStack(spacing:0) {
                                Text("\(entry.jobs.count)").frame(width:70)
                                Text("\(entry.jobs.filter { $0.status == .doing }.count)").foregroundStyle(accent).frame(width:86)
                                Text("\(entry.jobs.filter { $0.status == .done }.count)").foregroundStyle(Stage.done.color).frame(width:78)
                                Image(systemName:"chevron.right").foregroundStyle(muted).frame(width:26)
                            }.font(.system(size:14,weight:.medium)).monospacedDigit()
                        }.padding(.horizontal,14).frame(height:76).modifier(Hover())
                    }.buttonStyle(.plain)
                    Divider()
                }
            }
        }
    }
    var headers: some View {
        HStack(spacing:0) {
            Text("Всего").frame(width:70)
            Text("В работе").frame(width:86)
            Text("Готово").frame(width:78)
            Color.clear.frame(width:26,height:1)
        }
    }
}
struct Empty: View {
    let symbol,title,hint,action: String
    let onClick: () -> Void
    var body: some View {
        HStack(spacing:16) {
            Image(systemName:symbol).font(.system(size:24)).foregroundStyle(accent)
                .frame(width:48,height:48).background(.white,in:RoundedRectangle(cornerRadius:13))
            VStack(alignment:.leading,spacing:5) {
                Text(title).font(.system(size:15,weight:.semibold))
                Text(hint).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            }
            Spacer()
            Button(action,action:onClick).buttonStyle(ActionStyle())
        }.padding(20).background(sidebar.opacity(0.65),in:RoundedRectangle(cornerRadius:14))
    }
}
struct Jobs: View {
    @EnvironmentObject var model: Model
    var office: Bool { model.page == .office }
    var body: some View {
        let jobs = model.visible
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:14) {
                if model.page != .tasks {
                    Text(office ? "Последние задачи" : "Задачи").font(.system(size:21,weight:.bold,design:.rounded))
                }
                if !office {
                    HStack {
                        Image(systemName:"magnifyingglass").foregroundStyle(muted)
                        TextField("Поиск по названию, ID или имени",text:$model.search).textFieldStyle(.plain)
                        if !model.search.isEmpty {
                            Button { model.search = "" } label: { Image(systemName:"xmark.circle.fill").foregroundStyle(muted) }.buttonStyle(.plain)
                        }
                    }.frame(maxWidth:340).padding(9).background(sidebar,in:RoundedRectangle(cornerRadius:8))
                }
                Spacer()
                if office {
                    Button { model.navigate(.tasks) } label: {
                        HStack { Text("Все задачи"); Image(systemName:"arrow.right") }
                    }.buttonStyle(.plain).foregroundStyle(accent)
                } else {
                    Picker("Статус",selection:$model.filter) {
                        Text("Все статусы").tag(Stage?.none)
                        ForEach(Stage.allCases) { stage in Text(stage.title).tag(Optional(stage)) }
                    }.labelsHidden().frame(width:159)
                }
            }
            if jobs.isEmpty {
                empty
            } else {
                VStack(spacing:0) {
                    HStack(spacing:10) {
                        Text("Задача и проект").frame(maxWidth:.infinity,alignment:.leading)
                        Text("Исполнитель").frame(width:120,alignment:.leading)
                        Text("Статус").frame(width:140,alignment:.leading)
                        Text("Подтверждено").frame(width:144,alignment:.leading)
                    }.padding(.horizontal,12).frame(height:34).font(.system(size:12,weight:.medium)).foregroundStyle(muted)
                        .background(sidebar.opacity(0.75),in:RoundedRectangle(cornerRadius:8))
                    ForEach(jobs.prefix(office ? 5 : jobs.count)) { item in
                        Button { model.panel = .job(item) } label: {
                            HStack(spacing:10) {
                                VStack(alignment:.leading,spacing:5) {
                                    Text(item.title).font(.system(size:14,weight:.semibold)).help(item.title)
                                    let plan=model.data.plan(item.id)
                                    Text([model.data.project(item.project)?.name ?? item.project,plan.priority == .normal ? "" : "Приоритет: "+plan.priority.title,plan.due.isEmpty ? "" : "Срок: "+displayDue(plan.due),plan.scheduled.map{"План: "+displayDue($0)} ?? ""].filter{!$0.isEmpty}.joined(separator:" · ")).foregroundStyle(plan.priority == .high ? Color.orange:muted).font(.system(size:12))
                                }.frame(maxWidth:.infinity,alignment:.leading)
                                Text(model.data.person(item.employee)?.name ?? item.employee).frame(width:120,alignment:.leading)
                                Badge(stage:item.status).frame(width:140,alignment:.leading)
                                Text(dateLabel(item.confirmedAt)).font(.system(size:12)).monospacedDigit()
                                    .foregroundStyle(muted).frame(width:144,alignment:.leading)
                            }.lineLimit(1).padding(.horizontal,12).frame(height:65).modifier(Hover())
                        }.buttonStyle(.plain)
                        Divider()
                    }
                }
            }
        }
    }
    @ViewBuilder var empty: some View {
        if model.filter != nil || !model.search.isEmpty {
            Empty(symbol:"magnifyingglass",title:"Задачи не найдены",hint:"Попробуйте изменить запрос или статус.",action:"Сбросить") {
                model.search = ""; model.filter = nil
            }
        } else if model.data.projects.isEmpty {
            Empty(symbol:"folder.badge.plus",title:"Начните с проекта",hint:"Затем добавьте сотрудника и назначьте ему задачу.",action:"Создать проект") { model.panel = .project }
        } else if model.data.employees.isEmpty {
            Empty(symbol:"person.badge.plus",title:"Кому назначить задачу?",hint:"Укажите имя и отдел первого сотрудника.",action:"Добавить сотрудника") { model.panel = .employee }
        } else {
            Empty(symbol:"checklist",title:"Задач пока нет",hint:"Выберите исполнителя и укажите статус.",action:"Создать задачу") { model.panel = .task }
        }
    }
}

// Results are first-class, dated releases, not overwritten task notes.
struct ReportArchive:View {
    @EnvironmentObject var model:Model
    @Environment(\.dismiss) var dismiss
    let employee:String
    let initial:String?
    @State private var selected:String?
    private var issues:[WorkReport] {model.data.reportsFor(employee)}
    private var chosen:WorkReport? {issues.first{$0.id==selected} ?? issues.first}
    var body:some View {
        VStack(spacing:0) {
            HStack(alignment:.center) {
                VStack(alignment:.leading,spacing:4) {
                    Text("Архив результатов").font(.system(size:25,weight:.bold,design:.rounded))
                    Text((model.data.person(employee)?.name ?? "Сотрудник")+" · \(issues.count) выпусков").font(.subheadline).foregroundStyle(muted)
                }
                Spacer()
                Button("Закрыть"){dismiss()}.buttonStyle(ActionStyle())
            }.padding(21).background(.white)
            Divider()
            HStack(spacing:0) {
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:8) {
                        Text("ВЫПУСКИ").font(.caption.weight(.semibold)).foregroundStyle(muted).padding(.bottom,5)
                        ForEach(issues) {issue in
                            Button {selected=issue.id} label:{
                                VStack(alignment:.leading,spacing:6) {
                                    Text(issue.date==officeDay() ? "СЕГОДНЯ" : displayDue(issue.date)).font(.system(size:11,weight:.bold)).foregroundStyle(accent)
                                    Text(issue.title).font(.system(size:14,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                                    Text("\(issue.items.count) материалов").font(.caption).foregroundStyle(muted)
                                }.padding(11).frame(maxWidth:.infinity,alignment:.leading)
                                    .background(chosen?.id==issue.id ? Color.white:Color.clear,in:RoundedRectangle(cornerRadius:9))
                                    .overlay(RoundedRectangle(cornerRadius:9).stroke(chosen?.id==issue.id ? accent.opacity(0.35):.clear,lineWidth:1))
                            }.buttonStyle(.plain)
                        }
                    }.padding(16)
                }.frame(width:220).background(sidebar)
                Divider()
                if let issue=chosen {
                    ScrollView {
                        ReportIssueContent(issue:issue,project:model.data.project(issue.project)?.name ?? issue.project)
                            .padding(24).frame(maxWidth:.infinity,alignment:.leading)
                    }.id(issue.id)
                } else {
                    VStack(alignment:.leading,spacing:12) {
                        Image(systemName:"tray").font(.system(size:34)).foregroundStyle(muted)
                        Text("Первый результат ещё не сохранён").font(.title2.bold())
                        Text("После работы сотрудника здесь появится выпуск с датой, материалами и полезными идеями.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                    }.padding(30).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                }
            }
        }.frame(minWidth:760,idealWidth:880,minHeight:540,idealHeight:680)
            .foregroundStyle(ink).background(.white).onAppear {selected=initial ?? issues.first?.id}
    }
}
struct ReportIssueContent:View {
    let issue:WorkReport
    let project:String
    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            HStack(spacing:7) {
                Label(displayDue(issue.date),systemImage:"calendar")
                Text("·  "+project)
            }.font(.caption.weight(.medium)).foregroundStyle(muted)
            Text(issue.title).font(.system(size:28,weight:.bold,design:.rounded)).fixedSize(horizontal:false,vertical:true)
            if !issue.summary.isEmpty {
                Text(issue.summary).font(.system(size:15)).lineSpacing(4).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
                    .padding(15).frame(maxWidth:.infinity,alignment:.leading).background(sidebar,in:RoundedRectangle(cornerRadius:11))
            }
            if issue.items.isEmpty {
                Text("Новых материалов не отобрано.").foregroundStyle(muted)
            }
            ForEach(Array(issue.items.enumerated()),id:\.offset) { index,item in
                VStack(alignment:.leading,spacing:10) {
                    HStack(alignment:.center,spacing:8) {
                        Text(String(format:"%02d",index+1)).font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(accent)
                        if !item.kind.isEmpty { Text(item.kind).font(.caption.weight(.semibold)).padding(.horizontal,9).padding(.vertical,4).foregroundStyle(accent).background(accent.opacity(0.08),in:Capsule())}
                        Spacer()
                        if !item.date.isEmpty {Text(displayDue(item.date)).font(.caption).foregroundStyle(muted)}
                    }
                    Text(item.title).font(.system(size:17,weight:.semibold)).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
                    if !item.source.isEmpty {Text(item.source).font(.caption).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)}
                    if !item.insight.isEmpty {Text(item.insight).font(.system(size:14)).lineSpacing(4).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)}
                    if !item.angle.isEmpty {
                        HStack(alignment:.top,spacing:8) {
                            Image(systemName:"lightbulb").foregroundStyle(accent).padding(.top,3)
                            VStack(alignment:.leading,spacing:5){
                                Text("Для блога").font(.caption.weight(.semibold)).foregroundStyle(accent)
                                Text(item.angle).font(.system(size:14)).lineSpacing(3).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
                            }
                        }.padding(12).frame(maxWidth:.infinity,alignment:.leading).background(sidebar.opacity(0.75),in:RoundedRectangle(cornerRadius:8))
                    }
                    if let url=URL(string:item.url),url.scheme=="https" {
                        Link(destination:url) {Label("Открыть источник",systemImage:"arrow.up.right").font(.system(size:13,weight:.semibold)).foregroundStyle(accent)}
                    }
                }.padding(17).frame(maxWidth:.infinity,alignment:.leading).background(.white,in:RoundedRectangle(cornerRadius:13)).overlay(RoundedRectangle(cornerRadius:13).stroke(stroke,lineWidth:1))
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}
