import SwiftUI
import Testing
@testable import Vocab

@MainActor
struct KeyFilmTests {
    private func pixel(_ view: some View) -> [UInt8] {
        let renderer = ImageRenderer(content: view.frame(width: 60, height: 60))
        guard let image = renderer.cgImage else { return [] }
        var out = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &out, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: -30, y: -30, width: 60, height: 60))
        return out
    }

    private func close(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        !a.isEmpty && zip(a, b).allSatisfy { abs(Int($0) - Int($1)) <= 1 }
    }

    @Test(arguments: [(Theme.pageGrey, Theme.controlGrey), (Theme.cardGrey, Theme.controlGrey),
                      (Theme.tabPageGrey, Theme.tileGrey), (Theme.wordPageGrey, Theme.controlGrey)])
    func theFilmLooksLikeTheSolidGreyOnItsOwnPage(page: CGFloat, key: CGFloat) {
        let film = pixel(ZStack { Theme.grey(page); Theme.film(Theme.keyFilm(key, on: page)) })
        #expect(close(film, pixel(Theme.grey(key))))
    }

    @Test func aRoundKeyIsSolidUnlessItGetsAFilm() {
        let light = Theme.aiGlow.mid
        let solid = pixel(ZStack { light; CircleKey { EmptyView() } })
        let clear = pixel(ZStack { light; CircleKey(film: Theme.keyFilm()) { EmptyView() } })
        #expect(close(solid, pixel(Theme.control)))
        #expect(clear[0] > solid[0] && clear[2] > clear[1])
    }

    @Test func theKeyKeepsItsGreyWhileThePageOpens() {
        for style in [WordPageStyle.row, .stack, .tabs, .pile] {
            for open in stride(from: CGFloat(0), through: 1, by: 0.1) {
                let page = OpeningCurve.mix(Theme.pageGrey, style.pageGrey, open)
                let film = OpeningCurve.mix(Theme.keyFilm(), style.keyFilm, open)
                let solid = OpeningCurve.mix(Theme.controlGrey, style.keyGrey, open)
                #expect(abs(page + film * (1 - page) - solid) < 1 / 255)
            }
        }
    }

    @Test func thePageKeyLeavesItsFilmToTheDeckOnceItIsBack() {
        let page = Theme.grey(Theme.pageGrey)
        let back = PageOpening()
        #expect(back.stage == .deck)
        let key = OpeningGlyph(opening: back) { EmptyView() } deck: { EmptyView() }
        #expect(close(pixel(ZStack { page; key }), pixel(page)))
        let alone = OpeningGlyph(opening: nil) { EmptyView() } deck: { EmptyView() }
        #expect(close(pixel(ZStack { page; alone }), pixel(Theme.control)))
    }
}
