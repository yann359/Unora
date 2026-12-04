import XCTest
@testable import MusicDL

final class LyricsTests: XCTestCase {
    func testMultipleTimestampsAndOffset() {
        let lines = LyricLine.parse("[offset:-500]\n[00:02.00][00:05.20]一句歌词\n[00:00.00]开始")
        XCTAssertEqual(lines.map(\.text), ["开始", "一句歌词", "一句歌词"])
        XCTAssertEqual(lines.compactMap(\.time), [0, 1.5, 4.7])
    }
    func testPlainTextDoesNotPretendToBeSynchronized() {
        let lines = LyricLine.parse("第一句\n第二句")
        XCTAssertEqual(lines.count, 2)
        XCTAssertTrue(lines.allSatisfy { $0.time == nil })
    }
    func testMetadataStaysOutOfSungLyricsAndInlineTagsAreHidden() {
        let lines = LyricLine.parse("[ti:歌名]\n[00:01.00]<00:01.00>第一<00:01.50>句")
        XCTAssertEqual(lines.filter(\.credit).map(\.text), ["歌名"])
        let sung = lines.filter { !$0.credit }
        XCTAssertEqual(sung.map(\.text), ["第一句"])
        XCTAssertEqual(sung.first?.segments.compactMap(\.start), [1, 1.5])
        XCTAssertNil(LyricTimeline(lines).current(at: 0.5))
    }

    func testLibraryVerbatimWordBoundariesNeverDuplicateWholeLines() {
        // Exact square-bracket format emitted by music-lib ConvertVerbatimLRC.
        let lines = LyricLine.parse("[00:01.00]作[00:01.20]曲：周杰伦[00:02.00]\n[00:03.00]编曲：林迈可[00:04.00]\n[00:05.00]你[00:05.50]好[00:06.00]")
        XCTAssertEqual(lines.map(\.text), ["作曲：周杰伦", "编曲：林迈可", "你好"])
        XCTAssertEqual(lines.compactMap(\.time), [1, 3, 5])
    }

    func testCreditBlockDeduplicatesOnlyMatchingRolesAndPeople() {
        let lines = LyricLine.parse("[00:01.00]作曲: 周杰伦\n[00:02.00]编曲：林迈可\n[00:03.00]作曲：周杰伦\n[00:04.00]編曲 : 林迈可\n[00:05.00]作曲：另一位\n[00:06.00]第一句\n[00:07.00]第一句\n[00:08.00]作曲：周杰伦")
        XCTAssertEqual(lines.map(\.text), ["作曲：周杰伦", "编曲：林迈可", "作曲：另一位", "第一句", "第一句", "作曲：周杰伦"])
        XCTAssertEqual(lines.compactMap(\.time), [1, 2, 5, 6, 7, 8])
        XCTAssertEqual(lines.map(\.id), Array(0..<6))
    }

    func testChorusRepeatedTimestampsAndSameTimeHarmoniesStayIntact() {
        let lines = LyricLine.parse("[00:01.00][00:11.00]副歌\n[00:01.00]和声\n[00:12.00]副歌")
        XCTAssertEqual(lines.map(\.text), ["副歌", "和声", "副歌", "副歌"])
        XCTAssertEqual(lines.compactMap(\.time), [1, 1, 11, 12])
    }

    func testPlainCreditNormalizationDoesNotRemoveRepeatedWords() {
        let lines = LyricLine.parse("作詞 : 方文山\n作词： 方文山\n想你\n想你")
        XCTAssertEqual(lines.map(\.text), ["作词：方文山", "想你", "想你"])
    }

    func testProviderYRCQRCAndKRCNormalizeAbsoluteMilliseconds() throws {
        let rows = [
            "[1000,2500](1000,600,0)你(1600,1600,0)好",
            "[1000,2500]你(1000,600)好(1600,1600)",
            "[1000,2500]<0,600,0>你<600,1600,0>好"
        ]
        for row in rows {
            let line = try XCTUnwrap(LyricLine.parse(row).first)
            XCTAssertEqual(line.time, 1)
            XCTAssertEqual(line.end, 3.5)
            XCTAssertEqual(line.text, "你好")
            XCTAssertTrue(line.isWordTimed)
            XCTAssertEqual(line.segments.map(\.text), ["你", "好"])
            XCTAssertEqual(line.segments.compactMap(\.start), [1, 1.6])
            XCTAssertEqual(line.segments.compactMap(\.end), [1.6, 3.2])
        }
    }

    func testVerbatimLRCSeparatesGapsFromWordsAndDoesNotPromoteLineEnds() {
        let lines = LyricLine.parse("""
        [offset:+50]
        [00:00.90][00:01.00]你好[00:01.40][00:01.80] Unora[00:02.75]
        [00:03.00]普通歌词[00:05.00]
        [00:04.00][00:09.00]副歌
        """)
        XCTAssertTrue(lines[0].isWordTimed)
        XCTAssertEqual(lines[0].segments.count, 2)
        XCTAssertEqual(lines[0].segments[1].text, " Unora")
        XCTAssertEqual(lines[0].segments[1].start ?? 0, 1.85, accuracy: 0.0001)
        XCTAssertFalse(lines[1].isWordTimed)
        XCTAssertEqual(lines.dropFirst(2).map(\.text), ["副歌", "副歌"])
        XCTAssertEqual(lines[0].segments[0].progress(at: 1.5), 1)
        XCTAssertEqual(lines[0].segments[1].progress(at: 1.5), 0)
        let translated = LyricLine.parse("[00:00.90][00:01.00]已翻译的一整行[00:02.75]")
        XCTAssertEqual(translated.map(\.time), [0.9])
        XCTAssertFalse(translated.first?.isWordTimed ?? true)
    }

    func testEnhancedLRCUsesNativeWordSpacingAndFollowsSeeksInBothDirections() throws {
        let lines = LyricLine.parse("""
        [ti:标题]
        [00:00.25]作曲：名字
        [00:01.00]<00:01.00>Hi <00:01.50>世<00:02.00>界<00:04.00>
        [00:05.00]下一句
        """)
        let timeline = LyricTimeline(lines)
        let line = lines[2]
        XCTAssertEqual(line.text, "Hi 世界")
        XCTAssertTrue(lines[0].credit)
        XCTAssertTrue(lines[1].credit)
        XCTAssertNil(timeline.current(at: 0.7))
        XCTAssertEqual(timeline.current(at: 5.2)?.lines, [3])
        XCTAssertEqual(timeline.current(at: 2.8)?.lines, [2])
        XCTAssertEqual(line.segments[2].progress(at: 2.8), 0.4, accuracy: 0.0001)
        XCTAssertEqual(line.segments[0].progress(at: 1.25), 0.5, accuracy: 0.0001)
        XCTAssertEqual(line.segments[2].progress(at: 1.25), 0)
    }

    func testTTMLUsesParentRelativeSpansAndLeavesUntimedTranslationUntimed() throws {
        let lyrics = """
        <?xml version="1.0"?>
        <tt xmlns="http://www.w3.org/ns/ttml"><body begin="1s"><div><p begin="2s" dur="4s">
        <span begin="500ms" dur="900ms">Hello</span>
        <span begin="1.75s" end="3s">中国</span></p>
        <p begin="8s">This line has no timed segments.</p>
        </div></body></tt>
        """
        let lines = LyricLine.parse(lyrics)
        XCTAssertEqual(lines.map(\.text), ["Hello 中国", "This line has no timed segments."])
        let line = try XCTUnwrap(lines.first)
        XCTAssertEqual(line.time, 3)
        XCTAssertEqual(line.segments.compactMap(\.start), [3.5, 4.75])
        XCTAssertEqual(line.segments.compactMap(\.end), [4.4, 6])
        XCTAssertFalse(lines.last?.isWordTimed ?? true)
    }

    func testQRCEnvelopeAndMalformedTimingDowngrade() {
        let qrc = """
        <?xml version="1.0"?><QrcInfos><Lyric_1 LyricContent="[1000,2000]你(1000,500)好(1600,1000)
        [4000,2000]新(4000,500)句(4500,1000)"/></QrcInfos>
        """
        let lines = LyricLine.parse(qrc)
        XCTAssertEqual(lines.first?.segments.map(\.text), ["你", "好"])
        XCTAssertEqual(lines.last?.segments.map(\.text), ["新", "句"])
        XCTAssertFalse(LyricLine.parse("[00:02.00]<00:04.00>甲<00:03.00>乙").first?.isWordTimed ?? true)
        XCTAssertTrue(LyricLine.parse("<!DOCTYPE tt><tt><body><p>wrong</p></body></tt>").isEmpty)
    }

    func testAMLLUsesAbsoluteSongTimeWithSeparateBackgroundVoiceAndTranslation() throws {
        let lyrics = """
        <tt xmlns="http://www.w3.org/ns/ttml" xmlns:amll="http://www.example.com/ns/amll"
        xmlns:ttm="http://www.w3.org/ns/ttml#metadata"><body><div>
        <p begin="10.0" end="14.0"><span begin="10.3" end="12.0">Hello</span>
        <span ttm:role="x-translation">你好</span>
        <span ttm:role="x-bg" begin="11.0" end="13.0"><span begin="11.0" end="13.0">Ah</span></span></p>
        </div></body></tt>
        """
        let lines = LyricLine.parse(lyrics)
        XCTAssertEqual(lines.map(\.text), ["Hello", "Ah"])
        let lead = try XCTUnwrap(lines.first)
        XCTAssertEqual(lead.segments.compactMap(\.start), [10.3])
        XCTAssertEqual(lead.annotations, ["你好"])
        XCTAssertEqual(LyricTimeline(lines).current(at: 11.5)?.lines, [1, 0])
        XCTAssertNil(LyricTimeline(lines).current(at: 14.1))
    }
}
