import Foundation
import RadioCore
func reply(_ x: Any) throws { let data=try JSONSerialization.data(withJSONObject:x,options:[.sortedKeys]); print(String(decoding:data,as:UTF8.self)) }
func object<T:Encodable>(_ x:T) throws -> Any { try JSONSerialization.jsonObject(with:JSONEncoder().encode(x)) }
do {
    let args=CommandLine.arguments
    if args.contains("--store") || args.contains("--hold") {
        let flag=args.contains("--store") ? "--store":"--hold",i=args.firstIndex(of:flag)!
        guard i+1<args.count else { throw RadioError("Missing root.") };let root=URL(fileURLWithPath:args[i+1]);guard root.path.hasPrefix("/private/tmp/radiobridge-fixture-"),ProfileStore.normalized(root.path)==root.path else { throw RadioError("Isolated root required.") };let store=try ProfileStore(root:root)
        if let f=args.firstIndex(of:"--fault"),f+1<args.count { store.fault={point in if point==args[f+1] { throw RadioError("Injected migration failure.") } } }
        var p=try store.load()
        if let rename=args.firstIndex(of:"--rename"),rename+1<args.count { p.name=args[rename+1];try store.save(p) }
        if let export=args.firstIndex(of:"--export"),export+1<args.count { let file=URL(fileURLWithPath:args[export+1]);guard file.path.hasPrefix("/private/tmp/radiobridge-fixture-") else { throw RadioError("Isolated export required.") };try store.export(p,to:file) }
        if flag=="--hold" { print("ready");fflush(stdout);while readLine() != nil {};withExtendedLifetime(store){} }
        else { try reply(["ok":true,"profile":try object(p)]) }
    }
    else { while let line=readLine() { do { let data=Data(line.utf8),input=try JSONSerialization.jsonObject(with:data) as! [String:Any],kind=input["kind"] as? String ?? "evaluate"
        if kind=="parse" { let p=try Profile.parse(JSONSerialization.data(withJSONObject:input["profile"]!,options:[.fragmentsAllowed])); try reply(["ok":true,"profile":try object(p)]) }
        else { let p=try Profile.parse(JSONSerialization.data(withJSONObject:input["profile"]!)),channels=try JSONDecoder().decode([Channel].self,from:JSONSerialization.data(withJSONObject:input["channels"] ?? [])); let out=evaluate(p,channels); try reply(["ok":true,"output":try object(out),"frc":try object(frcSnapshot(out)),"report":Array(gamepadReport(out)),"normalized":p.mappings.map { m in channels.first(where:{$0.id==m.source}).map { normalize($0,m) } ?? 0 }]) }
    } catch { try reply(["ok":false]) } } }
} catch { fputs(error.localizedDescription+"\n",stderr); exit(1) }
