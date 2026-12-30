import SwiftUI
import UniformTypeIdentifiers

extension View {
    func card() -> some View {
        padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(white: 0.09), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(white: 0.2)))
    }
}

struct RootView: View {
    @EnvironmentObject var m: AppModel
    var body: some View {
        TabView {
            DashboardView().tabItem { Label("Dashboard", systemImage: "chart.bar.fill") }
            ListView().tabItem { Label("Not Following Back", systemImage: "person.fill.xmark") }
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .disabled(m.status != nil)
        .overlay { if let s = m.status { ProgressView(s).padding(30).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16)) } }
        .fileImporter(isPresented: $m.picking, allowedContentTypes: [.zip, .json, .plainText]) { result in
            switch result {
            case .success(let url): Task { await m.importFile(url) }
            case .failure(let e): m.error = e.localizedDescription
            }
        }
        .alert("Something went wrong", isPresented: Binding(get: { m.error != nil }, set: { if !$0 { m.error = nil } })) {
            Button("OK") {}
        } message: { Text(m.error ?? "") }
    }
}

struct Stat: View {
    let title: String, value: String
    var body: some View {
        VStack(alignment: .leading) {
            Text(value).font(.title.bold()).contentTransition(.numericText())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.card()
    }
}

struct DashboardView: View {
    @EnvironmentObject var m: AppModel
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if let d = m.data {
                        LazyVGrid(columns: [GridItem(), GridItem()], spacing: 12) {
                            Stat(title: "Followers", value: d.followers.count.formatted())
                            Stat(title: "Following", value: d.following.count.formatted())
                            Stat(title: "Don’t follow back", value: m.notBack.count.formatted())
                            Stat(title: "Follow back", value: d.followBackCount.formatted())
                        }
                        Stat(title: "Follow-back rate", value: String(format: "%.1f%%", d.percentage))
                        Text("Imported \(d.date.formatted())").foregroundStyle(.secondary)
                        if d.skipped > 0 { Text("\(d.skipped) unreadable entries were skipped, so results may be incomplete.").foregroundStyle(.orange) }
                    } else {
                        ContentUnavailableView("No data yet", systemImage: "square.and.arrow.down", description: Text("Import your TikTok data export to begin."))
                    }
                    Button { m.picking = true } label: { Text("Import TikTok Data").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                }.padding().animation(.default, value: m.data)
            }.background(.black).navigationTitle("FOLLOWR")
        }
    }
}

struct ListView: View {
    @EnvironmentObject var m: AppModel
    @Environment(\.openURL) var openURL
    @State private var search = ""
    @State private var reverse = false
    var body: some View {
        NavigationStack {
            let found = search.isEmpty ? m.notBack : m.notBack.filter { $0.localizedCaseInsensitiveContains(search) }
            let rows = reverse ? Array(found.reversed()) : found
            List(rows, id: \.self) { name in
                Button {
                    if let url = URL(string: "https://www.tiktok.com/@\(name)") { openURL(url) }
                } label: {
                    HStack { Text("@\(name)"); Spacer(); Label("Open Profile", systemImage: "arrow.up.right").font(.caption) }
                }.foregroundStyle(.white)
            }
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView(m.data == nil ? "Import data first" : search.isEmpty ? "Everyone follows you back" : "No matches", systemImage: "person.2")
                }
            }
            .searchable(text: $search)
            .navigationTitle("\(rows.count) accounts")
            .toolbar { Button(reverse ? "Z–A" : "A–Z") { reverse.toggle() } }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var m: AppModel
    var body: some View {
        NavigationStack {
            Form {
                Section("Data") {
                    Button(m.data == nil ? "Import TikTok data" : "Re-import data") { m.picking = true }
                    LabeledContent("Last import", value: m.data?.date.formatted() ?? "Never")
                }
                Section("How to import") {
                    Text("In TikTok: Profile → menu → Settings and privacy → Account → Download your data. Choose JSON, request it, then download the ZIP to Files and import it here.")
                }
                Section("Privacy") {
                    Text("Everything is processed on this iPhone. No login, no uploads, no tracking. Opening a profile leaves the app.")
                }
                Section {
                    Button("Clear imported data (Reset App Data)", role: .destructive) { m.requestReset() }
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog("Reset app data?", isPresented: $m.confirmingReset, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) { m.confirmReset() }
            } message: {
                Text("Deletes imported followers, following, results, statistics and the import date. Your TikTok account and downloaded files aren’t touched.")
            }
        }
    }
}
