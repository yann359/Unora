package app.unora.music

import org.junit.Assert.*
import org.junit.Test

class TestLyrics {
    @Test fun repeatedAndOffset() {
        val lines=parseLyrics("[offset:-500]\n[00:02.00][00:05.20]一句\n[00:00.00]开始")
        assertEquals(listOf(0L,1500L,4700L),lines.map { it.time })
        assertEquals(1,lines.current(4600))
        assertTrue(lines.all { it.words.isEmpty() })
    }
    @Test fun wordTagsAndTranslation() {
        val rows=parseLyrics("[00:01.00]你[00:01.50]好[00:02.00]\n[00:01]Hello\n[00:01]Hello")
        assertEquals(1,rows.size)
        assertEquals("你好",rows.single().text)
        assertEquals("Hello",rows.single().translation)
        assertEquals(2000L,rows.single().words.last().end)
        assertEquals(-1,rows.current(200))
        assertEquals(2,parseLyrics("[00:02]<00:02>一<00:03>二").single().words.size)
    }
    @Test fun realMilliseconds() {
        val samples=listOf("[1000,900]<0,500,0>甲<500,400,0>乙",
            "[1000,900]甲(1000,500)乙(1500,400)","[1000,900](1000,500,0)甲(1500,400,0)乙")
        samples.forEach { raw ->
            val line=parseLyrics(raw).single()
            assertEquals("甲乙",line.text)
            assertEquals(1500L,line.words.last().start)
        }
    }
    @Test fun plainText() {
        assertNull(parseLyrics("纯音乐").single().time)
        assertTrue(parseLyrics("").isEmpty())
        assertTrue(parseLyrics("[00:03]甲[00:02]乙").single().words.isEmpty())
    }
    @Test fun libraryRoundTrip() {
        val song=Track("123","qq","音乐🎵",extra="sensitive")
        val shelf=Shelf().toggle(LIKES,song).put("歌单",listOf(song,song))
        assertEquals(shelf,Shelf.decode(shelf.encode()))
        assertFalse(shelf.encode(true).contains("sensitive"))
        assertEquals(1,Shelf.decode(shelf.encode(true),true).lists["歌单"]!!.size)
        assertFalse(shelf.toggle(LIKES,song).liked(song))
        assertTrue(runCatching { Shelf.decode("{}",true) }.isFailure)
    }
}
