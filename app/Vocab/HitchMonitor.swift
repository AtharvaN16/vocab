#if DEBUG
import Foundation
import QuartzCore

final class HitchMonitor: NSObject {
    static let shared = HitchMonitor()
    private var link: CADisplayLink?
    private var lastCPU: Double = 0
    private var windowStart: CFTimeInterval = 0
    private var windowWorst: Double = 0
    private var markStart: CFTimeInterval?
    private var markWorst: Double = 0
    private var markTotal: Double = 0
    private var traceUntil: CFTimeInterval = 0
    private var traceStart: CFTimeInterval = 0
    private var lastStamp: CFTimeInterval = 0

    func trace(_ seconds: Double) {
        guard link != nil else { return }
        traceStart = CACurrentMediaTime()
        traceUntil = traceStart + seconds
    }

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        lastCPU = Self.threadCPU()
    }

    func mark() {
        guard link != nil else { return }
        markStart = CACurrentMediaTime()
        markWorst = 0
        markTotal = 0
    }

    @objc private func tick(_ link: CADisplayLink) {
        let cpu = Self.threadCPU()
        let frame = (cpu - lastCPU) * 1000
        lastCPU = cpu
        let now = link.timestamp
        if now < traceUntil {
            print(String(format: "FRAME t=%4.0fms cpu=%5.2fms gap=%5.2fms", (now - traceStart) * 1000, frame,
                         (now - lastStamp) * 1000))
        }
        lastStamp = now
        if windowStart == 0 { windowStart = now }
        windowWorst = max(windowWorst, frame)
        if let start = markStart {
            markWorst = max(markWorst, frame)
            markTotal += frame
            if now - start >= 0.3 {
                print(String(format: "THROW worst=%.2fms total=%.2fms", markWorst, markTotal))
                fflush(stdout)
                markStart = nil
            }
        }
        if now - windowStart >= 2 {
            print(String(format: "WINDOW worst=%.2fms", windowWorst))
            fflush(stdout)
            windowStart = now
            windowWorst = 0
        }
    }

    private static func threadCPU() -> Double {
        var ts = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &ts)
        return Double(ts.tv_sec) + Double(ts.tv_nsec) / 1e9
    }
}
#endif

#if DEBUG
import UIKit

enum LayerCensus {
    static func start() {
        Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in
            MainActor.assumeIsolated { dump() }
        }
    }

    @MainActor static func dump() {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        var total = 0, filters: [String] = [], masks = 0, groupOpacity = 0, clips = 0
        func walk(_ layer: CALayer) {
            total += 1
            if let f = layer.filters, !f.isEmpty {
                let names = f.map { "\(($0 as AnyObject).value(forKey: "name") ?? "?")=\(($0 as AnyObject).value(forKey: "inputRadius") ?? "")" }
                filters.append("\(Int(layer.bounds.width))x\(Int(layer.bounds.height)) op=\(String(format: "%.2f", layer.opacity)) [\(names.joined(separator: ","))]")
            }
            if layer.mask != nil { masks += 1 }
            if layer.masksToBounds { clips += 1 }
            if layer.opacity < 1, layer.opacity > 0, layer.allowsGroupOpacity, (layer.sublayers?.count ?? 0) > 0 { groupOpacity += 1 }
            layer.sublayers?.forEach(walk)
        }
        walk(window.layer)
        print("LAYERS total=\(total) filters=\(filters.count) masks=\(masks) clips=\(clips) groupOpacity=\(groupOpacity) :: \(filters.joined(separator: " | "))")
        fflush(stdout)
    }
}
#endif
