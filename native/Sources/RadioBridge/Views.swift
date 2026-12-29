import SwiftUI
import AppKit
import RadioCore

extension Color { init(hex:UInt32) { self.init(.sRGB,red:Double(hex>>16&255)/255,green:Double(hex>>8&255)/255,blue:Double(hex&255)/255,opacity:1) } }
enum Ink { static let canvas=Color(hex:0xc7cfd0),sidebar=Color(hex:0xbdc8cb),text=Color(hex:0x26383d),muted=Color(hex:0x4c6067),teal=Color(hex:0x315e60),panel=Color(hex:0xe2e8e8),line=Color(hex:0xa5b5ba),control=Color(hex:0xd7e0e0) }
func cssTypeface(_ size:CGFloat,weight:Int)->NSFont {
    // The public variable axis preserves CSS weights instead of rounding intermediate values.
    let descriptor=NSFont.systemFont(ofSize:size).fontDescriptor.addingAttributes([.variation:[NSNumber(value:0x77676874):NSNumber(value:weight)]])
    return NSFont(descriptor:descriptor,size:size) ?? NSFont.systemFont(ofSize:size,weight:weight==500 ? .medium:.semibold)
}
func css550(_ size:CGFloat)->Font { Font(cssTypeface(size,weight:550)) }
enum CSSLineBox {
    static let native12=NSLayoutManager().defaultLineHeight(for:NSFont.systemFont(ofSize:12))
    static let native13=NSLayoutManager().defaultLineHeight(for:NSFont.systemFont(ofSize:13))
    static func leading(_ size:CGFloat,_ target:CGFloat)->CGFloat {
        let intrinsic=size==12 ? native12:size==13 ? native13:NSLayoutManager().defaultLineHeight(for:NSFont.systemFont(ofSize:size))
        return max(0,target-intrinsic)
    }
}
struct StudioFrames:PreferenceKey {
    static let defaultValue:[String:CGRect]=[:]
    static func reduce(value:inout [String:CGRect],nextValue:()->[String:CGRect]) { value.merge(nextValue(),uniquingKeysWith:{$1}) }
}
struct StudioFrameProbe:ViewModifier {
    let name:String;let enabled:Bool
    @ViewBuilder func body(content:Content)->some View {
        if enabled { content.background(GeometryReader { geometry in Color.clear.preference(key:StudioFrames.self,value:[name:geometry.frame(in:.named("studio"))]) }) }
        else { content }
    }
}
extension View { func studioFrame(_ name:String,_ enabled:Bool)->some View { modifier(StudioFrameProbe(name:name,enabled:enabled)) } }
struct StudioFrameCollector:ViewModifier {
    let enabled:Bool;let root:URL
    @ViewBuilder func body(content:Content)->some View {
        if enabled { content.coordinateSpace(name:"studio").onPreferenceChange(StudioFrames.self) { frames in
            let payload=frames.mapValues{["x":$0.minX,"y":$0.minY,"width":$0.width,"height":$0.height]}
            if let data=try? JSONSerialization.data(withJSONObject:payload,options:[.sortedKeys]) { try? ProfileStore.atomic(data,to:root.appendingPathComponent("layout-frames.json")) }
        } } else { content }
    }
}
struct StudioButton:PrimitiveButtonStyle {
    var primary=false; var compact=false; var selected=false; var danger=false; var lineHeight:CGFloat?=nil
    @Environment(\.actionTitle) private var title;@Environment(\.actionFill) private var fill
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration)->some View {
        let content=configuration.label.font(css550(compact ? 11:12)).frame(minHeight:lineHeight).padding(.horizontal,compact ? 12:16).padding(.vertical,compact ? 9:12)
            .foregroundColor(primary ? Color(hex:0xf1f7f3):danger ? Color(hex:0xfff1eb):Color(hex:0x294349))
            .background(RoundedRectangle(cornerRadius:5).fill(danger ? Color(hex:0x854537):primary ? Ink.teal:selected ? Color(hex:0xbdd1c9):Ink.control))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(primary ? Ink.teal:selected ? Color(hex:0x607f71):Color(hex:0x8ca1a8),lineWidth:1)).opacity(enabled ? 1:0.4)
        return ActionBridge(bodyView:AnyView(content),title:title,enabled:enabled,fill:fill,invoke:configuration.trigger).frame(height:lineHeight.map{$0+(compact ? 18:24)})
    }
}
struct LinkButton:PrimitiveButtonStyle {
    @Environment(\.actionTitle) private var title;@Environment(\.actionFill) private var fill
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration)->some View { ActionBridge(bodyView:AnyView(configuration.label.font(.system(size:11)).underline().foregroundColor(Ink.teal).padding(.vertical,5).opacity(enabled ? 1:0.4)),title:title,enabled:enabled,fill:fill,invoke:configuration.trigger) }
}
struct StudioIcon:View {
    var kind:String; var size:CGFloat=20
    var body:some View { Canvas { c,s in
        let scale=s.width/24; var p=Path()
        func line(_ points:[CGPoint]) { guard let first=points.first else{return}; p.move(to:first); for point in points.dropFirst() { p.addLine(to:point) } }
        switch kind {
        case "radio":p.addRoundedRect(in:CGRect(x:5,y:8,width:14,height:13),cornerSize:CGSize(width:4,height:4)); line([CGPoint(x:8,y:8),CGPoint(x:6,y:2)]); line([CGPoint(x:16,y:8),CGPoint(x:18,y:2)]); p.addEllipse(in:CGRect(x:7,y:11,width:4,height:4)); p.addEllipse(in:CGRect(x:13,y:14,width:4,height:4))
        case "pulse":line([CGPoint(x:2,y:12),CGPoint(x:7,y:12),CGPoint(x:10,y:4),CGPoint(x:14,y:20),CGPoint(x:17,y:12),CGPoint(x:22,y:12)])
        case "map":line([CGPoint(x:4,y:18),CGPoint(x:4,y:6),CGPoint(x:13,y:6),CGPoint(x:10,y:3)]); line([CGPoint(x:10,y:9),CGPoint(x:13,y:6)]); line([CGPoint(x:20,y:6),CGPoint(x:20,y:18),CGPoint(x:11,y:18),CGPoint(x:14,y:15)]); line([CGPoint(x:14,y:21),CGPoint(x:11,y:18)]); p.addEllipse(in:CGRect(x:18,y:4,width:4,height:4));p.addEllipse(in:CGRect(x:2,y:16,width:4,height:4))
        case "save":line([CGPoint(x:5,y:3),CGPoint(x:17,y:3),CGPoint(x:20,y:6),CGPoint(x:20,y:21),CGPoint(x:4,y:21),CGPoint(x:4,y:3),CGPoint(x:5,y:3)]);line([CGPoint(x:8,y:3),CGPoint(x:8,y:9),CGPoint(x:16,y:9),CGPoint(x:16,y:3)]);line([CGPoint(x:8,y:21),CGPoint(x:8,y:13),CGPoint(x:16,y:13),CGPoint(x:16,y:21)])
        default:p.addEllipse(in:CGRect(x:3,y:3,width:18,height:18));line([CGPoint(x:12,y:8),CGPoint(x:12,y:13)]);p.addEllipse(in:CGRect(x:11.5,y:15.5,width:1,height:1))
        }; c.scaleBy(x:scale,y:scale); c.stroke(p,with:.foreground,style:StrokeStyle(lineWidth:1.7,lineCap:.round,lineJoin:.round))
    }.frame(width:size,height:size).accessibilityHidden(true) }
}
struct StudioSelect:View {
    var label:String; var value:String; var options:[(String,String)]; var large=false; var compact=false; var action:(String)->Void
    var title:String { options.first(where:{$0.0==value})?.1 ?? value }
    var body:some View { HStack(spacing:6) { Text(title).lineLimit(1);Spacer(minLength:0);SelectChevron().stroke(style:StrokeStyle(lineWidth:1,lineCap:.round,lineJoin:.round)).frame(width:large ? 8:5,height:large ? 4:3) }.font(large ? Font(cssTypeface(17,weight:550)):.system(size:compact ? 10:12)).padding(.horizontal,large ? 0:6).padding(.leading,large ? 4:5).padding(.trailing,large ? 3:0).frame(width:large ? (options.map{($0.1 as NSString).size(withAttributes:[.font:cssTypeface(17,weight:550)]).width}.max() ?? 0)+42:nil).frame(height:large ? 34:compact ? 27:32).foregroundColor(Color(hex:large ? 0x253e43:0x2d4a52)).background(large ? Color.clear:Color(hex:0xeaf0ef)).overlay(RoundedRectangle(cornerRadius:4).strokeBorder(large ? Color.clear:Color(hex:0x9bb0b7))).cornerRadius(4).overlay(SelectHit(label:label,value:value,options:options,action:action)).accessibilityElement(children:.contain) }
}
struct SelectChevron:Shape { func path(in r:CGRect)->Path { var p=Path();p.move(to:CGPoint(x:r.minX,y:r.minY));p.addLine(to:CGPoint(x:r.midX,y:r.maxY));p.addLine(to:CGPoint(x:r.maxX,y:r.minY));return p } }
// The web reference's block glyph fallback has a descending full block.
// Keep its measured geometry independent of SwiftUI's different fallback font.
struct SignalBars:View {
    var body:some View { Canvas { context,_ in
        for rect in [CGRect(x:0,y:16,width:18.5,height:4.5),CGRect(x:23,y:11.5,width:18,height:9),CGRect(x:45.5,y:7,width:18.5,height:13.5),CGRect(x:68,y:1.5,width:19,height:22.5)] { context.fill(Path(rect),with:.foreground) }
    }.accessibilityHidden(true) }
}
struct TriggerTrack:View {
    var value:Double
    var body:some View { Capsule().fill(Color(hex:0xdadada)).overlay(Capsule().strokeBorder(Color(hex:0xbfbfbf),lineWidth:0.5)).overlay(alignment:.leading) { Rectangle().fill(Ink.teal).frame(width:80*clamp(value,0,1)) }.frame(width:80,height:2).clipShape(Capsule()).frame(height:5) }
}
struct SelectHit:NSViewRepresentable {
    var label:String;var value:String;var options:[(String,String)];var action:(String)->Void
    @Environment(\.isEnabled) var enabled
    func makeCoordinator()->Coordinator { Coordinator() }
    func makeNSView(context:Context)->NSButton { let b=SelectButton();b.isTransparent=true;b.isBordered=false;b.target=context.coordinator;b.action=#selector(Coordinator.show(_:));b.setAccessibilityRole(.popUpButton);return b }
    func updateNSView(_ b:NSButton,context:Context) { context.coordinator.parent=self;b.isEnabled=enabled;(b as? SelectButton)?.radioOrder=context.environment.radioFocusOrder ?? defaultFocusOrder(label);b.title=label;b.setAccessibilityLabel(label);b.setAccessibilityValue(options.first(where:{$0.0==value})?.1 ?? value) }
    final class Coordinator:NSObject { var parent:SelectHit?;@objc func show(_ sender:NSButton) { guard let parent else{return};let menu=NSMenu();menu.font=NSFont.systemFont(ofSize:12);for (key,title) in parent.options { let item=NSMenuItem(title:title,action:#selector(choose(_:)),keyEquivalent:"");item.target=self;item.representedObject=key;item.state=key==parent.value ? .on:.off;menu.addItem(item) };menu.popUp(positioning:menu.items.first(where:{($0.representedObject as? String)==parent.value}),at:NSPoint(x:0,y:sender.bounds.height),in:sender) };@objc func choose(_ item:NSMenuItem) { if let key=item.representedObject as? String { parent?.action(key) } } }
}
struct Panel<Content:View>:View { var fill:Color=Ink.panel; @ViewBuilder var content:()->Content; var body:some View { VStack(spacing:0,content:content).padding(1).background(fill).clipShape(RoundedRectangle(cornerRadius:7)).overlay(RoundedRectangle(cornerRadius:7).strokeBorder(Ink.line,lineWidth:1)) } }
struct SectionTitle<Trailing:View>:View { var index:String; var title:String; var compact=false; @ViewBuilder var trailing:()->Trailing; var body:some View { HStack(spacing:10) { Text(index).font(.system(size:11)).frame(height:13).foregroundColor(Color(hex:0x536d76));Text(title).font(Font(cssTypeface(16,weight:600))).tracking(-0.3).frame(height:19).foregroundColor(Color(hex:0x29434a)); Spacer(minLength:4); trailing() }.padding(.horizontal,compact ? 16:21).padding(.vertical,compact ? 17:20) } }
struct SmallLabel:View { var text:String; var body:some View { Text(text).font(.system(size:10)).tracking(0.8).foregroundColor(Color(hex:0x526a74)) } }

struct StudioView:View {
    @ObservedObject var s:Studio
    var measuring:Bool { s.fixture && CommandLine.arguments.contains("--capture") }
    var body:some View { GeometryReader { geo in let narrow=geo.size.width<=1100;let wide=geo.size.width>=1500; HStack(spacing:0) {
        sidebar(narrow:narrow)
        VStack(spacing:0) { ScrollViewReader { scroll in ScrollView { VStack(spacing:0) { header(narrow:narrow).id("top");page(narrow:narrow,wide:wide,width:geo.size.width-(narrow ? 178:214)).padding(.horizontal,narrow ? 22:wide ? 48:32).padding(.top,30).padding(.bottom,20).frame(maxWidth:1530).frame(maxWidth:.infinity) } }.onReceive(NotificationCenter.default.publisher(for:NSNotification.Name("RadioScroll"))) { n in if let id=n.object as? String { scroll.scrollTo(id,anchor:.top) } } } }
    }.background(Ink.canvas).foregroundColor(Ink.text).font(.system(size:14)).environment(\.colorScheme,.light).modifier(StudioFrameCollector(enabled:measuring,root:s.root)) } }
    func sidebar(narrow:Bool)->some View {
        let navWidth:CGFloat=(narrow ? 178:214)-2*(narrow ? 10:17)-1
        let brandFont=cssTypeface(narrow ? 16:19,weight:650),subtitleFont=cssTypeface(narrow ? 8:9,weight:500)
        let brandTextWidth=max(("RadioBridge" as NSString).size(withAttributes:[.font:brandFont,.kern:-0.45]).width,("MACOS INPUT STUDIO" as NSString).size(withAttributes:[.font:subtitleFont,.kern:1]).width)
        let brandIconBasis:CGFloat=narrow ? 30:35,brandGap:CGFloat=narrow ? 7:10,brandIconWidth=brandIconBasis*min(1,(navWidth-16-brandGap)/(brandIconBasis+brandTextWidth))
        return VStack(alignment:.leading,spacing:0) {
            StudioAction("RadioBridge",fill:true,action:{NotificationCenter.default.post(name:NSNotification.Name("RadioScroll"),object:"top")}) { HStack(spacing:narrow ? 7:10) { StudioIcon(kind:"radio").foregroundColor(Color(hex:0xedf5f2)).frame(width:brandIconWidth,height:39).background(Ink.teal).cornerRadius(6); VStack(alignment:.leading,spacing:6) { Text("RadioBridge").font(Font(brandFont)).tracking(-0.45).frame(height:narrow ? 19:22.5);Text("MACOS INPUT STUDIO").font(Font(subtitleFont)).tracking(1).lineLimit(2).fixedSize(horizontal:false,vertical:true).frame(height:narrow ? 18:21,alignment:.top).foregroundColor(Color(hex:0x52676e)) }.frame(maxWidth:.infinity,alignment:.leading).layoutPriority(1) }.padding(.horizontal,8) }.buttonStyle(PlainActionStyle(color:Color(hex:0x23393d))).studioFrame("brand",measuring).padding(.bottom,52)
            nav("Input studio","pulse",width:navWidth,active:true) { NotificationCenter.default.post(name:NSNotification.Name("RadioScroll"),object:"inputs") }
            nav("Mappings","map",width:navWidth) { NotificationCenter.default.post(name:NSNotification.Name("RadioScroll"),object:"mappings") }
            nav("Setup & compatibility","help",width:navWidth) { s.help.toggle() }
            Spacer()
            VStack(alignment:.leading,spacing:0) { Rectangle().fill(Color(hex:0x9caeb2)).frame(height:1).padding(.horizontal,-12).padding(.bottom,23);Text("◎").font(.system(size:23)).frame(height:27.5).foregroundColor(Ink.teal).padding(.bottom,12);Text("Local profiles").font(css550(13)).frame(height:16.5).foregroundColor(Color(hex:0x2c454a));Text("RADIOBRIDGE / 0.2.0").font(.system(size:9)).tracking(1).frame(height:10.5).foregroundColor(Color(hex:0x53696e)).padding(.top,31) }.padding(.horizontal,12).studioFrame("footer",measuring)
        }.padding(.horizontal,narrow ? 10:17).padding(.top,narrow ? 25:29).padding(.bottom,narrow ? 25:29).padding(.trailing,1).frame(width:narrow ? 178:214).background(Ink.sidebar).overlay(alignment:.trailing) { Rectangle().fill(Color(hex:0x9fadb2)).frame(width:1) }
    }
    func nav(_ title:String,_ icon:String,width:CGFloat,active:Bool=false,action:@escaping()->Void)->some View {
        let font=cssTypeface(13,weight:500),textBasis=(title as NSString).size(withAttributes:[.font:font]).width
        // CSS flex-shrink:1 distributes a deficit across each item's full max-content basis.
        let basis:CGFloat=18+textBasis+(active ? 5:0),available=max(0,width-24-11*(active ? 2:1)),scale=min(1,available/basis)
        return StudioAction(title,fill:true,action:action) { HStack(spacing:11) {
            StudioIcon(kind:icon,size:18*scale).frame(height:20)
            Text(title).font(Font(font)).fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)
            if active { Circle().fill(Ink.teal).frame(width:5*scale,height:5) }
        }.padding(.horizontal,12).padding(.vertical,13).contentShape(Rectangle()) }.buttonStyle(PlainActionStyle(color:active ? Color(hex:0x203e40):Color(hex:0x3e565e))).background(active ? Color(hex:0xa7bbba):.clear).cornerRadius(5).studioFrame("nav."+title,measuring).padding(.vertical,4)
    }
    func header(narrow:Bool)->some View { HStack(spacing:0) { Text("INPUT STUDIO").font(.system(size:10)).tracking(1).foregroundColor(Color(hex:0x405a62));Spacer();HStack(spacing:7) { Circle().fill(s.frame.armed ? Color(hex:0x2e684d):Color(hex:0x597078)).frame(width:5,height:5);Text(s.frame.armed ? "OUTPUT ACTIVE":"OUTPUT STOPPED").font(.system(size:10)).tracking(0.8) }.foregroundColor(Color(hex:0x455c64));if !narrow { Text("macOS · Apple Silicon").font(.system(size:11)).foregroundColor(Color(hex:0x4c626a)).padding(.leading,20) } }.padding(.horizontal,narrow ? 22:32).frame(height:66).overlay(alignment:.bottom) { Rectangle().fill(Color(hex:0xa7b6ba)).frame(height:1) } }
    @ViewBuilder func page(narrow:Bool,wide:Bool,width:CGFloat)->some View {
        VStack(spacing:0) {
            HStack { VStack(alignment:.leading,spacing:9) { Text("USB CONTROLLER MAPPING").font(Font(cssTypeface(10,weight:600))).tracking(1.25).frame(height:11.5).foregroundColor(Ink.teal).studioFrame("eyebrow",measuring);Text("RadioMaster input mapper").font(Font(cssTypeface(narrow ? 26:29,weight:600))).tracking(-0.8).frame(height:narrow ? 30.5:34).studioFrame("title",measuring).padding(.bottom,8) };Spacer(minLength:16);StudioAction(s.saving ? "Saving…":s.dirty ? "Save changes":"Save profile",action:s.save) { HStack(spacing:8) { StudioIcon(kind:"save",size:15);Text(s.saving ? "Saving…":s.dirty ? "Save changes":"Save profile") } }.buttonStyle(StudioButton()).disabled(s.saving || !s.storageReady) }.studioFrame("titleRow",measuring).padding(.bottom,16)
            HStack(spacing:7) { StudioIcon(kind:"pulse",size:14);Text(s.service=="starting" ? "Connecting to local input service…":s.service=="stopped" ? "Local input service stopped. Reopen RadioBridge to reconnect.":"Local input service ready").font(.system(size:11));Spacer() }.foregroundColor(Color(hex:0x49676a)).frame(height:30).studioFrame("service",measuring).padding(.bottom,13)
            if !s.error.isEmpty || !s.notice.isEmpty { message }
            if !s.storageReady { HStack { Text("Configuration could not be loaded. Original data is preserved.").font(.system(size:12));Spacer();StudioAction("Retry load") { s.load();s.configure() }.buttonStyle(StudioButton(compact:true)) }.padding(14).background(Color(hex:0xecd7cf)).cornerRadius(5).padding(.bottom,18) }
            if s.help { help }
            connection(narrow:narrow).studioFrame("connection",measuring).id("inputs").padding(.bottom,22)
            if s.simulation { HStack(spacing:10) { Text("◉");Text("Simulation · no system output").font(.system(size:12)).lineSpacing(CSSLineBox.leading(12,18)).padding(.vertical,CSSLineBox.leading(12,18)/2);Spacer() }.frame(minHeight:18).foregroundColor(Color(hex:0x395f4d)).padding(.horizontal,17).padding(.vertical,12).padding(1).background(Color(hex:0xd2e0d7)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color(hex:0x8ea895),style:StrokeStyle(lineWidth:1,dash:[4]))).cornerRadius(5).padding(.top,-8).padding(.bottom,22) }
            if narrow { VStack(spacing:14) { liveInputs(narrow:true).studioFrame("live",measuring);output(narrow:true).studioFrame("output",measuring) }.padding(.bottom,22) } else { HStack(alignment:.top,spacing:20) { liveInputs(narrow:false).studioFrame("live",measuring).frame(maxWidth:.infinity);output(narrow:false).studioFrame("output",measuring).frame(width:((min(1530,width)-(wide ? 96:64)-20)/2.18)) }.padding(.bottom,22) }
            mappings(width:min(1530,width)-(narrow ? 44:wide ? 96:64),narrow:narrow).id("mappings").padding(.bottom,22)
            activation
            HStack { Text("USB HID → YOUR MAPPINGS → YOUR APPS");Spacer();Text("Local profiles  ·  Manual startup") }.font(.system(size:9)).tracking(0.8).foregroundColor(Color(hex:0x4d666e)).padding(.top,22)
        }
    }
    var message:some View { HStack { Text(s.error.isEmpty ? s.notice:s.error).font(.system(size:12)).lineSpacing(CSSLineBox.leading(12,19.2)).padding(.vertical,CSSLineBox.leading(12,19.2)/2);Spacer();StudioAction("×",accessibilityTitle:"Dismiss message") { s.error="";s.notice="" }.buttonStyle(PlainActionStyle()).font(.system(size:20)).accessibilityLabel("Dismiss message") }.frame(minHeight:33).foregroundColor(s.error.isEmpty ? Color(hex:0x2b5140):Color(hex:0x743c2d)).padding(.horizontal,16).padding(.vertical,12).padding(1).background(s.error.isEmpty ? Color(hex:0xd0e2d5):Color(hex:0xecd7cf)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(s.error.isEmpty ? Color(hex:0x91ac98):Color(hex:0xbd8f7a))).cornerRadius(5).padding(.bottom,18) }
    var help:some View { Panel(fill:Color(hex:0xdce5e4)) {
        VStack(alignment:.leading,spacing:0) {
            Text("Setup").font(Font(cssTypeface(18,weight:500))).foregroundColor(Color(hex:0x2c484f)).frame(height:29.7).studioFrame("help.title",measuring).padding(.bottom,14.94)
            VStack(alignment:.leading,spacing:0) {
                setupLine(1,Text("Connect the radio’s USB data port. Select ")+Text("USB Joystick (HID)").bold()+Text("."))
                setupLine(2,Text("Select the radio. Your EdgeTX model determines channel assignments."))
                setupLine(3,Text("Add mappings or a preset. Use Learn to identify inputs."))
                setupLine(4,Text("Keyboard/mouse output needs Accessibility access. Input Monitoring may also be required."))
            }.studioFrame("help.list",measuring).padding(.bottom,13)
            (Text("Preview:").bold()+Text(" FRC mode shows mapped values without sending inputs. Virtual gamepad output requires platform support.")).font(.system(size:13)).lineSpacing(CSSLineBox.leading(13,21.45)).padding(.vertical,(CSSLineBox.leading(13,21.45))/2).frame(maxWidth:900,alignment:.leading).studioFrame("help.preview",measuring).padding(.bottom,13)
            HStack(spacing:10) { StudioAction("Accessibility settings ↗") { s.settings("accessibility") }.buttonStyle(StudioButton(lineHeight:19.8));StudioAction("Input Monitoring ↗") { s.settings("input") }.buttonStyle(StudioButton(lineHeight:19.8)) }
        }.foregroundColor(Color(hex:0x415e66)).frame(maxWidth:.infinity,alignment:.leading).padding(20)
    }.studioFrame("help",measuring).padding(.bottom,20) }
    // Decimal outside markers include their period/space suffix and tabular digits in the40pt list indent.
    func setupLine(_ n:Int,_ text:Text)->some View { HStack(alignment:.firstTextBaseline,spacing:0) { Text("\(n). ").monospacedDigit().frame(width:40,alignment:.trailing);text.frame(maxWidth:.infinity,alignment:.leading) }.font(.system(size:13)).lineSpacing(CSSLineBox.leading(13,21.45)).frame(minHeight:21.45).padding(.vertical,4).studioFrame("help.item"+String(n),measuring) }
    func connection(narrow:Bool)->some View { Panel { HStack(spacing:18) {
        StudioIcon(kind:"radio",size:29).foregroundColor(Ink.teal).frame(width:54,height:58).background(Color(hex:0xc1d1cb)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color(hex:0x8ca89c))).cornerRadius(5)
        VStack(alignment:.leading,spacing:5) { Text("INPUT DEVICE").font(Font(cssTypeface(10,weight:600))).tracking(1).frame(height:11.5).offset(y:4).foregroundColor(Color(hex:0x4d646c)); StudioSelect(label:"Input device",value:s.simulation ? "simulation":s.selected,options:[("","Select a USB joystick")]+s.frame.devices.map{($0.id,$0.name)}+[("simulation","Simulation · no system output")],large:true) { value in if value=="simulation" { s.setSimulation(true) } else { s.selected=value;s.setSimulation(false) } };HStack(spacing:7) { Circle().fill(s.frame.connected ? Color(hex:0x2e654b):Color(hex:0x895f2d)).frame(width:5,height:5);Text(s.simulation ? "Simulated signal":s.frame.connected ? "USB HID connected":"Waiting for USB joystick");Text("·").padding(.horizontal,4);Text("\(s.axes.count) axes");Text("/").padding(.horizontal,4);Text("\(s.buttons.count) buttons") }.font(.system(size:11)).frame(height:13).foregroundColor(Color(hex:0x456069)) }.frame(maxWidth:.infinity,alignment:.leading)
        StudioAction(s.simulation ? "Exit simulation":"Simulation") { s.setSimulation(!s.simulation) }.buttonStyle(StudioButton(selected:s.simulation)).accessibilityIdentifier("simulation")
        // The CSS text advance includes trailing letter spacing; its border also occupies one point.
        if !narrow { VStack(alignment:.trailing,spacing:6) { SignalBars().frame(width:90.9609375,height:28);Text(s.simulation ? "DEMO SIGNAL":s.frame.connected ? "INPUT READY":"NO SIGNAL").font(.system(size:9)).tracking(0.9).frame(height:10.5).foregroundColor(Color(hex:0x3f6250)) }.foregroundColor(Color(hex:0x426e59)).padding(.leading,26).overlay(alignment:.leading) { Rectangle().fill(Color(hex:0xa8b9bd)).frame(width:1) } }
    }.padding(.horizontal,23).padding(.vertical,20).background(Color(hex:0xd8e2e1)) } }
    func liveInputs(narrow:Bool)->some View { Panel { SectionTitle(index:"01",title:"Live inputs",compact:narrow) { SmallLabel(text:"RAW CHANNELS") }
        if s.channels.isEmpty { VStack(spacing:14) { StudioIcon(kind:"radio").foregroundColor(Ink.teal);Text("Connect a radio or select Simulation.").font(.system(size:12)).frame(height:14.4).foregroundColor(Color(hex:0x536c74)) }.frame(maxWidth:.infinity).padding(25).padding(.top,23).padding(.bottom,3) }
        else { LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:22),count:narrow ? 4:2),spacing:22) { ForEach(s.showAll ? s.axes:Array(s.axes.prefix(4))) { c in axis(c,index:(s.axes.firstIndex(where:{$0.id==c.id}) ?? 0)+1) } }.padding(.horizontal,22).padding(.top,4).padding(.bottom,19) }
        if s.axes.count>4 { HStack { StudioAction(s.showAll ? "Show primary axes ↑":"Show all \(s.axes.count) axes ↓") { s.showAll.toggle() }.buttonStyle(LinkButton());Spacer() }.padding(.horizontal,22).padding(.bottom,17) }
        if !s.buttons.isEmpty { VStack(alignment:.leading,spacing:12) { SmallLabel(text:"BUTTONS & SWITCHES");LazyVGrid(columns:[GridItem(.adaptive(minimum:27,maximum:27),spacing:5)],alignment:.leading,spacing:5) { ForEach(Array(s.buttons.enumerated()),id:\.element.id) { i,c in Text(String(format:"%02d",i+1)).font(.system(size:10,design:.monospaced)).frame(width:27,height:27).foregroundColor(c.value>c.min ? Color(hex:0xf1f7f3):Color(hex:0x48616a)).background(c.value>c.min ? Ink.teal:Color(hex:0xd3ddde)).overlay(RoundedRectangle(cornerRadius:3).strokeBorder(c.value>c.min ? Ink.teal:Color(hex:0xa2b5b9))).cornerRadius(3).help("\(c.name) · \(c.id)") } } }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,22).padding(.vertical,18).overlay(alignment:.top) { Rectangle().fill(Color(hex:0xafbec1)).frame(height:1) } }
        HStack(spacing:8) { VStack(alignment:.leading,spacing:5) { Text(s.calibrating ? "Sweep fully, then center sticks":"Axis calibration").font(css550(12)).foregroundColor(Color(hex:0x314e53)).frame(minHeight:16.5);Text(s.calibrating ? "Return to center before finishing.":"Sweep mapped axes, then return to center.").font(.system(size:narrow ? 10:11)).frame(minHeight:narrow ? 15:16.5).foregroundColor(Color(hex:0x4c6770)) };Spacer(minLength:0);StudioAction(s.calibrating ? "Finish calibration":"Calibrate",action:s.calibrate).buttonStyle(StudioButton(compact:true)).disabled(s.axes.isEmpty || s.profile.mappings.isEmpty) }.padding(.horizontal,narrow ? 16:20).padding(.vertical,17).padding(.top,1).background(Color(hex:0xd3dfde)).overlay(alignment:.top) { Rectangle().fill(Color(hex:0xaabbbd)).frame(height:1) }
    } }
    func axis(_ c:Channel,index:Int)->some View { VStack(spacing:0) {
        HStack(alignment:.firstTextBaseline,spacing:5) { Text("AXIS \(index)").font(.system(size:10)).foregroundColor(Color(hex:0x506974));Text(c.name).font(Font(cssTypeface(12,weight:600))).foregroundColor(Color(hex:0x29434a)).lineLimit(1);Spacer(minLength:0);Text(String(format:"%.0f",c.value)).font(.system(size:12,weight:.medium,design:.monospaced)).foregroundColor(Ink.teal) }.padding(.bottom,13)
        GeometryReader { g in let percent=clamp((c.value-c.min)/(c.max-c.min),0,1);ZStack(alignment:.leading) { Capsule().fill(Color(hex:0xb7c6c8)).frame(height:6);Capsule().fill(Color(hex:0x8aa9a1)).frame(width:g.size.width*percent,height:6);Rectangle().fill(Color(hex:0x536f72)).frame(width:1,height:11).offset(x:g.size.width/2);RoundedRectangle(cornerRadius:2).fill(Ink.teal).frame(width:5,height:11).offset(x:g.size.width*percent-2.5) } }.frame(height:11)
        HStack { Text(String(format:"%g",c.min));Spacer();Text(String(format:"%g",c.max)) }.font(.system(size:10,design:.monospaced)).foregroundColor(Color(hex:0x576d76)).padding(.top,5)
    }.accessibilityElement(children:.combine) }
    func output(narrow:Bool)->some View { Panel {
        SectionTitle(index:"02",title:"Output preview",compact:narrow) { Text("PREVIEW").font(.system(size:9)).tracking(1).frame(height:10.5).foregroundColor(Color(hex:0x496770)).padding(.horizontal,7).padding(.vertical,5).background(Color(hex:0xd6e1df)).overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Color(hex:0xa3b8bb))).cornerRadius(4) }
        HStack(spacing:0) { ForEach([("frc","FRC preview"),("keyboard","Keyboard & mouse"),("gamepad","Gamepad")],id:\.0) { key,title in StudioAction(title,fill:true,action:{s.setMode(key)}) { Text(title).font(Font(cssTypeface(12,weight:s.mode==key ? 600:400))).foregroundColor(s.mode==key ? Ink.teal:Color(hex:0x405c65)).frame(maxWidth:.infinity).frame(height:14).padding(.vertical,9).padding(.horizontal,7).background(s.mode==key ? Color(hex:0xeaf0eb):.clear).cornerRadius(3) }.buttonStyle(PlainActionStyle()) } }.padding(4).background(Color(hex:0xc5d2d2)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color(hex:0xa0b3b7))).cornerRadius(5).padding(.horizontal,20)
        if s.mode=="frc" { frc } else if s.mode=="keyboard" { keyboard } else { gamepad }
        HStack(spacing:7) { Circle().fill(s.mode=="frc" || s.mode=="keyboard" && s.frame.permission || s.mode=="gamepad" && s.frame.virtualAvailable ? Color(hex:0x2e654b):Color(hex:0x895f2d)).frame(width:5,height:5);Text(s.mode=="frc" ? "Preview only · nothing sent to the robot":s.mode=="keyboard" ? s.frame.permission ? "Accessibility access granted":"Accessibility permission required for output":s.frame.virtualAvailable ? "Virtual HID available · game support varies":s.frame.virtualError=="Not probed" ? "Virtual HID capability has not been checked":"Virtual HID unavailable on this Mac").font(.system(size:11)).foregroundColor(Color(hex:0x4a6269)).frame(maxWidth:.infinity,alignment:.leading);if s.mode=="gamepad" { StudioAction("Probe") { s.worker.command("probe") }.buttonStyle(LinkButton()) } else if s.mode=="keyboard" && !s.frame.permission { StudioAction("Set up ↗") { s.worker.command("permission");s.settings("accessibility") }.buttonStyle(LinkButton()) } }.padding(.horizontal,20).frame(minHeight:narrow ? 60:72).background(Color(hex:0xd3dfde)).overlay(alignment:.top) { Rectangle().fill(Color(hex:0xaabbbd)).frame(height:1) }
    } }
    func source(_ target:String)->String { guard let m=s.profile.mappings.first(where:{$0.target==target}) else { return "Unmapped" }; guard let c=s.channels.first(where:{$0.id==m.source}) else { return "Source disconnected" }; return "\(c.name) · raw \(String(format:"%g",c.value))" }
    var frc:some View { let state=frcSnapshot(s.frame.preview);return VStack(spacing:0) {
        Text("WPILib XboxController").font(Font(cssTypeface(12,weight:600))).foregroundColor(Color(hex:0x29464d)).frame(maxWidth:.infinity,alignment:.leading).frame(height:16.5)
        HStack(spacing:16) { Text("AXIS").frame(width:22,alignment:.leading);Text("ROBOT CODE READS").frame(maxWidth:.infinity,alignment:.leading);Text("VALUE").frame(width:56,alignment:.trailing) }.font(Font(cssTypeface(8,weight:500))).tracking(0.6).foregroundColor(Color(hex:0x47636d)).padding(8).frame(height:26).background(Color(hex:0xcfdbdc)).studioFrame("frc.header",measuring)
        ForEach(state.axes,id:\.index) { a in HStack(alignment:.center,spacing:16) { Text("\(a.index)").font(.system(size:11)).frame(width:22,alignment:.leading);VStack(alignment:.leading,spacing:4) { Text(a.method).font(.system(size:10,design:.monospaced));Text(source(a.target)).font(.system(size:9)).foregroundColor(Color(hex:0x526e76)) }.frame(maxWidth:.infinity,alignment:.leading);VStack(alignment:.trailing,spacing:4) { Text(String(format:"%.3f",a.value)).font(.system(size:13,weight:.semibold,design:.monospaced)).foregroundColor(Ink.teal);Text("\(Int(a.min)) to \(Int(a.max))").font(.system(size:9)).foregroundColor(Color(hex:0x526e76)) }.frame(width:56,alignment:.trailing) }.padding(.horizontal,8).padding(.vertical,7.75).overlay(alignment:.top) { Rectangle().fill(Color(hex:0xb5c6c9)).frame(height:1) }.studioFrame("frc.row"+String(a.index),measuring) }
        VStack(alignment:.leading,spacing:10) { Text("BUTTONS · 1–10").font(.system(size:9)).tracking(0.5).foregroundColor(Color(hex:0x526a74)).frame(maxWidth:.infinity,alignment:.leading).frame(height:10.5).studioFrame("frc.buttonLabel",measuring);LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:5),spacing:6) { ForEach(state.buttons,id:\.index) { b in VStack(spacing:4) { HStack(spacing:5) { Text("\(b.index)").font(.system(size:8));Text(b.target).font(.system(size:10)) };Text(b.pressed ? "true":"false").font(.system(size:9)) }.frame(maxWidth:.infinity).padding(.vertical,7).foregroundColor(b.pressed ? Color(hex:0xeef5ef):Color(hex:0x37575c)).background(b.pressed ? Ink.teal:Color(hex:0xd3dfdf)).overlay(RoundedRectangle(cornerRadius:3).strokeBorder(Color(hex:0xa7bbbd))).cornerRadius(3).studioFrame("frc.button"+String(b.index),measuring).help("\(b.method) · \(source(b.target))") } } }.padding(.top,17).padding(.bottom,12).studioFrame("frc.buttons",measuring)
        HStack { Text("getPOV()").font(.system(size:11,design:.monospaced));Spacer();Text(state.pov == -1 ? "-1 · released":"\(state.pov)°").font(.system(size:11,weight:.semibold)) }.padding(.vertical,12).overlay(alignment:.top) { Rectangle().fill(Color(hex:0xa7bbbd)).frame(height:1) }.studioFrame("frc.pov",measuring)
        Text("Driver Station compatibility is unverified.").font(.system(size:10)).frame(height:16).foregroundColor(Color(hex:0x4b6670)).frame(maxWidth:.infinity,alignment:.leading).studioFrame("frc.disclaimer",measuring)
    }.padding(.horizontal,20).padding(.top,14).padding(.bottom,18).studioFrame("frc",measuring) }
    func keycap(_ key:String,_ title:String?=nil)->some View { let down=s.frame.preview.keys.contains(key);return Text(title ?? key).font(.system(size:title==nil ? 12:9,design:.monospaced)).tracking(title==nil ? 0:1.5).frame(width:title==nil ? 36:114,height:title==nil ? 36:27).foregroundColor(down ? Color(hex:0xf4f7f2):Color(hex:0x3d5960)).background(down ? Ink.teal:Color(hex:0xdce5e5)).overlay(alignment:.bottom) { Rectangle().fill(down ? Ink.teal:Color(hex:0x9bafb3)).frame(height:3) }.overlay(RoundedRectangle(cornerRadius:4).strokeBorder(down ? Ink.teal:Color(hex:0xa4b8bc))).cornerRadius(4).padding(3) }
    var keyboard:some View { VStack(spacing:0) { keycap("W");HStack(spacing:0) { keycap("A");keycap("S");keycap("D") };keycap("Space","SPACE");Text(s.frame.preview.keys.isEmpty ? "Mapped keys":"Active: "+s.frame.preview.keys.joined(separator:" + ")).font(.system(size:11)).foregroundColor(Color(hex:0x526b74)).padding(.vertical,16);HStack(spacing:12) { mouseValue("Mouse X",s.frame.preview.mouseX);mouseValue("Mouse Y",s.frame.preview.mouseY);Text("Left click").foregroundColor(s.frame.preview.mouseButtons.contains(0) ? Ink.teal:Ink.muted);Text("Right click").foregroundColor(s.frame.preview.mouseButtons.contains(1) ? Ink.teal:Ink.muted) }.font(.system(size:10)).foregroundColor(Color(hex:0x4f6971)) }.frame(maxWidth:.infinity).padding(.horizontal,22).padding(.top,24).padding(.bottom,18) }
    func mouseValue(_ title:String,_ value:Double)->some View { HStack(spacing:4) { Text(title);Text(String(format:"%.2f",value)).font(.system(size:11,design:.monospaced)).foregroundColor(Ink.teal) } }
    var gamepad:some View { VStack(spacing:0) {
        HStack(spacing:22) {
            ForEach(["L","R"],id:\.self) { side in
                Circle().fill(Color(hex:0xcadad2)).overlay(Circle().strokeBorder(Color(hex:0x94b0a0))).overlay {
                    Circle().fill(Color(hex:0x719c85)).overlay(Circle().strokeBorder(Ink.teal,lineWidth:2)).frame(width:23,height:23).offset(x:(s.frame.preview.axes[side+"X"] ?? 0)*25,y:(s.frame.preview.axes[side+"Y"] ?? 0)*25)
                }.frame(width:65,height:65).overlay(alignment:.top) {
                    Text(side=="L" ? "LEFT STICK":"RIGHT STICK").font(.system(size:8)).tracking(1).foregroundColor(Color(hex:0x426454)).fixedSize().offset(y:76)
                }
            }
            VStack(spacing:2) { face("Y");HStack(spacing:2) { face("X");Color.clear.frame(width:22,height:22);face("B") };face("A") }
        }.padding(.bottom,32)
        HStack(spacing:25) { ForEach(["LT","RT"],id:\.self) { k in HStack(spacing:6) { Text(k).font(.system(size:10));TriggerTrack(value:((s.frame.preview.axes[k] ?? -1)+1)/2) } } }
        Text("Xbox-style layout · generic HID output").font(.system(size:11)).foregroundColor(Color(hex:0x526b74)).padding(.top,16).padding(.bottom,7)
        Text("Buttons: "+(s.frame.preview.buttons.isEmpty ? "none":s.frame.preview.buttons.joined(separator:", "))).font(.system(size:10)).foregroundColor(Color(hex:0x476959))
    }.frame(maxWidth:.infinity).padding(.horizontal,20).padding(.top,27).padding(.bottom,22) }
    func face(_ key:String)->some View { Text(key).font(.system(size:10)).frame(width:22,height:22).foregroundColor(s.frame.preview.buttons.contains(key) ? Color(hex:0xf5f8f2):Ink.teal).background(s.frame.preview.buttons.contains(key) ? Ink.teal:.clear).clipShape(Circle()).overlay(Circle().strokeBorder(Color(hex:0x8bab9b))) }
    func mappings(width:CGFloat,narrow:Bool)->some View { Panel {
        HStack(spacing:10) { Text("03").font(.system(size:11)).foregroundColor(Color(hex:0x536d76));Text("Mappings").font(Font(cssTypeface(16,weight:600))).foregroundColor(Color(hex:0x29434a));if !narrow { Text("\(s.profile.mappings.count) mappings").font(.system(size:10)).foregroundColor(Color(hex:0x3c5d55)).padding(.horizontal,7).padding(.vertical,4).background(Color(hex:0xd0dfd6)).cornerRadius(3) };Spacer(minLength:5);StudioAction("Use \(s.mode=="frc" ? "FRC Xbox":s.mode=="keyboard" ? "WASD + mouse":"gamepad") preset",action:s.usePreset).buttonStyle(StudioButton(compact:true)).disabled(s.channels.isEmpty);StudioAction("+ Add mapping") { if let c=s.channels.first { s.change{$0.mappings.append(Mapping(source:c.id))} } }.buttonStyle(StudioButton(primary:true,compact:true)).disabled(s.channels.isEmpty) }.padding(.horizontal,narrow ? 16:21).padding(.vertical,narrow ? 17:20)
        if s.profile.mappings.isEmpty { VStack(spacing:0) { StudioIcon(kind:"map").frame(width:41,height:41).foregroundColor(Ink.teal).background(Color(hex:0xceded5)).cornerRadius(7).padding(.bottom,14);Text("No mappings yet").font(css550(14)).foregroundColor(Color(hex:0x304c51)).padding(.bottom,8);Text("Add a mapping or use a preset.").font(.system(size:12)).foregroundColor(Color(hex:0x536c74)) }.frame(maxWidth:.infinity).padding(.top,30).padding(.bottom,36) }
        else { let tableWidth=max(780,width-2);let columns=MappingColumns(width:tableWidth,channels:s.channels,profile:s.profile,learning:s.learning != nil,narrow:narrow)
            ScrollView(.horizontal) { VStack(spacing:0) { HStack(spacing:0) { columnTitle("RADIO INPUT",width:columns.source,first:true);Color.clear.frame(width:30);columnTitle("OUTPUT CONTROL",width:columns.target);columnTitle("FEEL & ACTIVATION",width:columns.feel);Color.clear.frame(width:columns.remove) }.frame(height:36).font(Font(cssTypeface(9,weight:500))).tracking(0.9).foregroundColor(Color(hex:0x47636d)).background(Color(hex:0xcfdbdc));ForEach(s.profile.mappings) { mapping in MappingRow(s:s,m:mapping,columns:columns) } }.frame(width:tableWidth) } }
        HStack(spacing:13) { Text("PROFILE").font(.system(size:10)).tracking(1).foregroundColor(Color(hex:0x4e6871));StudioInput(label:"Profile name",value:Binding(get:{s.profile.name},set:{v in s.change{$0.name=v}}),maximumUTF16:80).frame(width:narrow ? 170:230).accessibilityLabel("Profile name");Spacer();StudioAction("Import profile",action:s.pickImport).buttonStyle(LinkButton());Text("/").foregroundColor(Color(hex:0x657d84));StudioAction("Export profile",action:s.export).buttonStyle(LinkButton()) }.padding(.horizontal,21).padding(.vertical,14).background(Color(hex:0xd4dfdf)).overlay(alignment:.top) { Rectangle().fill(Color(hex:0xaabbbf)).frame(height:1) }
    } }
    func columnTitle(_ title:String,width:CGFloat,first:Bool=false)->some View { Text(title).frame(maxWidth:.infinity,alignment:.leading).padding(.leading,first ? 22:15).frame(width:width) }
    var activation:some View { HStack(spacing:15) { Circle().fill(s.frame.armed ? Color(hex:0x245c3b):Color(hex:0x587c65)).frame(width:8,height:8);VStack(alignment:.leading,spacing:6) { Text(s.mode=="frc" ? "FRC translation preview":s.frame.armed ? "Output is active":s.simulation ? "Simulation only. Output is disabled.":"Output is stopped.").font(css550(14));Text(s.mode=="frc" ? "Move a stick or switch to inspect its mapped value.":s.frame.armed ? "Stop before editing. Emergency stop: ⌘ ⇧ Esc":s.simulation ? "Select a radio to enable output.":"Focused app receives input. Stop: ⌘ ⇧ Esc").font(.system(size:11)).foregroundColor(Color(hex:0x3d5d50)) };Spacer();StudioAction(s.mode=="frc" ? "Read-only preview":s.frame.armed ? "■ Stop output":"▶ Start output") { s.worker.command(s.frame.armed ? "stop":"arm") }.buttonStyle(StudioButton(primary:!s.frame.armed,danger:s.frame.armed)).disabled(!s.frame.armed && !s.canStart) }.foregroundColor(Color(hex:0x2b4c40)).padding(.horizontal,23).padding(.vertical,21).background(Color(hex:0xb9cdc3)).overlay(RoundedRectangle(cornerRadius:6).strokeBorder(Color(hex:0x8ba697))).cornerRadius(6) }
}

let targetLabels:[String:String] = ["none":"Unmapped","key":"Keyboard key","mouseX":"Mouse · horizontal","mouseY":"Mouse · vertical","mouseLeft":"Mouse · left click","mouseRight":"Mouse · right click","LX":"Left stick · X","LY":"Left stick · Y","RX":"Right stick · X","RY":"Right stick · Y","LT":"Left trigger","RT":"Right trigger","LB":"Left bumper","RB":"Right bumper","Back":"View / Back","Start":"Menu / Start","LS":"Left stick press","RS":"Right stick press","Up":"D-pad up","Down":"D-pad down","Left":"D-pad left","Right":"D-pad right"]
struct MappingRow:View {
    @ObservedObject var s:Studio; var m:Mapping;var columns:MappingColumns
    var disabled:Bool { s.frame.armed || s.calibrating }
    var channel:Channel? { s.channels.first{$0.id==m.source} }
    var digital:Bool { ["key","mouseLeft","mouseRight"].contains(m.target) || gameButtons.contains(m.target) }
    func number(_ label:String,_ value:Double,range:ClosedRange<Double>,scale:Double=1)->some View {
        StudioInput(label:label,value:Binding(get:{numberText(value,scale:scale)},set:{v in if let n=Double(v),n.isFinite { let clipped=clamp(n/scale,range.lowerBound,range.upperBound);s.update(m.id) { if label=="Dead zone" {$0.deadzone=clipped} else if label=="Activation threshold" {$0.threshold=clipped} else {$0.curve=clipped} } } }),fontSize:11,ringOutset:4,numeric:NumericInput(range:range.lowerBound*scale...range.upperBound*scale,step:scale==100 ? 1:0.1)).padding(4).frame(width:42,height:27).background(Color(hex:0xeaf0ef)).overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Color(hex:0x9bb0b7))).cornerRadius(4).disabled(disabled).accessibilityLabel(label)
    }
    var base:Int { 1000+(s.profile.mappings.firstIndex(where:{$0.id==m.id}) ?? 0)*100 }
    var body:some View { HStack(spacing:0) {
        VStack(spacing:8) { HStack(spacing:6) { StudioSelect(label:"Mapping input",value:m.source,options:(channel==nil ? [(m.source,"Disconnected · "+m.source)]:[])+s.channels.map{($0.id,"\($0.name) (\($0.id))")}) { value in s.update(m.id){$0.source=value;$0.calibration=nil} }.frame(width:min(195,max(0,columns.source-22-columns.pad-6-columns.learn))).environment(\.radioFocusOrder,base).disabled(disabled);StudioAction(s.learning==m.id ? "Move input…":"Learn") { s.learn(m.id) }.buttonStyle(LearnStyle(listening:s.learning==m.id)).frame(width:columns.learn).environment(\.radioFocusOrder,base+1).disabled(disabled);Spacer(minLength:0) };GeometryReader { g in Rectangle().fill(Color(hex:0xbccfd1)).overlay(alignment:.leading) { Rectangle().fill(Color(hex:0x5a8270)).frame(width:g.size.width*((channel.map{normalize($0,m)} ?? 0)+1)/2) } }.frame(height:3) }.padding(.leading,22).padding(.trailing,columns.pad).frame(width:columns.source)
        Text("→").font(.system(size:18)).foregroundColor(Color(hex:0x557e65)).frame(width:30,alignment:.leading)
        VStack(alignment:.leading,spacing:5) { HStack(spacing:6) { StudioSelect(label:"Output control",value:m.target,options:targets.map{($0,targetLabels[$0] ?? $0)}) { value in s.update(m.id){$0.target=value} }.frame(width:min(180,(columns.target-2*columns.pad-(m.target=="key" ? 6:0))/(m.target=="key" ? 2:1))).environment(\.radioFocusOrder,base+2).disabled(disabled);if m.target=="key" { StudioSelect(label:"Keyboard key",value:m.key,options:keyCodes.keys.sorted().map{($0,$0)}) { value in s.update(m.id){$0.key=value} }.frame(width:min(180,(columns.target-2*columns.pad-6)/2)).environment(\.radioFocusOrder,base+3).disabled(disabled) };Spacer(minLength:0) };if m.calibration != nil { HStack { Text("✓ Calibrated").font(.system(size:10));StudioAction("Reset") { s.update(m.id){$0.calibration=nil} }.buttonStyle(LinkButton()).environment(\.radioFocusOrder,base+4) }.foregroundColor(Color(hex:0x2b6044)) } }.padding(.horizontal,columns.pad).frame(width:columns.target)
        VStack(alignment:.leading,spacing:6) { HStack(spacing:5) { Text("Dead zone");number("Dead zone",m.deadzone,range:0...0.95,scale:100).environment(\.radioFocusOrder,base+5);Text("%");FlatCheck(value:Binding(get:{m.invert},set:{v in s.update(m.id){$0.invert=v}})).frame(width:51,height:15).padding(.leading,6).environment(\.radioFocusOrder,base+6).disabled(disabled) };if digital { HStack(spacing:5) { StudioSelect(label:"Activation direction",value:m.direction,options:[("positive","Positive"),("negative","Negative"),("both","Either side")],compact:true) { v in s.update(m.id){$0.direction=v} }.frame(width:100).padding(.trailing,5).environment(\.radioFocusOrder,base+7).disabled(disabled);Text("at");number("Activation threshold",m.threshold,range:0.05...1,scale:100).environment(\.radioFocusOrder,base+8);Text("%") } } else { HStack(spacing:5) { Text("Curve");number("Curve",m.curve,range:0.2...5).environment(\.radioFocusOrder,base+7) } } }.font(.system(size:10)).foregroundColor(Color(hex:0x486770)).frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,columns.pad).frame(width:columns.feel)
        StudioAction("×",accessibilityTitle:"Remove mapping") { s.change{$0.mappings.removeAll{$0.id==m.id}} }.buttonStyle(PlainActionStyle(color:Color(hex:0x795f51))).font(.system(size:20)).frame(width:28,height:32).padding(.leading,columns.pad).frame(width:columns.remove,alignment:.leading).help("Remove mapping").accessibilityLabel("Remove mapping").environment(\.radioFocusOrder,base+9).disabled(disabled)
    }.padding(.vertical,15.5).overlay(alignment:.top) { Rectangle().fill(Color(hex:0xb5c6c9)).frame(height:1) } }
}
