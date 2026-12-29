import Foundation
public protocol OutputSink: AnyObject {
    var permission: Bool { get }
    var virtualAvailable: Bool { get }
    func key(_ key: String, _ down: Bool)
    func mouse(_ button: Int, _ down: Bool)
    func move(_ x: Double, _ y: Double, speed: Double, dt: Double)
    func report(_ data: Data) throws
    func closeVirtual()
}
public final class OutputLatch {
    public private(set) var heldKeys=[String](); public private(set) var heldButtons=[Int]()
    private let sink: OutputSink
    public init(_ sink: OutputSink) { self.sink=sink }
    public func update(_ out: Output) {
        let mod:(String)->Int = { ["Shift","Control","Option"].contains($0) ? 1:0 }
        let stable:([String],Bool)->[String] = { a,reverse in a.enumerated().sorted { let l=mod($0.element),r=mod($1.element); return l==r ? $0.offset<$1.offset:(reverse ? l>r:l<r) }.map(\.element) }
        for k in stable(heldKeys,false) where !out.keys.contains(k) { sink.key(k,false) }
        for k in stable(out.keys,true) where !heldKeys.contains(k) { sink.key(k,true) }
        for b in heldButtons where !out.mouseButtons.contains(b) { sink.mouse(b,false) }
        for b in out.mouseButtons where !heldButtons.contains(b) { sink.mouse(b,true) }
        heldKeys=out.keys; heldButtons=out.mouseButtons
    }
    public func release() { update(Output()) }
}
public final class SafetyEngine {
    public private(set) var armed=false; public private(set) var profile=Profile(); public private(set) var simulation=false; public private(set) var mode="frc"; public private(set) var selected=""
    public private(set) var lastHeartbeat: Double=0
    private var configurationValid=false
    public let latch: OutputLatch; private let sink: OutputSink
    public init(_ sink: OutputSink) { self.sink=sink; latch=OutputLatch(sink) }
    public func stop() { armed=false; latch.release(); if sink.virtualAvailable { try? sink.report(gamepadReport(Output())) }; sink.closeVirtual() }
    public func configure(_ p: Profile, selected: String, simulation: Bool, mode: String) throws { stop(); configurationValid=false; guard ["keyboard","gamepad","frc"].contains(mode) else { throw RadioError("Unknown output mode.") }; profile=try p.validated(); self.selected=selected; self.simulation=simulation; self.mode=mode;configurationValid=true }
    public func heartbeat(_ now: Double) { lastHeartbeat=now }
    public func arm(connected: Bool, now: Double) throws {
        armed=false; latch.release()
        guard configurationValid else { throw RadioError("Fix the invalid configuration before starting output.") }
        guard !simulation else { throw RadioError("Simulation never emits system input.") }
        guard mode != "frc" else { throw RadioError("FRC preview is read-only.") }
        guard connected,!selected.isEmpty else { throw RadioError("Select a connected USB joystick first.") }
        guard profile.mappings.contains(where:{$0.target != "none"}) else { throw RadioError("Add a mapping before starting output.") }
        if mode=="keyboard" && !sink.permission { throw RadioError("Accessibility permission required for output.") }
        if mode=="gamepad" && !sink.virtualAvailable { throw RadioError("Virtual HID unavailable on this Mac.") }
        lastHeartbeat=now; armed=true
    }
    public func tick(channels: [Channel], connected: Bool, now: Double, dt: Double) throws -> Output {
        let preview=evaluate(profile,channels)
        if armed && (!connected || now-lastHeartbeat>0.75 || now<lastHeartbeat || simulation || mode=="frc" || (mode=="keyboard" && !sink.permission) || (mode=="gamepad" && !sink.virtualAvailable)) { stop() }
        guard armed else { return preview }
        do { if mode=="keyboard" { latch.update(preview); if preview.mouseX != 0 || preview.mouseY != 0 { sink.move(preview.mouseX,preview.mouseY,speed:profile.mouseSpeed,dt:Swift.min(0.04,Swift.max(0,dt))) } } else { try sink.report(gamepadReport(preview)) } }
        catch { stop(); throw error }; return preview
    }
    deinit { stop() }
}
public final class FixtureSink: OutputSink {
    public var permission=false; public var virtualAvailable=false; public var events=[String](); public init() {}
    public func key(_ key: String,_ down: Bool) { events.append("key:\(key):\(down)") }
    public func mouse(_ button: Int,_ down: Bool) { events.append("mouse:\(button):\(down)") }
    public func move(_ x: Double,_ y: Double,speed: Double,dt: Double) { events.append("move") }
    public func report(_ data: Data) throws { events.append("report:\(data.base64EncodedString())") }
    public func closeVirtual() { virtualAvailable=false }
}
