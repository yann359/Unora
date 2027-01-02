package app.unora.music

data class Word(val start:Long,val end:Long?,val from:Int,val to:Int)
data class Line(val time:Long?,val text:String,val words:List<Word> = emptyList(),val translation:String="")
private val offsetPattern=Regex("""(?i)\[offset:\s*([+-]?\d{1,8})]""")
private val stamp=Regex("""[\[<](\d{1,4}):(\d\d)(?:[.:](\d{1,3}))?[]>]""")
private val msHeader=Regex("""^\[(\d{1,9}),(\d{1,9})]""")
private val msWord=Regex("""([<(])(\d{1,9}),(\d{1,9})(?:,\d+)?[>)]""")
private val metadata=Regex("""(?i)^\[[a-z]+:.*]$""")

fun parseLyrics(raw:String):List<Line> {
    val offset=offsetPattern.find(raw)?.groupValues?.get(1)?.toLongOrNull() ?: 0L
    fun time(m:MatchResult) = ((m.groupValues[1].toLong()*60+m.groupValues[2].toLong())*1000 +
        m.groupValues[3].padEnd(3,'0').toLong()+offset).coerceAtLeast(0)
    val result=mutableListOf<Line>()
    val body=raw.substringAfter("LyricContent=\"",raw).substringBefore("\"/>")
    body.lineSequence().take(10000).forEach { value ->
        val line=value.trim().take(6000)
        if(line.isEmpty() || metadata.matches(line)) return@forEach
        val head=msHeader.find(line)
        val text=StringBuilder()
        val words=mutableListOf<Word>()
        fun append(part:String,start:Long,end:Long?) {
            if(part.isEmpty()) return
            val from=text.length
            text.append(part)
            words+=Word(start,end?.takeIf { it>start },from,text.length)
        }
        if(head!=null) {
            val base=head.groupValues[1].toLong()
            val content=line.drop(head.value.length)
            val tags=msWord.findAll(content).toList()
            val trailing=tags.firstOrNull()?.range?.first?.let { it>0 }==true
            tags.forEachIndexed { i,tag ->
                val part=if(trailing) content.substring(tags.getOrNull(i-1)?.range?.last?.plus(1) ?: 0,tag.range.first)
                    else content.substring(tag.range.last+1,tags.getOrNull(i+1)?.range?.first ?: content.length)
                val start=tag.groupValues[2].toLong()+offset+if(tag.value.startsWith("<")) base else 0L
                append(part,start.coerceAtLeast(0),start+tag.groupValues[3].toLong())
            }
            if(tags.isEmpty()) text.append(content)
            result+=Line((base+offset).coerceAtLeast(0),text.toString(),words)
        } else {
            val tags=stamp.findAll(line).toList()
            if(tags.isEmpty()) {
                result+=Line(null,line)
                return@forEach
            }
            var prefix=1
            while(prefix<tags.size && tags[prefix].value.startsWith("[") &&
                tags[prefix].range.first==tags[prefix-1].range.last+1) prefix++
            for(i in prefix-1..tags.lastIndex) {
                val next=tags.getOrNull(i+1)
                append(line.substring(tags[i].range.last+1,next?.range?.first ?: line.length),
                    time(tags[i]),next?.let { time(it) })
            }
            val valid=words.size>1 && words.zipWithNext().all { it.first.start<it.second.start }
            tags.take(prefix).forEach { tag ->
                result+=Line(time(tag),text.toString(),if(valid && prefix==1) words else emptyList())
            }
        }
    }
    val clean=result.filter { it.text.isNotBlank() }
    if(clean.none { it.time!=null }) return clean
    return clean.filter { it.time!=null }.distinctBy { it.time to it.text.trim() }.groupBy { it.time!! }
        .toSortedMap().values.map { group ->
            val main=group.maxBy { it.words.size }
            main.copy(translation=group.filter { it!==main }.joinToString("\n") { it.text })
        }
}
fun List<Line>.current(ms:Long):Int {
    if(firstOrNull()?.time==null) return -1
    val match=binarySearchBy(ms) { it.time }
    return if(match>=0) match else -match-2
}
