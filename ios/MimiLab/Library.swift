import SwiftUI
import SwiftData
import UniformTypeIdentifiers

extension Color {
    static let coral = Color(red: 0.88, green: 0.29, blue: 0.16)
    static let paper = Color(uiColor: .secondarySystemGroupedBackground)
}

@Model final class SavedVideo {
    @Attribute(.unique) var videoID: String
    var title: String
    var source: String
    var target: String
    var position = 0.0
    var updated = Date()
    var bookmarks: [Double] = []
    @Attribute(.externalStorage) var transcript: Data?
    init(_ id: String, source: String, target: String) {
        videoID = id
        title = id
        self.source = source
        self.target = target
    }
}

@main struct MimiLabApp: App {
    var body: some Scene {
        WindowGroup { Library().tint(.coral) }
            .modelContainer(for: SavedVideo.self)
    }
}

struct Library: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SavedVideo.updated, order: .reverse) private var videos: [SavedVideo]
    @State private var selected: SavedVideo?
    @State private var importing = false
    @State private var link = ""
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        importing = true
                    } label: {
                        Label("Import YouTube", systemImage: "plus.circle.fill")
                            .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 7)
                    }
                    .foregroundStyle(.white).listRowBackground(Color.coral)
                } header: {
                    Label("Listening library", systemImage: "waveform")
                }
                if videos.isEmpty {
                    Section("Try a lesson") {
                        Button { save("ewHktqEnxTQ", "ja", "zh-CN", true) } label: {
                            HStack {
                                Image(systemName: "headphones").font(.title).padding(12)
                                    .background(Color.coral.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("JLPT listening practice").foregroundStyle(.primary)
                                    Text("Japanese · Chinese translation").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } else {
                    Section("Recently saved") {
                        ForEach(videos.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }) { video in
                            Button { selected = video } label: {
                                HStack(spacing: 12) {
                                    AsyncImage(url: URL(string:"https://i.ytimg.com/vi/\(video.videoID)/mqdefault.jpg")) { image in
                                        image.resizable().scaledToFill()
                                    } placeholder: { Image(systemName:"play.rectangle.fill") }
                                    .frame(width: 100, height: 60).background(.quaternary).clipShape(RoundedRectangle(cornerRadius: 9))
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(video.title).font(.headline).lineLimit(2)
                                        Text("\(video.source.uppercased()) · \(Lesson.clock(video.position)) · \(video.bookmarks.count) saved lines")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }.buttonStyle(.plain)
                            .swipeActions {
                                Button("Remove", role: .destructive) { context.delete(video) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("MimiLab")
            .searchable(text: $query, prompt: "Find a lesson")
            .navigationDestination(item: $selected) { video in Practice(video: video).id(video.videoID) }
            .sheet(isPresented: $importing, onDismiss: { link = "" }) { ImportSheet(link: link, save: save) }
            .onOpenURL { url in
                guard url.scheme == "mimilab", url.host == "import",
                      let shared = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "url" })?.value,
                      let id = Lesson.videoID(shared) else { return }
                selected = nil
                link = id
                importing = true
            }
        }
    }

    private func save(_ id: String, _ source: String, _ target: String, _ open: Bool) {
        let video: SavedVideo
        if let old = videos.first(where: { $0.videoID == id }) {
            video = old
            if old.source != source || old.target != target { old.transcript = nil }
            old.source = source
            old.target = target
        } else {
            video = SavedVideo(id, source: source, target: target)
            context.insert(video)
        }
        video.updated = Date()
        importing = false
        link = ""
        if open { selected = video }
    }
}

struct ImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var link: String
    @State private var source = "auto"
    @State private var target = "zh-CN"
    let save: (String, String, String, Bool) -> Void
    private static let languages = Set(Locale.LanguageCode.isoLanguageCodes.map(\.identifier) + ["zh-CN","zh-TW","zh-Hans","zh-Hant","en-US","en-GB","pt-BR"])
        .map { ($0, Locale.current.localizedString(forIdentifier: $0) ?? $0) }
        .sorted { $0.1 < $1.1 }

    func picker(_ title: String, _ choice: Binding<String>, _ fallback: String, _ label: String) -> some View {
        Picker(title, selection: choice) {
            Text(label).tag(fallback)
            ForEach(Self.languages, id: \.0) { code, name in
                Text(name).tag(code)
            }
        }.pickerStyle(.navigationLink)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("YouTube link") {
                    TextField("Paste a link or video ID", text: $link)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    PasteButton(payloadType: String.self) { items in link = items.first ?? "" }
                    if !link.isEmpty && Lesson.videoID(link) == nil { Text("Check the YouTube link.").foregroundStyle(.red) }
                }
                Section {
                    picker("Captions", $source, "auto", "Auto")
                    picker("Translate to", $target, "off", "Off")
                } footer: {
                    Text("Auto uses an available YouTube caption track. MimiLab sends caption text to Google Translate when translation is on.")
                }
                Section {
                    Button("Start listening") { submit(true) }.font(.headline)
                    Button("Save for later") { submit(false) }
                }.disabled(Lesson.videoID(link) == nil)
            }
            .navigationTitle("Import video").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }
    func submit(_ open: Bool) {
        if let id = Lesson.videoID(link) { save(id, source, target, open) }
    }
}
