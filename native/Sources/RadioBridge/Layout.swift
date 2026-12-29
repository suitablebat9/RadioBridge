import AppKit
import SwiftUI
import RadioCore

// HTML's auto table allocates spare width in proportion to preferred cell widths.
// These preferences come from the original control padding, type and limits.
struct MappingColumns {
    var source:CGFloat;var arrow:CGFloat=30;var target:CGFloat;var feel:CGFloat;var remove:CGFloat;var pad:CGFloat;var learn:CGFloat
    var widths:[CGFloat] { [source,arrow,target,feel,remove] }
    static func text(_ s:String,_ size:CGFloat)->CGFloat { (s as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:size)]).width }
    init(width:CGFloat,channels:[Channel],profile:Profile,learning:Bool,narrow:Bool) {
        pad=narrow ? 9:15
        let names=channels.map{"\($0.name) (\($0.id))"}+profile.mappings.filter{m in !channels.contains{$0.id==m.source}}.map{"Disconnected · \($0.source)"}
        let sourceSelect=min(195,(names.map{Self.text($0,12)}.max() ?? 0)+34)
        learn=Self.text(learning ? "Move input…":"Learn",10)+16
        let first=sourceSelect+6+learn+22+pad
        let outputSelect=min(180,targets.map{Self.text(targetLabels[$0] ?? $0,12)}.max()!+34)
        let keySelect=min(180,keyCodes.keys.map{Self.text($0,12)}.max()!+34)
        let output=outputSelect+(profile.mappings.contains{$0.target=="key"} ? 6+keySelect:0)+2*pad
        let topFeel=Self.text("Dead zone",10)+5+42+5+Self.text("%",10)+10+13+5+Self.text("Invert",10)
        let digital=profile.mappings.contains{["key","mouseLeft","mouseRight"].contains($0.target)||gameButtons.contains($0.target)}
        let secondFeel=digital ? 100+10+Self.text("at",10)+5+42+5+Self.text("%",10):Self.text("Curve",10)+5+42
        let activation=max(topFeel,secondFeel)+2*pad, deletion=28+2*pad
        let scale=max(0,width-30)/(first+output+activation+deletion)
        source=first*scale;target=output*scale;feel=activation*scale;remove=deletion*scale
    }
}

final class RadioContentView:NSView {
    let host:NSHostingView<StudioView>
    init(studio:Studio) { host=NSHostingView(rootView:StudioView(s:studio));super.init(frame:.zero);addSubview(host) }
    required init?(coder:NSCoder) { fatalError("init(coder:) is unavailable") }
    override func setFrameSize(_ newSize:NSSize) { super.setFrameSize(newSize);needsLayout=true }
    override func layout() {
        super.layout();host.frame=bounds
    }
    override func draw(_ dirtyRect:NSRect) { NSColor(Ink.canvas).setFill();bounds.fill() }
}
