import SwiftUI

enum AIPacing {
    static let minimumWait: TimeInterval = 2.4
    static let shimmerPeriod: TimeInterval = 2.4

    static func shimmer(since: TimeInterval, base: Color, peak: Color) -> LinearGradient {
        let x = phase(since) * 1.6 - 0.3
        return LinearGradient(stops: [
            .init(color: base, location: 0),
            .init(color: base, location: min(1, max(0, x - 0.3))),
            .init(color: peak, location: min(1, max(0, x))),
            .init(color: base, location: min(1, max(0, x + 0.3))),
            .init(color: base, location: 1)
        ], startPoint: .leading, endPoint: .trailing)
    }

    static func holdMinimum(since start: Date) async {
        let rest = minimumWait - Date.now.timeIntervalSince(start)
        if rest > 0 { try? await Task.sleep(for: .seconds(rest)) }
    }

    private static func phase(_ since: TimeInterval) -> Double {
        let p = (since - 0.5 + 1.2).truncatingRemainder(dividingBy: shimmerPeriod) / shimmerPeriod
        return p < 0 ? p + 1 : p
    }
}
