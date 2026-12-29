import Foundation
import Darwin
import CryptoKit

public final class ProfileStore {
    public let root: URL; public let directory: URL; private var lockFD: Int32 = -1
    public var fault: ((String) throws -> Void)?
    public init(root: URL) throws {
        self.root=URL(fileURLWithPath:Self.normalized(root.path),isDirectory:true); directory=self.root.appendingPathComponent("native-v1",isDirectory:true)
        try Self.noLinks(self.root); try FileManager.default.createDirectory(at:self.root,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]); try Self.noLinks(directory)
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]);try Self.noLinks(directory)
        let lock=directory.appendingPathComponent("writer.lock"); lockFD=Darwin.open(lock.path,O_CREAT|O_RDWR|O_NOFOLLOW,0o600)
        guard lockFD>=0 else { throw RadioError("Cannot open the native store lock.") }
        guard flock(lockFD,LOCK_EX|LOCK_NB)==0 else { Darwin.close(lockFD); lockFD = -1; throw RadioError("Another native RadioBridge instance is using this store.") }
    }
    deinit { if lockFD>=0 { flock(lockFD,LOCK_UN); Darwin.close(lockFD) } }
    public static func noLinks(_ url: URL) throws {
        var p=Self.normalized(url.path)
        while p != "/" { var s=stat(); if lstat(p,&s)==0 { guard s.st_mode&S_IFMT != S_IFLNK else { throw RadioError("Symbolic links are not allowed in configuration storage.") } } else if errno != ENOENT { throw RadioError("Configuration path is inaccessible.") }; p=(p as NSString).deletingLastPathComponent }
    }
    public static func normalized(_ path:String)->String { var parts=[Substring]();for part in path.split(separator:"/") { if part=="." { continue };if part==".." { if !parts.isEmpty { parts.removeLast() } } else { parts.append(part) } };return "/"+parts.joined(separator:"/") }
    private static func exists(_ url: URL) throws -> Bool { try noLinks(url); var s=stat(); if lstat(url.path,&s)==0 { guard s.st_mode&S_IFMT==S_IFREG else { throw RadioError("Configuration is not a regular file.") }; guard s.st_size<=1_024_000 else { throw RadioError("Configuration is too large.") }; return true }; if errno==ENOENT { return false }; throw RadioError("Cannot read configuration.") }
    public static func read(_ url: URL) throws -> Data { guard try exists(url) else { throw CocoaError(.fileReadNoSuchFile) }; return try Data(contentsOf:url,options:.mappedIfSafe) }
    public static func atomic(_ data: Data, to url: URL) throws {
        try noLinks(url); let parent=url.deletingLastPathComponent(); try noLinks(parent)
        let temp=parent.appendingPathComponent(".write-"+UUID().uuidString); let fd=Darwin.open(temp.path,O_CREAT|O_EXCL|O_WRONLY|O_NOFOLLOW,0o600); guard fd>=0 else { throw RadioError("Cannot create an atomic configuration write.") }
        defer { Darwin.close(fd); try? FileManager.default.removeItem(at:temp) }
        try data.withUnsafeBytes { raw in var offset=0; while offset<raw.count { let n=Darwin.write(fd,raw.baseAddress!.advanced(by:offset),raw.count-offset); guard n>0 else { throw RadioError("Configuration write failed.") }; offset += n } }
        guard fsync(fd)==0,rename(temp.path,url.path)==0 else { throw RadioError("Configuration activation failed.") }
        let d=Darwin.open(parent.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW); if d>=0 { defer { Darwin.close(d) }; guard fsync(d)==0 else { throw RadioError("Configuration directory sync failed.") } }
    }
    public func load(legacyRunning: () -> Bool = { false }) throws -> Profile {
        let active=directory.appendingPathComponent("profile.json")
        if try Self.exists(active) { return try Profile.parse(Self.read(active)) }
        guard !legacyRunning() else { throw RadioError("Quit the Electron RadioBridge before importing its configuration.") }
        let source=root.appendingPathComponent("profile.json")
        guard try Self.exists(source) else { return Profile() }
        let bytes=try Self.read(source),p=try Profile.parse(bytes)
        let backup=directory.appendingPathComponent("legacy-profile.json")
        if try Self.exists(backup) { guard try Self.read(backup)==bytes else { throw RadioError("The original profile changed after a previous migration attempt. Export a recovery copy before reconciling it.") } }
        else { try Self.atomic(bytes,to:backup) }
        guard try Self.read(backup)==bytes else { throw RadioError("Legacy backup verification failed.") }
        try fault?("afterBackup")
        let encoded=try p.data(), staging=directory.appendingPathComponent("migration.pending.json")
        try Self.atomic(encoded,to:staging); guard try Profile.parse(Self.read(staging))==p else { throw RadioError("Migrated profile verification failed.") }
        try fault?("beforeActivation")
        guard !legacyRunning(),try Self.read(source)==bytes else { throw RadioError("The original profile changed during migration. It has not been activated.") }
        try Self.atomic(encoded,to:active); guard try Profile.parse(Self.read(active))==p else { throw RadioError("Activated profile verification failed.") }
        return p
    }
    public func save(_ p: Profile) throws { let data=try p.data(); try fault?("beforeSave"); try Self.atomic(data,to:directory.appendingPathComponent("profile.json")); guard try Profile.parse(Self.read(directory.appendingPathComponent("profile.json")))==p.validated() else { throw RadioError("Saved profile verification failed.") } }
    public func export(_ p: Profile, to destination: URL) throws {
        let d=Self.normalized(destination.path).lowercased(),r=root.path.lowercased(); guard destination.path.hasPrefix("/"),d != r,!d.hasPrefix(r+"/") else { throw RadioError("Choose a recovery destination outside the configuration store.") }
        try Self.atomic(p.data(),to:destination)
    }
    public static func digest(_ data: Data) -> String { SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined() }
}
