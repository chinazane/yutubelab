import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct Practice: View {
    let video: SavedVideo
    @Environment(\.scenePhase) var phase
    @StateObject private var player = Playback()
    @StateObject private var mic = Shadow()
    @AppStorage("kana") private var kana = true
    @AppStorage("romaji") private var romaji = true
    @AppStorage("translated") private var translated = true
    @State private var cues: [Cue] = []
    @State private var follow = true
    @State private var loop: Int?
    @State private var loading = true
    @State private var message: String?
    @State private var importing = false
    @State private var explain: Int?
    @State private var loadID = UUID()
    @State private var input: [Cue]?
    @State private var scrub: Double?
    @State private var recordingTask: Task<Void,Never>?
    private var active: Int? { Lesson.index(cues, at: player.position) }
    private var index: Int { active ?? 0 }

    var body: some View {
        VStack(spacing: 0) {
            Video(id: video.videoID, start: Int(video.position), playback: player)
                .aspectRatio(16/9, contentMode: .fit).frame(minHeight: 200).background(.black)
            if let error = player.error {
                Link(error + " Open YouTube", destination: URL(string: "https://youtu.be/"+video.videoID)!)
                    .font(.caption).padding(6)
            }
            transcriptHeader
            Divider()
            if cues.isEmpty {
                ScrollView {
                    VStack(spacing: 14) {
                        if loading { ProgressView("Loading captions…").padding() }
                        if let message { Text(message).font(.callout) }
                        if !loading { Button("Retry captions") { input = nil; loadID = UUID() } }
                        Button("Import SRT or VTT") { importing = true }
                    }.padding().frame(maxWidth: .infinity)
                }
            } else { transcript }
            controls
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(video.title).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu {
                Button("Import SRT or VTT", systemImage: "doc") { importing = true }
                if !video.bookmarks.isEmpty {
                    Section("Saved lines") {
                        ForEach(video.bookmarks.sorted(), id: \.self) { mark in
                            Button(Lesson.clock(mark)) { loop = nil; player.seek(mark); follow = true }
                        }
                    }
                }
            } label: { Image(systemName: "ellipsis.circle") }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let lines = Lesson.subtitles(try String(contentsOf: url, encoding: .utf8))
                guard !lines.isEmpty else { throw API.Problem(message: "Choose a timed SRT or VTT file.") }
                input = lines
                loadID = UUID()
            } catch { mic.error = error.localizedDescription }
        }
        .alert("MimiLab", isPresented: Binding(get: { mic.error != nil }, set: { if !$0 { mic.error = nil } })) {
            Button("OK") {}
        } message: { Text(mic.error ?? "") }
        .task(id: loadID) { await load() }
        .onChange(of: player.title) { _, title in if !title.isEmpty { video.title = title } }
        .onChange(of: player.position) { _, time in
            if abs(video.position-time) >= 5 { video.position = time }
            if let loop, cues.indices.contains(loop), player.playing {
                let next = loop+1 < cues.count ? cues[loop+1].t : player.duration
                let end = min(cues[loop].end ?? next, next)
                if end > cues[loop].t && time >= end { player.seek(cues[loop].t) }
            }
        }
        .onChange(of: phase) { _, state in
            if state == .background { player.pause(); video.position = player.position; if mic.recording { mic.stop() } }
        }
        .onDisappear {
            video.position = player.position
            recordingTask?.cancel()
            mic.close()
            player.pause()
        }
    }

    private var transcriptHeader: some View {
        HStack {
            Text("Transcript").font(.headline)
            Spacer()
            Button { follow.toggle() } label: {
                Label("Follow", systemImage: follow ? "scope" : "circle.dashed").font(.subheadline.weight(.medium))
            }.tint(follow ? Color.coral : .secondary)
            Menu {
                if cues.first?.words != nil {
                    Toggle("Furigana", isOn: $kana)
                    Toggle("Romaji", isOn: $romaji)
                }
                if video.target != "off" { Toggle("Translation", isOn: $translated) }
                Button("Import subtitles") { importing = true }
            } label: { Image(systemName: "slider.horizontal.3").frame(width: 40, height: 44) }
        }.padding(.horizontal, 16).background(Color.paper)
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 6) {
                    if let message { Text(message).font(.caption).padding(6) }
                    ForEach(cues.indices, id: \.self) { i in
                        line(i).id(i)
                    }
                }.padding(10)
            }
            .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in follow = false })
            .onAppear { proxy.scrollTo(index, anchor: .center) }
            .onChange(of: active) { _, _ in
                if follow { withAnimation(.easeOut(duration: 0.22)) { proxy.scrollTo(index, anchor: .center) } }
            }
            .onChange(of: follow) { _, enabled in if enabled { proxy.scrollTo(index, anchor: .center) } }
        }
    }

    private func line(_ i: Int) -> some View {
        let cue = cues[i]
        let saved = video.bookmarks.contains(cue.t)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Lesson.clock(cue.t)).font(.caption.monospacedDigit().bold())
                    .foregroundStyle(i == active ? Color.coral : .secondary)
                Spacer()
                if cue.words != nil {
                    Button("Explain") { explain = explain == i ? nil : i }.font(.caption.bold())
                }
                Button {
                    if saved { video.bookmarks.removeAll { $0 == cue.t } }
                    else { video.bookmarks.append(cue.t) }
                } label: { Image(systemName: saved ? "bookmark.fill" : "bookmark").frame(width: 32, height: 32) }
                .accessibilityLabel(saved ? "Remove bookmark" : "Save line")
            }
            Button { jump(i) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    if let words = cue.words {
                        WordWrap {
                            ForEach(words.indices, id: \.self) { j in
                                if words[j].count >= 5 {
                                    WordView(word: words[j], kana: kana, romaji: romaji, active: i == active)
                                }
                            }
                        }
                    } else { Text(cue.text).font(.title3.weight(.medium)) }
                    if translated, let text = cue.translation {
                        Text(text).font(.body).foregroundStyle(.secondary)
                    }
                }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if explain == i, let words = cue.words {
                ForEach(words.indices, id: \.self) { j in
                    if words[j].count >= 5 && words[j][3] != "記号" {
                        Text("\(words[j][0])   ·   \(words[j][3])   ·   \(words[j][4])").font(.subheadline)
                    }
                }
            }
        }.padding(.horizontal, 14).padding(.vertical, 9)
        .background(i == active ? Color.coral.opacity(0.12) : Color.paper, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(i == active ? Color.coral.opacity(0.6) : .clear))
    }

    private func jump(_ i: Int) {
        guard !cues.isEmpty else { return }
        let n = max(0, min(i, cues.count-1))
        if loop != nil { loop = n }
        follow = true
        player.seek(cues[n].t)
    }

    private var controls: some View {
        VStack(spacing: 4) {
            HStack {
                Text(Lesson.clock(scrub ?? player.position))
                Slider(value: Binding(get: { min(scrub ?? player.position, max(player.duration,1)) }, set: { scrub = $0 }),
                       in: 0...max(player.duration,1), onEditingChanged: { editing in
                    if !editing, let destination = scrub { loop = nil; player.seek(destination); scrub = nil }
                }).disabled(player.duration <= 0)
                Text(Lesson.clock(player.duration))
            }.font(.caption.monospacedDigit())
            HStack {
                Button {
                    if loop != nil { loop = nil } else { loop = index; jump(index) }
                } label: { Image(systemName: "repeat.1").foregroundStyle(loop == nil ? Color.primary : .coral) }
                    .disabled(cues.isEmpty).accessibilityLabel("Repeat line")
                Spacer()
                Button { jump(index-1) } label: { Image(systemName: "backward.end.fill") }.accessibilityLabel("Previous")
                Spacer()
                Button { player.toggle() } label: {
                    Image(systemName: player.playing ? "pause.fill" : "play.fill").foregroundStyle(.white)
                        .frame(width: 50, height: 50).background(Color.coral, in: Circle())
                }.accessibilityLabel(player.playing ? "Pause" : "Play")
                Spacer()
                Button { jump(active == nil ? 0 : index+1) } label: { Image(systemName: "forward.end.fill") }.accessibilityLabel("Next")
                Spacer()
                Menu {
                    ForEach(player.rates, id: \.self) { rate in
                        Button(String(format: "%g×",rate)) { player.run("setPlaybackRate(\(rate))") }
                    }
                } label: { Text(String(format: "%g×",player.rate)).font(.body.bold()) }
            }.font(.title3).tint(.primary).disabled(mic.recording)
            HStack {
                Button {
                    if mic.recording { mic.stop() }
                    else { player.pause(); recordingTask = Task { await mic.record() } }
                } label: { Label(mic.recording ? "Stop recording" : "Shadow", systemImage: mic.recording ? "stop.circle.fill" : "mic.fill") }
                if mic.available && !mic.recording {
                    Spacer()
                    Button("Hear my voice") { player.pause(); mic.replay() }
                }
            }.font(.subheadline.weight(.semibold)).frame(minHeight: 36)
        }.padding(.horizontal, 20).padding(.top, 5).background(.regularMaterial)
    }

    @MainActor private func load() async {
        loading = true
        message = nil
        loop = nil
        video.updated = Date()
        if player.duration == 0 { player.position = video.position }
        do {
            if input == nil, let cached = video.transcript, let saved = try? JSONDecoder().decode([Cue].self, from: cached) {
                cues = saved
            } else {
                let loaded = try await API.lesson(video.videoID, language: video.source, subtitles: input)
                try Task.checkCancellation()
                cues = loaded
                video.transcript = try JSONEncoder().encode(cues)
            }
            loading = false
            guard video.target != "off" else { return }
            let from = cues.first?.lang ?? video.source
            for start in stride(from: 0, to: cues.count, by: 20) {
                let range = start..<min(start+20, cues.count)
                if cues[range].allSatisfy({ $0.translation != nil }) { continue }
                let texts = cues[range].map { $0.text.replacingOccurrences(of: "\n", with: " ") }
                let result: [String] = try await API.post("translate", body: ["text":texts,"from":from,"to":video.target])
                try Task.checkCancellation()
                guard result.count == texts.count else { throw API.Problem(message: "Translation unavailable.") }
                for i in range { cues[i].translation = result[i-start] }
                if start % 200 == 0 || range.upperBound == cues.count { video.transcript = try JSONEncoder().encode(cues) }
            }
        } catch {
            if !Task.isCancelled { message = error.localizedDescription; loading = false }
        }
    }
}

struct WordView: View {
    let word: [String]
    let kana, romaji, active: Bool
    var body: some View {
        VStack(spacing: 2) {
            if kana { Text(word[1].isEmpty ? " " : word[1]).font(.caption2).foregroundStyle(.secondary) }
            Text(word[0]).font(.title3.bold())
                .background(alignment: .bottom) {
                    if active {
                        let color: Color = ["名詞":.yellow,"動詞":.green,"助詞":.teal][word[3]] ?? .clear
                        color.opacity(0.5).frame(height: 5)
                    }
                }
            if romaji { Text(word[2].isEmpty ? " " : word[2]).font(.caption).foregroundStyle(.secondary) }
        }
    }
}

struct WordWrap: Layout {
    func layout(_ width: CGFloat, _ views: Subviews) -> ([CGPoint], CGSize) {
        var points = [CGPoint]()
        var x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0
        for view in views {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += height + 9; height = 0 }
            points.append(CGPoint(x:x,y:y))
            height = max(height, size.height)
            x += size.width + 8
        }
        return (points, CGSize(width: width, height: y+height))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(proposal.width ?? 320, subviews).1
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view,point) in zip(subviews,layout(bounds.width,subviews).0) {
            view.place(at: CGPoint(x:bounds.minX+point.x,y:bounds.minY+point.y), anchor:.topLeading, proposal:.unspecified)
        }
    }
}
