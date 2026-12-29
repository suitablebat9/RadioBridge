import XCTest
@testable import RadioCore
final class BoundaryTests:XCTestCase {
    func testFailedHandlerNeverRegistersHotkey() { let s=EmergencyStopState();var calls=0;s.register(handler:{-1},hotkey:{calls += 1;return 0});XCTAssertEqual(calls,0);XCTAssertFalse(s.permitsOutput(storageReady:true));XCTAssertFalse(s.permitsOutput(storageReady:false));XCTAssertFalse(s.permitsOutput(storageReady:true)) }
    func testShortcutConflictSurvivesStorageReload() { let s=EmergencyStopState();s.register(handler:{0},hotkey:{-9878});for ready in [false,true,false,true] { XCTAssertFalse(s.permitsOutput(storageReady:ready)) } }
    func testOnlySuccessfulRegistrationAllowsOutput() { let s=EmergencyStopState();s.register(handler:{0},hotkey:{0});XCTAssertTrue(s.permitsOutput(storageReady:true));XCTAssertFalse(s.permitsOutput(storageReady:false)) }
    func testOutputFailureIsConsumedForRecoverableInspection() { let f=OutputFailure();f.record("event construction failed");XCTAssertEqual(f.take(),"event construction failed");XCTAssertNil(f.take());f.record("second failure");XCTAssertEqual(f.take(),"second failure") }
    func testFixtureBoundaryRefusesRealAdapters() { let b=HardwareBoundary();b.isolate();for name in ["physicalHIDInitializations","systemOutputPosts","virtualHIDCreations"] { XCTAssertThrowsError(try b.enter(name)) };XCTAssertTrue(b.snapshot.isEmpty) }
}
