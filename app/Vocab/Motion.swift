import SwiftUI

extension Animation {
    static func strongEaseOut(_ duration: Double) -> Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: duration)
    }

    static func strongEaseInOut(_ duration: Double) -> Animation {
        .timingCurve(UnitCurve.strongEaseInOut, duration: duration)
    }

    static func smoothStep(_ duration: Double) -> Animation {
        .timingCurve(1.0 / 3, 0, 2.0 / 3, 1, duration: duration)
    }

    static func drawer(_ duration: Double) -> Animation {
        .timingCurve(0.32, 0.72, 0, 1, duration: duration)
    }

    static var drawerOpen: Animation { .drawer(0.5) }
    static var drawerClose: Animation { .drawer(0.4) }
}

extension UnitCurve {
    nonisolated static let strongEaseOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.23, y: 1), endControlPoint: UnitPoint(x: 0.32, y: 1))
    nonisolated static let strongEaseInOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.77, y: 0), endControlPoint: UnitPoint(x: 0.175, y: 1))
}
