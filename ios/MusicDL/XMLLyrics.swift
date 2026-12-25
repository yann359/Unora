import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// Reads media-clock TTML paragraphs and timed spans, plus QQ's XML envelope.
final class XMLLyrics: NSObject, XMLParserDelegate {
    private struct Element {
        let name: String
        let start: Double
        let end: Double?
        let span: LyricSegment?
        let preserveSpace: Bool
        let timed: Bool
        let voice: Int
        let annotation: Int?
    }

    private var elements: [Element] = []
    private var lines: [LyricLine] = []
    private var paragraph: Element?
    private var voices: [[LyricSegment]] = []
    private var notes: [(voice: Int, text: String, roman: Bool)] = []
    private var usesSongClock = false
    private var buffer = ""
    private var inBody = false
    private var validTTML = false
    private var qrc: String?
    private var frameRate = 30.0
    private var nominalFrameRate = 30.0
    private var subFrameRate = 1.0
    private var tickRate = 1.0
    private static let offset = LyricPattern(#"^(\d{1,12}(?:\.\d{1,9})?)(ms|h|m|s|f|t)$"#)
    private static let frames = LyricPattern(#"^(\d{1,6}:\d{2}:\d{2}):(\d{2,})(?:\.(\d+))?$"#)
    private static let qrcAttribute = LyricPattern(#"(?s)<Lyric_1\b[^>]*\bLyricContent\s*=\s*"([^"]*)""#)

    static func read(_ raw: String) -> [LyricLine] {
        guard !raw.uppercased().contains("<!DOCTYPE") else { return [] }
        // XML normalizes literal newlines in attributes to spaces. In QRC the
        // LyricContent attribute uses them to separate physical lyric lines.
        var input = raw
        if let match = qrcAttribute.matches(raw).first, match[1].contains(where: \.isNewline) {
            let content = match[1].replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n").replacingOccurrences(of: "\n", with: "&#10;")
            let tag = match[0].replacingOccurrences(of: match[1], with: content)
            input = (raw as NSString).replacingCharacters(in: match.range, with: tag)
        }
        let document = XMLLyrics()
        let parser = XMLParser(data: Data(input.utf8))
        parser.shouldResolveExternalEntities = false
        parser.delegate = document
        guard parser.parse() else { return [] }
        if let decoded = document.qrc, !decoded.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("<") {
            return LyricLine.parse(decoded)
        }
        return document.validTTML ? document.lines : []
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName: String?, attributes attrs: [String: String]) {
        guard elements.count < 128 else { parser.abortParsing(); return }
        let name = elementName.split(separator: ":").last.map(String.init) ?? elementName
        guard name != "p" || paragraph == nil else { parser.abortParsing(); return }
        if name == "Lyric_1" { qrc = attrs["LyricContent"] }
        if elements.isEmpty && name == "tt" {
            // Apple Music and AMLL timestamps are song positions, including on nested spans.
            usesSongClock = attrs.contains {
                $0.key.hasPrefix("xmlns:") && ["http://itunes.apple.com/lyric-ttml-extensions", "http://www.example.com/ns/amll"].contains($0.value)
            }
            validTTML = (attrs["ttp:timeBase"] ?? "media") == "media"
            nominalFrameRate = positive(attrs["ttp:frameRate"]) ?? 30
            frameRate = nominalFrameRate
            subFrameRate = positive(attrs["ttp:subFrameRate"]) ?? 1
            if let ratio = attrs["ttp:frameRateMultiplier"]?.split(separator: " "), ratio.count == 2,
               let n = positive(String(ratio[0])), let d = positive(String(ratio[1])) {
                frameRate *= n / d
            }
            tickRate = positive(attrs["ttp:tickRate"]) ?? (attrs["ttp:frameRate"] == nil ? 1 : frameRate * subFrameRate)
        }
        if name == "body" { inBody = true }
        if attrs["timeContainer"] == "seq" { validTTML = false }
        flush()
        let parent = elements.last
        let begin = attrs["begin"].flatMap(time)
        let origin = usesSongClock ? 0 : parent?.start ?? 0
        let start = begin.map { origin + $0 } ?? parent?.start ?? 0
        let explicitEnd = attrs["end"].flatMap(time).map { origin + $0 }
        let durationEnd = attrs["dur"].flatMap(time).map { start + $0 }
        let end = [explicitEnd, durationEnd, parent?.end].compactMap { $0 }.min()
        let span = name == "span" && begin != nil
            ? LyricSegment(text: "", start: start, end: end) : parent?.span
        let preserve = attrs["xml:space"].map { $0 == "preserve" } ?? parent?.preserveSpace ?? false
        let timed = begin != nil || parent?.timed == true
        var voice = parent?.voice ?? 0
        var annotation = parent?.annotation
        if name == "p", inBody, validTTML {
            voice = 0
            voices = [[]]
            notes = []
        } else if name == "span", paragraph != nil {
            switch attrs["ttm:role"] {
            case "x-bg" where annotation == nil:
                voice = voices.count
                voices.append([])
            case "x-translation", "x-roman":
                annotation = notes.count
                notes.append((voice, "", attrs["ttm:role"] == "x-roman"))
            default: break
            }
        }
        let element = Element(name: name, start: start, end: end, span: span, preserveSpace: preserve, timed: timed,
                              voice: voice, annotation: annotation)
        elements.append(element)
        if name == "p", inBody, validTTML {
            paragraph = element
        }
        if name == "br", paragraph != nil {
            if let annotation { notes[annotation].text += "\n" }
            else { voices[voice].append(LyricSegment(text: "\n", start: nil, end: nil)) }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if paragraph != nil { buffer += string }
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let text = String(data: CDATABlock, encoding: .utf8) { self.parser(parser, foundCharacters: text) }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        flush()
        guard let element = elements.popLast() else { return }
        if element.name == "p", let paragraph {
            for (voice, pieces) in voices.enumerated() {
                let text = pieces.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                let segments = LyricLine.valid(pieces)
                let firstWord = segments.compactMap(\.start).first
                let start = voice == 0 && paragraph.timed ? paragraph.start : firstWord ?? (paragraph.timed ? paragraph.start : nil)
                func annotations(roman: Bool) -> [String] {
                    notes.filter { $0.voice == voice && $0.roman == roman }
                        .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                }
                lines.append(LyricLine(time: start, text: text, end: paragraph.end, segments: segments, annotations: annotations(roman: false), romanizations: annotations(roman: true)))
            }
            self.paragraph = nil
        }
        if element.name == "body" { inBody = false }
    }

    private func flush() {
        guard paragraph != nil, !buffer.isEmpty, let element = elements.last else { return }
        defer { buffer = "" }
        var text = buffer
        if !element.preserveSpace {
            if usesSongClock, text.contains(where: \.isNewline), text.allSatisfy(\.isWhitespace) { return }
            text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            let last = element.annotation.map { notes[$0].text.last } ?? voices[element.voice].last?.text.last
            if last?.isWhitespace != false && text.hasPrefix(" ") { text.removeFirst() }
        }
        if !text.isEmpty {
            if let annotation = element.annotation { notes[annotation].text += text }
            else { voices[element.voice].append(LyricSegment(text: text, start: element.span?.start, end: element.span?.end)) }
        }
    }

    private func positive(_ value: String?) -> Double? {
        guard let value, let number = Double(value), number.isFinite, number > 0 else { return nil }
        return number
    }

    private func time(_ value: String) -> Double? {
        if usesSongClock, let seconds = Double(value), seconds.isFinite, seconds >= 0 { return seconds }
        if let match = Self.offset.matches(value).first, let amount = Double(match[1]) {
            let unit = ["h": 3600.0, "m": 60.0, "s": 1.0, "ms": 0.001, "f": 1 / frameRate, "t": 1 / tickRate]
            return unit[match[2]].map { amount * $0 }
        }
        if let match = Self.frames.matches(value).first, let start = LyricTimestamp.clock(match[1]),
           let frame = Double(match[2]), frame < nominalFrameRate {
            let subframes = Double(match[3]) ?? 0
            guard subframes < subFrameRate else { return nil }
            return start + (frame + subframes / subFrameRate) / frameRate
        }
        return LyricTimestamp.clock(value)
    }
}
