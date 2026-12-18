import SwiftUI
import WebKit
import AVFoundation

@MainActor final class Playback: ObservableObject {
    @Published var position = 0.0
    @Published var duration = 0.0
    @Published var playing = false
    @Published var rates: [Double] = [1]
    @Published var rate = 1.0
    @Published var error: String?
    @Published var title = ""
    weak var web: WKWebView?
    func run(_ command: String) { web?.evaluateJavaScript("if(window.p && p.playVideo){p." + command + "}") }
    func pause() { run("pauseVideo()") }
    func toggle() { run(playing ? "pauseVideo()" : "playVideo()") }
    func seek(_ time: Double) {
        position = max(0, time)
        run("seekTo(\(position),true);p.playVideo()")
    }
}

struct Video: UIViewRepresentable {
    let id: String
    let start: Int
    let playback: Playback

    final class Bridge: NSObject, WKScriptMessageHandler {
        let player: Playback
        init(_ player: Playback) { self.player = player }
        @MainActor func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, let data = message.body as? [String:Any] else { return }
            if let error = data["error"] as? Int {
                player.error = "YouTube couldn’t play this embed (\(error))."
                return
            }
            if let rates = data["rates"] as? [Double], !rates.isEmpty { player.rates = rates }
            if let title = data["title"] as? String, !title.isEmpty { player.title = title }
            guard let state = data["state"] as? Int else { return }
            player.playing = state == 1
            player.duration = data["duration"] as? Double ?? 0
            player.rate = data["rate"] as? Double ?? 1
            if [0,1,2].contains(state), let value = data["time"] as? Double {
                player.position = value
            }
        }
    }
    func makeCoordinator() -> Bridge { Bridge(playback) }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "events")
        let view = WKWebView(frame: .zero, configuration: config)
        playback.web = view
        view.scrollView.isScrollEnabled = false
        view.isOpaque = false
        let origin = "https://" + (Bundle.main.bundleIdentifier ?? "com.chinazane.MimiLab").lowercased()
        let html = """
        <!doctype html><meta name="viewport" content="width=device-width, initial-scale=1">
        <style>html,body,#yt{margin:0;width:100%;height:100%;background:black;border:0}</style>
        <div id="yt"></div><script>
        const send = value => window.webkit.messageHandlers.events.postMessage(value);
        function onYouTubeIframeAPIReady(){
          window.p=new YT.Player('yt',{videoId:'\(id)',playerVars:{playsinline:1,start:\(start),origin:'\(origin)'},events:{
            onReady:()=>{
              send({rates:p.getAvailablePlaybackRates(),title:p.getVideoData().title});
              setInterval(()=>send({state:p.getPlayerState(),time:p.getCurrentTime(),duration:p.getDuration(),rate:p.getPlaybackRate()}),250);
            },
            onStateChange:()=>send({title:p.getVideoData().title,rates:p.getAvailablePlaybackRates()}),
            onError:e=>send({error:e.data})
          }});
        }
        </script><script src="https://www.youtube.com/iframe_api" onerror="send({error:-1})"></script>
        """
        view.loadHTMLString(html, baseURL: URL(string: origin + "/"))
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    static func dismantleUIView(_ view: WKWebView, coordinator: Bridge) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "events")
        view.loadHTMLString("", baseURL: nil)
    }
}

@MainActor final class Shadow: ObservableObject {
    @Published var recording = false
    @Published var available = false
    @Published var error: String?
    private var recorder: AVAudioRecorder?
    private var audio: AVAudioPlayer?
    private let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".m4a")

    func record() async {
        guard await AVAudioApplication.requestRecordPermission() else {
            error = "Enable Microphone for MimiLab in Settings."
            return
        }
        guard !Task.isCancelled else { return }
        audio?.stop()
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, options: [.defaultToSpeaker])
            try session.setActive(true)
            recorder = try AVAudioRecorder(url: file, settings: [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1
            ])
            available = false
            recording = recorder?.record() == true
            if !recording { stop(); error = "Couldn’t start recording." }
        } catch { stop(); self.error = error.localizedDescription }
    }
    func stop() {
        recorder?.stop()
        available = available || recording
        recording = false
        recorder = nil
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.playback)
    }
    func replay() {
        do {
            audio = try AVAudioPlayer(contentsOf: file)
            audio?.play()
        } catch { self.error = error.localizedDescription }
    }
    func close() {
        if recording { stop() }
        audio?.stop()
        try? FileManager.default.removeItem(at: file)
    }
}
