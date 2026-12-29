import Foundation
import Darwin
import RadioCore

// GUI-reference clones reject normal launches before loading Electron/AppKit.
let arguments=CommandLine.arguments
func refuse()->Never { fputs("RadioElectronFixtureRejected:v1\n",stderr);exit(78) }
guard Bundle.main.object(forInfoDictionaryKey:"NativeMigrationFixtureOnly") as? Bool == true,
      arguments.contains("--fixture"),arguments.contains("--use-mock-keychain"),let index=arguments.firstIndex(of:"--root"),index+1<arguments.count,
      arguments[index+1].hasPrefix("/private/tmp/radiobridge-fixture-"),
      ProfileStore.normalized(arguments[index+1])==arguments[index+1],
      (try? ProfileStore.noLinks(URL(fileURLWithPath:arguments[index+1]))) != nil
else { refuse() }
// Keep the running executable bound to the signed app's CFBundleExecutable.
// Electron v39.8.10 exports this C entry point (electron_library_main.h).
let framework=Bundle.main.bundleURL.appendingPathComponent("Contents/Frameworks/Electron Framework.framework/Versions/A/Electron Framework").path
guard let library=dlopen(framework,RTLD_NOW|RTLD_GLOBAL),let symbol=dlsym(library,"ElectronMain") else {
    fputs("Fixture framework entry unavailable.\n",stderr)
    if let message=dlerror() { fputs(String(cString:message)+"\n",stderr) }
    exit(127)
}
typealias ElectronEntry = @convention(c) (Int32,UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> Int32
let electronMain=unsafeBitCast(symbol,to:ElectronEntry.self)
var pointers:[UnsafeMutablePointer<CChar>?]=arguments.map{strdup($0)}+[nil]
let code=pointers.withUnsafeMutableBufferPointer { electronMain(Int32(arguments.count),$0.baseAddress) }
for pointer in pointers { free(pointer) }
exit(code)
