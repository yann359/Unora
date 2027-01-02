package app.unora.music

import android.app.Application
import android.content.Context
import androidx.compose.runtime.mutableStateOf
import kotlinx.coroutines.sync.Mutex
import android.provider.MediaStore.Audio.Media
import android.util.AtomicFile
import coil.ImageLoader
import coil.ImageLoaderFactory
import coil.disk.DiskCache
import coil.memory.MemoryCache
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.util.concurrent.atomic.AtomicLong
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

class Unora : Application(), ImageLoaderFactory {
    val appScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    val accounts=mutableStateOf(setOf<String>())
    val accountLock=Mutex()
    val library by lazy { Library(this, appScope) }
    override fun newImageLoader() = ImageLoader.Builder(this)
        .memoryCache { MemoryCache.Builder(this).maxSizePercent(.13).build() }
        .diskCache { DiskCache.Builder().directory(cacheDir.resolve("covers")).maxSizeBytes(96L shl 20).build() }
        .build()
}

fun obj(vararg entries: Pair<String, Any>) = JSONObject().apply { entries.forEach { put(it.first,it.second) } }
fun JSONArray?.objects(): List<JSONObject> = if (this == null) emptyList() else
    List(length()) { getJSONObject(it) }

data class Source(val id:String, val name:String, val flags:Set<String>)
data class Track(val id:String, val source:String, val name:String, val artist:String = "",
    val cover:String = "", val album:String = "", val seconds:Int = 0, val extra:String = "{}",
    val vip:Boolean = false, val albumId:String = "") {
    val key get() = "$source:$id"
    val local get() = source == "local"
    val preview get() = source == "apple" || source == "spotify"
    fun json(portable:Boolean=false) = obj("id" to id,"source" to source,"name" to name,
        "artist" to artist,"cover" to cover.substringBeforeIfBackup(portable),
        "album" to album,"album_id" to albumId,"duration" to seconds,"is_vip" to vip,
        "extra" to if (portable) "{}" else extra)
    private fun String.substringBeforeIfBackup(strip:Boolean) = if (strip) substringBefore("?") else this
}
fun JSONObject.track() = Track(getString("id"),getString("source"),getString("name"),
    optString("artist",optString("creator")),if(optString("source")=="local" && optString("album_id").toLongOrNull()!=null)
        "content://media/external/audio/albumart/"+optString("album_id") else optString("cover").secureUrl(),optString("album"),
    optInt("duration"), optString("extra","{}"),optBoolean("is_vip"),optString("album_id"))
fun String.secureUrl():String {
    val url = replaceFirst(Regex("^http://"),"https://")
    return if (url.startsWith("https://")) url else ""
}
fun JSONObject.rows(field:String="songs") = optJSONArray(field).objects().map { it.track() }
    .distinctBy { it.key }

object Bridge {
    private external fun call(id:Long, data:ByteArray):ByteArray?
    private external fun cancel(id:Long)
    private val ids = AtomicLong()
    private val workers = Dispatchers.IO.limitedParallelism(6)
    private val scope = CoroutineScope(SupervisorJob()+workers)
    @Volatile private var initialized = false

    @Synchronized fun init(context:Context) {
        if (initialized) return
        System.loadLibrary("unora")
        val dir = File(context.filesDir,"bridge").apply { mkdirs() }
        execute(ids.incrementAndGet(),"init",dir.absolutePath)
        initialized = true
    }
    private fun execute(id:Long,action:String,params:Any):JSONObject {
        val input = obj("action" to action, "params" to params).toString().toByteArray()
        val data = call(id,input) ?: throw IOException("音乐服务暂不可用")
        val reply = JSONObject(data.decodeToString())
        if (reply.has("error")) throw IOException(reply.getString("error"))
        return reply.optJSONObject("data") ?: reply
    }
    fun resolve(song:Track) = execute(ids.incrementAndGet(),"resolve",song.json())
    suspend fun request(action:String, vararg params:Pair<String,Any>):JSONObject =
        suspendCancellableCoroutine { cont ->
            val id = ids.incrementAndGet()
            val job = scope.launch {
                if (!cont.isActive) return@launch
                if (!initialized) {
                    cont.resumeWithException(IOException("音乐服务正在启动"))
                    return@launch
                }
                try { cont.resume(execute(id,action,obj(*params))) }
                catch (e:Exception) { cont.resumeWithException(e) }
            }
            cont.invokeOnCancellation { job.cancel(); if (initialized) cancel(id) }
        }
    suspend fun sources() = request("sources").getJSONArray("sources").objects().map { data ->
        Source(data.getString("id"),data.getString("name"),data.keys().asSequence().filter { data.optBoolean(it) }.toSet())
    }
    suspend fun detail(item:Track,kind:String) = request("detail","kind" to kind,
        "source" to item.source,"id" to item.id).rows()
}

fun localTracks(context:Context):List<Track> {
    val fields = arrayOf(Media._ID,Media.TITLE,Media.ARTIST,Media.ALBUM,Media.DURATION,Media.ALBUM_ID)
    return buildList {
        context.contentResolver.query(Media.EXTERNAL_CONTENT_URI,fields,"duration > 0",null,"title ASC")?.use { rows ->
            while (rows.moveToNext()) add(Track(rows.getLong(0).toString(),"local",rows.getString(1).orEmpty(),
                rows.getString(2)?.takeUnless { it == "<unknown>" }.orEmpty(),
                "content://media/external/audio/albumart/"+rows.getLong(5),rows.getString(3).orEmpty(),
                (rows.getLong(4)/1000).toInt(),albumId=rows.getLong(5).toString()))
        }
    }
}

data class Discover(val lists:List<Track> = emptyList(), val charts:List<Track> = emptyList(),
    val hot:List<Track> = emptyList(), val albums:List<Track> = emptyList()) {
    fun write(file:File) {
        val value = JSONArray(listOf(lists,charts,hot,albums).map { it.map { row -> row.json() } })
        val target = AtomicFile(file)
        val stream = target.startWrite()
        try { stream.write(value.toString().toByteArray()); target.finishWrite(stream) }
        catch(e:IOException) { target.failWrite(stream) }
    }
    companion object {
        fun read(file:File) = runCatching {
            val (a,b,c,d) = JSONArray(AtomicFile(file).readFully().decodeToString()).let { data ->
                (0..3).map { i -> data.getJSONArray(i).objects().map { it.track() } }
            }
            Discover(a,b,c,d)
        }.getOrDefault(Discover())
    }
}

suspend fun <T> attempt(block:suspend () -> T):T? = try { block() }
    catch(e:CancellationException) { throw e } catch(_:Exception) { null }
