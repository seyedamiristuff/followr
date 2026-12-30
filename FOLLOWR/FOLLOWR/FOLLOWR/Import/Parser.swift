import Foundation

struct ImportError: LocalizedError {
    let message: String
    init(_ m: String) { message = m }
    var errorDescription: String? { message }
}

enum Kind: Hashable { case followers, following }

struct Parsed {
    var names: [Kind: Set<String>] = [:]
    var found: Set<Kind> = []
    var bad: [Kind: Int] = [:]

    static func normalize(_ raw: String) -> String? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if s.hasPrefix("@") { s.removeFirst() }
        return s != "n/a" && s.range(of: "^[a-z0-9._]{1,64}$", options: .regularExpression) != nil ? s : nil
    }

    mutating func add(_ raw: String?, _ kind: Kind) {
        if let n = raw.flatMap(Parsed.normalize) { names[kind, default: []].insert(n) }
        else { bad[kind, default: 0] += 1 }
    }

    static func kind(of label: String) -> Kind? {
        let k = label.lowercased().filter(\.isLetter)
        if k.contains("count") || k.contains("hashtag") { return nil }
        if k.contains("following") { return .following }
        return k.contains("follower") || k.contains("fanslist") ? .followers : nil
    }

    mutating func json(_ value: Any, _ current: Kind? = nil) {
        if let dict = value as? [String: Any] {
            if let k = current, let user = dict.first(where: { $0.key.lowercased() == "username" }) {
                add(user.value as? String, k)
                return
            }
            for (key, child) in dict {
                let k = Parsed.kind(of: key)
                if let k, child is [Any] || child is [String: Any] || child is NSNull { found.insert(k) }
                json(child, k ?? current)
            }
        } else if let array = value as? [Any] {
            for item in array {
                if let k = current, let s = item as? String { add(s, k) }
                else if let k = current, let d = item as? [String: Any],
                        !d.keys.contains(where: { $0.lowercased() == "username" }) { bad[k, default: 0] += 1 }
                else { json(item, current) }
            }
        }
    }

    mutating func file(named name: String, data: Data) throws {
        let base = (name as NSString).lastPathComponent
        if base.lowercased().hasSuffix(".json") {
            guard let object = try? JSONSerialization.jsonObject(with: data) else {
                throw ImportError("\(base) is damaged or is not valid JSON.")
            }
            json(object, Parsed.kind(of: (base as NSString).deletingPathExtension))
        } else if base.lowercased().hasSuffix(".txt"), let k = Parsed.kind(of: base) {
            guard let text = String(data: data, encoding: .utf8) else { throw ImportError("\(base) is not readable text.") }
            found.insert(k)
            var matched = 0
            for line in text.split(whereSeparator: \.isNewline) {
                let parts = line.split(separator: ":", maxSplits: 1)
                if parts.count == 2, parts[0].trimmingCharacters(in: .whitespaces).lowercased() == "username" {
                    add(String(parts[1]), k)
                    matched += 1
                }
            }
            let lower = text.lowercased()
            if matched == 0, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !lower.hasPrefix("no data") {
                throw ImportError("\(base) has an unsupported TXT layout (no “Username:” lines).")
            }
        }
    }

    func snapshot(date: Date = .now) throws -> Snapshot {
        if found.isEmpty { throw ImportError("No follower or following data found. Choose your TikTok data export.") }
        if !found.contains(.followers) { throw ImportError("Follower data is missing, so an accurate comparison isn’t possible.") }
        if !found.contains(.following) { throw ImportError("Following data is missing, so an accurate comparison isn’t possible.") }
        for k in found where names[k, default: []].isEmpty && bad[k, default: 0] > 0 {
            throw ImportError("The export’s account entries are in a format FOLLOWR doesn’t recognise.")
        }
        let a = names[.followers] ?? [], b = names[.following] ?? []
        if a.isEmpty && b.isEmpty { throw ImportError("The export is empty: it lists no followers or following.") }
        return Snapshot(followers: a.sorted(), following: b.sorted(), date: date, skipped: bad.values.reduce(0, +))
    }
}
