import Foundation
public final class EmergencyStopState {
    public private(set) var ready=false; public init() {}
    public func register(handler:()->Int32,hotkey:()->Int32) { ready=false;guard handler()==0 else{return};ready=hotkey()==0 }
    public func permitsOutput(storageReady:Bool)->Bool { ready && storageReady }
}
public final class OutputFailure {
    private var value:String?;public init() {}
    public func record(_ value:String) { self.value=value }
    public func take()->String? { defer { value=nil };return value }
}
public final class HardwareBoundary {
    public static let shared=HardwareBoundary()
    private let lock=NSLock();private var isolated=false;private var counts=[String:Int]()
    public init() {}
    public func isolate() { lock.lock();defer{lock.unlock()};isolated=true }
    public func enter(_ name:String) throws { lock.lock();defer{lock.unlock()};guard !isolated else { throw RadioError("Real hardware access is disabled in fixture mode.") };counts[name,default:0] += 1 }
    public var snapshot:[String:Int] { lock.lock();defer{lock.unlock()};return counts }
}
