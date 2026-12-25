import SwiftUI
import AppKit

let out = CommandLine.arguments[1]
let boxShape = RoundedRectangle(cornerRadius: 28, style: .continuous)

func h(_ v: Int) -> Color { Color(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }

struct Tone {
    let name: String, fill, ink, ink2: Color
    static let all = [
        Tone(name: "grey", fill: h(0x3B3B3B), ink: h(0xE0E0E0), ink2: h(0xA8A8A8)),
        Tone(name: "white", fill: h(0xE0E0E0), ink: h(0x0F0F0F), ink2: h(0x5C5C5C)),
        Tone(name: "black", fill: h(0x050505), ink: h(0xE0E0E0), ink2: h(0x8F8F8F)),
        Tone(name: "ash", fill: h(0x575757), ink: h(0xF2F2F2), ink2: h(0xCACACA)),
        Tone(name: "graphite", fill: h(0xB8B8BE), ink: h(0x0F0F10), ink2: h(0x45454A)),
        Tone(name: "slate", fill: h(0x353942), ink: h(0xE4E6EA), ink2: h(0xA3A8B3)),
        Tone(name: "taupe", fill: h(0x3E3832), ink: h(0xEBE6DF), ink2: h(0xB0A79C)),
        Tone(name: "stone", fill: h(0xA39E93), ink: h(0x12110F), ink2: h(0x38352F)),
        Tone(name: "bone", fill: h(0xEBE2D1), ink: h(0x16130E), ink2: h(0x655D4F)),
    ]
}

struct Message {
    let id, lead, name: String
    var undo = false
    let glyph: String
    static let all = [
        Message(id: "added", lead: "Added", name: "Aplomb", undo: true, glyph: "checkmark"),
        Message(id: "collection", lead: "Added to", name: "Literary", glyph: "checkmark"),
        Message(id: "removed", lead: "Removed", name: "Aplomb", undo: true, glyph: "trash.fill"),
        Message(id: "failed", lead: "Couldn’t add", name: "Aplomb", glyph: "xmark"),
        Message(id: "long", lead: "Skipped", name: "3 long words", glyph: "exclamationmark"),
    ]
}

struct Glyph: View {
    let m: Message, size: CGFloat
    var body: some View {
        Image(systemName: m.glyph).font(.system(size: size, weight: .heavy))
    }
}

struct Undo: View {
    let tone: Tone
    var body: some View { Text("Undo").font(.system(size: 17, weight: .semibold)).foregroundStyle(tone.ink2) }
}

struct Square: View {
    let m: Message, tone: Tone
    var body: some View {
        VStack(spacing: 0) {
            Glyph(m: m, size: 40).foregroundStyle(tone.ink).frame(height: 44).padding(.bottom, 12)
            VStack(spacing: 1) {
                if !m.undo { Text(m.lead).foregroundStyle(tone.ink2) }
                Text(m.name).foregroundStyle(tone.ink).lineLimit(2)
            }
            .font(.system(size: 17, weight: .semibold)).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            if m.undo { Undo(tone: tone).padding(.top, 1) }
        }
        .padding(.horizontal, 10)
        .frame(width: 152, height: 152)
        .background(tone.fill, in: boxShape)
    }
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
    let r = ImageRenderer(content: v.compositingGroup().shadow(color: .black.opacity(0.35), radius: 24, y: 10)
        .frame(width: 375, height: 360).environment(\.colorScheme, .dark))
    r.scale = 3
    guard let cg = r.cgImage else { print("error: could not render", name); exit(1) }
    try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}

@main struct Main {
    @MainActor static func main() {
        for tone in Tone.all {
            for m in Message.all {
                save(Square(m: m, tone: tone), "square-\(m.id)-\(tone.name)")
            }
        }
    }
}
