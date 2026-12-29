import UIKit

@MainActor struct TitleFit {
    let size: CGFloat
    let width: CGFloat
    let fits: Bool

    private static let font = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: Theme.titleUIWeight)
    private static let spare: CGFloat = 2

    init(_ text: String, in room: CGFloat) {
        let full = ceil((text as NSString).size(withAttributes: [.font: Self.font, .kern: Theme.wordTracking]).width)
        let least = Theme.detailWordLeast / Theme.detailWordSize
        let part = full <= room ? 1 : (100 * (room - Self.spare) / full).rounded(.down) / 100
        size = Theme.detailWordSize * min(1, max(least, part))
        width = ceil(full * size / Theme.detailWordSize)
        fits = part >= least
    }

    var tracking: CGFloat { Theme.wordTracking * size / Theme.detailWordSize }
    var above: CGFloat { Self.font.ascender * (1 - size / Theme.detailWordSize) }
    var below: CGFloat { -Self.font.descender * (1 - size / Theme.detailWordSize) }
}
