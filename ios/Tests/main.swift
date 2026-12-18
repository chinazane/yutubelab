import Foundation
let id = "ewHktqEnxTQ"
for url in [id, "https://youtu.be/"+id+"?si=abc","https://m.youtube.com/watch?v="+id,"youtube.com/shorts/"+id] {
    precondition(Lesson.videoID(url) == id)
}
precondition(Lesson.videoID("https://other.example/watch?v="+id) == nil)
let cues = Lesson.subtitles("WEBVTT\n\n00:01.500 --> 00:03.000\n一\n\n2\n00:00:05,300 --> 00:00:07,200\n<b>二</b>")
precondition(cues.count == 2 && cues[1].text == "二")
precondition(Lesson.index(cues, at: 1) == nil)
precondition(Lesson.index(cues, at: 1.5) == 0)
precondition(Lesson.index(cues, at: 5.3) == 1)
precondition(Lesson.clock(223) == "3:43")
if CommandLine.arguments.count > 1 {
    let real = try JSONDecoder().decode([Cue].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
    precondition(real.count > 0 && real.first?.words?.first?.count == 5)
    print("Decoded", real.count, "live cues")
}
print("Lesson tests passed")
