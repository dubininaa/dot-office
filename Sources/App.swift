import SwiftUI
import AppKit

enum Page: String, CaseIterable, Identifiable {
    case office = "Мой офис", tasks = "Задачи", projects = "Проекты", departments = "Отделы", people = "Сотрудники"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .office: return "building.2"
        case .tasks: return "checklist"
        case .projects: return "folder"
        case .departments: return "square.grid.2x2"
        case .people: return "person.2"
        }
    }
}
enum Panel: Identifiable {
    case project, employee, task, job(Job), console, university(String), plan(String), reports(String, String?)
    var id: String {
        switch self {
        case .project: return "Новый проект"
        case .employee: return "Новый сотрудник"
        case .task: return "Новая задача"
        case .job(let j): return "Задача " + j.id
        case .console: return "Подключение CLI"
        case .university(let id): return "Университет "+id
        case .plan(let id): return "План "+id
        case .reports(let person,let issue): return "Результаты "+person+(issue ?? "")
        }
    }
}
let accent = Color(hex: 0x315cf5), ink = Color(hex: 0x182940), muted = Color(hex: 0x63738c)
let sidebar = Color(hex: 0xeef3fa), stroke = Color(hex: 0xe1e7f0)
extension Color {
    init(hex: Int) { self.init(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}
extension Stage {
    var color: Color {
        switch self {
        case .todo: return muted
        case .doing: return accent
        case .blocked: return Color(hex: 0xba481d)
        case .done: return Color(hex: 0x147957)
        }
    }
    var icon: String {
        switch self {
        case .todo: return "circle"
        case .doing: return "circle.lefthalf.filled"
        case .blocked: return "exclamationmark.octagon.fill"
        case .done: return "checkmark.circle.fill"
        }
    }
}
private let iso: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
    return f
}()
private let localTime: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "ru_RU")
    f.dateFormat = "dd.MM.yyyy, HH:mm:ss"
    return f
}()
func dateLabel(_ stamp: String) -> String {
    guard let d = iso.date(from: stamp) else { return "—" }
    return localTime.string(from: d)
}
final class Model: ObservableObject {
    @Published var data = Snapshot()
    @Published var problem: String?
    @Published var panel: Panel?
    @Published var page = Page.office
    @Published var group: String?
    @Published var search = ""
    @Published var filter: Stage?
    private(set) var db: OfficeStore?
    private var version = ""
    private var fileNumber: NSNumber?
    private var originalURL: URL?
    init() { refresh(true) }
    func refresh(_ force: Bool = false) {
        do {
            if let url = originalURL {
                let current = try FileManager.default.attributesOfItem(atPath:url.path)[.systemFileNumber] as? NSNumber
                if current != fileNumber { db=nil;version="" }
            }
            if db == nil {
                db = try OfficeStore()
                originalURL = db?.file
                if let url = originalURL {
                    fileNumber = try FileManager.default.attributesOfItem(atPath:url.path)[.systemFileNumber] as? NSNumber
                }
            }
            guard let db else { return }
            let v = try db.version()
            if !force && v == version && problem == nil { return }
            var value = try db.snapshot()
            if value.probe?.receivedAt.isEmpty == true {
                try db.acknowledge()
                value = try db.snapshot()
            }
            data = value
            version = v
            if problem != nil { problem = nil }
        } catch {
            // A removed or remounted file may leave SQLite holding a stale descriptor.
            // Keep the last snapshot for display. Reopen only when the original path exists.
            db=nil
            version=""
            if problem != error.localizedDescription { problem = error.localizedDescription }
        }
    }
    func navigate(_ page: Page, group: String? = nil) {
        self.page = page
        self.group = group
        filter = nil
        search = ""
    }
    var title: String {
        guard let group else { return page.rawValue }
        switch page {
        case .projects: return data.project(group)?.name ?? group
        case .people: return data.person(group)?.name ?? group
        default: return group
        }
    }
    func chosen(_ job: Job) -> Bool {
        guard let group else { return true }
        switch page {
        case .projects: return job.project == group
        case .departments: return data.person(job.employee)?.department == group
        case .people: return group == "chief" || job.employee == group
        default: return true
        }
    }
    var visible: [Job] {
        data.ordered(data.tasks.filter { item in
            guard chosen(item), filter == nil || item.status == filter else { return false }
            if search.isEmpty { return true }
            let names = [item.title,item.id,item.project,item.employee,data.project(item.project)?.name ?? "",data.person(item.employee)?.name ?? ""]
            return names.contains { $0.localizedCaseInsensitiveContains(search) }
        })
    }
}
struct Badge: View {
    let stage: Stage
    var body: some View {
        Label(stage.title, systemImage: stage.icon)
            .font(.system(size: 12,weight: .medium)).foregroundStyle(stage.color)
            .padding(.horizontal,9).padding(.vertical,5)
            .background(stage.color.opacity(0.09),in:Capsule())
    }
}
struct ActionStyle: ButtonStyle {
    var main = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13, weight:.semibold))
            .foregroundStyle(main ? .white : accent)
            .padding(.horizontal,14).frame(height:34)
            .background(main ? accent : accent.opacity(0.09),in:RoundedRectangle(cornerRadius:9))
            .opacity(enabled ? (configuration.isPressed ? 0.6 : 1) : 0.4)
    }
}
struct Hover: ViewModifier {
    @State private var over = false
    func body(content: Content) -> some View {
        content.contentShape(Rectangle()).background(over ? accent.opacity(0.065) : .clear,in:RoundedRectangle(cornerRadius:9)).onHover { over = $0 }
    }
}
struct Header: View {
    @EnvironmentObject var model: Model
    var body: some View {
        HStack {
            VStack(alignment:.leading,spacing:7) {
                if model.group != nil {
                    Button { model.navigate(model.page) } label: {
                        Label(model.page.rawValue,systemImage:"chevron.left")
                    }.buttonStyle(.plain).foregroundStyle(accent)
                }
                Text(model.title).font(.system(size:30,weight:.bold,design:.rounded)).lineLimit(1).help(model.title)
                if let id = model.group, model.page == .people, let p = model.data.person(id) {
                    Text([p.department,p.role,p.id].filter { !$0.isEmpty }.joined(separator:"  ·  ")).foregroundStyle(muted)
                } else if let id = model.group, model.page == .projects {
                    Text(id).foregroundStyle(muted).textSelection(.enabled)
                }
            }
            Spacer()
            Menu {
                Button("Задачу") { model.panel = .task }
                Button("Проект") { model.panel = .project }
                Button("Сотрудника") { model.panel = .employee }
            } label: {
                Label("Создать",systemImage:"plus")
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width:128,height:38)
                .overlay {
                    HStack(spacing:7) {
                        Image(systemName:"plus")
                        Text("Создать")
                        Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
                    }.font(.system(size:14,weight:.semibold)).foregroundStyle(.white)
                        .frame(width:128,height:38).background(accent,in:RoundedRectangle(cornerRadius:10))
                        .allowsHitTesting(false)
                }
        }
    }
}
class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
@main
struct DotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = Model()
    var body: some Scene {
        Window("Дот",id:"office") {
            Root().environmentObject(model)
        }.windowStyle(.hiddenTitleBar).defaultSize(width:1120,height:806)
        .commands {
            CommandGroup(replacing:.newItem) {
                Button("Новая задача") { model.panel = .task }.keyboardShortcut("n")
                Button("Новый проект") { model.panel = .project }.keyboardShortcut("p",modifiers:[.command,.shift])
                Button("Новый сотрудник") { model.panel = .employee }.keyboardShortcut("e",modifiers:[.command,.shift])
            }
        }
    }
}
