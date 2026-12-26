import AVFoundation
import Foundation
import UniformTypeIdentifiers

/// Progressive media requiring a public Referer goes through a range loader.
/// All other streams use AVFoundation's native HTTP transport.
final class MediaStream {
    let asset: AVURLAsset
    private let loader: StreamRangeLoader?

    init(_ media: AudioFiles.Prepared) {
        if let referer = media.referer, !media.url.isFileURL,
           var url = URLComponents(url: media.url, resolvingAgainstBaseURL: false) {
            url.scheme = "unora-audio"
            if let resource = url.url {
                let loader = StreamRangeLoader(url: media.url, referer: referer, userAgent: media.userAgent)
                self.loader = loader
                asset = AVURLAsset(url: resource)
                asset.resourceLoader.setDelegate(loader, queue: loader.queue)
                return
            }
        }
        loader = nil
        var options: [String: Any] = [:]
        if let userAgent = media.userAgent { options[AVURLAssetHTTPUserAgentKey] = userAgent }
        asset = AVURLAsset(url: media.url, options: options)
    }

    #if DEBUG
    func observeDelivery(_ callback: @escaping @Sendable (Int64) -> Void) {
        guard let loader else { return }
        loader.queue.async { loader.delivered = callback }
    }
    #endif
    var lastFailure: PlaybackFault? { loader?.lastFailure }
    deinit { loader?.close() }
}

/// Endpoints are exclusive. A successful URLSession completion is not proof
/// that the original AVFoundation request has been satisfied.
struct StreamCursor {
    private(set) var next: Int64
    private var end: Int64?
    private(set) var total: Int64?
    private var segmentEnd: Int64?
    private var interruptions = 0
    private var continuations = 0
    private(set) var ranges = true
    private var discard: Int64 = 0

    init(offset: Int64, current: Int64, length: Int64?) throws {
        guard offset >= 0 else { throw PlaybackFault(.truncated) }
        next = max(current, offset)
        if let length {
            guard length > 0, offset <= Int64.max - length, next <= offset + length else {
                throw PlaybackFault(.truncated)
            }
            end = offset + length
        }
    }

    var complete: Bool { end == next }
    var range: String { "bytes=\(next)-" + (end.map { String($0 - 1) } ?? "") }

    mutating func accept(_ http: HTTPURLResponse, sequential: Bool = false) throws {
        let malformed = PlaybackFault(.truncated, status: http.statusCode)
        guard [200, 206, 416].contains(http.statusCode) else { throw PlaybackFault(http: http.statusCode) }
        func number(_ s: Substring) throws -> Int64 {
            guard s.allSatisfy({ $0.isASCII && $0.isNumber }), let value = Int64(s) else { throw malformed }
            return value
        }
        let range = http.value(forHTTPHeaderField: "Content-Range")?.lowercased() ?? ""
        let size: Int64
        let stop: Int64
        if http.statusCode == 416 {
            guard range.hasPrefix("bytes */") else { throw malformed }
            size = try number(range.dropFirst(8))
            guard size > 0, next == size else { throw malformed }
            stop = size
        } else {
            let mime = http.mimeType?.lowercased() ?? ""
            guard !mime.hasPrefix("text/"), !mime.contains("json"), !mime.contains("mpegurl"),
                  !mime.contains("multipart"), !mime.contains("xml"),
                  (http.value(forHTTPHeaderField: "Content-Encoding") ?? "identity").lowercased() == "identity"
            else { throw PlaybackFault(.unsupported, status: http.statusCode) }
            let length = try http.value(forHTTPHeaderField: "Content-Length").map { try number($0[...]) }
            if http.statusCode == 206 {
                let parts = range.dropFirst(6).split(separator: "/", omittingEmptySubsequences: false)
                guard range.hasPrefix("bytes "), parts.count == 2 else { throw malformed }
                let pair = parts[0].split(separator: "-", omittingEmptySubsequences: false)
                guard pair.count == 2, try number(pair[0]) == next else { throw malformed }
                let last = try number(pair[1])
                size = try number(parts[1])
                guard last >= next, last < size, last < (end ?? Int64.max) else { throw malformed }
                stop = last + 1
                guard length == nil || length == stop - next else { throw malformed }
            } else {
                // A server that ignores Range may serve the initial probe twice.
                // Only discard a small prefix on known sequential streams. Never
                // pass byte zero to a nonzero seek or replay a whole song to seek.
                guard range.isEmpty, let length, length > next,
                      next == 0 || (sequential && next <= 65536) else { throw malformed }
                ranges = false
                discard = next
                size = length
                stop = size
            }
        }
        guard total == nil || total == size else { throw malformed }
        total = size
        end = min(end ?? size, size)
        segmentEnd = stop
    }

    mutating func skipPrefix(_ bytes: Int) -> Int {
        let count = min(discard, Int64(bytes))
        discard -= count
        return Int(count)
    }

    mutating func consume(_ count: Int) throws -> Int {
        guard let segmentEnd, let end, count >= 0, Int64(count) <= segmentEnd - next else {
            throw PlaybackFault(.truncated)
        }
        let delivered = min(Int64(count), end - next)
        next += delivered
        return Int(delivered)
    }

    mutating func resume(after error: Error?) -> Bool {
        // Permit large recordings on CDNs capped at 16 KiB while bounding
        // tiny-response loops independently of a server's claimed length.
        let budget = min(4096, max(128, Int((total ?? 0) / 16384) + 4))
        guard !complete, ranges, continuations < budget else { return false }
        if let error, !PlaybackFault(error).transient { return false }
        if segmentEnd != next {
            guard interruptions < 2 else { return false }
            interruptions += 1
        }
        segmentEnd = nil
        continuations += 1
        return true
    }
}

private final class StreamRangeLoader: NSObject, AVAssetResourceLoaderDelegate, URLSessionDataDelegate, @unchecked Sendable {
    struct Transfer {
        let loading: AVAssetResourceLoadingRequest
        let task: URLSessionDataTask
        var cursor: StreamCursor
    }

    let queue = DispatchQueue(label: "unora.media-range")
    private let url: URL
    private let referer: String
    private let userAgent: String?
    private var transfers: [Int: Transfer] = [:]
    private var closed = false
    private var total: Int64?
    private var validator: String?
    private var sequential = false
    private let lock = NSLock()
    #if DEBUG
    var delivered: (@Sendable (Int64) -> Void)?
    #endif
    private var failure: PlaybackFault?
    var lastFailure: PlaybackFault? { lock.withLock { failure } }

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.httpShouldSetCookies = false
        config.httpMaximumConnectionsPerHost = 4
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 3_600
        let callbacks = OperationQueue()
        callbacks.maxConcurrentOperationCount = 1
        callbacks.underlyingQueue = queue
        return URLSession(configuration: config, delegate: self, delegateQueue: callbacks)
    }()

    init(url: URL, referer: String, userAgent: String?) {
        self.url = url
        self.referer = referer
        self.userAgent = userAgent
    }

    func close() {
        queue.async {
            self.closed = true
            for transfer in self.transfers.values where !transfer.loading.isCancelled {
                transfer.loading.finishLoading(with: URLError(.cancelled))
            }
            self.transfers.removeAll()
            self.session.invalidateAndCancel()
        }
    }

    func resourceLoader(_ resourceLoader: AVAssetResourceLoader,
                        shouldWaitForLoadingOfRequestedResource request: AVAssetResourceLoadingRequest) -> Bool {
        guard !closed else { return false }
        let data = request.dataRequest
        do {
            let cursor = try StreamCursor(offset: data?.requestedOffset ?? 0, current: data?.currentOffset ?? 0,
                length: data?.requestsAllDataToEndOfResource == true ? nil : Int64(data?.requestedLength ?? 2))
            if cursor.complete { request.finishLoading() } else { start(request, cursor) }
        } catch { reject(request, error) }
        return true
    }

    private func start(_ request: AVAssetResourceLoadingRequest, _ cursor: StreamCursor) {
        guard !closed, !request.isCancelled else { return }
        var upstream = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        upstream.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        upstream.setValue(referer, forHTTPHeaderField: "Referer")
        upstream.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if !sequential {
            upstream.setValue(cursor.range, forHTTPHeaderField: "Range")
            upstream.setValue(validator, forHTTPHeaderField: "If-Range")
        }
        let task = session.dataTask(with: upstream)
        transfers[task.taskIdentifier] = Transfer(loading: request, task: task, cursor: cursor)
        task.resume()
    }

    private func reject(_ loading: AVAssetResourceLoadingRequest, _ error: Error) {
        guard !closed, !loading.isCancelled else { return }
        lock.withLock { failure = PlaybackFault(error, default: .truncated) }
        loading.finishLoading(with: error)
    }

    func resourceLoader(_ resourceLoader: AVAssetResourceLoader, didCancel request: AVAssetResourceLoadingRequest) {
        guard let id = transfers.first(where: { $0.value.loading === request })?.key else { return }
        transfers.removeValue(forKey: id)?.task.cancel()
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let id = dataTask.taskIdentifier
        guard var transfer = transfers.removeValue(forKey: id), !transfer.loading.isCancelled else {
            completionHandler(.cancel); return
        }
        do {
            guard let http = response as? HTTPURLResponse else { throw PlaybackFault(.service) }
            try transfer.cursor.accept(http, sequential: sequential)
            let tag = http.value(forHTTPHeaderField: "ETag").flatMap { $0.hasPrefix("W/") ? nil : $0 }
                ?? http.value(forHTTPHeaderField: "Last-Modified")
            guard let size = transfer.cursor.total, total == nil || total == size,
                  validator == nil || tag == nil || validator == tag else { throw PlaybackFault(.truncated) }
            total = size
            validator = validator ?? tag
            sequential = !transfer.cursor.ranges
            if let info = transfer.loading.contentInformationRequest {
                let mime = http.mimeType.flatMap { UTType(mimeType: $0) }
                let path = UTType(filenameExtension: url.pathExtension)
                info.contentType = (mime == nil || mime == .data ? path : mime)?.identifier
                info.contentLength = size
                info.isByteRangeAccessSupported = !sequential
            }
            if transfer.loading.dataRequest == nil || transfer.cursor.complete {
                transfer.loading.finishLoading()
                completionHandler(.cancel)
            } else {
                transfers[id] = transfer
                completionHandler(.allow)
            }
        } catch {
            reject(transfer.loading, error)
            completionHandler(.cancel)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let id = dataTask.taskIdentifier
        guard var transfer = transfers.removeValue(forKey: id), !transfer.loading.isCancelled,
              let sink = transfer.loading.dataRequest else { dataTask.cancel(); return }
        do {
            let bytes = data.dropFirst(transfer.cursor.skipPrefix(data.count))
            let count = try transfer.cursor.consume(bytes.count)
            if count > 0 {
                sink.respond(with: Data(bytes.prefix(count)))
                #if DEBUG
                delivered?(transfer.cursor.next)
                #endif
            }
            if transfer.cursor.complete {
                transfer.loading.finishLoading()
                dataTask.cancel()
            } else {
                transfers[id] = transfer
            }
        } catch { reject(transfer.loading, error); dataTask.cancel() }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard var transfer = transfers.removeValue(forKey: task.taskIdentifier),
              !transfer.loading.isCancelled else { return }
        if transfer.cursor.resume(after: error) {
            start(transfer.loading, transfer.cursor)
        } else {
            reject(transfer.loading, error ?? PlaybackFault(.truncated))
        }
    }
}
