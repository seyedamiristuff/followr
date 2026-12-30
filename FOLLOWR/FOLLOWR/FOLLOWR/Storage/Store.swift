import Foundation

struct Snapshot: Codable, Equatable {
    var followers: [String]
    var following: [String]
    var date: Date
    var skipped = 0
    var notFollowingBack: [String] { Set(following).subtracting(followers).sorted() }
    var followBackCount: Int { Set(following).intersection(followers).count }
    var percentage: Double { following.isEmpty ? 0 : Double(followBackCount) / Double(following.count) * 100 }
}

struct Store {
    var url = URL.applicationSupportDirectory.appending(path: "followr.json")
    func load() throws -> Snapshot? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: url))
    }
    func save(_ s: Snapshot) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(s).write(to: url, options: [.atomic, .completeFileProtection])
    }
    func delete() throws {
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }
}
