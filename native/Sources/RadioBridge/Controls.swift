import SwiftUI
import AppKit
struct LearnStyle:PrimitiveButtonStyle {
    var listening:Bool
    @Environment(\.isEnabled) var enabled
    @Environment(\.actionTitle) var title;@Environment(\.actionFill) var fill
    func makeBody(configuration:Configuration)->some View { ActionBridge(bodyView:AnyView(configuration.label.font(.system(size:10)).foregroundColor(Ink.teal).padding(.horizontal,8).frame(minHeight:32).background(listening ? Color(hex:0xaccabb):Color(hex:0xc8dbd1)).overlay(RoundedRectangle(cornerRadius:3).strokeBorder(Color(hex:0x96afa2))).cornerRadius(3).opacity(enabled ? 1:0.4)),title:title,enabled:enabled,fill:fill,invoke:configuration.trigger) }
}
struct FlatCheck:NSViewRepresentable {
    @Binding var value:Bool
    @Environment(\.isEnabled) var enabled
    func makeCoordinator()->Coordinator { Coordinator() }
    func makeNSView(context:Context)->CheckButton { let b=CheckButton();b.setButtonType(.switch);b.title="Invert";b.target=context.coordinator;b.action=#selector(Coordinator.toggle(_:));b.setAccessibilityLabel("Invert");return b }
    func updateNSView(_ b:CheckButton,context:Context) { context.coordinator.parent=self;b.state=value ? .on:.off;b.isEnabled=enabled;b.radioOrder=context.environment.radioFocusOrder ?? 19000;b.needsDisplay=true }
    final class Coordinator:NSObject { var parent:FlatCheck?;@objc func toggle(_ sender:NSButton) { parent?.value=sender.state == .on } }
}
final class CheckButton:NSButton,RadioOrderedControl {
    var radioOrder=0
    override var acceptsFirstResponder:Bool { isEnabled }
    override var wantsDefaultClipping:Bool { false }
    override var intrinsicContentSize:NSSize { NSSize(width:51,height:15) }
    override func draw(_ dirtyRect:NSRect) {
        let alpha:CGFloat=isEnabled ? 1:0.4;let box=NSRect(x:0.5,y:(bounds.height-13)/2+0.5,width:12,height:12),path=NSBezierPath(roundedRect:box,xRadius:2,yRadius:2)
        (state == .on ? NSColor(srgbRed:49/255,green:94/255,blue:96/255,alpha:alpha):NSColor.white.withAlphaComponent(alpha)).setFill();path.fill();NSColor(srgbRed:118/255,green:118/255,blue:118/255,alpha:alpha).setStroke();path.lineWidth=1;path.stroke()
        if state == .on { let p=NSBezierPath();p.move(to:NSPoint(x:3,y:box.midY));p.line(to:NSPoint(x:6,y:box.minY+3));p.line(to:NSPoint(x:11,y:box.maxY-3));NSColor.white.withAlphaComponent(alpha).setStroke();p.lineWidth=1.5;p.stroke() }
        let attrs:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:10),.foregroundColor:NSColor(srgbRed:72/255,green:103/255,blue:112/255,alpha:alpha)];let text="Invert" as NSString;let size=text.size(withAttributes:attrs);text.draw(at:NSPoint(x:19,y:(bounds.height-size.height)/2),withAttributes:attrs)
        if window?.firstResponder === self { NSColor(Ink.teal).setStroke();let p=NSBezierPath(roundedRect:box.insetBy(dx:-4,dy:-4),xRadius:2,yRadius:2);p.lineWidth=2;p.stroke() }
    }
}
final class SelectButton:NSButton,RadioOrderedControl {
    var radioOrder=0
    override var acceptsFirstResponder:Bool { isEnabled }
    override var wantsDefaultClipping:Bool { false }
    override func becomeFirstResponder()->Bool { let result=super.becomeFirstResponder();needsDisplay=true;return result }
    override func resignFirstResponder()->Bool { needsDisplay=true;return super.resignFirstResponder() }
    override func keyDown(with event:NSEvent) { if [36,49,76].contains(event.keyCode) { performClick(nil) } else { super.keyDown(with:event) } }
    override func draw(_ dirtyRect:NSRect) { if window?.firstResponder === self { NSColor(Ink.teal).setStroke();let p=NSBezierPath(roundedRect:bounds.insetBy(dx:-3,dy:-3),xRadius:5,yRadius:5);p.lineWidth=2;p.stroke() } }
}
