import SwiftUI
import SwiftData
import QuartzCore

struct Flick {
    private var points: [(at: CGPoint, time: CFTimeInterval)] = []

    static let sample: CFTimeInterval = 0.008
    static let stopped: CFTimeInterval = 0.05

    mutating func add(_ point: CGPoint, at time: CFTimeInterval) {
        points.append((point, time))
        if points.count > 6 { points.removeFirst() }
    }

    func speed(at now: CFTimeInterval) -> CGSize {
        guard let last = points.last, now - last.time <= Self.stopped,
              let before = points.last(where: { last.time - $0.time >= Self.sample }) else { return .zero }
        let span = last.time - before.time
        return CGSize(width: (last.at.x - before.at.x) / span, height: (last.at.y - before.at.y) / span)
    }

    static func throwsBack(_ v: CGSize) -> Bool {
        v.height < -CardSlide.awaySpeed && abs(v.height) > abs(v.width)
    }
}

enum ListRoll {
    static func speed(finger y: CGFloat, top: CGFloat, edge: CGFloat, scroll: CGFloat, most: CGFloat) -> CGFloat {
        if y > edge - CardSlide.rollZone, scroll < most {
            return CardSlide.rollSpeed * smooth((y - edge + CardSlide.rollZone) / 40)
        }
        if scroll > 0, y > top - 50, y < top + 36 {
            return -CardSlide.rollSpeed * smooth((top + 36 - y) / 40)
        }
        return 0
    }

    private static func smooth(_ x: CGFloat) -> CGFloat {
        let u = min(1, max(0, x))
        return u * u * (3 - 2 * u)
    }
}

extension CollectDrop {
    var listTop: CGFloat? { frames.values.map(\.minY).min() }
    var listBottom: CGFloat? { frames.values.map(\.maxY).max() }

    func scale(of id: PersistentIdentifier) -> CGFloat {
        taken == id ? give : hover == id ? CardSlide.rowHeld : 1
    }

    func holds(_ point: CGPoint) -> Bool {
        point.y >= viewport.minY - CardSlide.leaveSlop
    }
}

extension LiftTracker {
    func startAiming(_ step: @escaping (CFTimeInterval) -> Bool) {
        aiming?.stop()
        aimedAt = nil
        let link = FrameLink(step)
        aiming = link
        link.start()
    }

    func stopAiming() {
        aiming?.stop()
        aiming = nil
    }

    func showPile(after delay: Double) {
        pileWaits = delay
        pileAway = false
    }

    func comeBack(pileAfter delay: Double) {
        lift = nil
        hidden = nil
        showPile(after: delay)
    }

    func aim(at now: CFTimeInterval, drop: CollectDrop, follow: SheetFollow, reduce: Bool) {
        guard let lift, lift.goal == nil else { return }
        roll(at: now, drop: drop, follow: follow)
        if rise <= CardSlide.rowsShowAt { rowsSince = nil } else if rowsSince == nil { rowsSince = now }
        let ready = rowsSince.map { now - $0 >= CardSlide.rowsReady } ?? false
        let active = reduce ? broken : rise > CardSlide.rowsAt && ready
        let row = active ? drop.target(at: finger, holding: drop.hover) : nil
        if row != drop.hover {
            drop.hover = row
            withAnimation(.spring(duration: 0.25, bounce: 0)) { h = row == nil ? 0 : 1 }
        }
        if row == nil {
            ticked = nil
        } else if reduce || rise >= CardSlide.settled, now - rolledAt >= CardSlide.rollRest, ticked != row {
            ticked = row
            hovers += 1
        }
    }

    private func roll(at now: CFTimeInterval, drop: CollectDrop, follow: SheetFollow) {
        let dt = min(1.0 / 30, max(0, now - (aimedAt ?? now)))
        aimedAt = now
        guard up, dt > 0, let top = drop.listTop, let bottom = drop.listBottom else { return }
        let edge = min(drop.viewport.maxY, follow.screen - CardSlide.edgeGap)
        let most = follow.scroll + max(0, bottom + CardSlide.edgeGap - edge)
        let speed = ListRoll.speed(finger: finger.y, top: top + follow.scroll, edge: edge, scroll: follow.scroll, most: most)
        let next = min(most, max(0, follow.scroll + speed * dt))
        guard abs(next - follow.scroll) > 0.01 else { return }
        rolledAt = now
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { follow.scroll = next }
    }
}

struct RowTaken: ViewModifier {
    let drop: CollectDrop?
    let id: PersistentIdentifier

    func body(content: Content) -> some View {
        content.scaleEffect(drop?.scale(of: id) ?? 1)
    }
}

struct RollingRows: ViewModifier {
    let follow: SheetFollow?

    func body(content: Content) -> some View {
        content.offset(y: -(follow?.scroll ?? 0))
    }
}
