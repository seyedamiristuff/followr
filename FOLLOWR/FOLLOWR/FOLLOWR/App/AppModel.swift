import SwiftUI

@MainActor final class AppModel: ObservableObject {
    @Published private(set) var data: Snapshot?
    @Published private(set) var notBack: [String] = []
    @Published private(set) var status: String?
    @Published var error: String?
    @Published var picking = false
    @Published var confirmingReset = false
    private let store: Store

    init(store: Store = Store()) {
        self.store = store
        do { apply(try store.load()) }
        catch { self.error = "Saved data couldn’t be read. Re-import your export." }
    }
    private func apply(_ s: Snapshot?) {
        data = s
        notBack = s?.notFollowingBack ?? []
    }
    func importFile(_ url: URL) async {
        guard status == nil else { return }
        status = "Opening file…"
        defer { status = nil }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let result = try await Task.detached {
                try Importer.run(url) { step in Task { @MainActor in if self.status != nil { self.status = step } } }
            }.value
            status = "Saving…"
            try store.save(result)
            apply(result)
        } catch { self.error = "Import failed. " + error.localizedDescription }
    }
    func requestReset() { confirmingReset = true }
    func confirmReset() {
        do { try store.delete(); apply(nil) }
        catch { self.error = "Couldn’t delete the data: " + error.localizedDescription }
    }
}
