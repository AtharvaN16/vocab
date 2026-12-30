import SwiftUI

enum AIPacing {
    static let minimumWait: TimeInterval = 2.4
    nonisolated static let half = 0.3

    nonisolated enum Pace {
        case work, voice

        var period: TimeInterval { self == .work ? 2.4 : 0.9 }
        var lead: TimeInterval { self == .work ? 0.7 : 0 }
    }

    static func shimmer(since: TimeInterval, base: Color = Theme.aiShimmer, peak: Color = Theme.aiShimmerPeak,
                        pace: Pace = .work) -> LinearGradient {
        let x = center(since: since, pace: pace)
        return LinearGradient(stops: [
            .init(color: base, location: 0),
            .init(color: base, location: min(1, max(0, x - half))),
            .init(color: peak, location: min(1, max(0, x))),
            .init(color: base, location: min(1, max(0, x + half))),
            .init(color: base, location: 1)
        ], startPoint: .leading, endPoint: .trailing)
    }

    static func holdMinimum(since start: Date) async {
        let rest = minimumWait - Date.now.timeIntervalSince(start)
        if rest > 0 { try? await Task.sleep(for: .seconds(rest)) }
    }

    static func center(since: TimeInterval, pace: Pace = .work) -> Double {
        let p = (since + pace.lead).truncatingRemainder(dividingBy: pace.period) / pace.period
        return (p < 0 ? p + 1 : p) * 1.6 - 0.3
    }
}
