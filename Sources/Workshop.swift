import SceneKit
import AppKit

// The scene takes presentation data only. It never advances tasks or opens a store.
struct Seat: Equatable {
    let key, name: String
    let look: Int
    let signal: Int?
    var urgent: Bool = false
    var activity: WorkBadge? = nil
}
struct Bay: Equatable {
    let title: String
    var seats: [Seat]
}

private typealias N = SCNNode
private typealias V = SCNVector3
private func color(_ rgb: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed:CGFloat(rgb >> 16)/255, green:CGFloat(rgb >> 8 & 255)/255, blue:CGFloat(rgb & 255)/255, alpha:a)
}
private let walnut = 0x874732, oak = 0xd78048, maple = 0xffbe76, cream = 0xffe7be
private let metal = 0x314058, dark = 0x23233b, petal = 0xff7656, mustard = 0xffb337
private let leaves = [0x2c8a67,0x6bb660,0x97ce64,0x288672,0x48ae82]
private let bindings = [0xec794a,0xffbb56,0x53a496,0xffefd0,0x4f6688,0xe68c84]
private let lights = [0x8292ae,0x4fd7ff,0xff885a,0x77edab]
private func group(_ parent:N, _ x:CGFloat = 0, _ y:CGFloat = 0, _ z:CGFloat = 0, _ yaw:CGFloat = 0) -> N {
    let n=N(); parent.addChildNode(n); n.position=V(x,y,z); n.eulerAngles.y=yaw; return n
}
private func graphic(_ w:Int,_ h:Int,_ draw: () -> Void) -> NSImage {
    let image=NSImage(size:NSSize(width:w,height:h))
    image.lockFocus(); draw(); image.unlockFocus()
    return image
}
private func rect(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ tint:Int) {
    color(tint).setFill(); NSRect(x:x,y:y,width:w,height:h).fill()
}
private let sunset = graphic(768,320) {
    NSGradient(colors:[color(0xffbf89),color(0xfc9491),color(0x9a85ca),color(0x485d9d)])!.draw(in:NSRect(x:0,y:0,width:768,height:320),angle:90)
    for i in 1...44 { let n=i%3+1; rect((i*47)%765,146+i*127%170,n,n,0xffebce) }
    color(0xffefb5).setFill(); NSBezierPath(ovalIn:NSRect(x:513,y:159,width:78,height:78)).fill()
    for i in 0..<20 {
        let x=i*109%768, y=113+i*31%93
        rect(x,y,25+i*9%89,3,0xffb4a1); rect(x+18,y+3,18+i*19%46,3,0xffb4a1)
    }
    for layer in 0..<3 {
        for j in 0..<23 {
            let x=j*37-layer*11, h=42+(j*97+layer*31)%89+(2-layer)*27, c=[0x9775a0,0x625e8e,0x364973][layer]
            rect(x,0,35,h,c); rect(x+6,h,20,7,c)
            if j%4==0 { rect(x+9,h,2,33,c) }
            for iy in stride(from:8,to:h-6,by:12) {
                for ix in 0...2 where (ix*7+iy+j)%5<2 { rect(x+6+ix*9,iy,4,6,(iy+j)%3==0 ? 0xffdc91 : 0xb094bc) }
            }
        }
    }
}
private let shade = graphic(128,128) {
    NSGradient(colors:[color(0x311331,0.64),color(0x381731,0.24),color(0x402034,0)])!.draw(in:NSRect(x:0,y:0,width:128,height:128),relativeCenterPosition:.zero)
}
private let halo = graphic(128,128) {
    NSGradient(colors:[color(0xffc15b,0.68),color(0xffb858,0.16),color(0xff9f33,0)])!.draw(in:NSRect(x:0,y:0,width:128,height:128),relativeCenterPosition:.zero)
}

final class Workshop {
    let scene = SCNScene()
    let eye = SCNNode()
    private let back = N(), side = N()
    private var materials: [Int:SCNMaterial] = [:]
    private var bays = [N]()
    private(set) var seats = [String:SCNNode]()
    private(set) var screens = [String:SCNNode]()
    private(set) var labels = [(SCNNode,Seat)]()
    private(set) var zones = [(SCNNode,String)]()
    private var previous: [Bay]?
    private var renderSignals = [String:SCNNode]()
    var yaw:CGFloat = 0.18
    var pitch:CGFloat = 0.19
    private var houseHeight:CGFloat=4.5
    private var houseWidth:CGFloat=14.6
    private let houseDepth:CGFloat=5.1
    var zoom:CGFloat = 1
    var aim = SCNVector3(0,1.5,0)
    var offset: CGFloat = 0
    var aspect:CGFloat = 1.5
    var baseScale:CGFloat = 1
    private var root:N { scene.rootNode }
    init() {
        scene.background.contents = color(0x26263f)
        eye.camera=SCNCamera()
        eye.camera?.usesOrthographicProjection=true
        eye.camera?.zFar=140
        eye.camera?.zNear=0.1
        root.addChildNode(eye)
        root.addChildNode(back);root.addChildNode(side)
        light(.ambient,0xffedff,445)
        let sun = light(.directional,0xffe0b3,760)
        sun.position=V(5,11,7);sun.look(at:VZero)
        sun.light?.castsShadow=true
        sun.light?.shadowMode = .deferred
        sun.light?.shadowColor=color(0x30122b,0.31)
        sun.light?.shadowSampleCount=12
        sun.light?.shadowRadius=5
        sun.light?.shadowMapSize=CGSize(width:2048,height:2048)
        sun.light?.orthographicScale=11
        sun.light?.zNear=0.1
        sun.light?.zFar=30
        sun.light?.shadowBias=0.03
        let rim = light(.directional,0xffcdac,335)
        rim.position=V(-6,5,-8);rim.look(at:VZero)
        camera()
    }
    private var VZero: V { V(0,0,0) }
    @discardableResult private func light(_ type:SCNLight.LightType,_ rgb:Int,_ value:CGFloat) -> N {
        let n=group(root);let l=SCNLight()
        n.light=l;l.type=type;l.color=color(rgb);l.intensity=value;return n
    }
    func camera(animated:Bool=false) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration=animated ? 0.38 : 0
        SCNTransaction.animationTimingFunction=CAMediaTimingFunction(name:.easeInEaseOut)
        let c=cos(yaw), s=sin(yaw)
        let depth=houseWidth*abs(s)+houseDepth*abs(c)
        let height=depth*sin(pitch)+houseHeight*cos(pitch)
        let width=houseWidth*abs(c)+houseDepth*abs(s)
        baseScale=max(height*1.14,width*1.15/max(0.1,aspect))
        let scale=baseScale/zoom
        eye.camera?.orthographicScale=Double(scale*0.49)
        let x=aim.x+offset*scale*c, z=aim.z-offset*scale*s
        eye.position=V(x+36*s*cos(pitch),aim.y+36*sin(pitch),z+36*c*cos(pitch))
        eye.eulerAngles=V(-pitch,yaw,0)
        back.isHidden=c < 0.08
        side.isHidden=s < 0.08
        SCNTransaction.commit()
    }
    func reset(animated:Bool=true) {
        yaw=0.18; pitch=0.19; zoom=1; offset=0; aim=V(0,houseHeight/2-0.12,0);camera(animated:animated)
    }
    func focus(_ key:String,shift:CGFloat=0.24,animated:Bool=true) {
        guard let n=seats[key] else {return}
        aim=n.worldPosition;aim.y += 0.68; yaw=0.32; pitch=0.17;zoom=max(1.7,baseScale/5.15);offset=shift
        camera(animated:animated)
    }
    private func material(_ tint:Int,glow:Bool=false) -> SCNMaterial {
        let id=tint+(glow ? 0x1000000 : 0)
        if let m=materials[id] {return m}
        let m=SCNMaterial();m.lightingModel=glow ? .constant : .lambert
        m.diffuse.contents=color(tint)
        materials[id]=m;return m
    }
    @discardableResult private func box(_ p:N,_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ w:CGFloat,_ h:CGFloat,_ d:CGFloat,_ tint:Int,_ round:CGFloat=0.03,_ glow:Bool=false) -> N {
        let shape=SCNBox(width:w,height:h,length:d,chamferRadius:min(round,min(w,h,d)*0.49))
        shape.chamferSegmentCount=round > 0.06 ? 4 : 1
        shape.firstMaterial=material(tint,glow:glow)
        let n=group(p,x,y,z);n.geometry=shape;return n
    }
    @discardableResult private func ball(_ p:N,_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ w:CGFloat,_ h:CGFloat,_ d:CGFloat,_ tint:Int,_ glow:Bool=false) -> N {
        let diameter=max(w,h,d); let shape=SCNSphere(radius:diameter*0.5);shape.segmentCount=20
        shape.firstMaterial=material(tint,glow:glow)
        let n=group(p,x,y,z);n.geometry=shape;n.scale=V(w/diameter,h/diameter,d/diameter);return n
    }
    @discardableResult private func tube(_ p:N,_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ r:CGFloat,_ h:CGFloat,_ tint:Int,_ glow:Bool=false) -> N {
        let shape=SCNCylinder(radius:r,height:h);shape.radialSegmentCount=28
        shape.firstMaterial=material(tint,glow:glow)
        let n=group(p,x,y,z);n.geometry=shape;return n
    }
    @discardableResult private func printOn(_ p:N,_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ w:CGFloat,_ h:CGFloat,_ image:NSImage,flat:Bool=false) -> N {
        let plane=SCNPlane(width:w,height:h)
        let m=SCNMaterial();m.lightingModel = .constant;m.diffuse.contents=image
        m.writesToDepthBuffer=false
        plane.firstMaterial=m
        let n=group(p,x,y,z);n.geometry=plane
        if flat {n.eulerAngles.x = -.pi/2}
        n.castsShadow=false;n.renderingOrder=3;return n
    }
    private func shadow(_ p:N,_ x:CGFloat,_ z:CGFloat,_ w:CGFloat,_ h:CGFloat,_ y:CGFloat=0.047) {
        printOn(p,x,y,z,w,h,shade,flat:true)
    }
    private func floorAndWalls() {
        shadow(root,0,0,23,17,-0.83)
        box(root,0,-0.44,0,14.55,0.58,10.55,0x533446,0.22)
        box(root,0,-0.285,0,14.56,0.07,10.56,0xffad59,0.03,true)
        box(root,0,-0.15,0,14.54,0.24,10.54,walnut,0.11)
        box(root,0,-0.05,0,14.24,0.08,10.24,0x66383a)
        for i in 0..<20 {
            let z=CGFloat(i)*0.51-4.845
            let seam=CGFloat(i*17%9)-4
            for (j,a,b) in [(0,CGFloat(-7.09),seam),(1,seam,CGFloat(7.09))] {
                box(root,(a+b)/2, -0.035,z,b-a-0.017,0.07,0.5,[0xc87c50,0xcd8452,0xd78f5a,0xd68857,0xe19a64][(i*7+j)%5],0.01)
            }
        }
        let wall=group(back,0,0,-5.04)
        let left=group(side,-7.03,0,0,.pi/2)
        for (frame,w) in [(wall,CGFloat(14.3)),(left,CGFloat(10.2))] {
            box(frame,0,2,0,w,4,0.28,0x436672,0.06)
            box(frame,0,4.02,0,w+0.04,0.14,0.33,0x70423b)
            box(frame,0,0.59,0.17,w,1.18,0.12,0x835049)
            box(frame,0,1.15,0.22,w,0.11,0.18,maple)
            box(frame,0,0.08,0.24,w,0.16,0.18,walnut)
            for x in stride(from:-w/2+0.27,to:w/2,by:0.54) {box(frame,x,0.6,0.25,0.055,1,0.06,0x9b5b40)}
            for sign:CGFloat in [-1,1] { box(frame,sign*(w/2-0.095),2,0.1,0.2,4,0.32,walnut) }
        }
        window(wall,0,7.8);window(left,0.1,5.9)
        bookcase(wall,-5.37);bookcase(wall,5.37)
        for s:CGFloat in [-1,1] {
            let x=s*3.35
            let y:CGFloat=3.10
            tube(wall,x,3.55,0.82,0.028,1.15,metal)
            box(wall,x,3.96,0.47,0.09,0.1,0.88,metal)
            tube(wall,x,y+0.1,0.82,0.1,0.25,walnut)
            let lamp=SCNCone(topRadius:0.17,bottomRadius:0.42,height:0.31)
            lamp.firstMaterial=material(mustard)
            group(wall,x,y,0.82).geometry=lamp
            ball(wall,x,y-0.15,0.82,0.47,0.31,0.47,0xffed99,true)
            printOn(wall,x,y-0.2,0.94,1.65,1.65,halo)
            plant(wall,x*0.68,1.27,0.46,0.49)
        }
        let clock=group(left,-3.93,2.62,0.22)
        for (z,r,c) in [(0.01,0.71,walnut),(0.08,0.62,cream)] {
            tube(clock,0,0,z,r,0.1,c).eulerAngles.x = .pi/2
        }
        box(clock,-0.12,0.1,0.16,0.06,0.36,0.05,dark).eulerAngles.z=0.8
        box(clock,0.11,0.18,0.16,0.055,0.48,0.05,dark).eulerAngles.z = -0.55
        ball(clock,0,0,0.19,0.12,0.12,0.1,petal)
        sofa(wall)
        plant(root,-6.05,0,3.95,1.45)
        plant(root,6.12,0,-3.18,1.14)
        plant(root,-6.02,0,-3.6,1.05)
        table(root,0,3.8)
        floorLamp(root,6.42,0.5)
    }
    private func window(_ p:N,_ x:CGFloat,_ w:CGFloat) {
        let n=group(p,x,2.47,0.18)
        printOn(n,0,0,0.035,w,2.42,sunset)
        for s:CGFloat in [-1,1] {
            box(n,0,1.23*s,0.1,w+0.24,0.15,0.24,walnut)
            box(n,w/2*s,0,0.1,0.17,2.5,0.24,walnut)
        }
        box(n,0,0.62,0.12,w,0.075,0.1,dark)
        for i in -1...1 {box(n,CGFloat(i)*w/4,0,0.11,0.10,2.42,0.13,dark)}
        box(n,0,-1.23,0.26,w+0.34,0.12,0.55,maple)
        for i in 0...18 {
            let t=CGFloat(i)/18
            let h=1.09-0.27*abs(sin(t*6.283))
            ball(n,(t-0.5)*w,h,0.28,0.084,0.106,0.084,0xffef97,true)
            if i<18 {box(n,(t-0.5)*w+w/36,h,0.26,w/18+0.02,0.018,0.02,metal).eulerAngles.z = -0.14*cos(6.283*t)*(i<9 ? 1 : -1)}
        }
    }
    private func bookcase(_ wall:N,_ x:CGFloat) {
        let n=group(wall,x,0,0.55)
        box(n,0,1.72,-0.27,2.24,3.45,0.15,0x583841)
        for s:CGFloat in [-1,1] {box(n,s*1.08,1.72,0,0.13,3.44,0.73,oak)}
        for j in 0...4 {
            let h=CGFloat(j)*0.81+0.17
            box(n,0,h,0,2.26,0.12,0.76,maple)
            if j==4 {continue}
            if j==0 {
                for s:CGFloat in [-1,1] {
                    box(n,s*0.51,0.58,0.1,0.98,0.67,0.56,oak)
                    ball(n,s*0.19,0.64,0.39,0.11,0.11,0.09,mustard)
                }
                continue
            }
            let side:CGFloat=(j%2==0 ? -1 : 1)*(x>0 ? 1 : -1)
            for i in 0..<6 {
                let b=CGFloat((i*7+j)%5)*0.058+0.36, a=(0.91-CGFloat(i)*0.19)*side
                box(n,a,h+0.06+b/2,0.07,0.17,b,0.47,bindings[(i+j)%6])
                box(n,a,h+0.18,0.314,0.15,0.033,0.01,cream)
            }
            if j==2 { plant(n,-side*0.63,h+0.06,0.08,0.44) }
            else {box(n,-side*0.6,h+0.26,0.01,0.6,0.38,0.5,j==1 ? 0x82b9b1 : cream,0.05);box(n,-side*0.6,h+0.29,0.28,0.23,0.065,0.03,metal)}
        }
        plant(n,-0.43,3.48,0,0.56)
        for i in 0..<8 {ball(n,0.7+0.07*sin(CGFloat(i)*2),3.49-CGFloat(i)*0.112,0.39,0.22,0.22,0.13,leaves[i%5])}
    }
    private func sofa(_ p:N) {
        let n=group(p,0,0,1.07)
        shadow(n,0,0,5.5,2.45)
        box(n,0,0.27,0,3.84,0.38,1.2,0x9f4944,0.17)
        box(n,0,0.85,-0.41,3.75,1.12,0.48,0xe56042,0.21)
        for s:CGFloat in [-1,1] {
            box(n,0.81*s,0.56,0.12,1.58,0.34,0.96,0xfe985f,0.15)
            box(n,1.79*s,0.64,0,0.44,0.87,1.29,0xed704a,0.2)
            let cushion=box(n,1.19*s,0.98,0.01,0.65,0.63,0.3,s>0 ? mustard : cream,0.14)
            cushion.eulerAngles=V(-0.3,0,0.21*s)
        }
    }
    private func plant(_ p:N,_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ size:CGFloat) {
        let n=group(p,x,y,z);n.scale=V(size,size,size)
        shadow(n,0,0,1.55,1.55,0.016)
        let pot=SCNCone(topRadius:0.37,bottomRadius:0.27,height:0.55)
        pot.firstMaterial=material(0xffcf9a)
        group(n,0,0.28,0).geometry=pot
        tube(n,0,0.52,0,0.391,0.12,0xe7774d);tube(n,0,0.59,0,0.34,0.04,walnut)
        for i in 0...11 {
            let leaf=group(n,0,0.54,0,CGFloat(i)*2.399)
            let stem=group(leaf)
            stem.eulerAngles.z=CGFloat(i%4)*0.32+0.13
            ball(stem,0,0.53,0,0.27,1.07,0.16,leaves[i%5])
        }
    }
    private func floorLamp(_ p:N,_ x:CGFloat,_ z:CGFloat) {
        shadow(p,x,z,1.7,1.7)
        tube(p,x,0.09,z,0.46,0.14,metal)
        tube(p,x,1.12,z,0.052,2.2,walnut)
        let shade=SCNCone(topRadius:0.33,bottomRadius:0.55,height:0.57)
        shade.firstMaterial=material(0xffcf79,glow:true);group(p,x,2.13,z).geometry=shade
        tube(p,x,2.43,z,0.34,0.046,oak)
        ball(p,x,1.83,z,0.36,0.24,0.36,0xffeda1,true)
        printOn(p,x,2,z,2.5,2.5,halo).constraints=[SCNBillboardConstraint()]
    }
    private func table(_ p:N,_ x:CGFloat,_ z:CGFloat) {
        let n=group(p,x,0,z)
        shadow(n,0,0,2.8,2.8)
        tube(n,0,0.37,0,0.41,0.68,walnut)
        tube(n,0,0.74,0,0.81,0.15,maple)
        plant(n,0,0.82,-0.19,0.58)
        box(n,0.16,0.866,0.36,0.59,0.08,0.36,0x418299).eulerAngles.y=0.35
        box(n,0.11,0.94,0.36,0.54,0.06,0.3,cream)
    }
    private func rug(_ parent:N,_ i:Int) {
        let c=i==0 ? 0x388b86 : 0xb75354, border=i==0 ? 0x8dd3b1 : 0xffaa74
        box(parent,0,0.013,0,5.13,0.026,6.99,c)
        for s:CGFloat in [-1,1] {
            for d:CGFloat in [0.07,0.17] {
                box(parent,s*(2.56-d),0.03,0,0.034,0.008,6.9-d*2,border)
                box(parent,0,0.03,s*(3.46-d),5.14-d*2,0.008,0.034,border)
            }
            for j in -9...9 {box(parent,CGFloat(j)*0.245,0.014,s*3.55,0.1,0.02,0.13,cream)}
            for j in -4...4 { box(parent,2.25*s,0.03,CGFloat(j)*0.74,0.13,0.01,0.13,border).eulerAngles.y=0.785 }
        }
    }
    private func station(_ p:N,_ seat:Seat?,_ idx:Int,compact:Bool=false) {
        let n=group(p,0,0,compact ? 0 : (idx%2==0 ? -1.68 : 1.68),compact ? -0.65 : 1.53)
        shadow(n,0,0.62,4.35,2.61)
        shadow(n,0,-0.83,2.51,2.37)
        for a:CGFloat in [-1,1] {
            for b:CGFloat in [-1,1] {
                box(n,a*1.14,0.6,0.63+0.38*b,0.16,1.11,0.16,walnut)
            }
        }
        box(n,0,1.09,0.64,2.75,0.21,1.35,oak,0.09)
        box(n,0,1.192,0.64,2.79,0.11,1.38,maple,0.05)
        for i in 0..<3 {
            let y=0.235+CGFloat(i)*0.298
            box(n,-0.91,y,0.66,0.74,0.282,0.94,0xec9859)
            box(n,-0.91,y,0.16,0.28,0.065,0.1,walnut)
        }
        box(n,0,1.26,0.29,1.58,0.02,0.56,0x467077)
        box(n,0,1.299,0.26,0.92,0.065,0.33,cream)
        for i in -3...3 {box(n,CGFloat(i)*0.117,1.335,0.23,0.08,0.02,0.164,0xc19173)}
        ball(n,0.612,1.33,0.3,0.18,0.1,0.24,cream)
        plant(n,-1.06,1.25,0.97,0.45)
        tube(n,1.05,1.409,0.44,0.135,0.31,petal)
        tube(n,1.05,1.568,0.44,0.115,0.01,walnut)
        let handle=SCNTorus(ringRadius:0.087,pipeRadius:0.027);handle.firstMaterial=material(petal)
        group(n,1.185,1.43,0.44).geometry=handle
        n.childNodes.last?.eulerAngles.x = .pi/2
        let monitor=group(n,0,1.89,0.88)
        box(monitor,0,-0.64,0,0.71,0.093,0.4,metal)
        box(monitor,0,-0.39,0,0.16,0.58,0.13,metal)
        box(monitor,0,0,0,1.59,1.01,0.16,dark,0.077)
        box(monitor,0,0,0.087,1.37,0.81,0.072,metal,0.034)
        box(monitor,0,0,-0.087,1.46,0.88,0.017,0x22334b,0.005,true)
        let bubble=ball(monitor,0,0.04,0.132,0.201,0.201,0.028,cream,true)
        let line=box(monitor,0,0,-0.105,0.8,0.085,0.025,cream,0.01,true)
        line.isHidden=true
        // Front and back of a monitor share the same confirmation lamp.
        let lamp=box(monitor,0,0.514,0,0.45,0.082,0.161,cream,0.039,true)
        let chair=group(n,0,0,-0.75)
        tube(chair,0,0.41,0,0.092,0.55,metal)
        for i in 0..<5 {
            let a=group(chair,0,0,0,CGFloat(i)*1.2566)
            box(a,0,0.204,0.28,0.11,0.094,0.61,metal)
            ball(a,0,0.135,0.56,0.19,0.19,0.19,dark)
        }
        box(chair,0,0.74,0,1.22,0.26,1.03,0x344962,0.12)
        box(chair,0,1.21,-0.46,1.21,1.07,0.24,0x476687,0.11)
        guard let seat else {
            monitor.name="vacant"; bubble.isHidden=true;lamp.isHidden=true;return
        }
        monitor.name="person/"+seat.key
        screens[seat.key]=monitor
        renderSignals[seat.key]=monitor
        lamp.name="light";line.name="line";bubble.name="dot"
        let person=group(chair,0,0.84,0.02)
        person.name=monitor.name
        seats[seat.key]=person
        if seat.key=="chief" {fire(person)} else {critter(person,seat.look)}
        labels.append((group(person,0,2.26,0),seat))
    }
    private func critter(_ n:N,_ variant:Int) {
        let i=variant%8
        let fur=[0xffaa53,0xffefd7,0xb17459,0x9299bc,0xffdbad,0xe88963,0xaed1bf,0xf5c8d6][i]
        let top=[0x3f918a,0xff7c64,0x5983cc,0xf7b63d,0xc57292,0x639869,0x526fa0,0x9367be][i]
        let creamFur=0xffeed2
        let head=group(n,0,1.09,0.07,-0.32)
        ball(n,0,0.41,0,1.01,1.13,0.83,top)
        tube(n,0,0.744,0,0.462,0.129,creamFur)
        box(head,0,0.18,0,1.26,1.084,1.04,fur,0.48)
        for s:CGFloat in [-1,1] {
            let bunny=i==1 || i==4 || i==7
            if i==0 || i==3 {
                let ear=SCNCone(topRadius:0.046,bottomRadius:0.267,height:0.47)
                ear.firstMaterial=material(fur)
                let e=group(head,0.416*s,0.681,-0.017);e.geometry=ear;e.eulerAngles.z = -s*0.24
                ball(head,0.434*s,0.678,0.118,0.18,0.23,0.105,0xff9581).eulerAngles.z = -s*0.24
            } else {
                let ear=group(head,s*(bunny ? 0.271 : 0.472),bunny ? 0.833 : 0.578,0)
                ear.eulerAngles.z = -s*0.21
                ball(ear,0,0,0,bunny ? 0.345 : 0.46,bunny ? 0.81 : 0.46,0.29,fur)
                ball(ear,0,0,0.115,0.214,bunny ? 0.58 : 0.26,0.102,bunny ? 0xffaca2 : 0x864232)
            }
            ball(head,0.24*s,0.235,0.51,0.126,0.166,0.078,dark)
            ball(head,0.24*s-0.017,0.269,0.548,0.039,0.047,0.02,0xfff9d5,true)
            ball(head,0.373*s,0.106,0.456,0.166,0.088,0.077,0xf88976)
            ball(n,0.46*s,0.412,0.19,0.296,0.377,0.55,top).eulerAngles.x=0.25
            ball(n,0.46*s,0.38,0.423,0.282,0.263,0.27,fur)
            ball(n,0.23*s,0.046,0.394,0.356,0.3,0.43,fur)
        }
        ball(head,0,0.053,0.508,0.403,0.268,0.15,creamFur)
        ball(head,0,0.11,0.583,0.118,0.073,0.059,0x502e3a)
        if i==2 || i==3 {
            for side:CGFloat in [-1,1] {
                let frame=SCNTorus(ringRadius:0.207,pipeRadius:0.022)
                frame.firstMaterial=material(dark)
                let f=group(head,side*0.248,0.23,0.55); f.geometry=frame; f.eulerAngles.x = .pi/2
            }
            box(head,0,0.24,0.566,0.1,0.037,0.045,dark)
        }
        if i==0 || i==5 {
            for j in -1...1 {ball(head,CGFloat(j)*0.138,0.579,0.355,0.072,0.18,0.116,0xb75c37).eulerAngles.x = -0.75}
        }
    }
    private func fire(_ n:N) {
        // A little original hearth flame, distinct from the office animals.
        ball(n,0,0.42,0,0.9,0.78,0.78,0xef6931)
        let head=group(n,0,1.03,0.12)
        ball(head,0,0,0,1.25,1.45,0.95,0xff9836,true)
        for (x,y,w,h,angle) in [(CGFloat(-0.3),CGFloat(0.63),CGFloat(0.35),CGFloat(0.69),CGFloat(0.40)),(0,0.81,0.38,0.95,-0.27),(0.29,0.56,0.31,0.62,-0.40)] {
            let tip=SCNCone(topRadius:0,bottomRadius:w,height:h)
            tip.firstMaterial=material(0xff9b32,glow:true);let t=group(head,x,y,0);t.geometry=tip;t.eulerAngles.z=angle
        }
        ball(head,0,-0.30,0.32,0.76,0.75,0.35,0xffc15c,true)
        for s:CGFloat in [-1,1] {
            ball(head,s*0.23,0.08,0.49,0.16,0.21,0.065,dark)
            ball(head,s*0.23-0.02,0.12,0.52,0.045,0.05,0.02,cream,true)
        }
        ball(head,0,-0.21,0.52,0.18,0.09,0.045,walnut)
    }
    private func roomShell(_ n:N,_ title:String,_ tint:Int,_ wide:CGFloat,_ count:Int) {
        n.name="room/"+title
        let wallColor=[0x476c70,0x76575d,0x62798c,0x687a63,0x546579][tint%5]
        box(n,0,-0.23,0,wide,0.36,5.1,0x563647,0.09)
        box(n,0,-0.10,2.52,wide+0.04,0.10,0.10,0xf5b16b,0.02,true)
        for i in 0..<10 {box(n,0,-0.025,CGFloat(i)*0.49-2.2,wide-0.16,0.07,0.475,[0xc87c50,0xcd8452,0xd78f5a,0xd68857,0xe19a64][i%5],0.01)}
        let wall=group(n,0,0,-2.45)
        box(wall,0,1.92,0,wide,3.8,0.16,wallColor)
        box(wall,0,0.46,0.11,wide-0.15,0.92,0.10,walnut)
        box(wall,0,0.94,0.15,wide-0.12,0.10,0.18,maple)
        box(wall,0,3.79,0,wide+0.06,0.13,0.25,walnut)
        // The tall side uprights suggest the building without hiding the open rooms.
        for s:CGFloat in [-1,1] {
            box(n,s*(wide/2-0.08),1.87,-2.35,0.16,3.74,0.27,walnut)
            box(n,s*(wide/2-0.08),0.60,0,0.12,1.2,4.68,walnut,0.02)
            box(n,s*(wide/2-0.08),0.08,2.43,0.18,0.16,0.18,maple)
        }
        let win=group(wall,0,-0.25,0)
        window(win,0,min(wide*0.58,4.8))
        if wide>6.0 {let shelf=group(wall,-wide/2+0.71,0,0.27);bookcase(shelf,0);shelf.scale=V(0.50,0.68,0.52)}
        let plantPos=wide/2-0.58
        plant(n,plantPos,0,-1.62,0.78)
        if count <= 1 { floorLamp(n,plantPos,1.53) }
        else {
            // Keep the front of a crowded room free so each employee stays visible.
            box(wall,plantPos,2.7,0.28,0.40,0.56,0.35,0xffcf79,0.07,true)
            box(wall,plantPos,3.00,0.28,0.54,0.09,0.42,walnut)
        }
        // One broad rug per room, a distinct muted color per department.
        let rugColor=[0x388b86,0xb75354,0x72779b,0x9b694c,0x498c74][tint%5]
        box(n,0,0.022,0.22,wide-0.76,0.045,3.66,rugColor,0.035)
        for s:CGFloat in [-1,1] {
            box(n,0,0.048,0.22+s*1.69,wide-1.10,0.018,0.035,cream)
        }
        zones.append((group(n,0,-0.12,2.56),title))
    }
    func populate(_ input:[Bay]) {
        let sameLayout = previous?.map { $0.seats.map { $0.key+"|"+$0.name+"|"+String($0.look) } } == input.map { $0.seats.map { $0.key+"|"+$0.name+"|"+String($0.look) } } && previous?.map(\.title)==input.map(\.title)
        if !sameLayout {
            bays.forEach { $0.removeFromParentNode() }
            bays=[]; seats=[:];screens=[:];renderSignals=[:];labels=[];zones=[]
            let rooms=input.isEmpty ? [Bay(title:"",seats:[])] : input
            let rows=max(1,(rooms.count+1)/2)
            let singleFirst=rooms.count%2==1
            houseHeight=CGFloat(rows)*4.45-0.36
            houseWidth=rooms.count==1 ? 8.0 : 14.6
            for (i,data) in rooms.enumerated() {
                let topSingle=singleFirst && i==0
                let pos=singleFirst ? i-1:i
                let row=topSingle ? 0 : (singleFirst ? pos/2+1 : pos/2)
                let x:CGFloat=topSingle ? 0 : (pos%2==0 ? -3.57:3.57)
                let y=CGFloat(rows-1-row)*4.45
                let width:CGFloat=topSingle ? 7.5:7.02
                let bay=group(root,x,y,0)
                bays.append(bay);roomShell(bay,data.title,i,width,data.seats.count)
                let count=max(1,data.seats.count)
                let spacing=min(3.0,(width-0.98)/CGFloat(count))
                let scale=min(0.89,spacing/2.95)
                for j in 0..<count {
                    let child=group(bay,(CGFloat(j)-CGFloat(count-1)/2)*spacing,0,0.15)
                    child.scale=V(scale,scale,scale)
                    station(child,data.seats.indices.contains(j) ? data.seats[j] : nil,j,compact:true)
                }
            }
            reset(animated:false)
        }
        for item in input.flatMap(\.seats) {
            guard let m=renderSignals[item.key] else {continue}
            for name in ["light","dot","line"] {
                let part=m.childNode(withName:name,recursively:false)
                part?.isHidden = item.signal == nil
                if let k=item.signal {part?.geometry?.firstMaterial=material(lights[k],glow:true)}
            }
        }
        // Update the screen-space badge when a deadline changes, without rebuilding the furniture.
        let current=Dictionary(uniqueKeysWithValues:input.flatMap(\.seats).map{($0.key,$0)})
        labels=labels.map{($0.0,current[$0.1.key] ?? $0.1)}
        previous=input
    }
    static func target(_ node:SCNNode) -> String? {
        var current:N?=node
        while let n=current {
            if let name=n.name, name.hasPrefix("person/") {return String(name.dropFirst(7))}
            if n.name=="vacant" {return ""}
            if let name=n.name,name.hasPrefix("room/") {return name}
            current=n.parent
        }
        return nil
    }
}
