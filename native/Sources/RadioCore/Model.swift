import Foundation

public struct Channel: Codable, Equatable, Identifiable {
    public var id: String; public var name: String; public var kind: String
    public var min: Double; public var max: Double; public var value: Double
    public init(id: String, name: String, kind: String = "axis", min: Double = -1024, max: Double = 1024, value: Double = 0) { self.id=id; self.name=name; self.kind=kind; self.min=min; self.max=max; self.value=value }
}
public struct Device: Codable, Equatable, Identifiable {
    public var id: String; public var name: String; public var vendor: Int; public var product: Int; public var channels: [Channel]
    public init(id: String, name: String, vendor: Int = 0, product: Int = 0, channels: [Channel]) { self.id=id; self.name=name; self.vendor=vendor; self.product=product; self.channels=channels }
}
public struct Calibration: Codable, Equatable { public var min: Double; public var center: Double; public var max: Double; public init(min: Double, center: Double, max: Double) { self.min=min; self.center=center; self.max=max } }
public let keyCodes: [String: UInt16] = ["A":0,"S":1,"D":2,"F":3,"H":4,"G":5,"Z":6,"X":7,"C":8,"V":9,"B":11,"Q":12,"W":13,"E":14,"R":15,"Y":16,"T":17,"1":18,"2":19,"3":20,"4":21,"6":22,"5":23,"9":25,"7":26,"8":28,"0":29,"O":31,"U":32,"I":34,"P":35,"Return":36,"L":37,"J":38,"K":40,"Tab":48,"Space":49,"Backspace":51,"Escape":53,"Shift":56,"Control":59,"Option":58,"Left":123,"Right":124,"Down":125,"Up":126]
public let targets = ["none","key","mouseX","mouseY","mouseLeft","mouseRight","LX","LY","RX","RY","LT","RT","A","B","X","Y","LB","RB","Back","Start","LS","RS","Up","Down","Left","Right"]
public let gameButtons = ["A","B","X","Y","LB","RB","Back","Start","LS","RS","Up","Down","Left","Right"]
public let axisTargets = ["LX","LY","RX","RY","LT","RT"]
public struct Mapping: Codable, Equatable, Identifiable {
    public var id: String; public var source: String; public var target: String; public var key: String
    public var invert: Bool; public var deadzone: Double; public var curve: Double; public var threshold: Double; public var direction: String; public var calibration: Calibration?
    public init(source: String, target: String = "none", id: String = UUID().uuidString) { self.id=id; self.source=source; self.target=target; key="Space"; invert=false; deadzone=0.06; curve=1; threshold=0.5; direction="positive" }
    enum CodingKeys:String,CodingKey { case id,source,target,key,invert,deadzone,curve,threshold,direction,calibration }
    public init(from decoder:Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        id=try c.decode(String.self,forKey:.id);source=try c.decode(String.self,forKey:.source);target=try c.decode(String.self,forKey:.target);key=try c.decode(String.self,forKey:.key);invert=try c.decode(Bool.self,forKey:.invert);deadzone=try c.decode(Double.self,forKey:.deadzone);curve=try c.decode(Double.self,forKey:.curve);threshold=try c.decode(Double.self,forKey:.threshold);direction=try c.decode(String.self,forKey:.direction)
        if !c.contains(.calibration) || (try? c.decodeNil(forKey:.calibration))==true { calibration=nil }
        else if (try? c.decode(Bool.self,forKey:.calibration))==false || (try? c.decode(Double.self,forKey:.calibration))==0 || (try? c.decode(String.self,forKey:.calibration))=="" { calibration=nil }
        else { calibration=try c.decode(Calibration.self,forKey:.calibration) }
    }
}
public struct Profile: Codable, Equatable {
    private static let nameWhitespace=CharacterSet(charactersIn:"\u{0009}\u{000A}\u{000B}\u{000C}\u{000D}\u{0020}\u{00A0}\u{1680}\u{2000}\u{2001}\u{2002}\u{2003}\u{2004}\u{2005}\u{2006}\u{2007}\u{2008}\u{2009}\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}")
    public var version: Int = 1; public var name: String = "My RadioMaster"; public var mappings: [Mapping] = []; public var mouseSpeed: Double = 700
    public init() {}
    public static func parse(_ data: Data) throws -> Profile {
        guard data.count <= 1_024_000, let text=String(data:data,encoding:.utf8), text.utf16.count<=256_000 else { throw RadioError("Profile exceeds 256 KB.") }
        let p=try JSONDecoder().decode(Profile.self,from:data)
        return try p.validated()
    }
    public func validated() throws -> Profile {
        guard version==1, !name.trimmingCharacters(in:Self.nameWhitespace).isEmpty, name.utf16.count<=80, mappings.count<=128, mouseSpeed.isFinite, (10...3000).contains(mouseSpeed) else { throw RadioError("Invalid profile format or mouse speed.") }
        var ids=Set<String>()
        for m in mappings {
            guard ids.insert(m.id).inserted, m.source.utf16.count<=160, targets.contains(m.target), keyCodes[m.key] != nil, ["positive","negative","both"].contains(m.direction), m.deadzone.isFinite, (0...0.95).contains(m.deadzone), m.curve.isFinite, (0.2...5).contains(m.curve), m.threshold.isFinite, (0.05...1).contains(m.threshold) else { throw RadioError("Invalid mapping settings.") }
            if let c=m.calibration { guard c.min.isFinite,c.center.isFinite,c.max.isFinite,c.min<c.center,c.center<c.max else { throw RadioError("Calibration needs min < center < max.") } }
        }
        var p=self; p.name=p.name.trimmingCharacters(in:Self.nameWhitespace); return p
    }
    public func data() throws -> Data { let e=JSONEncoder(); e.outputFormatting=[.prettyPrinted,.sortedKeys]; return try e.encode(validated()) }
}
public struct RadioError: Error, LocalizedError { public var message: String; public init(_ s: String) { message=s }; public var errorDescription: String? { message } }
public struct Output: Codable, Equatable {
    public var keys: [String] = []; public var mouseButtons: [Int] = []; public var mouseX: Double = 0; public var mouseY: Double = 0
    public var axes: [String: Double] = ["LX":0,"LY":0,"RX":0,"RY":0,"LT": -1,"RT": -1]; public var buttons: [String] = []
    public init() {}
}
public func clamp(_ x: Double, _ lo: Double = -1, _ hi: Double = 1) -> Double { Swift.min(hi,Swift.max(lo,x)) }
public func normalize(_ c: Channel, _ m: Mapping) -> Double {
    guard c.value.isFinite,c.min.isFinite,c.max.isFinite,c.max>c.min else { return 0 }
    var n: Double
    if c.kind=="button" { n=c.value>c.min ? 1:0 }
    else if let a=m.calibration { let d=c.value>=a.center ? a.max-a.center : a.center-a.min; n=d>0 ? (c.value-a.center)/d:0 }
    else { n=2*(c.value-c.min)/(c.max-c.min)-1 }
    n=clamp(n)*(m.invert ? -1:1)
    let a=abs(n); return a<=m.deadzone ? 0:(n<0 ? -1:1)*pow((a-m.deadzone)/(1-m.deadzone),m.curve)
}
public func evaluate(_ p: Profile, _ channels: [Channel]) -> Output {
    var out=Output(); var byID=[String:Channel](); channels.forEach { byID[$0.id]=$0 }
    for m in p.mappings { guard let c=byID[m.source],m.target != "none" else { continue }; let v=normalize(c,m)
        let active=(m.direction=="negative" ? -v:m.direction=="both" ? abs(v):v)>=m.threshold
        switch m.target {
        case "key": if active && !out.keys.contains(m.key) { out.keys.append(m.key) }
        case "mouseLeft","mouseRight": let b=m.target=="mouseLeft" ? 0:1; if active && !out.mouseButtons.contains(b) { out.mouseButtons.append(b) }
        case "mouseX": out.mouseX += v
        case "mouseY": out.mouseY += v
        default:
            if axisTargets.contains(m.target) { out.axes[m.target] = ["LT","RT"].contains(m.target) && c.kind=="button" ? ((c.value>c.min) != m.invert ? 1: -1):v }
            else if active && gameButtons.contains(m.target) && !out.buttons.contains(m.target) { out.buttons.append(m.target) }
        }
    }; out.mouseX=clamp(out.mouseX); out.mouseY=clamp(out.mouseY); return out
}
public func gamepadReport(_ out: Output) -> Data {
    var bytes=[UInt8](repeating:0,count:15)
    for (i,k) in axisTargets.enumerated() { let x=UInt16(bitPattern:Int16(floor(clamp(out.axes[k] ?? 0)*32767+0.5))); bytes[i*2]=UInt8(x&255); bytes[i*2+1]=UInt8(x>>8) }
    var mask: UInt16=0; for b in out.buttons { if let i=gameButtons.firstIndex(of:b) { mask |= 1<<i } }; bytes[12]=UInt8(mask&255); bytes[13]=UInt8(mask>>8); return Data(bytes)
}
public struct FRCAxis: Codable { public var index: Int; public var target: String; public var method: String; public var min: Double; public var max: Double; public var value: Double }
public struct FRCButton: Codable { public var index: Int; public var target: String; public var method: String; public var pressed: Bool }
public struct FRCSnapshot: Codable { public var axes: [FRCAxis]; public var buttons: [FRCButton]; public var pov: Int }
public func frcSnapshot(_ out: Output = Output()) -> FRCSnapshot {
    let order=["LX","LY","LT","RT","RX","RY"], methods=["getLeftX()","getLeftY()","getLeftTriggerAxis()","getRightTriggerAxis()","getRightX()","getRightY()"]
    let bm=["getAButton()","getBButton()","getXButton()","getYButton()","getLeftBumperButton()","getRightBumperButton()","getBackButton()","getStartButton()","getLeftStickButton()","getRightStickButton()"]
    let axes=order.enumerated().map { i,k -> FRCAxis in let trigger=["LT","RT"].contains(k); let raw=out.axes[k] ?? (trigger ? -1:0); let v=raw.isFinite ? clamp(raw):0; return FRCAxis(index:i,target:k,method:methods[i],min:trigger ? 0: -1,max:1,value:trigger ? (v+1)/2:v) }
    let buttons=Array(gameButtons.prefix(10)).enumerated().map { FRCButton(index:$0.offset+1,target:$0.element,method:bm[$0.offset],pressed:out.buttons.contains($0.element)) }
    let x=(out.buttons.contains("Right") ? 1:0)-(out.buttons.contains("Left") ? 1:0), y=(out.buttons.contains("Down") ? 1:0)-(out.buttons.contains("Up") ? 1:0)
    let pov=x==0 && y==0 ? -1:(Int(floor(atan2(Double(x),Double(-y))*180/Double.pi+0.5))+360)%360
    return FRCSnapshot(axes:axes,buttons:buttons,pov:pov)
}
public func preset(_ kind: String, _ channels: [Channel]) throws -> [Mapping] {
    let axes=channels.filter { kind=="frc" ? $0.kind=="axis":$0.kind != "button" }, buttons=channels.filter { $0.kind=="button" }
    if kind=="frc" { return axes.prefix(6).enumerated().map { Mapping(source:$0.element.id,target:axisTargets[$0.offset]) } + buttons.prefix(10).enumerated().map { Mapping(source:$0.element.id,target:gameButtons[$0.offset]) } }
    guard axes.count>=4 else { throw RadioError("Connect a radio or use Simulation to create a preset.") }
    if kind=="gamepad" { return axes.prefix(4).enumerated().map { Mapping(source:$0.element.id,target:axisTargets[$0.offset]) } + buttons.prefix(4).enumerated().map { Mapping(source:$0.element.id,target:gameButtons[$0.offset]) } }
    var ms=[Mapping](); for (i,key,negative) in [(0,"D",false),(0,"A",true),(1,"S",false),(1,"W",true)] { var m=Mapping(source:axes[i].id,target:"key"); m.key=key; m.direction=negative ? "negative":"positive"; ms.append(m) }
    ms += [Mapping(source:axes[2].id,target:"mouseX"),Mapping(source:axes[3].id,target:"mouseY")]
    ms += buttons.prefix(2).enumerated().map { i,b in var m=Mapping(source:b.id,target:"key"); m.key=i==0 ? "Space":"Escape"; return m }; return ms
}
public final class InputTools {
    public var ranges=[String:(min:Double,max:Double)](); public var baseline=[String:Double]()
    public init() {}
    public func sweep(_ channels: [Channel]) { for c in channels { let r=ranges[c.id]; ranges[c.id]=(Swift.min(r?.min ?? c.value,c.value),Swift.max(r?.max ?? c.value,c.value)) } }
    public func learn(_ channels: [Channel]) -> Channel? { var best=0.2; var result: Channel?; for c in channels { guard let b=baseline[c.id],c.max>c.min else { continue }; let d=abs(c.value-b)/(c.max-c.min); if d>best { best=d; result=c } }; return result }
    public func calibrate(_ profile: Profile, _ channels: [Channel]) throws -> (Profile,Int) { var p=profile; var count=0; for i in p.mappings.indices { guard let c=channels.first(where:{$0.id==p.mappings[i].source}),c.kind != "button",let r=ranges[c.id],r.min<c.value,c.value<r.max else { continue }; p.mappings[i].calibration=Calibration(min:r.min,center:c.value,max:r.max); count += 1 }; guard count>0 else { throw RadioError("No mapped axis captured both sides of its center. Add mappings, sweep the sticks fully, then center them.") }; return (p,count) }
}
public func simulatedDevice(_ time: Double = 0) -> Device {
    var channels=[Channel]()
    for i in 0..<8 {
        let axis=i<4
        let name=axis ? ["Roll","Pitch","Throttle","Yaw"][i]:"Switch \(i-3)"
        let value:Double
        if axis { value=floor(sin(time/1100+Double(i))*850+0.5) }
        else { value=Double(Int(floor(time/Double(1500+i*100)))%2) }
        channels.append(Channel(id:"sim:\(i)",name:name,kind:axis ? "axis":"button",min:axis ? -1024:0,max:axis ? 1024:1,value:value))
    }
    return Device(id:"simulation",name:"Simulation · no system output",channels:channels)
}
