import SwiftUI
import Testing
@testable import Vocab

@MainActor
struct CollectCushionTests {
    private func visible(_ view: some View) throws -> Int {
        let renderer = ImageRenderer(content: view.frame(width: 90, height: 90).background(.black))
        renderer.scale = 3
        let image = try #require(renderer.cgImage), side = image.width
        var pixels = [UInt8](repeating: 0, count: side * side)
        let context = try #require(CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
                                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        return pixels.count { $0 > 100 }
    }

    private func bookmark(fill: Double, hole: Double) -> some View {
        CushionBookmark(hole: hole, fill: fill, progress: 1, size: 60)
    }

    @Test func itIsFlatOnlyBeforeTheHaptic() {
        #expect(Cushion.isFlat(0))
        #expect(!Cushion.isFlat(0.01))
        #expect(!Cushion.isFlat(1))
    }

    @Test func itOnlyGrows() {
        #expect(Cushion.size(60, fill: 0) == 60)
        #expect(Cushion.size(60, fill: -0.1) == 60)
        #expect(abs(Cushion.size(60, fill: 1) - 64.2) < 0.001)
    }

    @Test func aFullCushionLooksLargerThanTheFlatOne() throws {
        let flat = try visible(bookmark(fill: 0, hole: 1)), full = try visible(bookmark(fill: 1, hole: 1))
        #expect(flat > 5000)
        #expect(Double(full) > Double(flat) * 1.05)
    }

    @Test func thePlusIsCutOut() throws {
        let closed = try visible(CushionBookmark(hole: 0, fill: 1, progress: 1, size: 60))
        let open = try visible(bookmark(fill: 1, hole: 1))
        #expect(closed - open > 1000)
    }
}
