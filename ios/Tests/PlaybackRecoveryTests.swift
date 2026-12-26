import XCTest
import AVFoundation
@testable import MusicDL

final class PlaybackRecoveryTests: XCTestCase {
    private func http(_ status: Int = 206, _ range: String?, _ count: String) -> HTTPURLResponse {
        var headers = ["Content-Length": count, "Content-Type": "audio/mpeg"]
        headers["Content-Range"] = range
        return HTTPURLResponse(url: URL(string: "https://example.invalid/file")!, statusCode: status,
                               httpVersion: nil, headerFields: headers)!
    }

    func testResumedRequestNeverExtendsOriginalEnd() throws {
        var cursor = try StreamCursor(offset: 10, current: 13, length: 8)
        XCTAssertEqual(cursor.range, "bytes=13-17")
        try cursor.accept(http(206, "bytes 13-15/20", "3"))
        XCTAssertEqual(try cursor.consume(2), 2)
        XCTAssertFalse(cursor.complete)
        XCTAssertTrue(cursor.resume(after: URLError(.networkConnectionLost)))
        XCTAssertEqual(cursor.range, "bytes=15-17")
        try cursor.accept(http(206, "bytes 15-15/20", "1"))
        XCTAssertEqual(try cursor.consume(1), 1)
        XCTAssertTrue(cursor.resume(after: nil))
        XCTAssertEqual(cursor.range, "bytes=16-17")
        try cursor.accept(http(206, "bytes 16-17/20", "2"))
        XCTAssertEqual(try cursor.consume(2), 2)
        XCTAssertTrue(cursor.complete)
        XCTAssertFalse(cursor.resume(after: nil))
    }

    func testRejectsWrongStartLengthTotalAndOverrun() throws {
        for bad in [http(206,"bytes 1-4/9","4"), http(206,"bytes 0-4/9","4"),
                    http(206,"bytes 0-8/9","9"), http(206,"bytes 0-3/3","4"),
                    http(206,"bytes 0-3/*","4"), http(416,"bytes */9","0")] {
            var cursor = try StreamCursor(offset: 0, current: 0, length: 4)
            XCTAssertThrowsError(try cursor.accept(bad))
        }
        var cursor = try StreamCursor(offset: 0, current: 0, length: nil)
        try cursor.accept(http(206,"bytes 0-1/10","2"))
        XCTAssertThrowsError(try cursor.consume(3))
        _ = try cursor.consume(2)
        XCTAssertTrue(cursor.resume(after: nil))
        XCTAssertThrowsError(try cursor.accept(http(206,"bytes 2-4/11","3")))
        XCTAssertThrowsError(try StreamCursor(offset: .max, current: 0, length: 2))
    }

    func testWholeResponseEofAndBoundedTruncation() throws {
        var cursor = try StreamCursor(offset: 0, current: 0, length: 2)
        try cursor.accept(http(200,nil,"30"))
        XCTAssertEqual(try cursor.consume(30), 2)
        XCTAssertTrue(cursor.complete)
        var seek = try StreamCursor(offset: 12, current: 0, length: nil)
        XCTAssertThrowsError(try seek.accept(http(200,nil,"30")))
        try seek.accept(http(416,"bytes */12","0"))
        XCTAssertTrue(seek.complete)
        var lost = try StreamCursor(offset: 0, current: 0, length: nil)
        for i in 0...2 {
            try lost.accept(http(206,"bytes 0-9/10","10"))
            XCTAssertEqual(lost.resume(after: nil), i < 2)
        }
        XCTAssertFalse(lost.complete)
    }

    func testDiagnosticWhitelistAndRequestIsolation() throws {
        XCTAssertEqual(MediaSessionDiagnostics.playbackSource("https://invalid.test/?secret=1"), "other")
        XCTAssertEqual(MediaSessionDiagnostics.playbackSource("qq"), "qq")
        let data = try JSONEncoder().encode(Song(id: "1", source: "qq", name: "", artist: "", album: "",
            cover: "", duration: 3, extra: "", failedRecordings: ["test"], allowedSources: ["qq"]))
        let json = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(json.contains("failedRecordings"))
        XCTAssertFalse(json.contains("allowedSources"))
    }

    func testClassificationDoesNotBlameInternetForHTTPOrTruncation() {
        XCTAssertEqual(PlaybackFault(URLError(.notConnectedToInternet)).kind, .offline)
        XCTAssertEqual(PlaybackFault(URLError(.timedOut)).kind, .timeout)
        XCTAssertEqual(PlaybackFault(http: 403).kind, .expired)
        XCTAssertEqual(PlaybackFault(http: 401).kind, .authorization)
        XCTAssertEqual(PlaybackFault(http: 503).kind, .service)
        XCTAssertEqual(PlaybackFault(URLError(.networkConnectionLost)).kind, .truncated)
        for kind in PlaybackFault.Kind.allCases where kind != .offline {
            XCTAssertFalse(kind.message.contains("互联网"))
        }
    }
}
