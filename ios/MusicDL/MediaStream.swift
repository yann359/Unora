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

    deinit { loader?.close() }
}

private final class StreamRangeLoader: NSObject, AVAssetResourceLoaderDelegate, URLSessionDataDelegate, @unchecked Sendable {
    struct Transfer {
        let loading: AVAssetResourceLoadingRequest
        let task: URLSessionDataTask
        let start: Int64
        var remaining: Int64?
    }

    let queue = DispatchQueue(label: "unora.media-range")
    private let url: URL
    private let referer: String
    private let userAgent: String?
    private var transfers: [Int: Transfer] = [:]
    private var closed = false
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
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
            for transfer in self.transfers.values { transfer.loading.finishLoading(with: URLError(.cancelled)) }
            self.transfers.removeAll()
            self.session.invalidateAndCancel()
        }
    }

    func resourceLoader(_ resourceLoader: AVAssetResourceLoader,
                        shouldWaitForLoadingOfRequestedResource request: AVAssetResourceLoadingRequest) -> Bool {
        guard !closed, transfers.count < 4 else { return false }
        let data = request.dataRequest
        let start = max(data?.currentOffset ?? 0, data?.requestedOffset ?? 0)
        let length = data?.requestsAllDataToEndOfResource == true ? nil : Int64(data?.requestedLength ?? 2)
        guard start >= 0, length.map({ $0 > 0 && start <= Int64.max - $0 }) ?? true else { return false }
        var upstream = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        upstream.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        upstream.setValue(referer, forHTTPHeaderField: "Referer")
        if let userAgent { upstream.setValue(userAgent, forHTTPHeaderField: "User-Agent") }
        let end = length.map { String(start + $0 - 1) } ?? ""
        upstream.setValue("bytes=\(start)-\(end)", forHTTPHeaderField: "Range")
        let task = session.dataTask(with: upstream)
        transfers[task.taskIdentifier] = Transfer(loading: request, task: task, start: start, remaining: length)
        task.resume()
        return true
    }

    func resourceLoader(_ resourceLoader: AVAssetResourceLoader, didCancel request: AVAssetResourceLoadingRequest) {
        guard let id = transfers.first(where: { $0.value.loading === request })?.key else { return }
        transfers.removeValue(forKey: id)?.task.cancel()
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let id = dataTask.taskIdentifier
        guard let transfer = transfers[id] else { completionHandler(.cancel); return }
        guard let http = response as? HTTPURLResponse,
              let content = Self.contentLength(http, start: transfer.start),
              http.mimeType?.hasPrefix("text/") != true,
              !["application/vnd.apple.mpegurl", "application/x-mpegurl"].contains(http.mimeType?.lowercased() ?? "") else {
            transfers.removeValue(forKey: id)
            transfer.loading.finishLoading(with: URLError(.badServerResponse))
            completionHandler(.cancel)
            return
        }
        if let info = transfer.loading.contentInformationRequest {
            let mime = http.mimeType.flatMap { UTType(mimeType: $0) }
            let path = UTType(filenameExtension: url.pathExtension)
            info.contentType = (mime == nil || mime == .data ? path : mime)?.identifier
            info.contentLength = content.length
            info.isByteRangeAccessSupported = content.ranges
        }
        if transfer.loading.dataRequest == nil {
            transfers.removeValue(forKey: id)
            transfer.loading.finishLoading()
            completionHandler(.cancel)
        } else {
            completionHandler(.allow)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let id = dataTask.taskIdentifier
        guard var transfer = transfers[id], let sink = transfer.loading.dataRequest else { return }
        guard let remaining = transfer.remaining else { sink.respond(with: data); return }
        let count = min(data.count, Int(remaining))
        sink.respond(with: count == data.count ? data : Data(data.prefix(count)))
        if remaining == Int64(count) {
            transfers.removeValue(forKey: id)
            transfer.loading.finishLoading()
            dataTask.cancel()
        } else {
            transfer.remaining = remaining - Int64(count)
            transfers[id] = transfer
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let transfer = transfers.removeValue(forKey: task.taskIdentifier) else { return }
        if let error { transfer.loading.finishLoading(with: error) }
        else { transfer.loading.finishLoading() }
    }

    private static func contentLength(_ response: HTTPURLResponse, start: Int64) -> (length: Int64, ranges: Bool)? {
        if response.statusCode == 206, let range = response.value(forHTTPHeaderField: "Content-Range"),
           range.hasPrefix("bytes ") {
            let fields = range.dropFirst(6).split(whereSeparator: { $0 == "-" || $0 == "/" })
            if fields.count == 3, Int64(fields[0]) == start, let end = Int64(fields[1]),
               let length = Int64(fields[2]), end >= start, length > end {
                return (length, true)
            }
        } else if response.statusCode == 200 && start == 0 && response.expectedContentLength > 0 {
            return (response.expectedContentLength, false)
        }
        return nil
    }
}
