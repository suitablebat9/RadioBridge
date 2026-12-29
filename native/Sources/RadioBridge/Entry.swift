import AppKit
import SwiftUI
import Carbon
import RadioCore

@MainActor final class Delegate:NSObject,NSApplicationDelegate,NSWindowDelegate {
    var window:NSWindow!; var studio:Studio!; var fixture=false; var root:URL!; var captureTimer:Timer?; var hotkey:EventHotKeyRef?; var handler:EventHandlerRef?
    var signalSources=[DispatchSourceSignal]()
    func applicationDidFinishLaunching(_ notification:Notification) {
        do {
            let args=CommandLine.arguments; fixture=args.contains("--fixture");var fixtureWidth=1280
            if args.contains("--root") && !fixture { throw RadioError("A custom root requires fixture mode.") }
            if fixture {
                if let index=args.firstIndex(of:"--fixture-width") { guard index+1<args.count,let width=Int(args[index+1]),(900...1800).contains(width) else { throw RadioError("Fixture width must be within the normal window limits.") };fixtureWidth=width }
                HardwareBoundary.shared.isolate()
                guard let i=args.firstIndex(of:"--root"),i+1<args.count else { throw RadioError("Fixture mode requires an isolated root.") }; let path=args[i+1]; guard path.hasPrefix("/private/tmp/radiobridge-fixture-"),ProfileStore.normalized(path)==path else { throw RadioError("Isolated fixture root required.") }; root=URL(fileURLWithPath:path);try ProfileStore.noLinks(root)
            } else { root=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("RadioBridge",isDirectory:true) }
            UserDefaults.standard.register(defaults:["AppleFontSmoothing":0])
            studio=Studio(root:root,fixture:fixture)
            if fixture && args.contains("--capture") && args.contains("--fixture-help") { studio.help=true }
            window=RadioWindow(contentRect:NSRect(x:0,y:0,width:1280,height:842),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false); window.title="RadioBridge";window.minSize=NSSize(width:900,height:660);window.isReleasedWhenClosed=false;window.delegate=self
            let content=RadioContentView(studio:studio);window.contentView=content;var outer=window.frame;outer.size=NSSize(width:CGFloat(fixtureWidth),height:870);window.setFrame(outer,display:false);window.backgroundColor=NSColor(srgbRed:199/255,green:207/255,blue:208/255,alpha:1);window.center();content.layoutSubtreeIfNeeded();studio.window=window;menu();window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true);studio.start()
            for sig in [SIGTERM,SIGINT] { Darwin.signal(sig,SIG_IGN);let source=DispatchSource.makeSignalSource(signal:sig,queue:.main);source.setEventHandler { NSApp.terminate(nil) };source.resume();signalSources.append(source) }
            if !fixture { registerEmergencyStop() }
            else { DispatchQueue.main.asyncAfter(deadline:.now()+0.5) { [self] in
                try? write(["pid":ProcessInfo.processInfo.processIdentifier,"fixture":true,"physicalHID":false,"systemOutput":false],name:"ready.json")
                if args.contains("--capture") { capture("window.png") }
                if args.contains("--check") { check() }
                captureTimer=Timer(timeInterval:0.15,repeats:true) { [weak self] _ in guard let self else{return};let request=root.appendingPathComponent("capture.request");var st=stat();if lstat(request.path,&st)==0,st.st_mode&S_IFMT==S_IFREG { try? FileManager.default.removeItem(at:request);capture("current-view.png") } };RunLoop.main.add(captureTimer!,forMode:.common)
            } }
        } catch { fputs(error.localizedDescription+"\n",stderr);NSApp.terminate(nil) }
    }
    func write(_ object:Any,name:String) throws { try ProfileStore.atomic(JSONSerialization.data(withJSONObject:object,options:[.sortedKeys]),to:root.appendingPathComponent(name)) }
    func capture(_ name:String) {
        guard fixture,let v=(window.contentView as? RadioContentView)?.host as NSView? ?? window.contentView,let rep=v.bitmapImageRepForCachingDisplay(in:v.bounds) else{return};v.cacheDisplay(in:v.bounds,to:rep);if let data=rep.representation(using:.png,properties:[:]) { try? ProfileStore.atomic(data,to:root.appendingPathComponent(name)) }
        let p=(try? JSONSerialization.jsonObject(with:studio.profile.data())) ?? [:];try? write(["profile":p,"simulation":studio.simulation,"mode":studio.mode,"armed":studio.frame.armed,"channels":studio.channels.count,"dirty":studio.dirty,"error":studio.error,"service":studio.service,"hardwareTrace":HardwareBoundary.shared.snapshot,"viewport":["width":v.bounds.width,"height":v.bounds.height],"window":["width":window.frame.width,"height":window.frame.height],"focusOrder":(window as? RadioWindow)?.orderedControls().map{["label":$0.accessibilityLabel() ?? "","order":($0 as! RadioOrderedControl).radioOrder]} ?? []],name:"state.json")
    }
    func check() {
        guard fixture else{return};studio.setSimulation(true)
        Task { @MainActor [self] in
            try? await Task.sleep(nanoseconds:150_000_000);studio.usePreset();try? await Task.sleep(nanoseconds:100_000_000)
            let ui=await checkInputs();studio.save();studio.worker.command("arm");try? await Task.sleep(nanoseconds:150_000_000)
            capture("check.png");let result=studio.channels.count==8 && studio.profile.mappings.count==8 && !studio.dirty && !studio.frame.armed && HardwareBoundary.shared.snapshot.isEmpty && ui.values.allSatisfy{$0};try? write(["pass":result,"channels":studio.channels.count,"mappings":studio.profile.mappings.count,"simulationArmRefused": !studio.frame.armed,"hardwareTrace":HardwareBoundary.shared.snapshot,"uiChecks":ui],name:"check.json");NSApp.terminate(nil)
        }
    }
    private func checkInputs() async->[String:Bool] {
        var checks=[String:Bool]();window.contentView?.layoutSubtreeIfNeeded()
        let fields=(window as! RadioWindow).orderedControls().compactMap{$0 as? RadioField}
        guard let deadzone=fields.first(where:{$0.accessibilityLabel()=="Dead zone"}),let curve=fields.first(where:{$0.accessibilityLabel()=="Curve"}),let id=studio.profile.mappings.first?.id else{return ["renderedNumericFields":false]}
        func key(_ code:UInt16,_ text:String) async { if let event=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:window.windowNumber,context:nil,characters:text,charactersIgnoringModifiers:text,isARepeat:false,keyCode:code) { NSApp.postEvent(event,atStart:false) };try? await Task.sleep(nanoseconds:60_000_000) }
        window.makeFirstResponder(deadzone);deadzone.selectText(nil)
        await key(126,"\u{F700}");checks["numericArrowUp"]=abs(studio.profile.mappings[0].deadzone-0.07)<1e-10
        await key(125,"\u{F701}");checks["numericArrowDown"]=abs(studio.profile.mappings[0].deadzone-0.06)<1e-10
        checks["numericCaretMatchesText"]=(deadzone.currentEditor() as? NSTextView)?.insertionPointColor == deadzone.textColor
        let incremented=deadzone.accessibilityPerformIncrement();try? await Task.sleep(nanoseconds:40_000_000);checks["numericAccessibilityIncrement"]=incremented && abs(studio.profile.mappings[0].deadzone-0.07)<1e-10
        let decremented=deadzone.accessibilityPerformDecrement();try? await Task.sleep(nanoseconds:40_000_000);checks["numericAccessibilityDecrement"]=decremented && abs(studio.profile.mappings[0].deadzone-0.06)<1e-10
        await key(48,"\t");checks["numericTabToInvert"]=window.firstResponder is CheckButton
        await key(49," ");checks["checkboxSpaceActivates"]=studio.profile.mappings[0].invert
        await key(49," ");checks["checkboxSpaceRestores"]=studio.profile.mappings[0].invert == false
        window.makeFirstResponder(window);studio.update(id){$0.curve=1.26};try? await Task.sleep(nanoseconds:60_000_000);window.makeFirstResponder(curve);curve.selectText(nil)
        await key(126,"\u{F700}");checks["numericOffStepArrow"]=abs(studio.profile.mappings[0].curve-1.3)<1e-10
        window.makeFirstResponder(window);studio.update(id){$0.curve=1;$0.deadzone=0.06;$0.invert=false};return checks
    }
    func registerEmergencyStop() {
        var spec=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        let registration=EmergencyStopState()
        registration.register(handler:{ InstallEventHandler(GetApplicationEventTarget(),{ _,_,context in guard let context else { return noErr };let d=Unmanaged<Delegate>.fromOpaque(context).takeUnretainedValue();DispatchQueue.main.async { d.stop(nil) };return noErr },1,&spec,Unmanaged.passUnretained(self).toOpaque(),&handler) },hotkey:{ RegisterEventHotKey(UInt32(kVK_Escape),UInt32(cmdKey|shiftKey),EventHotKeyID(signature:0x52425247,id:1),GetApplicationEventTarget(),0,&hotkey) })
        studio.emergencyReady=registration.ready;studio.worker.setEmergencyReady(registration.ready)
        if !registration.ready { studio.fail("Emergency stop shortcut is unavailable. Output remains disabled.") }
    }
    func menu() {
        let main=NSMenu(),application=NSMenu(),edit=NSMenu(),win=NSMenu()
        let a=main.addItem(withTitle:"RadioBridge",action:nil,keyEquivalent:"");a.submenu=application
        application.addItem(withTitle:"About RadioBridge",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"");application.addItem(.separator())
        let stop=application.addItem(withTitle:"Stop all output",action:#selector(self.stop(_:)),keyEquivalent:"\u{1b}");stop.keyEquivalentModifierMask=[.command,.shift];stop.target=self
        application.addItem(withTitle:"Quit RadioBridge",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let e=main.addItem(withTitle:"Edit",action:nil,keyEquivalent:"");e.submenu=edit
        for (title,action,key) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] { edit.addItem(withTitle:title,action:Selector(action),keyEquivalent:key) }
        let w=main.addItem(withTitle:"Window",action:nil,keyEquivalent:"");w.submenu=win;win.addItem(withTitle:"Minimize",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m");win.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w");NSApp.mainMenu=main;NSApp.windowsMenu=win
    }
    @objc func stop(_ sender:Any?) { studio?.worker.command("stop");studio?.notice="Emergency stop: output released." }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool { true }
    func applicationWillTerminate(_ notification:Notification) { captureTimer?.invalidate();studio?.shutdown();if let hotkey { UnregisterEventHotKey(hotkey) };if let handler { RemoveEventHandler(handler) } }
}
@main @MainActor struct RadioBridgeMain {
    static func main() {
        if Bundle.main.object(forInfoDictionaryKey:"NativeMigrationFixtureOnly") as? Bool == true {
            let args=CommandLine.arguments
            guard args.contains("--fixture"),let i=args.firstIndex(of:"--root"),i+1<args.count,args[i+1].hasPrefix("/private/tmp/radiobridge-fixture-"),ProfileStore.normalized(args[i+1])==args[i+1],(try? ProfileStore.noLinks(URL(fileURLWithPath:args[i+1]))) != nil else { fputs("RadioNativeFixtureRejected:v1\n",stderr);exit(78) }
        }
        let app=NSApplication.shared;let delegate=Delegate();app.delegate=delegate;app.setActivationPolicy(.regular);app.run();withExtendedLifetime(delegate) {}
    }
}
