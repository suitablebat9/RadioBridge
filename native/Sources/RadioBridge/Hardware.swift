import AppKit
import ApplicationServices
import IOKit.hid
import IOKit.hidsystem
import RadioCore

final class HIDReader {
    private let manager: IOHIDManager
    private struct Entry { var ref: IOHIDDevice; var elements: [IOHIDElement]; var device: Device }
    private var entries=[Entry]()
    private(set) var status: IOReturn = 0
    init(queue:DispatchQueue) throws {
        try HardwareBoundary.shared.enter("physicalHIDInitializations")
        manager=IOHIDManagerCreate(kCFAllocatorDefault,IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(manager,[kIOHIDDeviceUsagePageKey:1] as CFDictionary)
        IOHIDManagerSetDispatchQueue(manager,queue)
        // The SDK requires the manager to live through cancellation completion.
        let retained=Unmanaged.passRetained(manager)
        IOHIDManagerSetCancelHandler(manager) { retained.release() }
        IOHIDManagerActivate(manager)
        status=IOHIDManagerOpen(manager,IOOptionBits(kIOHIDOptionsTypeNone))
        guard status==kIOReturnSuccess else { IOHIDManagerCancel(manager);throw RadioError("USB HID access unavailable (\(status)). Input Monitoring may be required.") }
        scan()
    }
    func scan() {
        for e in entries { IOHIDDeviceClose(e.ref,0) }; entries=[]
        guard let devices=IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> else { return }
        let names: [UInt32:String]=[48:"X",49:"Y",50:"Z",51:"Rx",52:"Ry",53:"Rz",54:"Slider",55:"Dial",56:"Wheel",57:"Hat"]
        for ref in devices {
            func number(_ key: String)->Int { (IOHIDDeviceGetProperty(ref,key as CFString) as? NSNumber)?.intValue ?? 0 }
            func text(_ key: String)->String { IOHIDDeviceGetProperty(ref,key as CFString) as? String ?? "" }
            let name=text(kIOHIDProductKey).isEmpty ? "USB Joystick":text(kIOHIDProductKey)
            guard number(kIOHIDPrimaryUsagePageKey)==1,[4,5,8].contains(number(kIOHIDPrimaryUsageKey)),!name.hasPrefix("RadioBridge Virtual"),IOHIDDeviceOpen(ref,0)==kIOReturnSuccess else { continue }
            let elements=(IOHIDDeviceCopyMatchingElements(ref,nil,0) as? [IOHIDElement] ?? []).filter { e in
                let type=IOHIDElementGetType(e).rawValue,p=IOHIDElementGetUsagePage(e),u=IOHIDElementGetUsage(e)
                return (1...4).contains(type) && (p==9 || p==2 || p==1 && (48...57).contains(u)) && IOHIDElementGetLogicalMax(e)>IOHIDElementGetLogicalMin(e)
            }
            let channels=elements.map { e -> Channel in let p=IOHIDElementGetUsagePage(e),u=IOHIDElementGetUsage(e),min=Double(IOHIDElementGetLogicalMin(e)),max=Double(IOHIDElementGetLogicalMax(e)); return Channel(id:"\(p):\(u):\(IOHIDElementGetCookie(e))",name:p==9 ? "Button \(u)":p==1 ? (names[u] ?? "Axis \(u)"):"Control \(u)",kind:p==9 ? "button":p==1 && u==57 ? "hat":"axis",min:min,max:max,value:p==9 ? min:(min+max)/2) }
            let vendor=number(kIOHIDVendorIDKey),product=number(kIOHIDProductIDKey),serial=text(kIOHIDSerialNumberKey)
            entries.append(Entry(ref:ref,elements:elements,device:Device(id:"\(vendor):\(product):\(serial.isEmpty ? String(number(kIOHIDLocationIDKey)):serial)",name:name,vendor:vendor,product:product,channels:channels)))
        }
        entries.sort { $0.device.id<$1.device.id }
    }
    func read(_ selected: String) -> (devices:[Device],current:Device?,connected:Bool) {
        var connected=false
        for i in entries.indices where entries[i].device.id==selected {
            let value=UnsafeMutablePointer<Unmanaged<IOHIDValue>>.allocate(capacity:1); defer { value.deallocate() }
            for j in entries[i].elements.indices { if IOHIDDeviceGetValue(entries[i].ref,entries[i].elements[j],value)==kIOReturnSuccess { entries[i].device.channels[j].value=Double(IOHIDValueGetIntegerValue(value.pointee.takeUnretainedValue())); connected=true } }
        }
        return (entries.map(\.device),entries.first(where:{$0.device.id==selected})?.device,connected)
    }
    deinit { for e in entries { IOHIDDeviceClose(e.ref,0) }; IOHIDManagerClose(manager,0);IOHIDManagerCancel(manager) }
}

final class QuartzSink: OutputSink {
    private var flags=CGEventFlags(); private var heldButtons=Set<Int>(); private var virtual: IOHIDUserDevice?
    private(set) var virtualAvailable=false; private(set) var virtualError="Not probed"; private let failure=OutputFailure()
    func takeFailure()->String? { failure.take() }
    private var lastPermissionCheck:Double = -1;private var cachedPermission=false
    var permission: Bool { let now=ProcessInfo.processInfo.systemUptime;if now-lastPermissionCheck>=1 { cachedPermission=AXIsProcessTrusted() && CGPreflightPostEventAccess();lastPermissionCheck=now };return cachedPermission }
    func requestPermission() { _=CGRequestPostEventAccess() }
    func probe(keep: Bool = false) {
        closeVirtual();_=failure.take()
        do { try HardwareBoundary.shared.enter("virtualHIDCreations") } catch { virtualAvailable=false;virtualError=error.localizedDescription;return }
        let descriptor=Data([0x05,0x01,0x09,0x05,0xa1,0x01,0x15,0x01,0x26,0xff,0x7f,0x16,0x01,0x80,0x75,0x10,0x95,0x06,0x09,0x30,0x09,0x31,0x09,0x33,0x09,0x34,0x09,0x32,0x09,0x35,0x81,0x02,0x05,0x09,0x19,0x01,0x29,0x10,0x15,0x00,0x25,0x01,0x75,0x01,0x95,0x10,0x81,0x02,0x75,0x08,0x95,0x01,0x81,0x03,0xc0])
        virtual=IOHIDUserDeviceCreateWithProperties(kCFAllocatorDefault,["ReportDescriptor":descriptor,"Product":"RadioBridge Virtual Gamepad","Manufacturer":"RadioBridge","VendorID":0x1209,"ProductID":0x5242,"PrimaryUsagePage":1,"PrimaryUsage":5,"Transport":"Virtual"] as CFDictionary,0)
        virtualAvailable=virtual != nil
        virtualError=virtualAvailable ? "Generic virtual HID created. Game recognition depends on the game.":"macOS refused virtual HID creation. A signed entitlement/driver may be required; keyboard/mouse mapping remains available."
        if virtualAvailable { do { try report(gamepadReport(Output())) } catch { virtualAvailable=false; virtualError=error.localizedDescription; closeVirtual() } }
        if !keep { closeVirtual() }
    }
    func key(_ key: String,_ down: Bool) {
        guard let code=keyCodes[key] else { failure.record("Unknown key."); return }
        let mods: [String:CGEventFlags]=["Shift":.maskShift,"Control":.maskControl,"Option":.maskAlternate]
        if let mod=mods[key] { if down { flags.insert(mod) } else { flags.remove(mod) } }
        guard let e=CGEvent(keyboardEventSource:nil,virtualKey:code,keyDown:down) else { failure.record("Could not construct keyboard input."); return }; e.flags=flags;post(e)
    }
    func mouse(_ button: Int,_ down: Bool) {
        let type:CGEventType=button==0 ? (down ? .leftMouseDown:.leftMouseUp):(down ? .rightMouseDown:.rightMouseUp)
        guard let e=CGEvent(mouseEventSource:nil,mouseType:type,mouseCursorPosition:CGEvent(source:nil)?.location ?? .zero,mouseButton:button==0 ? .left:.right) else { failure.record("Could not construct mouse input."); return };post(e);if down { heldButtons.insert(button) } else { heldButtons.remove(button) }
    }
    func move(_ x: Double,_ y: Double,speed: Double,dt: Double) {
        let p=CGEvent(source:nil)?.location ?? .zero,button: CGMouseButton=heldButtons.contains(0) ? .left:heldButtons.contains(1) ? .right:.left
        guard let e=CGEvent(mouseEventSource:nil,mouseType:heldButtons.contains(0) ? .leftMouseDragged:heldButtons.contains(1) ? .rightMouseDragged:.mouseMoved,mouseCursorPosition:CGPoint(x:p.x+x*speed*dt,y:p.y+y*speed*dt),mouseButton:button) else { failure.record("Could not construct pointer input."); return };post(e)
    }
    private func post(_ event:CGEvent) { do { try HardwareBoundary.shared.enter("systemOutputPosts");event.post(tap:.cghidEventTap) } catch { failure.record(error.localizedDescription) } }
    func report(_ data: Data) throws { guard let virtual else { throw RadioError("Virtual HID device is unavailable.") }; let status=data.withUnsafeBytes { IOHIDUserDeviceHandleReportWithTimeStamp(virtual,mach_absolute_time(),$0.bindMemory(to:UInt8.self).baseAddress!,data.count) }; guard status==kIOReturnSuccess else { virtualAvailable=false; virtualError="Virtual report rejected (\(status))."; throw RadioError(virtualError) } }
    func closeVirtual() { virtual=nil; flags=[] }
}
