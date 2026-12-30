import Foundation
@main struct DeadlineChecks {
    static func main() {
        var s=Snapshot()
        func job(_ id:String,_ status:Stage,_ note:String="")->Job {
            Job(id:id,title:"Задача "+id,project:"p",employee:"e",status:status,confirmedAt:"2026-12-29T05:00:00Z",note:note,revision:0)
        }
        s.tasks=[job("today",.todo),job("late",.doing,"Этап: Проверяю источники | Результат: "),job("future",.todo),job("none",.todo),job("done",.done),job("check",.blocked),job("checkdone",.todo),job("parentdone",.done)]
        s.plans=[TaskPlan(task:"today",priority:.normal,due:"2026-12-29"),
                 TaskPlan(task:"late",priority:.normal,due:"2026-12-28"),
                 TaskPlan(task:"future",priority:.high,due:"2026-12-30"),
                 TaskPlan(task:"none",priority:.high,due:""),
                 TaskPlan(task:"done",priority:.high,due:"2026-12-28")]
        func check(_ task:String,_ done:Bool,_ due:String)->ChecklistItem {
            ChecklistItem(id:"c-"+task,task:task,groupName:"g",title:"Пункт",due:due,note:"",updatedAt:"",done:done)
        }
        s.checklist=[check("check",false,"2026-12-29"),check("checkdone",true,"2026-12-27"),check("parentdone",false,"2026-12-27")]
        let flags=s.deadlineFlags(on:"2026-12-29")
        precondition(flags == ["today":.today,"late":.overdue,"check":.today])
        precondition(s.deadlineFlags(on:"2026-12-30")["today"] == .overdue)
        precondition(s.tasks[1].currentActivity == "Проверяю источники")
        precondition(s.tasks[0].currentActivity == nil && s.tasks[4].currentActivity == nil)
        let dt=ISO8601DateFormatter().date(from:"2026-12-29T18:00:00Z")!
        precondition(officeDay(dt,zone:TimeZone(secondsFromGMT:7*3600)!)=="2026-12-30")
        precondition(displayDue("2026-12-29")=="29.12.2026")
        precondition((try? inputDue("29.12.2026"))=="2026-12-29")
        precondition((try? inputDue("2026-12-29"))=="2026-12-29")
        precondition((try? inputDue("29.02.2027"))==nil)
        precondition((try? inputDue("29.02.2028"))=="2028-02-29")
        precondition((try? inputDue(""))=="")
        let day="2026-12-29", z=TimeZone(secondsFromGMT:7*3600)!
        let planned=job("p",.todo), done=job("d",.done)
        s.plans.append(TaskPlan(task:"p",priority:.normal,due:"",scheduled:day))
        precondition(s.workBadge(for:[planned],on:day,zone:z)?.kind == .planned)
        precondition(s.workBadge(for:[planned,s.tasks[1],done],on:day,zone:z)?.kind == .working)
        precondition(s.workBadge(for:[done],on:day,zone:z)?.kind == .finished)
        precondition(s.workBadge(for:[done],on:"2026-12-30",zone:z) == nil)
        precondition(s.workBadge(for:[job("backlog",.todo)],on:day,zone:z) == nil)
        precondition(s.workBadge(for:[planned,done],on:day,zone:z)?.kind == .planned)
        precondition(s.workBadge(for:[planned,done],on:"2026-12-28",zone:z)?.kind == .planned)
        s.plans.append(TaskPlan(task:"d",priority:.normal,due:"",scheduled:"2027-01-03"))
        precondition(s.workBadge(for:[done],on:"2026-12-29",zone:z)?.kind == .finished)
        precondition(s.workBadge(for:[done],on:"2026-12-30",zone:z)?.kind == .planned)
        print("PASS: overdue/today/future, completed tasks and checklists ignored, local midnight, activity labels from real task")
    }
}
