import SwiftUI
import AppKit

private struct RadioFocusOrderKey:EnvironmentKey { static let defaultValue:Int?=nil }
extension EnvironmentValues { var radioFocusOrder:Int? { get { self[RadioFocusOrderKey.self] } set { self[RadioFocusOrderKey.self]=newValue } } }
protocol RadioOrderedControl:AnyObject { var radioOrder:Int { get set } }
func defaultFocusOrder(_ title:String)->Int {
    switch title {
    case "RadioBridge":return 0
    case "Input studio":return 10
    case "Mappings":return 20
    case "Setup & compatibility":return 30
    case "Save profile","Save changes","Saving…":return 40
    case "×","Dismiss message":return 41
    case "Retry load":return 42
    case "Accessibility settings ↗":return 43
    case "Input Monitoring ↗":return 44
    case "Input device":return 50
    case "Simulation","Exit simulation":return 60
    case "Calibrate","Finish calibration":return 70
    case "FRC preview":return 80
    case "Keyboard & mouse":return 90
    case "Gamepad":return 100
    case "Probe","Set up ↗":return 110
    case "+ Add mapping":return 130
    case "Profile name":return 19990
    case "Import profile":return 20000
    case "Export profile":return 20010
    case "Read-only preview","■ Stop output","▶ Start output":return 21000
    default: if title.hasPrefix("Use ") { return 120 };if title.hasPrefix("Show ") { return 65 };return 19000
    }
}
final class RadioWindow:NSWindow {
    func orderedControls()->[NSControl] {
        var result=[NSControl]()
        func walk(_ view:NSView) { if view.isHidden { return };if let control=view as? NSControl,control is RadioOrderedControl,control.isEnabled { result.append(control) };for child in view.subviews { walk(child) } }
        if let contentView { walk(contentView) }
        return result.enumerated().sorted { a,b in let x=(a.element as! RadioOrderedControl).radioOrder,y=(b.element as! RadioOrderedControl).radioOrder;return x==y ? a.offset<b.offset:x<y }.map(\.element)
    }
    @discardableResult func cycleFocus(backward:Bool)->Bool {
        let controls=orderedControls();guard !controls.isEmpty else{return false}
        let index=controls.firstIndex { control in if control === firstResponder { return true };if let field=control as? NSTextField,let editor=field.currentEditor() { return editor === firstResponder };return false }
        let next:Int;if let index { next=(index+(backward ? -1:1)+controls.count)%controls.count } else { next=backward ? controls.count-1:0 }
        let target=controls[next];guard makeFirstResponder(target) else{return false};target.scrollToVisible(target.bounds.insetBy(dx:-5,dy:-5));target.needsDisplay=true;return true
    }
    override func sendEvent(_ event:NSEvent) {
        if event.type == .keyDown,event.keyCode==48,event.modifierFlags.intersection([.command,.control,.option]).isEmpty,attachedSheet==nil,cycleFocus(backward:event.modifierFlags.contains(.shift)) { return }
        super.sendEvent(event)
    }
}
func numberText(_ value:Double,scale:Double=1)->String { let n=value*scale;if scale==100 { return String(Int(floor(n+0.5))) };return n.rounded()==n ? String(Int(n)):String(n) }
struct NumericInput {
    var range:ClosedRange<Double>;var step:Double
    func adjusted(_ text:String,direction:Double)->String { let n=Double(text) ?? range.lowerBound;let index=(n-range.lowerBound)/step;let nextIndex=direction>0 ? floor(index+1e-10)+1:ceil(index-1e-10)-1;let next=min(range.upperBound,max(range.lowerBound,range.lowerBound+nextIndex*step));return numberText((next*1e10).rounded()/1e10) }
}
struct StudioInput:NSViewRepresentable {
    var label:String;@Binding var value:String;var fontSize:CGFloat=12;var maximumUTF16:Int?;var ringOutset:CGFloat=0;var numeric:NumericInput?
    @Environment(\.isEnabled) var enabled;@Environment(\.radioFocusOrder) var order
    func makeCoordinator()->Coordinator { Coordinator() }
    func makeNSView(context:Context)->RadioField { let f=RadioField();f.isBordered=false;f.drawsBackground=false;f.focusRingType = .none;f.delegate=context.coordinator;return f }
    func updateNSView(_ f:RadioField,context:Context) { context.coordinator.parent=self;f.font=NSFont.systemFont(ofSize:fontSize);f.textColor=NSColor(srgbRed:45/255,green:74/255,blue:82/255,alpha:1);f.isEnabled=enabled;f.radioOrder=order ?? defaultFocusOrder(label);f.setAccessibilityLabel(label);f.ringOutset=ringOutset;f.adjust={ [weak c=context.coordinator,weak f] direction in guard let c,let f,let parent=c.parent,let numeric=parent.numeric,parent.enabled else{return false};let text=numeric.adjusted(f.currentEditor()?.string ?? f.stringValue,direction:direction);f.stringValue=text;f.currentEditor()?.string=text;parent.value=text;return true };if f.currentEditor()==nil,f.stringValue != value { f.stringValue=value } }
    final class Coordinator:NSObject,NSTextFieldDelegate { var parent:StudioInput?
        func controlTextDidChange(_ note:Notification) { guard let field=note.object as? NSTextField,let parent else{return};var text=field.stringValue;if let limit=parent.maximumUTF16 { while text.utf16.count>limit { text.removeLast() };if text != field.stringValue { field.stringValue=text } };parent.value=text }
        func controlTextDidBeginEditing(_ note:Notification) { (note.object as? NSView)?.needsDisplay=true }
        func controlTextDidEndEditing(_ note:Notification) { guard let field=note.object as? NSTextField,let parent else{return};field.stringValue=parent.value;field.needsDisplay=true }
        func control(_ control:NSControl,textView:NSTextView,doCommandBy commandSelector:Selector)->Bool { guard let f=control as? RadioField,parent?.numeric != nil else{return false};if commandSelector==#selector(NSResponder.moveUp(_:)) { return f.adjust?(1) ?? false };if commandSelector==#selector(NSResponder.moveDown(_:)) { return f.adjust?(-1) ?? false };return false }
    }
}
final class RadioField:NSTextField,RadioOrderedControl {
    var radioOrder=0;var ringOutset:CGFloat=0;var adjust:((Double)->Bool)?
    override func becomeFirstResponder()->Bool { let accepted=super.becomeFirstResponder();if accepted { DispatchQueue.main.async { [weak self] in guard let self,let editor=self.currentEditor() as? NSTextView else{return};editor.insertionPointColor=self.textColor ?? NSColor(Ink.text) } };return accepted }
    override func accessibilityPerformIncrement()->Bool { adjust?(1) ?? false }
    override func accessibilityPerformDecrement()->Bool { adjust?(-1) ?? false }
    override var wantsDefaultClipping:Bool { false }
    override func draw(_ dirtyRect:NSRect) { super.draw(dirtyRect);if currentEditor() != nil { NSColor(Ink.teal).setStroke();let p=NSBezierPath(roundedRect:bounds.insetBy(dx:-ringOutset-1,dy:-ringOutset-1),xRadius:4,yRadius:4);p.lineWidth=2;p.stroke() } }
}
