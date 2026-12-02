#if DEBUG
import Foundation

/// Debug: `-slowNet <seconds>` holds every request for that long before it goes out and skips
/// the URL cache, so pages can be checked for content that jumps when data arrives late.
nonisolated final class SlowNetwork: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) private static var delay: TimeInterval = 0
    private static let handledKey = "SlowNetworkHandled"
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        return URLSession(configuration: config)
    }()
    private var forwarded: URLSessionDataTask?
    private var stopped = false

    static func installFromArguments() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-slowNet") else { return }
        delay = (i + 1 < args.count ? Double(args[i + 1]) : nil) ?? 3
        URLProtocol.registerClass(SlowNetwork.self)
    }

    override class func canInit(with request: URLRequest) -> Bool {
        delay > 0 && property(forKey: handledKey, in: request) == nil
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let copy = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else { return }
        URLProtocol.setProperty(true, forKey: Self.handledKey, in: copy)
        copy.cachePolicy = .reloadIgnoringLocalCacheData
        let outgoing = copy as URLRequest
        DispatchQueue.global().asyncAfter(deadline: .now() + Self.delay) { [self] in
            guard !stopped else { return }
            forwarded = Self.session.dataTask(with: outgoing) { [self] data, response, error in
                if let response { client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed) }
                if let data { client?.urlProtocol(self, didLoad: data) }
                if let error { client?.urlProtocol(self, didFailWithError: error) } else { client?.urlProtocolDidFinishLoading(self) }
            }
            forwarded?.resume()
        }
    }

    override func stopLoading() {
        stopped = true
        forwarded?.cancel()
    }
}
#endif
