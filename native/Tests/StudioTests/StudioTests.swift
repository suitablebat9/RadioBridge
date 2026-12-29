import XCTest
import RadioCore
import AppKit
@testable import RadioBridge
final class StudioTests:XCTestCase {
    func testNumericIncrementBoundsAndOriginalRounding() {
        let percent=NumericInput(range:0...95,step:1),curve=NumericInput(range:0.2...5,step:0.1)
        XCTAssertEqual(percent.adjusted("6",direction:1),"7");XCTAssertEqual(percent.adjusted("95",direction:1),"95");XCTAssertEqual(percent.adjusted("0",direction:-1),"0")
        XCTAssertEqual(curve.adjusted("1",direction:1),"1.1");XCTAssertEqual(curve.adjusted("0.2",direction:-1),"0.2");XCTAssertEqual(curve.adjusted("5",direction:1),"5")
        XCTAssertEqual(curve.adjusted("1.26",direction:1),"1.3");XCTAssertEqual(curve.adjusted("1.24",direction:-1),"1.2")
        XCTAssertEqual(numberText(0.065,scale:100),"7");XCTAssertEqual(numberText(1.23456789),"1.23456789")
    }
    func testUnchangedCalibrationFinishes() async {
        await MainActor.run { let s=Studio(root:URL(fileURLWithPath:"/private/tmp/radiobridge-fixture-unopened-"+UUID().uuidString),fixture:true);var m=Mapping(source:"axis");m.calibration=Calibration(min:-800,center:30,max:900);s.profile.mappings=[m];s.frame.current=Device(id:"test",name:"Synthetic",channels:[Channel(id:"axis",name:"Axis",kind:"axis",min:-1024,max:1024,value:30)]);s.tools.ranges=["axis":(min:-800,max:900)];s.calibrating=true;s.calibrate();XCTAssertFalse(s.calibrating);XCTAssertTrue(s.notice.hasPrefix("Calibration applied")) }
    }
    func testMappingColumnsMatchOriginalMeasuredFRCAndKeyboardTables() throws {
        let channels=simulatedDevice().channels
        var p=Profile();p.mappings=try preset("frc",channels)
        let frc=MappingColumns(width:1000,channels:channels,profile:p,learning:false,narrow:false)
        for (a,b) in zip(frc.widths,[317.21875,30,251.546875,314.640625,86.59375]) { XCTAssertEqual(a,b,accuracy:1) }
        p.mappings=try preset("keyboard",channels)
        let keyboard=MappingColumns(width:1000,channels:channels,profile:p,learning:false,narrow:false)
        for (a,b) in zip(keyboard.widths,[274.359375,30,348.609375,272.1328125,74.8984375]) { XCTAssertEqual(a,b,accuracy:1) }
    }
    func testUnchangedFieldUpdatePreservesErrorAndCleanState() async {
        await MainActor.run { let s=Studio(root:URL(fileURLWithPath:"/private/tmp/radiobridge-fixture-unopened-"+UUID().uuidString),fixture:true);let m=Mapping(source:"sim:0");s.profile.mappings=[m];s.error="No mapped axis captured both sides of its center.";s.notice="Earlier preset";s.update(m.id){$0.deadzone=m.deadzone};XCTAssertEqual(s.error,"No mapped axis captured both sides of its center.");XCTAssertFalse(s.dirty);XCTAssertEqual(s.profile.mappings,[m]) }
    }
    func testStorageRetryDoesNotRepairUnavailableEmergencyStop() async throws {
        try await MainActor.run { let root=URL(fileURLWithPath:"/private/tmp/radiobridge-fixture-ui-test-"+UUID().uuidString);defer{try? FileManager.default.removeItem(at:root)};let s=Studio(root:root,fixture:true);s.emergencyReady=false;s.load();XCTAssertTrue(s.storageReady);s.profile.mappings=[Mapping(source:"x",target:"key")];s.mode="keyboard";s.frame.connected=true;XCTAssertFalse(s.canStart);s.emergencyReady=true;XCTAssertTrue(s.canStart) }
    }
    func testNativeTraversalCyclesAcrossEnabledControlKinds() async {
        await MainActor.run {
            _=NSApplication.shared
            let w=RadioWindow(contentRect:NSRect(x:0,y:0,width:500,height:300),styleMask:[.titled],backing:.buffered,defer:false);w.isReleasedWhenClosed=false
            defer { w.close() }
            let content=NSView(frame:NSRect(x:0,y:0,width:500,height:300));w.contentView=content
            let action=KeyboardAction(frame:NSRect(x:0,y:0,width:80,height:30));action.radioOrder=10
            let disabled=KeyboardAction(frame:NSRect(x:90,y:0,width:80,height:30));disabled.radioOrder=15;disabled.isEnabled=false
            let selector=SelectButton(frame:NSRect(x:0,y:50,width:80,height:30));selector.radioOrder=20
            let field=RadioField(frame:NSRect(x:0,y:100,width:80,height:30));field.radioOrder=30
            let check=CheckButton(frame:NSRect(x:0,y:150,width:80,height:30));check.radioOrder=40
            let hidden=KeyboardAction(frame:NSRect(x:0,y:200,width:80,height:30));hidden.radioOrder=50;hidden.isHidden=true
            for v in [action,disabled,selector,field,check,hidden] { content.addSubview(v) }
            XCTAssertEqual(w.orderedControls().count,4)
            w.makeFirstResponder(w)
            XCTAssertTrue(w.cycleFocus(backward:false));XCTAssertTrue(w.firstResponder === action)
            XCTAssertTrue(w.cycleFocus(backward:false));XCTAssertTrue(w.firstResponder === selector)
            XCTAssertTrue(w.cycleFocus(backward:false));XCTAssertTrue(w.firstResponder === field || field.currentEditor() === w.firstResponder)
            XCTAssertTrue(w.cycleFocus(backward:false));XCTAssertTrue(w.firstResponder === check)
            XCTAssertTrue(w.cycleFocus(backward:false));XCTAssertTrue(w.firstResponder === action)
            XCTAssertTrue(w.cycleFocus(backward:true));XCTAssertTrue(w.firstResponder === check)
        }
    }
}
