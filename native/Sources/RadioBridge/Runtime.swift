import AppKit
import SwiftUI
import Carbon
import RadioCore

struct Frame:Equatable {
    var devices=[Device](); var current: Device?; var connected=false; var armed=false; var permission=false; var virtualAvailable=false; var virtualError="Not probed"; var preview=Output(); var error=""
}
final class Worker {
    private let queue=DispatchQueue(label:"RadioBridge.HID",qos:.userInteractive)
    private var timer: DispatchSourceTimer?; private var reader:HIDReader?; private var real:QuartzSink?; private var engine:SafetyEngine?; private var fake:FixtureSink?
    private let fixture:Bool; private var previous=ProcessInfo.processInfo.systemUptime; private var scanTime:Double=0
    private var emergencyReady=false
    private var fixtureVirtualError="Not probed"
    var receive: ((Frame)->Void)?
    init(fixture:Bool) { self.fixture=fixture }
    func start() {
        queue.async { [self] in
            if fixture { let sink=FixtureSink(); fake=sink; engine=SafetyEngine(sink) }
            else { let sink=QuartzSink(); real=sink; engine=SafetyEngine(sink); do { reader=try HIDReader(queue:queue) } catch { emit(error:error.localizedDescription) } }
            let t=DispatchSource.makeTimerSource(queue:queue); t.schedule(deadline:.now(),repeating:.milliseconds(16)); t.setEventHandler { [weak self] in self?.tick() }; timer=t; t.resume()
        }
    }
    func heartbeat() { queue.async { [weak self] in self?.engine?.heartbeat(ProcessInfo.processInfo.systemUptime) } }
    func setEmergencyReady(_ ready:Bool) { queue.async { [weak self] in self?.emergencyReady=ready;if !ready { self?.engine?.stop() } } }
    func configure(_ p:Profile,selected:String,simulation:Bool,mode:String) { queue.async { [weak self] in guard let self else{return}; do { try engine?.configure(p,selected:selected,simulation:simulation,mode:mode) } catch { engine?.stop(); emit(error:error.localizedDescription) } } }
    func command(_ kind:String) { queue.async { [weak self] in guard let self,let engine else{return}; do {
        switch kind {
        case "stop":engine.stop()
        case "arm": if fixture { throw RadioError("Fixture output is disabled.") };guard emergencyReady else { throw RadioError("Emergency stop shortcut is unavailable. Output is disabled.") }; let state=reader?.read(engine.selected); if engine.mode=="gamepad" { real?.probe(keep:true) }; try engine.arm(connected:state?.connected ?? false,now:ProcessInfo.processInfo.systemUptime)
        case "probe":engine.stop(); if fixture { fixtureVirtualError="macOS refused virtual HID creation. A signed entitlement/driver may be required; keyboard/mouse mapping remains available." } else { real?.probe() }
        case "permission":engine.stop(); if !fixture { real?.requestPermission() }
        default:throw RadioError("Unknown command.")
        }
        } catch { engine.stop(); emit(error:error.localizedDescription) } }
    }
    private func emit(error:String="") { var frame=Frame(); frame.error=error; DispatchQueue.main.async { [weak self] in self?.receive?(frame) } }
    private func tick() {
        guard let engine else { return }; let now=ProcessInfo.processInfo.systemUptime
        if now-scanTime>=2 { if !fixture { reader?.scan() }; scanTime=now }
        let state=reader?.read(engine.selected); var current=engine.simulation ? simulatedDevice(fixture ? 0:now*1000):state?.current
        if fixture,engine.simulation,CommandLine.arguments.contains("--many-inputs") { for i in 4..<8 { current?.channels.append(Channel(id:"extra-axis:\(i)",name:"Axis \(i+1)",value:Double(i)*100)) };for i in 4..<32 { current?.channels.append(Channel(id:"extra-button:\(i)",name:"Switch \(i+1)",kind:"button",min:0,max:1,value:0)) } }
        let connected=engine.simulation || (state?.connected ?? false)
        do {
            let out=try engine.tick(channels:current?.channels ?? [],connected:connected,now:now,dt:now-previous); previous=now
            if let failure=real?.takeFailure() { throw RadioError(failure) }
            let frame=Frame(devices:state?.devices ?? [],current:current,connected:connected,armed:engine.armed,permission:real?.permission ?? false,virtualAvailable:real?.virtualAvailable ?? false,virtualError:real?.virtualError ?? fixtureVirtualError,preview:out)
            DispatchQueue.main.async { [weak self] in self?.receive?(frame) }
        } catch { engine.stop(); emit(error:error.localizedDescription) }
    }
    func shutdown() { queue.sync { timer?.cancel(); timer=nil; engine?.stop(); engine=nil; reader=nil; real=nil; fake=nil } }
}

@MainActor final class Studio: ObservableObject {
    @Published var profile=Profile(); @Published var frame=Frame(); @Published var selected=""; @Published var simulation=false; @Published var mode="frc"
    @Published var notice=""; @Published var error=""; @Published var dirty=false; @Published var saving=false; @Published var showAll=false; @Published var help=false; @Published var calibrating=false; @Published var learning:String?
    @Published var service="starting"; @Published var storageReady=false
    @Published var emergencyReady=false
    let root:URL; let fixture:Bool; let tools=InputTools(); let worker:Worker; var store:ProfileStore?; var heartbeat:Timer?; weak var window:NSWindow?
    init(root:URL,fixture:Bool) { self.root=root; self.fixture=fixture; worker=Worker(fixture:fixture) }
    func start() {
        load(); worker.receive={ [weak self] f in guard let self else{return}; if !f.error.isEmpty { fail(f.error) };if frame != f { frame=f };if service != "ready" { service="ready" }
            if selected.isEmpty,let first=f.devices.first { selected=first.id; configure() }
            if calibrating { tools.sweep(channels) }
            if let id=learning,let c=tools.learn(channels) { update(id) { $0.source=c.id }; notice="Mapped input: \(c.name)"; learning=nil }
        }; worker.start(); configure()
        heartbeat=Timer(timeInterval:0.1,repeats:true) { [weak self] _ in self?.worker.heartbeat() }; RunLoop.main.add(heartbeat!,forMode:.common)
    }
    func load() { do { if store==nil { store=try ProfileStore(root:root) }; profile=try store!.load(legacyRunning:{ [self] in !fixture && NSRunningApplication.runningApplications(withBundleIdentifier:"local.radiobridge.app").contains { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier } }); storageReady=true; error="" } catch { storageReady=false; self.error=error.localizedDescription } }
    var channels:[Channel] { frame.current?.channels ?? [] }; var axes:[Channel] { channels.filter{$0.kind != "button"} }; var buttons:[Channel] { channels.filter{$0.kind=="button"} }
    func fail(_ message:String) { worker.command("stop"); error=message }
    func configure() { worker.configure(profile,selected:selected,simulation:simulation,mode:mode); calibrating=false; learning=nil }
    func change(_ action:(inout Profile)->Void) { var candidate=profile;action(&candidate);guard candidate != profile else{return};worker.command("stop");profile=candidate;dirty=true;error="";configure() }
    func update(_ id:String,_ action:(inout Mapping)->Void) { change { p in if let i=p.mappings.firstIndex(where:{$0.id==id}) { action(&p.mappings[i]) } } }
    func setSimulation(_ value:Bool) { simulation=value; configure() }
    func setMode(_ value:String) { mode=value; configure() }
    func usePreset() { do { let ms=try preset(mode,channels); change{$0.mappings=ms}; notice=mode=="frc" ? "FRC preset added. Adjust channel assignments as needed.":"Preset added. Check channel assignments." } catch { fail(error.localizedDescription) } }
    func calibrate() { worker.command("stop"); if calibrating { calibrating=false; do { let (p,n)=try tools.calibrate(profile,channels); change{$0=p}; notice="Calibration applied to \(n) mapping\(n==1 ? "":"s")." } catch { fail(error.localizedDescription) } } else { tools.ranges=[:]; calibrating=true } }
    func learn(_ id:String) { tools.baseline=Dictionary(uniqueKeysWithValues:channels.map{($0.id,$0.value)}); learning=learning==id ? nil:id }
    func save() { guard storageReady,let store else { fail("Configuration storage is unavailable. Retry loading before saving."); return }; saving=true; do { try store.save(profile); dirty=false; notice="Profile saved." } catch { fail(error.localizedDescription) }; saving=false }
    func pickImport() {
        worker.command("stop"); let p=NSOpenPanel(); p.allowedFileTypes=["json"]; p.allowsMultipleSelection=false; p.canChooseDirectories=false
        guard let window else{return};if fixture { p.directoryURL=root }; p.beginSheetModal(for:window) { [weak self] result in guard let self,result == .OK,let url=p.url else{return}; do { let imported=try Profile.parse(ProfileStore.read(url)); change{$0=imported}; notice="Profile imported. Save to keep it." } catch { fail(error.localizedDescription) } }
    }
    func export() {
        worker.command("stop"); let p=NSSavePanel(); p.allowedFileTypes=["json"]; p.nameFieldStringValue=profile.name+".json";if fixture { p.directoryURL=root };guard let window else{return}
        p.beginSheetModal(for:window) { [weak self] result in guard let self,result == .OK,let url=p.url else{return}; do { if let store { try store.export(profile,to:url) } else { throw RadioError("Configuration storage is unavailable.") } } catch { fail(error.localizedDescription) } }
    }
    func settings(_ section:String) { guard !fixture else { notice="System settings are disabled in isolated fixture."; return }; let strings=["accessibility":"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility","input":"x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"]; if let value=strings[section],let url=URL(string:value) { NSWorkspace.shared.open(url) } }
    var canStart:Bool { storageReady && emergencyReady && mode != "frc" && !simulation && frame.connected && profile.mappings.contains{$0.target != "none"} && !calibrating && (mode != "gamepad" || frame.virtualAvailable) }
    func shutdown() { heartbeat?.invalidate(); heartbeat=nil; worker.shutdown(); service="stopped" }
}
