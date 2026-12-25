import Foundation

enum LyricLoadError: LocalizedError {
    case unavailable(String)
    var errorDescription: String? {
        switch self { case .unavailable(let message): return message }
    }
}

struct LyricSegment: Hashable {
    let text: String
    let start: Double?
    let end: Double?

    func progress(at position: Double) -> Double {
        guard let start, position >= start else { return 0 }
        guard let end, end > start else { return 1 }
        return min(1, (position - start) / (end - start))
    }
}

struct LyricLine: Identifiable, Equatable {
    var id = 0
    var time: Double?
    var text: String
    var end: Double? = nil
    var segments: [LyricSegment] = []
    var credit = false
    var annotations: [String] = []
    var romanizations: [String] = []

    // UTF-16 offsets in the attributed line, including spaces and composed characters.
    var segmentRanges: [NSRange] {
        var cursor = 0
        return segments.map {
            let length = $0.text.utf16.count
            defer { cursor += length }
            return NSRange(location: cursor, length: length)
        }
    }

    var isWordTimed: Bool { segments.contains { $0.start != nil } && !credit }

    static func parse(_ raw: String, songTitle: String = "") -> [LyricLine] {
        guard raw.utf8.count <= 2 * 1024 * 1024 else { return [] }
        let raw = raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
        let xml = raw.hasPrefix("<")
        let lines = xml && (raw.contains("<tt") || raw.contains(":tt") || raw.contains("<Lyric_1"))
            ? XMLLyrics.read(raw) : parseText(raw)
        var credits = Set<String>()
        var seenSongTitle = false
        let title = songTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsed = lines.compactMap { input -> LyricLine? in
            var line = input
            if let info = normalizedCredit(line.text) {
                guard credits.insert(info.key).inserted else { return nil }
                line.text = info.text
                line.credit = true
            } else if !seenSongTitle && !title.isEmpty && line.text == title
                        && (line.time ?? 0) <= 1 && !line.isWordTimed {
                line.credit = true
            } else if !line.credit {
                seenSongTitle = true
                credits.removeAll()
            }
            if line.credit { line.segments = [] }
            return line
        }
        let ordered = parsed.enumerated().sorted { a, b in
            let lhs = a.element.time ?? -.infinity, rhs = b.element.time ?? -.infinity
            return lhs == rhs ? a.offset < b.offset : lhs < rhs
        }
        var result: [LyricLine] = []
        var previousStart: Double?
        var sameStart: [String: Int] = [:]
        for item in ordered {
            var line = item.element
            if line.time != previousStart {
                previousStart = line.time
                sameStart.removeAll(keepingCapacity: true)
            }
            if line.time != nil && !line.credit {
                if let index = sameStart[line.text] {
                    if line.isWordTimed && !result[index].isWordTimed {
                        line.id = index
                        result[index] = line
                    }
                    continue
                }
                sameStart[line.text] = result.count
            }
            line.id = result.count
            result.append(line)
        }
        return result
    }

    private static let square = LyricPattern(#"\[(\d{1,5}:\d{1,2}(?:\.\d{1,6})?)\]"#)
    private static let angle = LyricPattern(#"<(\d{1,5}:\d{1,2}(?:\.\d{1,6})?)>"#)
    private static let stampLine = LyricPattern(#"^\[(\d{1,12}),(\d{1,12})\]"#)
    private static let yrc = LyricPattern(#"\((\d{1,12}),(\d{1,12}),\d+\)"#)
    private static let qrc = LyricPattern(#"\((\d{1,12}),(\d{1,12})\)"#)
    private static let krc = LyricPattern(#"<(\d{1,12}),(\d{1,12}),\d+>"#)
    private static let header = LyricPattern(#"^\[([a-zA-Z]+):([^\]]*)\]$"#)

    private static func parseText(_ raw: String) -> [LyricLine] {
        let rows = raw.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        let offset = rows.lazy.compactMap { row -> Double? in
            guard let match = header.matches(row).first, match[1].lowercased() == "offset",
                  let value = Double(match[2]), value.isFinite else { return nil }
            return value / 1000
        }.first ?? 0
        return rows.flatMap { row -> [LyricLine] in
            if row.hasPrefix("{"), row.hasSuffix("}"),
               let object = try? JSONSerialization.jsonObject(with: Data(row.utf8)) as? [String: Any],
               object["t"] is NSNumber, let pieces = object["c"] as? [[String: Any]] {
                let info = pieces.compactMap { $0["tx"] as? String }.joined()
                return normalizedCredit(info).map { [LyricLine(time: nil, text: $0.text, credit: true)] } ?? []
            }
            if let match = header.matches(row).first {
                guard match[1].lowercased() == "ti", !match[2].isEmpty else { return [] }
                return [LyricLine(time: nil, text: match[2], credit: true)]
            }
            if let match = stampLine.matches(row).first,
               let start = milliseconds(match[1]), let duration = milliseconds(match[2]) {
                return [parseMillisecondLine(tail(row, after: match.range), start: start, end: start + duration).shifted(offset)]
            }
            return parseLRC(row).map { $0.shifted(offset) }
        }
    }

    private static func parseLRC(_ row: String) -> [LyricLine] {
        let brackets = square.matches(row)
        let angles = angle.matches(row)
        var prefixEnd = 0
        let starts = brackets.prefix { match in
            guard match.range.location == prefixEnd else { return false }
            prefixEnd = NSMaxRange(match.range)
            return true
        }.compactMap { LyricTimestamp.clock($0[1]) }
        let body = (row as NSString).substring(from: prefixEnd)
        let text = stripped(body).trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return [] }
        if !angles.isEmpty {
            let markers = angle.matches(body)
            let firstStart = starts.first ?? markers.first.flatMap { LyricTimestamp.clock($0[1]) }
            let segments = absoluteSegments(body, markers, initial: firstStart)
            return [LyricLine(time: firstStart, text: text, end: segments.last?.end, segments: valid(segments))]
        }
        let markers = square.matches(body)
        if !markers.isEmpty, let start = starts.first {
            let segments = absoluteSegments(body, markers, initial: starts.last)
            // Plain LRC and translated lines can acquire an extra start/end
            // during the provider's conversion. Internal text boundaries
            // distinguish square-bracket word timing from these line intervals.
            let timed = segments.filter { $0.start != nil && $0.text.contains { !$0.isWhitespace } }.count > 1
            return [LyricLine(time: start, text: text, end: segments.last?.end, segments: timed ? valid(segments) : [])]
        }
        if starts.isEmpty { return [LyricLine(time: nil, text: text)] }
        return starts.map { LyricLine(time: $0, text: text) }
    }

    private static func absoluteSegments(_ body: String, _ markers: [LyricPattern.Match], initial: Double?) -> [LyricSegment] {
        var previous = initial, cursor = 0
        var segments: [LyricSegment] = []
        let ns = body as NSString
        for marker in markers {
            let text = ns.substring(with: NSRange(location: cursor, length: marker.range.location - cursor))
            let next = LyricTimestamp.clock(marker[1])
            if !text.isEmpty { segments.append(LyricSegment(text: text, start: previous, end: next)) }
            previous = next
            cursor = NSMaxRange(marker.range)
        }
        if cursor < ns.length {
            segments.append(LyricSegment(text: ns.substring(from: cursor), start: previous, end: nil))
        }
        return segments
    }

    private static func parseMillisecondLine(_ body: String, start: Double, end: Double) -> LyricLine {
        let prefixMarkers = krc.matches(body)
        let markers = prefixMarkers.isEmpty ? yrc.matches(body) : prefixMarkers
        let ns = body as NSString
        var segments: [LyricSegment] = []
        if !markers.isEmpty {
            for (i, marker) in markers.enumerated() {
                let textStart = NSMaxRange(marker.range)
                let textEnd = i + 1 < markers.count ? markers[i + 1].range.location : ns.length
                if textEnd > textStart, let ms = milliseconds(marker[1]), let duration = milliseconds(marker[2]) {
                    let time = ms + (prefixMarkers.isEmpty ? 0 : start)
                    segments.append(LyricSegment(text: ns.substring(with: NSRange(location: textStart, length: textEnd - textStart)), start: time, end: time + duration))
                }
            }
        } else {
            var cursor = 0
            for marker in qrc.matches(body) {
                if marker.range.location > cursor, let time = milliseconds(marker[1]), let duration = milliseconds(marker[2]) {
                    let text = ns.substring(with: NSRange(location: cursor, length: marker.range.location - cursor))
                    segments.append(LyricSegment(text: text, start: time, end: time + duration))
                }
                cursor = NSMaxRange(marker.range)
            }
            if cursor < ns.length && !segments.isEmpty {
                segments.append(LyricSegment(text: ns.substring(from: cursor), start: nil, end: nil))
            }
        }
        let text = segments.isEmpty ? body : segments.map(\.text).joined()
        return LyricLine(time: start, text: text.trimmingCharacters(in: .whitespaces), end: end, segments: valid(segments))
    }

    static func valid(_ segments: [LyricSegment]) -> [LyricSegment] {
        var last = -Double.infinity
        for segment in segments {
            if let start = segment.start {
                guard start >= last, segment.end.map({ $0 >= start }) ?? true else { return [] }
                last = start
            }
        }
        return segments
    }

    private static func stripped(_ text: String) -> String { angle.removingMatches(in: square.removingMatches(in: text)) }
    private static func tail(_ text: String, after range: NSRange) -> String { (text as NSString).substring(from: NSMaxRange(range)) }
    private static func milliseconds(_ value: String) -> Double? { Double(value).map { $0 / 1000 } }

    private func shifted(_ offset: Double) -> LyricLine {
        guard offset != 0 else { return self }
        var line = self
        func shift(_ time: Double?) -> Double? { time.map { max(0, $0 + offset) } }
        line.time = shift(time)
        line.end = shift(end)
        line.segments = segments.map { LyricSegment(text: $0.text, start: shift($0.start), end: shift($0.end)) }
        return line
    }

    private static func normalizedCredit(_ text: String) -> (key: String, text: String)? {
        let parts = text.split(maxSplits: 1, whereSeparator: { $0 == ":" || $0 == "：" })
        guard parts.count == 2 else { return nil }
        let aliases = ["词": "作词", "詞": "作词", "作詞": "作词", "填词": "作词", "填詞": "作词", "曲": "作曲", "編曲": "编曲", "製作人": "制作人", "producer": "制作人", "produced by": "制作人"]
        let role = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
        let canonical = aliases[role] ?? role
        guard ["作词", "作曲", "编曲", "词曲", "制作人", "製作人", "composer", "arranger", "lyricist", "lyrics by", "composed by", "arranged by"].contains(canonical) else { return nil }
        let name = parts[1].trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return nil }
        let key = (canonical + ":" + name).folding(options: [.caseInsensitive, .widthInsensitive], locale: nil).filter { !$0.isWhitespace }
        return (key, canonical + "：" + name)
    }
}


struct LyricPattern {
    struct Match {
        let range: NSRange
        let fields: [String]
        subscript(_ index: Int) -> String { fields[index] }
    }

    private let expression: NSRegularExpression
    init(_ pattern: String) { expression = try! NSRegularExpression(pattern: pattern) }

    func matches(_ text: String) -> [Match] {
        let ns = text as NSString
        return expression.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
            Match(range: match.range, fields: (0..<match.numberOfRanges).map {
                let range = match.range(at: $0)
                return range.location == NSNotFound ? "" : ns.substring(with: range)
            })
        }
    }

    func removingMatches(in text: String) -> String {
        expression.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length), withTemplate: "")
    }
}

enum LyricTimestamp {
    static func clock(_ value: String) -> Double? {
        let fields = value.split(separator: ":", omittingEmptySubsequences: false)
        guard (2...3).contains(fields.count) else { return nil }
        let numbers = fields.compactMap { Double($0) }
        guard numbers.count == fields.count, numbers.allSatisfy({ $0.isFinite && $0 >= 0 }) else { return nil }
        return numbers.reduce(0) { $0 * 60 + $1 }
    }
}

struct LyricTimeline {
    struct Cue: Equatable {
        let start: Double
        var lines: [Int]
    }

    let lines: [LyricLine]
    let sungLines: [LyricLine]
    let details: [String]
    let cues: [Cue]
    let hasWordTimings: Bool
    private let lineEnds: [Int: Double]
    private let latestEnds: [Double]

    init(_ lines: [LyricLine] = []) {
        self.lines = lines
        self.sungLines = lines.filter { !$0.credit }
        var seen = Set<String>()
        self.details = lines.filter(\.credit).map(\.text).filter { seen.insert($0).inserted }
        self.hasWordTimings = sungLines.contains(where: \.isWordTimed)
        var cues: [Cue] = []
        for line in lines where !line.credit {
            guard let start = line.time else { continue }
            if let last = cues.last, last.start == start {
                cues[cues.count - 1].lines.append(line.id)
            } else { cues.append(Cue(start: start, lines: [line.id])) }
        }
        self.cues = cues
        var ends: [Int: Double] = [:]
        for line in sungLines { ends[line.id] = line.end }
        var latest = -Double.infinity
        self.latestEnds = cues.enumerated().map { index, cue in
            let next = index + 1 < cues.count ? cues[index + 1].start : Double.infinity
            for id in cue.lines {
                let end = ends[id] ?? next
                latest = max(latest, end)
                ends[id] = end
            }
            return latest
        }
        self.lineEnds = ends
    }

    func current(at position: Double) -> Cue? {
        var low = 0, high = cues.count
        while low < high {
            let mid = (low + high) / 2
            if cues[mid].start <= position { low = mid + 1 } else { high = mid }
        }
        var active: [Int] = []
        var start = 0.0
        while low > 0, latestEnds[low - 1] > position {
            let cue = cues[low - 1]
            let ids = cue.lines.filter { (lineEnds[$0] ?? .infinity) > position }
            if active.isEmpty && !ids.isEmpty { start = cue.start }
            active.append(contentsOf: ids)
            low -= 1
        }
        return active.isEmpty ? nil : Cue(start: start, lines: active)
    }

    func segment(at position: Double, in line: LyricLine) -> Int? {
        line.segments.lastIndex { segment in
            guard let start = segment.start, start <= position else { return false }
            return segment.end.map { position < $0 } ?? true
        }
    }
}
