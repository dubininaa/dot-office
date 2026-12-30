import AppKit
import SceneKit
@main struct HouseRender {
    @MainActor static func main() throws {
        let v=OfficeView(frame:NSRect(x:0,y:0,width:1160,height:660))
        let names=["Руководитель","Лира","Мята","Кедр","Плюш","Сова","Лиса","Луна"]
        let cast=names.enumerated().map {Seat(key:$0.offset==0 ? "chief":String($0.offset),name:$0.element,look:$0.offset,signal:$0.offset == 2 ? 1:nil)}
        let rooms=[Bay(title:"Управление",seats:[cast[0]]),Bay(title:"Исследования",seats:[cast[1]]),Bay(title:"Дизайн",seats:Array(cast[2...3])),Bay(title:"Редакция",seats:[cast[4]]),Bay(title:"Обучение",seats:Array(cast[5...7]))]
        v.update(rooms,nil,true);v.room.aspect=1160.0/660;v.room.reset(animated:false)
        let image=v.snapshot()
        let bitmap=NSBitmapImageRep(data:image.tiffRepresentation!)!
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"docs/office-demo.png"))
        precondition(v.room.seats.count==8 && v.room.zones.count==5)
        for key in ["chief","1","2","3","4","5","6","7"] {
            let actor=v.room.seats[key]!
            let pt=v.projectPoint(actor.convertPosition(SCNVector3(0,1.3,0),to:nil))
            precondition(pt.x>=0 && pt.x<=1160 && pt.y>=0 && pt.y<=660)
        }
        print("PASS: eight demo characters and five rooms")
    }
}
