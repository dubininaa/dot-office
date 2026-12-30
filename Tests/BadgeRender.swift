import AppKit
import SceneKit
@main struct BadgeRender {
    @MainActor static func main() throws {
        let v=OfficeView(frame:NSRect(x:0,y:0,width:1160,height:660))
        let names=["Руководитель","Лира","Мята","Кедр","Плюш","Сова","Лиса","Луна"]
        let cast=names.enumerated().map {Seat(key:String($0.offset),name:$0.element,look:$0.offset,signal:$0.offset == 2 ? 1:nil,urgent:$0.offset==2,activity:$0.offset==2 ? WorkBadge(kind:.working,task:"a",text:"Проверяю источники",detail:""):$0.offset==4 ? WorkBadge(kind:.planned,task:"b",text:"Собрать статьи",detail:"Сегодня"):$0.offset==6 ? WorkBadge(kind:.finished,task:"c",text:"План готов",detail:"Сегодня"):nil)}
        var rooms=[Bay(title:"Управление",seats:[cast[0]]),Bay(title:"Исследования",seats:[cast[1]]),Bay(title:"Дизайн",seats:Array(cast[2...3])),Bay(title:"Редакция",seats:[cast[4]]),Bay(title:"Обучение",seats:Array(cast[5...7]))]
        v.update(rooms,nil,true);v.room.aspect=1160.0/660;v.room.reset(animated:false)
        guard let tags=v.subviews.last else {fatalError("Missing overlay")}
        func render(_ name:String?) throws {
            let base=v.snapshot()
            guard let bitmap=tags.bitmapImageRepForCachingDisplay(in:tags.bounds) else {fatalError("Overlay bitmap")}
            tags.cacheDisplay(in:tags.bounds,to:bitmap)
            if let name {
                let overlay=NSImage(size:tags.bounds.size);overlay.addRepresentation(bitmap)
                let result=NSImage(size:v.bounds.size)
                result.lockFocus();base.draw(in:v.bounds);overlay.draw(in:v.bounds);result.unlockFocus()
                let rep=NSBitmapImageRep(data:result.tiffRepresentation!)!
                try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name))
            }
        }
        try render("BadgesPreview.png")
        precondition(v.visibleUrgentKeys.contains("2"),"red badge is missing")
        precondition(v.visibleActivityKeys == Set(["2","4","6"]),"activity badges missing: "+String(describing:v.visibleActivityKeys))
        let actor=v.room.seats["2"]
        rooms[2].seats[0].urgent=false;rooms[2].seats[0].activity=nil;rooms[3].seats[0].activity=nil;rooms[4].seats[1].activity=nil
        v.update(rooms,nil,true);try render(nil)
        precondition(v.visibleUrgentKeys.isEmpty && v.visibleActivityKeys.isEmpty && actor === v.room.seats["2"])
        print("PASS: both badges rendered, live updates remove them without replacing actor")
    }
}
