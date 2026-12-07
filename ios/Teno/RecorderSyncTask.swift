import Foundation
import CryptoKit

/// A checkpoint belongs to one account directory and one physical recorder file.
struct RecorderSyncTask: Codable {
    let device: String
    let directory: String
    let name: String
    let duration: Int
    let folder: String
    var total: Int64 = 0
    var highWater: Int64 = 0
    var failures = 0
    var retryAfter = Date.distantPast
    var fullRead = false
    struct CardFailure: Codable {
        let attempts: Int
        let reply: String
        let date: Date
    }
    // Optional so checkpoints written by earlier builds remain readable.
    private(set) var cardFailure: CardFailure?
    var skipped: Bool { (cardFailure?.attempts ?? 0) >= 3 }

    mutating func recordCardFailure(_ reply: String, at root: URL) throws {
        cardFailure = CardFailure(attempts:(cardFailure?.attempts ?? 0) + 1,reply:reply,date:Date())
        try save(root)
    }
    private var key: String {
        let parts = [device, directory, name, String(duration)]
        return SHA256.hash(data: Data(parts.joined(separator: "\n").utf8)).map { String(format:"%02x",$0) }.joined()
    }
    func metadata(_ root: URL) -> URL { root.appendingPathComponent(key + ".sync") }
    func part(_ root: URL) -> URL { root.appendingPathComponent(key + (fullRead ? ".replacement" : ".part")) }
    func stored(_ root: URL) -> Int64 { Int64((try? part(root).resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 0) }
    func save(_ root: URL) throws { try JSONEncoder().encode(self).write(to: metadata(root), options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication]) }
    func remove(_ root: URL) {
        for suffix in [".part",".replacement",".sync"] { try? FileManager.default.removeItem(at:root.appendingPathComponent(key + suffix)) }
    }
    static func open(_ root: URL, device: String, entry: JSONObject, folder: String) throws -> Self {
        let proposed = Self(device:device, directory:string(entry["dir"]), name:string(entry["name"]), duration:entry["duration"] as? Int ?? 0, folder:folder)
        let url = proposed.metadata(root)
        if FileManager.default.fileExists(atPath:url.path) { return try JSONDecoder().decode(Self.self,from:Data(contentsOf:url)) }
        try proposed.save(root)
        return proposed
    }
    static func pending(_ root: URL, device: String) -> [Self] {
        let files = (try? FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)) ?? []
        return files.filter { $0.pathExtension == "sync" }.compactMap { url in
            guard let data = try? Data(contentsOf:url), let item = try? JSONDecoder().decode(Self.self,from:data),
                  item.device == device, item.metadata(root) == url else { return nil }
            return item
        }
    }
    mutating func retry(_ root: URL, fresh: Bool) throws {
        let bytes = stored(root)
        failures = bytes > highWater ? 1 : min(failures + 1, 3)
        highWater = max(highWater, bytes)
        fullRead = fullRead || fresh
        retryAfter = Date().addingTimeInterval(failures >= 3 ? 120 : failures == 2 ? 5 : 1)
        try save(root)
    }
    // Reread the boundary. A legacy firmware can reply to a resume request by restarting at zero.
    func offset(_ root: URL) -> Int64 { fullRead ? 0 : max(0, min(total, stored(root)) - 4096) }

    static func append(_ data: Data, handle: FileHandle, cursor: inout Int64, saved: inout Int64, total: Int64) throws {
        guard cursor >= 0, cursor <= saved, Int64(data.count) <= total - cursor else { throw RuntimeFailure("JWD_DATA","Unexpected recorder data length") }
        let overlap = Int(min(Int64(data.count), saved - cursor))
        if overlap > 0 {
            let old = try handle.read(upToCount:overlap) ?? Data()
            guard old == data.prefix(overlap) else { throw RuntimeFailure("JWD_DATA","Recorder checkpoint differs") }
        }
        if overlap < data.count { try handle.write(contentsOf:data.dropFirst(overlap)) }
        cursor += Int64(data.count)
        saved = max(saved,cursor)
    }
    static func integrity(_ url: URL) throws -> (String, String) {
        let file = try FileHandle(forReadingFrom:url)
        defer { try? file.close() }
        var crc: UInt32 = 0
        var sha = SHA256()
        while let bytes = try file.read(upToCount:262144), !bytes.isEmpty {
            crc = StrictAudio.updateCRC32(crc,bytes:bytes)
            sha.update(data:bytes)
        }
        return (String(format:"%08X",crc),sha.finalize().map { String(format:"%02x",$0) }.joined())
    }
}
