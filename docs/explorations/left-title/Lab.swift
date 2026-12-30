import SwiftUI

/* The header of the deck, drawn six ways. Only in the copy that gen.sh builds; app/ is not changed. */
nonisolated enum LabHeader {
    nonisolated(unsafe) static var kind = "today"
    nonisolated(unsafe) static var name = "All words"
    nonisolated(unsafe) static var count = 128
    static var back: Bool { name != "All words" }
}

struct LabBar: View {
    private var name: String { LabHeader.name }

    private var gear: some View { CircleKey(film: Theme.keyFilm()) { DeckLeadGlyph(back: false) } }
    private var left: some View { gear.offset(x: -4) }
    private var plus: some View { CircleKey(inked: 1) { PlusCloseGlyph(morph: 0) }.offset(x: 4) }
    private var keys: some View { HStack(spacing: 8) { gear.offset(x: 4); plus } }

    private func arrows(_ size: CGFloat) -> some View {
        Image(systemName: "chevron.up.chevron.down")
            .font(.system(size: size, weight: Theme.glyphWeight))
            .foregroundStyle(Color.ink4)
    }
    private func title(_ size: CGFloat, least: CGFloat) -> some View {
        HStack(spacing: size > 28 ? 9 : 7) {
            Text(name).font(.system(size: size, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(least / size)
            arrows(size > 28 ? 17 : 14)
        }
    }
    private var words: some View {
        Text("\(LabHeader.count) words").font(.system(size: 15, weight: .medium).monospacedDigit()).foregroundStyle(Color.ink3).lineLimit(1)
    }
    private func block(_ size: CGFloat, least: CGFloat, gap: CGFloat = 0) -> some View {
        VStack(alignment: .leading, spacing: gap) { title(size, least: least); words }
    }
    private func fitted(_ size: CGFloat, least: CGFloat, room: CGFloat) -> CGFloat {
        let wide = (name as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .bold)]).width
        return max(least, min(size, floor(size * room / wide)))
    }
    private func large(_ trailing: some View, room: CGFloat) -> some View {
        let size = fitted(32, least: 20, room: room), short = size < 27
        return HStack(alignment: .top, spacing: 12) {
            block(size, least: 20).frame(height: short ? 48 : nil).padding(.top, short ? 0 : 4)
            Spacer(minLength: 0)
            trailing.frame(height: 48)
        }
        .frame(height: 64, alignment: .top)
    }

    var body: some View { header }

    @ViewBuilder private var header: some View {
        switch LabHeader.kind {
        case "beside":
            HStack(spacing: 12) { left; block(24, least: 20); Spacer(minLength: 0); plus }.frame(height: 48)
        case "same":
            HStack(spacing: 12) { block(24, least: 20); Spacer(minLength: 0); keys }.frame(height: 48)
        case "line":
            HStack(spacing: 12) {
                HStack(spacing: 7) {
                    Text(name).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(20.0 / 24)
                    Text(LabHeader.count.formatted()).monospacedDigit().foregroundStyle(Color.ink4).fixedSize()
                    arrows(14)
                }
                .font(.system(size: 24, weight: .bold))
                Spacer(minLength: 0)
                keys
            }
            .frame(height: 48)
        case "big": large(keys, room: 188)
        case "one": large(plus, room: 244)
        default:
            VStack(alignment: .leading, spacing: 8) {
                HStack { left; Spacer(); plus }.frame(height: 48)
                block(fitted(36, least: 24, room: 300), least: 24)
            }
        }
    }
}
