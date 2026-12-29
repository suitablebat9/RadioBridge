import AppKit
import SwiftUI

private struct ActionTitleKey:EnvironmentKey { static let defaultValue="" }
private struct ActionFillKey:EnvironmentKey { static let defaultValue=false }
extension EnvironmentValues {
    var actionTitle:String { get { self[ActionTitleKey.self] } set { self[ActionTitleKey.self]=newValue } }
    var actionFill:Bool { get { self[ActionFillKey.self] } set { self[ActionFillKey.self]=newValue } }
}
struct StudioAction<Label:View>:View {
    let title:String;var accessibilityTitle:String?;var fill=false;let action:()->Void;let label:Label
    init(_ title:String,fill:Bool=false,action:@escaping()->Void,@ViewBuilder label:()->Label) { self.title=title;self.fill=fill;self.action=action;self.label=label() }
    var body:some View { SwiftUI.Button(action:action) { label }.environment(\.actionTitle,accessibilityTitle ?? title).environment(\.actionFill,fill) }
}
extension StudioAction where Label==Text {
    init(_ title:String,accessibilityTitle:String?=nil,action:@escaping()->Void) { self.title=title;self.accessibilityTitle=accessibilityTitle;fill=false;self.action=action;label=Text(title) }
}
struct ActionBridge:NSViewRepresentable {
    var bodyView:AnyView;var title:String;var enabled:Bool;var fill:Bool;var invoke:()->Void
    @Environment(\.radioFocusOrder) var order
    func makeNSView(context:Context)->KeyboardAction { let b=KeyboardAction();b.isBordered=false;b.isTransparent=true;b.focusRingType = .none;b.target=b;b.action=#selector(KeyboardAction.activate);return b }
    func updateNSView(_ b:KeyboardAction,context:Context) { b.title=title;b.radioOrder=order ?? defaultFocusOrder(title);b.setAccessibilityLabel(title);b.isEnabled=enabled;b.invoke=invoke;b.bodyView=bodyView;b.applyLabel(width:fill ? b.labelWidth:nil);b.invalidateIntrinsicContentSize();b.needsLayout=true;b.needsDisplay=true }
    func sizeThatFits(_ proposal:ProposedViewSize,nsView:KeyboardAction,context:Context)->CGSize? { if fill,let width=proposal.width,width != nsView.labelWidth { nsView.applyLabel(width:width) };let size=nsView.intrinsicContentSize;return NSSize(width:fill ? proposal.width ?? size.width:size.width,height:size.height) }
}
private extension View { func erased()->AnyView { AnyView(self) } }
final class KeyboardAction:NSButton,RadioOrderedControl {
    let host=NSHostingView(rootView:AnyView(EmptyView()));var invoke:(()->Void)?
    let focusOverlay=ActionFocusOverlay()
    var radioOrder=0;var bodyView=AnyView(EmptyView());var labelWidth:CGFloat?
    func applyLabel(width:CGFloat?) { labelWidth=width;host.rootView=bodyView.frame(width:width).allowsHitTesting(false).accessibilityHidden(true).erased() }
    override init(frame:NSRect) { super.init(frame:frame);addSubview(host);focusOverlay.owner=self;addSubview(focusOverlay);setContentHuggingPriority(.required,for:.horizontal);setContentHuggingPriority(.required,for:.vertical) }
    required init?(coder:NSCoder) { fatalError("init(coder:) is unavailable") }
    override var acceptsFirstResponder:Bool { isEnabled }
    override var wantsDefaultClipping:Bool { false }
    override var intrinsicContentSize:NSSize { host.fittingSize }
    override func layout() { super.layout();host.frame=bounds;focusOverlay.frame=bounds }
    override func hitTest(_ point:NSPoint)->NSView? { bounds.contains(convert(point,from:superview)) ? self:nil }
    override func becomeFirstResponder()->Bool { let ok=super.becomeFirstResponder();focusOverlay.needsDisplay=true;return ok }
    override func resignFirstResponder()->Bool { focusOverlay.needsDisplay=true;return super.resignFirstResponder() }
    override func mouseDown(with event:NSEvent) { window?.makeFirstResponder(self);super.mouseDown(with:event);needsDisplay=true }
    override func keyDown(with event:NSEvent) { if [36,49,76].contains(event.keyCode) { performClick(nil) } else { super.keyDown(with:event) } }
    @objc func activate() { window?.makeFirstResponder(self);invoke?();focusOverlay.needsDisplay=true }
    override func draw(_ dirtyRect:NSRect) { if window?.firstResponder === self { NSColor(Ink.teal).setStroke();let p=NSBezierPath(roundedRect:bounds.insetBy(dx:-3,dy:-3),xRadius:6,yRadius:6);p.lineWidth=2;p.stroke() } }
}
final class ActionFocusOverlay:NSView {
    weak var owner:KeyboardAction?
    override func hitTest(_ point:NSPoint)->NSView? { nil }
    override func draw(_ dirtyRect:NSRect) { guard let owner,owner.window?.firstResponder === owner else{return};NSColor(Ink.teal).setStroke();let p=NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:1),xRadius:5,yRadius:5);p.lineWidth=2;p.stroke() }
}
struct PlainActionStyle:PrimitiveButtonStyle {
    var color:Color=Ink.text
    @Environment(\.actionTitle) var title;@Environment(\.actionFill) var fill;@Environment(\.isEnabled) var enabled;@Environment(\.font) var font
    func makeBody(configuration:Configuration)->some View { ActionBridge(bodyView:AnyView(configuration.label.font(font).foregroundColor(color)),title:title,enabled:enabled,fill:fill,invoke:configuration.trigger) }
}
