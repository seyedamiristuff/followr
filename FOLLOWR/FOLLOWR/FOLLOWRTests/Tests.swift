import XCTest
import ZIPFoundation
@testable import FOLLOWR

final class Tests: XCTestCase {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let good = #"{"Activity":{"Follower List":{"FansList":[{"UserName":"A"},{"UserName":"a"}]},"Following List":{"Following":[{"UserName":"a"},{"UserName":"b"}]}}}"#
    override func setUpWithError() throws { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: dir) }
    func file(_ name: String, _ text: String) throws -> URL {
        let u = dir.appending(path: name)
        try text.write(to: u, atomically: true, encoding: .utf8)
        return u
    }
    func zip(_ entries: [String: String]) throws -> URL {
        let u = dir.appending(path: UUID().uuidString + ".zip")
        let a = try Archive(url: u, accessMode: .create)
        for (name, text) in entries {
            let d = Data(text.utf8)
            try a.addEntry(with: name, type: .file, uncompressedSize: Int64(d.count)) { p, s in d.subdata(in: Int(p)..<Int(p) + s) }
        }
        return u
    }
    func testJSONNormalizesAndCompares() throws {
        let s = try Importer.run(file("data.json", good))
        XCTAssertEqual(s.followers, ["a"])
        XCTAssertEqual(s.notFollowingBack, ["b"])
        XCTAssertEqual(s.percentage, 50)
    }
    func testNestedZipAndTXT() throws {
        let s = try Importer.run(zip(["x/y/Follower.txt": "Date: 1\nUsername: a", "x/Following.txt": "Username: a\nUsername: c"]))
        XCTAssertEqual(s.notFollowingBack, ["c"])
        XCTAssertEqual(try Importer.run(zip(["n/d.json": good])).following, ["a", "b"])
    }
    func testFailures() throws {
        for (name, text) in [("a.json", "{"), ("a.csv", "x"), ("a.zip", "junk"), ("a.json", "{}"),
                             ("Following.txt", "Username: a"), ("Follower.txt", "Username: a"),
                             ("b.json", #"{"Follower List":[],"Following List":[]}"#),
                             ("c.json", #"{"Follower List":[{"id":1}],"Following List":[{"UserName":"a"}]}"#)] {
            XCTAssertThrowsError(try Importer.run(file(name, text)), "\(name) \(text)")
        }
        XCTAssertThrowsError(try Importer.run(zip(["d.json": good]), maxBytes: 10))
    }
    func testEdgeAndLargeComparisons() {
        let many = (0..<100_000).map { "u\($0)" }
        XCTAssertEqual(Snapshot(followers: [], following: ["a"], date: .now).notFollowingBack, ["a"])
        XCTAssertTrue(Snapshot(followers: ["a"], following: [], date: .now).notFollowingBack.isEmpty)
        XCTAssertTrue(Snapshot(followers: many, following: many, date: .now).notFollowingBack.isEmpty)
    }
    @MainActor func testPersistenceReimportAndReset() async throws {
        let store = Store(url: dir.appending(path: "store.json"))
        let model = AppModel(store: store)
        await model.importFile(try file("1.json", good))
        XCTAssertEqual(AppModel(store: store).notBack, ["b"])
        await model.importFile(try file("2.json", good.replacingOccurrences(of: "\"b\"", with: "\"z\"")))
        XCTAssertEqual(AppModel(store: store).notBack, ["z"])
        model.requestReset()
        XCTAssertNotNil(try store.load())
        model.confirmReset()
        XCTAssertNil(model.data)
        XCTAssertTrue(model.notBack.isEmpty)
        XCTAssertNil(AppModel(store: store).data)
    }
}
