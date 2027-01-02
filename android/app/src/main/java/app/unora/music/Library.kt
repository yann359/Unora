package app.unora.music

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import org.json.*

private val Context.data by preferencesDataStore("unora")
private val prefsKey = stringPreferencesKey("library-v1")
private val queueKey = stringPreferencesKey("session-v1")
private val positionKey = stringPreferencesKey("position")
const val LIKES = "我喜欢的音乐"
const val HISTORY = "最近播放"
fun List<Track>.encoded(portable:Boolean=false) = JSONArray(map { it.json(portable) })
data class Shelf(
    val lists:Map<String,List<Track>> = linkedMapOf(LIKES to emptyList(), HISTORY to emptyList()),
    val queries:List<String> = emptyList(),
    val disabled:Set<String> = emptySet(),
    val options:Map<String,Int> = emptyMap()
) {
    fun get(key:String) = options[key] ?: 0
    fun liked(song:Track) = lists[LIKES].orEmpty().any { it.key==song.key }
    fun put(name:String,rows:List<Track>) = copy(lists=lists+(name to rows.distinctBy { it.key }))
    fun toggle(name:String,row:Track):Shelf {
        val items = lists[name].orEmpty()
        return put(name,if(items.any { it.key == row.key }) items.filterNot { it.key==row.key } else listOf(row)+items)
    }
    fun encode(portable:Boolean=false) = obj("format" to "unora.android.1",
        "lists" to JSONObject().apply {
            lists.forEach { (name,tracks) -> put(name,tracks.filterNot { portable && it.local }.encoded(portable)) }
        }, "queries" to JSONArray(queries),"disabled" to JSONArray(disabled),"options" to JSONObject(options)).toString()

    companion object {
        fun decode(text:String,portable:Boolean=false):Shelf {
            val root=JSONObject(text)
            require(root.getString("format")=="unora.android.1")
            val all = root.getJSONObject("lists")
            val lists = all.keys().asSequence().associateWith { key ->
                require(key.isNotBlank() && key.length<=128)
                all.getJSONArray(key).objects().map { data ->
                    val song=data.track()
                    require(song.id.isNotBlank() && song.source.matches(Regex("[a-z0-9]+")))
                    if (portable) {
                        require(!song.local && song.id.length<=512 && !song.id.contains("://"))
                        song.copy(extra="{}",cover="")
                    } else song
                }.distinctBy { it.key }
            }
            require(lists.keys.containsAll(listOf(LIKES,HISTORY)))
            fun strings(key:String) = root.getJSONArray(key).let { a -> List(a.length()) { a.getString(it) } }
            val opt=root.getJSONObject("options")
            return Shelf(lists,strings("queries").take(24),strings("disabled").toSet(),
                opt.keys().asSequence().associateWith { opt.getInt(it).coerceIn(0,4) })
        }
    }
}

class Library(private val context:Context, private val scope:CoroutineScope) {
    private val queueLock=Mutex()
    val ready=CompletableDeferred<Unit>()
    val state = context.data.data.map { it[prefsKey] }.distinctUntilChanged()
        .map { it?.let { raw -> Shelf.decode(raw) } ?: Shelf() }
        .onEach { ready.complete(Unit) }
        .stateIn(scope,SharingStarted.Eagerly,Shelf())
    fun change(update:(Shelf)->Shelf) = scope.launch {
        context.data.edit { p -> p[prefsKey] = update(p[prefsKey]?.let { Shelf.decode(it) } ?: Shelf()).encode() }
    }
    fun set(key:String,value:Int) = change { it.copy(options=it.options+(key to value)) }
    fun record(song:Track) = change {
        it.put(HISTORY,(listOf(song)+it.lists[HISTORY].orEmpty()).distinctBy { row -> row.key }.take(150))
    }
    suspend fun save(queue:List<Track>?,index:Int,position:Long) = queueLock.withLock {
        context.data.edit { p ->
            if(queue!=null) p[queueKey]=queue.encoded().toString()
            p[positionKey]="$index,$position"
        }
    }
    suspend fun restore():Triple<List<Track>,Int,Long>? {
        val p=context.data.data.first()
        val q=JSONArray(p[queueKey] ?: return null).objects().map { it.track() }
        val (index,ms) = p[positionKey]?.split(",") ?: return null
        return if(index.toInt() in q.indices) Triple(q,index.toInt(),ms.toLong()) else null
    }
}
