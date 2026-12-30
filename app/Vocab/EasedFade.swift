import SwiftUI

enum EasedFade {
    static func veil(_ t: Double) -> Double {
        pow((1 - t) * (1 - t) * (1 + 2 * t), 1.6)
    }

    static func smooth(_ t: Double) -> Double { t * t * (3 - 2 * t) }

    static func stops(of color: Color = .black, _ opacity: (Double) -> Double) -> [Gradient.Stop] {
        (0...16).map { i in
            let u = Double(i) / 16
            return .init(color: color.opacity(opacity(u)), location: u)
        }
    }

    static var fadeIn: [Gradient.Stop] { stops { 1 - veil($0) } }
    static var fadeOut: [Gradient.Stop] { stops { 1 - veil(1 - $0) } }
}
