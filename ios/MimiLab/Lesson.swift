import Foundation

struct Cue: Codable {
    let t: Double
    let end: Double?
    let text: String
    var lang: String?
    var words: [[String]]?
    var translation: String?
}

enum Lesson {
    static func videoID(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        func valid(_ id: String?) -> String? {
            guard let id, id.range(of: #"^[A-Za-z0-9_-]{11}$"#, options: .regularExpression) != nil else { return nil }
            return id
        }
        if let id = valid(value) { return id }
        guard let parts = URLComponents(string: value.contains("://") ? value : "https://" + value),
              let host = parts.host?.lowercased() else { return nil }
        let path = parts.path.split(separator: "/").map(String.init)
        if host == "youtu.be" { return valid(path.first) }
        guard host == "youtube.com" || host.hasSuffix(".youtube.com") || host == "www.youtube-nocookie.com" else { return nil }
        if path.count >= 2 && ["shorts","embed","live"].contains(path[0]) { return valid(path[1]) }
        return valid(parts.queryItems?.first { $0.name == "v" }?.value)
    }

    static func clock(_ time: Double) -> String {
        let s = Int(max(0, time))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    static func index(_ cues: [Cue], at time: Double) -> Int? {
        var low = 0, high = cues.count
        while low < high {
            let mid = (low + high) / 2
            if cues[mid].t <= time { low = mid + 1 } else { high = mid }
        }
        return low == 0 ? nil : low - 1
    }

    static func subtitles(_ source: String) -> [Cue] {
        func seconds(_ raw: Substring) -> Double? {
            let parts = raw.replacingOccurrences(of: ",", with: ".").split(separator: ":")
            guard (2...3).contains(parts.count) else { return nil }
            var value = 0.0
            for part in parts {
                guard let number = Double(part), number >= 0 else { return nil }
                value = value * 60 + number
            }
            return value < 864000 ? value : nil
        }
        return source.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n\n").compactMap { block -> Cue? in
            let rows = block.split(separator: "\n")
            guard let i = rows.firstIndex(where: { $0.contains("-->") }) else { return nil }
            let timing = rows[i].split(whereSeparator: { $0.isWhitespace })
            guard timing.count >= 3, let start = seconds(timing[0]), let end = seconds(timing[2]), end > start else { return nil }
            let text = rows.dropFirst(i+1).joined(separator: "\n").replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            return text.isEmpty ? nil : Cue(t: start, end: end, text: text)
        }.sorted { $0.t < $1.t }
    }
}

enum API {
    struct Problem: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func post<T: Decodable>(_ route: String, body: [String: Any]) async throws -> T {
        var request = URLRequest(url: URL(string: "https://mimilab.vercel.app/" + route)!)
        request.httpMethod = "POST"
        request.timeoutInterval = 245
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            throw Problem(message: json?["error"] as? String ?? "MimiLab could not load this lesson.")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    static func lesson(_ id: String, language: String, subtitles: [Cue]?) async throws -> [Cue] {
        var body: [String: Any] = ["id": id, "lang": language]
        if let subtitles {
            body["lines"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(subtitles))
        }
        let lines: [Cue] = try await post("lesson", body: body)
        guard !lines.isEmpty else { throw Problem(message: "No captions returned.") }
        return lines.sorted { $0.t < $1.t }
    }
}
