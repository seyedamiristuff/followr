import Foundation
import ZIPFoundation

/// Reads entries straight into memory: nothing is extracted to disk, so there is no path traversal or temp cleanup.
enum Importer {
    static func run(_ url: URL, maxBytes: Int = 200_000_000, progress: (String) -> Void = { _ in }) throws -> Snapshot {
        let ext = url.pathExtension.lowercased()
        guard ["zip", "json", "txt"].contains(ext) else { throw ImportError("Unsupported file type. Choose a ZIP, JSON or TXT file.") }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        let tooBig = ImportError("This file is too large to import safely. Request only your profile data from TikTok.")
        var parsed = Parsed()
        if ext == "zip" {
            progress("Extracting archive…")
            let archive: Archive
            do { archive = try Archive(url: url, accessMode: .read) }
            catch { throw ImportError("This ZIP archive is invalid or damaged.") }
            var total = 0, count = 0
            for entry in archive where entry.type == .file {
                count += 1
                if count > 10_000 { throw tooBig }
                let name = entry.path.lowercased()
                guard name.hasSuffix(".json") || (name.hasSuffix(".txt") && Parsed.kind(of: (name as NSString).lastPathComponent) != nil) else { continue }
                progress("Reading follower and following information…")
                var data = Data()
                do {
                    _ = try archive.extract(entry) { chunk in
                        total += chunk.count
                        if total > maxBytes { throw tooBig }
                        data.append(chunk)
                    }
                } catch let e as ImportError { throw e }
                catch { throw ImportError("The archive could not be extracted. Download it again.") }
                try parsed.file(named: entry.path, data: data)
            }
        } else {
            if size > maxBytes { throw tooBig }
            progress("Reading file…")
            try parsed.file(named: url.lastPathComponent, data: Data(contentsOf: url))
        }
        progress("Comparing accounts…")
        return try parsed.snapshot()
    }
}
