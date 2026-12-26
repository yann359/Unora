import Foundation
import Network

/// Only synthetic bytes, only on loopback. Deliberately disconnect once,
/// and cap every other range to less than one AVFoundation read.
final class PlaybackFixture: @unchecked Sendable {
    private let queue = DispatchQueue(label: "unora.test.fixture")
    private let listener: NWListener
    private let audio: Data
    private var interrupted: Int?
    private var hanging: NWConnection?
    private var deliveredThrough: Int?
    private var requests: [Int] = []
    var history: String { queue.sync { "starts=\(requests), delivered=\(String(describing: deliveredThrough))" } }
    private var continued = false
    var resumed: Bool { queue.sync { continued } }
    private var readyURL: URL?
    var url: URL? { queue.sync { readyURL } }

    init(audio: Data) throws {
        self.audio = audio
        let options = NWParameters.tcp
        options.requiredInterfaceType = .loopback
        listener = try NWListener(using: options, on: .any)
        listener.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            if case .ready = state, let port = self.listener.port, port.rawValue > 0 {
                self.readyURL = URL(string: "http://127.0.0.1:\(port.rawValue)/")
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return }
            connection.start(queue: self.queue)
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
                guard let self, let data else { connection.cancel(); return }
                let before = self.interrupted
                let reply = self.reply(String(decoding: data, as: UTF8.self).lowercased())
                if before == nil && self.interrupted != nil {
                    // Withhold the tail. Close only when URLSession has handed
                    // the prefix to AVFoundation, not when the socket accepts it.
                    self.hanging = connection
                    connection.send(content: reply, completion: .contentProcessed { _ in })
                    return
                }
                connection.send(content: reply, contentContext: .finalMessage, isComplete: true,
                                completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        listener.start(queue: queue)
    }

    func delivered(_ next: Int64) {
        queue.async {
            guard let pending = self.hanging, self.interrupted == Int(next) else { return }
            self.deliveredThrough = Int(next)
            self.hanging = nil
            pending.cancel()
        }
    }

    func stop() {
        listener.cancel()
        queue.async { self.hanging?.cancel() }
    }

    private func reply(_ request: String) -> Data {
        guard request.hasPrefix("get /capped.wav"), request.contains("referer: https://example.invalid/"),
              let range = request.range(of: "range: bytes=") else {
            return Data("HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
        }
        let span = request[range.upperBound...].prefix { $0.isNumber || $0 == "-" }
            .split(separator: "-", omittingEmptySubsequences: false)
        let start = Int(span[0]) ?? 0
        let end = min(Int(span.last ?? "") ?? audio.count - 1, audio.count - 1, start + 16383)
        guard start <= end else {
            return Data("HTTP/1.1 416 Range Not Satisfiable\r\nContent-Range: bytes */\(audio.count)\r\nContent-Length: 0\r\n\r\n".utf8)
        }
        requests.append(start)
        if start == deliveredThrough { continued = true }
        let header = "HTTP/1.1 206 Partial Content\r\nContent-Type: audio/wav\r\nContent-Range: bytes \(start)-\(end)/\(audio.count)\r\nContent-Length: \(end - start + 1)\r\nConnection: close\r\n\r\n"
        var stop = end + 1
        if interrupted == nil && start >= 16384 && stop - start > 4096 {
            stop = start + 4096
            interrupted = stop
        }
        return Data(header.utf8) + audio[start..<stop]
    }
}
