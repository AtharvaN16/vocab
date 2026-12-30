import AVFoundation
let texts = Array(CommandLine.arguments.dropFirst(2)), out = CommandLine.arguments[1]
let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "en-US" || $0.language == "en-GB" }
FileHandle.standardError.write(voices.map { "\($0.name) \($0.language) q\($0.quality.rawValue) \($0.identifier)" }.joined(separator: "\n").data(using: .utf8)!)
let best = voices.filter { !$0.identifier.contains("eloquence") && !$0.identifier.contains("speech.synthesis") }.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "en-US")!
var result: [[String: Any]] = []
let synth = AVSpeechSynthesizer()
for (i, text) in texts.enumerated() {
    let u = AVSpeechUtterance(string: text); u.voice = best; u.rate = 0.46
    var file: AVAudioFile?, frames: Int64 = 0, done = false, rate = 22050.0; var marks: [[String: Any]] = []; var bpf = 4
    synth.write(u, toBufferCallback: { b in
        guard let p = b as? AVAudioPCMBuffer else { return }
        if p.frameLength == 0 { done = true; return }
        rate = p.format.sampleRate; bpf = Int(p.format.streamDescription.pointee.mBytesPerFrame)
        if file == nil { file = try? AVAudioFile(forWriting: URL(fileURLWithPath: "\(out)/v\(i).caf"), settings: p.format.settings, commonFormat: p.format.commonFormat, interleaved: p.format.isInterleaved) }
        try? file?.write(from: p); frames += Int64(p.frameLength)
    }, toMarkerCallback: { m in for x in m where x.mark == .word { marks.append(["at": x.byteSampleOffset, "loc": x.textRange.location, "len": x.textRange.length]) } })
    let end = Date().addingTimeInterval(20)
    while !done && Date() < end { RunLoop.current.run(until: Date().addingTimeInterval(0.05)) }
    RunLoop.current.run(until: Date().addingTimeInterval(0.3))
    file = nil
    result.append(["text": text, "rate": rate, "bytesPerFrame": bpf, "seconds": Double(frames) / rate, "marks": marks, "voice": best.name])
}
print(String(data: try! JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]), encoding: .utf8)!)
