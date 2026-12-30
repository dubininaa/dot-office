import SwiftUI
import SceneKit

// The camera and picking live entirely in SceneKit. Screen-space names stay legible at any zoom.
final class Rig: ObservableObject {
    weak var viewport: OfficeView?
    func orbit(_ delta:CGFloat) {viewport?.turn(delta,0)}
    func zoom(_ factor:CGFloat) {viewport?.magnifyBy(factor)}
    func reset() {viewport?.room.reset(animated:false);viewport?.redraw()}
}
private final class Names: NSView {
    weak var view:OfficeView?
    var hits:[(CGRect,String)]=[]
    private(set) var urgentKeys:Set<String>=[]
    private(set) var activityKeys:Set<String>=[]
    override func hitTest(_ point:NSPoint) -> NSView? {nil}
    override func draw(_ dirtyRect:NSRect) {
        hits=[];urgentKeys=[];activityKeys=[]
        guard let view else {return}
        let room=view.room
        var used:[CGRect]=[]
        func drawName(_ n:SCNNode,_ name:String,_ key:String?) {
            // Orthographic world-to-view projection, in Cocoa points.
            let pt=room.eye.convertPosition(n.worldPosition,from:nil)
            let k=bounds.height/CGFloat(room.eye.camera!.orthographicScale*2)
            let x=bounds.midX+k*pt.x, y=bounds.midY+k*pt.y
            let isRoom=key?.hasPrefix("room/") == true
            let attrs:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:isRoom ? 11 : 12,weight:.semibold),.foregroundColor:isRoom ? NSColor(srgbRed:1,green:0.80,blue:0.52,alpha:1):NSColor.white]
            let limit=isRoom ? 32:19
            let text=(name.count>limit ? String(name.prefix(limit-1))+"…" : name) as NSString
            let size=text.size(withAttributes:attrs)
            let rect=CGRect(x:x-size.width/2-9,y:y+(isRoom ? -11 : 3),width:size.width+18,height:22).integral
            guard bounds.contains(rect),!used.contains(where:{$0.intersects(rect)}) else {return}
            used.append(rect)
            NSColor(srgbRed:0.11,green:0.105,blue:0.18,alpha:isRoom ? 0.92 : 0.86).setFill()
            NSBezierPath(roundedRect:rect,xRadius:9,yRadius:9).fill()
            text.draw(at:NSPoint(x:rect.minX+9,y:rect.midY-size.height/2),withAttributes:attrs)
            if let key {hits.append((rect,key))}
        }
        func drawUrgency(_ n:SCNNode,_ item:Seat) {
            let pt=room.eye.convertPosition(n.worldPosition,from:nil)
            let k=bounds.height/CGFloat(room.eye.camera!.orthographicScale*2)
            let x=bounds.midX+k*pt.x, y=bounds.midY+k*pt.y
            guard bounds.contains(NSPoint(x:x,y:y)) else {return}
            let lift:CGFloat=view.names ? 28:7
            // A compact red thought bubble, placed just above the employee's name.
            let choices=[NSPoint(x:x,y:y+lift),NSPoint(x:x+25,y:y+lift),NSPoint(x:x-25,y:y+lift),NSPoint(x:x+20,y:y+4)]
            let boxes=choices.map{CGRect(x:$0.x-10,y:$0.y,width:21,height:21).integral}
            let box=boxes.first{candidate in bounds.contains(candidate) && !used.contains(where:{$0.intersects(candidate)})}
                ?? boxes.first{bounds.contains($0)}
            guard let box else {return}
            let red=NSColor(srgbRed:0.91,green:0.22,blue:0.25,alpha:1)
            red.setFill()
            for (dx,dy,w) in [(CGFloat(-3),CGFloat(-3),CGFloat(5)),(-6,-7,3)] {
                NSBezierPath(ovalIn:CGRect(x:box.midX+dx-w/2,y:box.minY+dy,width:w,height:w)).fill()
            }
            let bubble=NSBezierPath(roundedRect:box,xRadius:10,yRadius:10)
            bubble.fill()
            NSColor.white.withAlphaComponent(0.9).setStroke();bubble.lineWidth=1.1;bubble.stroke()
            let attrs:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:16,weight:.heavy),.foregroundColor:NSColor.white]
            let text="!" as NSString,sz=text.size(withAttributes:attrs)
            text.draw(at:NSPoint(x:box.midX-sz.width/2,y:box.midY-sz.height/2),withAttributes:attrs)
            used.append(box);hits.append((box,item.key));urgentKeys.insert(item.key)
        }
        func drawActivity(_ n:SCNNode,_ item:Seat,_ activity:WorkBadge) {
            let pt=room.eye.convertPosition(n.worldPosition,from:nil)
            let k=bounds.height/CGFloat(room.eye.camera!.orthographicScale*2)
            let x=bounds.midX+k*pt.x, y=bounds.midY+k*pt.y
            guard bounds.contains(NSPoint(x:x,y:y)) else {return}
            let attrs:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:11,weight:.semibold),.foregroundColor:NSColor.white]
            let label=activity.text
            let text=(label.count>24 ? String(label.prefix(23))+"…" : label) as NSString
            let size=text.size(withAttributes:attrs), w=size.width+29
            let lift:CGFloat=view.names ? 28:7
            let choices=[NSPoint(x:x,y:y+lift+(item.urgent ? 25:0)),NSPoint(x:x,y:y+lift+26),NSPoint(x:x+w/2+12,y:y+lift),NSPoint(x:x-w/2-12,y:y+lift)]
            let boxes=choices.map{CGRect(x:$0.x-w/2,y:$0.y,width:w,height:20).integral}
            guard let box=boxes.first(where:{candidate in bounds.contains(candidate) && !used.contains(where:{$0.intersects(candidate)})}) else {
                // On an extremely crowded view the card still shows full activity.
                return
            }
            let tint:NSColor
            switch activity.kind {
            case .working: tint=NSColor(srgbRed:0.18,green:0.34,blue:0.73,alpha:0.98)
            case .planned: tint=NSColor(srgbRed:0.45,green:0.34,blue:0.18,alpha:0.98)
            case .finished: tint=NSColor(srgbRed:0.13,green:0.50,blue:0.33,alpha:0.98)
            case .waiting: tint=NSColor(srgbRed:0.42,green:0.34,blue:0.50,alpha:0.98)
            }
            tint.setFill(); NSBezierPath(roundedRect:box,xRadius:7,yRadius:7).fill()
            let emoji:String
            switch activity.kind {
            case .working: emoji="✍️"
            case .planned: emoji="🗓"
            case .finished: emoji="✅"
            case .waiting: emoji="⏸"
            }
            let iconAttrs:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:12)]
            let icon=emoji as NSString, iconSize=icon.size(withAttributes:iconAttrs)
            icon.draw(at:NSPoint(x:box.minX+5,y:box.midY-iconSize.height/2),withAttributes:iconAttrs)
            text.draw(at:NSPoint(x:box.minX+23,y:box.midY-size.height/2),withAttributes:attrs)
            used.append(box);hits.append((box,item.key));activityKeys.insert(item.key)
        }
        for (n,title) in room.zones where !title.isEmpty {drawName(n,title,"room/"+title)}
        if view.names {
            for (n,item) in room.labels { drawName(n,item.name,item.key) }
        }
        for (n,item) in room.labels where item.urgent {drawUrgency(n,item)}
        for (n,item) in room.labels {if let activity=item.activity {drawActivity(n,item,activity)}}
    }
}
final class OfficeView:SCNView {
    let room=Workshop()
    private let tags=Names()
    var names=true
    var visibleUrgentKeys:Set<String> {tags.urgentKeys}
    var visibleActivityKeys:Set<String> {tags.activityKeys}
    var tapped:((String?) -> Void)?
    private var start:NSPoint?
    private var moved=false
    private var shown:[Bay]?
    private var choice:String?
    private var transitionID=0
    override init(frame:NSRect,options:[String:Any]?=nil) {
        super.init(frame:frame,options:options)
        scene=room.scene;pointOfView=room.eye
        antialiasingMode = .multisampling4X
        preferredFramesPerSecond=60
        tags.view=self
        tags.frame=bounds;tags.autoresizingMask=[.width,.height];addSubview(tags)
    }
    required init?(coder:NSCoder) {fatalError()}
    override var acceptsFirstResponder:Bool {true}
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool {true}
    override func layout() {
        super.layout()
        if bounds.height>1 && bounds.width>1 {
            let ratio=bounds.width/bounds.height
            if abs(room.aspect-ratio)>0.001 {room.aspect=ratio;room.camera();redraw()}
        }
    }
    func update(_ data:[Bay],_ selected:String?,_ show:Bool) {
        let changed=shown != data
        let refocus=choice != selected
        let movedSeat = shown?.map { $0.seats.map(\.key) } != data.map { $0.seats.map(\.key) }
        if changed {room.populate(data); shown=data}
        if names != show { names=show;tags.needsDisplay=true }
        if refocus || (movedSeat && selected != nil) {
            choice=selected
            let animate=refocus && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            if let key=selected { room.focus(key,shift:170/max(1,bounds.height),animated:animate) }
            else {room.reset(animated:animate)}
            if animate {
                transitionID += 1
                let token=transitionID
                tags.isHidden=true
                DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { [weak self] in
                    guard let self, self.transitionID==token else {return}
                    self.tags.isHidden=false;self.redraw()
                }
            }
        }
        if changed || refocus {redraw()}
    }
    func redraw() {needsDisplay=true;tags.needsDisplay=true}
    func turn(_ angle:CGFloat,_ lift:CGFloat) {
        room.yaw += angle
        room.pitch=min(1.33,max(0.19,room.pitch+lift))
        room.camera();redraw()
    }
    func magnifyBy(_ factor:CGFloat) {
        room.zoom=max(0.68,min(4.5,room.zoom*factor))
        room.camera();redraw()
    }
    override func magnify(with event:NSEvent) {magnifyBy(1+event.magnification)}
    override func scrollWheel(with event:NSEvent) {
        let f:CGFloat=event.hasPreciseScrollingDeltas ? 0.006 : 0.09
        magnifyBy(exp(event.scrollingDeltaY*f))
    }
    override func mouseDown(with event:NSEvent) {
        start=event.locationInWindow;moved=false
    }
    override func mouseDragged(with event:NSEvent) {
        guard let start else {return}
        if !moved && hypot(start.x-event.locationInWindow.x,start.y-event.locationInWindow.y)<3 {return}
        moved=true
        if event.modifierFlags.contains(.shift) {
            let k=CGFloat(room.eye.camera!.orthographicScale)*2/max(bounds.height,1)
            let dx=event.deltaX*k, dy=event.deltaY*k/max(0.2,sin(room.pitch))
            room.aim.x -= dx*cos(room.yaw)+dy*sin(room.yaw)
            room.aim.z += dx*sin(room.yaw)-dy*cos(room.yaw)
            room.camera();redraw()
        } else {turn(-event.deltaX*0.009,event.deltaY*0.006)}
    }
    func pick(_ point:NSPoint) -> String? {
        if !tags.isHidden, let key=tags.hits.first(where:{$0.0.contains(point)})?.1 {return key}
        let options:[SCNHitTestOption:Any]=[.searchMode:SCNHitTestSearchMode.all.rawValue,.ignoreHiddenNodes:true]
        for hit in hitTest(point,options:options) {
            if hit.node.geometry is SCNPlane {continue}
            if let key=Workshop.target(hit.node) {return key}
            return nil
        }
        return nil
    }
    override func mouseUp(with event:NSEvent) {
        defer {start=nil}
        guard start != nil,!moved else {return}
        tapped?(pick(convert(event.locationInWindow,from:nil)))
    }
}
struct OfficeCanvas:NSViewRepresentable {
    let rig:Rig
    let zones:[Bay]
    let selected:String?
    let names:Bool
    let tap:(String?) -> Void
    func makeNSView(context:Context) -> OfficeView {
        let view=OfficeView(frame:NSRect(x:0,y:0,width:1120,height:806))
        rig.viewport=view
        return view
    }
    func updateNSView(_ view:OfficeView,context:Context) {
        view.tapped=tap
        view.update(zones,selected,names)
    }
}
