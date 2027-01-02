package app.unora.music

import android.app.Application
import android.content.*
import android.net.Uri
import android.os.IBinder
import androidx.compose.runtime.*
import androidx.lifecycle.*
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.channels.Channel
import org.json.*
import java.net.URL
import java.io.File

data class Results(val songs:List<Track> = emptyList(),val collections:List<Track> = emptyList(),
    val busy:Boolean=false,val hint:String="",val kind:String="song")
data class Detail(val title:String, val rows:List<Track> = emptyList(),val busy:Boolean=false,
    val error:String="",val fromLibrary:Boolean=false)
class MusicModel(application:Application):AndroidViewModel(application) {
    val app=application as Unora
    val library=app.library
    val notices=MutableSharedFlow<String>(extraBufferCapacity=5)
    fun tell(s:String) { notices.tryEmit(s) }
    var service by mutableStateOf<PlaybackService?>(null)
    var sources by mutableStateOf(listOf<Source>())
    var home by mutableStateOf(Discover())
    var refreshing by mutableStateOf(true)
    var homeError by mutableStateOf("")
    var results by mutableStateOf(Results())
    var input by mutableStateOf("")
    var kind by mutableStateOf("song")
    var filter by mutableStateOf("")
    var tab by mutableIntStateOf(0)
    var page by mutableStateOf<Detail?>(null)
    var selected by mutableStateOf<Track?>(null)
    var sheet by mutableStateOf("")
    var full by mutableStateOf(false)
    var lyrics by mutableStateOf(false)
    val connected get()=app.accounts.value
    var account by mutableStateOf<Source?>(null)
    private var refreshJob:Job?=null
    private var searchJob:Job?=null
    private var detailJob:Job?=null
    private val disk=File(app.cacheDir,"discover.json")
    private val connection=object:ServiceConnection {
        override fun onServiceConnected(name:ComponentName,binder:IBinder) {
            service=(binder as PlaybackService.Local).service
        }
        override fun onServiceDisconnected(name:ComponentName) { service=null }
    }
    init {
        app.bindService(Intent(app,PlaybackService::class.java).setAction("app.unora.LOCAL"),connection,Context.BIND_AUTO_CREATE)
        viewModelScope.launch {
            home=withContext(Dispatchers.IO) { Discover.read(disk) }
            library.ready.await()
            refresh()
        }
    }
    override fun onCleared() { app.unbindService(connection); service=null }
    fun enabled()=sources.filterNot { it.id in library.state.value.disabled }
    fun name(key:String)=if(key=="local") "本地音乐" else sources.find { it.id==key }?.name ?: key
    fun play(rows:List<Track>,i:Int) {
        val track=rows.getOrNull(i) ?: return
        if(track.source in library.state.value.disabled) return tell("请先在音源管理中启用该平台")
        val items=rows.filterNot { it.source in library.state.value.disabled }
        service?.play(items,items.indexOf(track)) ?: tell("播放器正在连接，请稍后重试")
    }
    fun refresh() {
        refreshJob?.cancel()
        refreshJob=viewModelScope.launch {
            refreshing=true
            homeError=""
            try {
                if(sources.isEmpty()) sources=withContext(Dispatchers.IO) { Bridge.init(app); Bridge.sources() }
                val ids=enabled()
                suspend fun rows(action:String,field:String):List<Track> = withContext(Dispatchers.IO) {
                    val group=ids.filter { (if(action=="recommend") "recommend" else "toplist") in it.flags }
                        .map { it.id }.take(5)
                    if(group.isEmpty()) return@withContext emptyList()
                    attempt { Bridge.request(action,"sources" to JSONArray(group)).rows(field) }.orEmpty()
                        .groupBy { it.source }.values.flatMap { it.take(5) }
                }
                val lists=async { rows("recommend","playlists") }
                val charts=async { rows("toplists","toplists") }
                val top=charts.await()
                val old=home
                fun List<Track>.active()=filter { item -> ids.any { it.id==item.source } }
                home=Discover(lists.await().ifEmpty { old.lists.active() },top.ifEmpty { old.charts.active() },
                    old.hot.active(),old.albums.active())
                if(top.isEmpty() && lists.await().isEmpty()) homeError="平台暂未返回内容，可下拉重试或调整音源"
                val hit=top.firstOrNull { it.name.contains("热歌") } ?: top.firstOrNull()
                val songs=withContext(Dispatchers.IO) { hit?.let { attempt { Bridge.detail(it,"toplist") } }.orEmpty().take(24) }
                val albums=songs.filter { it.albumId.isNotBlank() && it.album.isNotBlank() }
                    .distinctBy { it.albumId }.map { it.copy(id=it.albumId,name=it.album) }
                home=home.copy(hot=songs.ifEmpty { home.hot },albums=albums.ifEmpty { home.albums })
                val save=home
                withContext(Dispatchers.IO) { save.write(disk) }
            } catch (e:CancellationException) { throw e }
            catch (_:Exception) { homeError="音乐服务暂不可用，请下拉重试" }
            finally { if(isActive) refreshing=false }
        }
    }
    fun search(value:String=input,type:String=kind,source:String=filter,immediate:Boolean=false) {
        input=value; kind=type; filter=source
        searchJob?.cancel()
        val q=value.trim()
        results=Results(busy=q.isNotEmpty(),kind=type)
        if(q.isEmpty()) return
        searchJob=viewModelScope.launch {
            if(!immediate) delay(420)
            val ids=enabled().filter { (source.isBlank() || source==it.id) &&
                (if(type=="song") "search" else type) in it.flags }
                .map { it.id }.filter { it!="spotify" }
            if(ids.isEmpty()) { results=Results(hint="所选平台未连接或不支持此搜索"); return@launch }
            val link=q.startsWith("https://")
            // Show the first providers immediately while slower calls complete.
            val groups=if(link) listOf(ids) else ids.chunked(3)
            val replies=Channel<Results?>(groups.size)
            groups.forEach { batch ->
                launch(Dispatchers.IO) {
                    val response=attempt {
                        val data=Bridge.request("search","sources" to JSONArray(batch),"type" to type,"q" to q)
                        val tracks=data.rows().filter { it.source in ids }
                        val items=data.rows("playlists").filter { it.source in ids }
                        Results(tracks,items,hint=if(data.optJSONArray("errors").objectsCount()>0) "部分音源未响应" else "",
                            kind=data.optString("kind",type))
                    }
                    replies.send(response)
                }
            }
            var collected=Results(kind=type)
            repeat(groups.size) { i ->
                val batch=replies.receive()
                collected=Results(collected.songs+batch?.songs.orEmpty(),collected.collections+batch?.collections.orEmpty(),
                    i<groups.lastIndex,if(batch==null || batch.hint.isNotBlank()) "部分音源未响应" else collected.hint,
                    batch?.kind ?: type)
                results=collected
            }
            if(collected.songs.isEmpty() && collected.collections.isEmpty()) {
                results=collected.copy(hint=if(collected.hint.isBlank()) "未找到匹配内容" else "没有可用结果，请检查网络或切换音源")
            } else if(!link) library.change { it.copy(queries=(listOf(q)+it.queries).distinct().take(24)) }
        }
    }
    fun changeSources(id:String) {
        viewModelScope.launch {
            library.change { shelf ->
                val disabled=shelf.disabled
                shelf.copy(disabled=if(id in disabled) disabled-id else disabled+id)
            }.join()
            search(source="")
            refresh()
        }
    }
    fun closeDetail() { detailJob?.cancel();page=null }
    fun open(title:String,local:Boolean=false,load:suspend ()->List<Track>) {
        closeDetail()
        page=Detail(title,busy=true,fromLibrary=local)
        detailJob=viewModelScope.launch {
            val rows=withContext(Dispatchers.IO) { attempt { load() } }
            page=Detail(title,rows.orEmpty(),false,if(rows==null) "读取失败，请检查网络或访问权限" else "",local)
        }
    }
    fun editList(old:String?,name:String,rows:List<Track>):Boolean {
        if(name.isBlank() || name.length>128 || name in library.state.value.lists) {
            tell("歌单名无效或已存在"); return false
        }
        library.change { shelf -> shelf.copy(lists=shelf.lists-(old ?: "")).put(name,rows) }
        if(old!=null) page=page?.copy(title=name)
        return true
    }
    fun backup(uri:Uri,read:Boolean) = viewModelScope.launch {
        val success=withContext(Dispatchers.IO) {
            attempt {
                if(read) {
                    val bytes=app.contentResolver.openInputStream(uri)!!.use { stream ->
                        val out=java.io.ByteArrayOutputStream()
                        val buf=ByteArray(8192)
                        while(true) {
                            val n=stream.read(buf)
                            if(n<0) break
                            require(out.size()+n<=8*1024*1024)
                            out.write(buf,0,n)
                        }
                        out.toByteArray()
                    }
                    val incoming=Shelf.decode(bytes.decodeToString(),true)
                    library.change { current ->
                        incoming.lists.entries.fold(current) { s,(k,v) -> s.put(k,s.lists[k].orEmpty()+v) }
                            .copy(queries=(current.queries+incoming.queries).distinct().take(24))
                    }.join()
                } else app.contentResolver.openOutputStream(uri,"wt")!!.bufferedWriter().use {
                    it.write(library.state.value.encode(true))
                }
                true
            }
        }
        tell(if(success==true) if(read) "已合并歌单与历史" else "已备份在线曲目和歌单记录" else "文件无法读取或写入")
    }
    fun checkUpdate()=viewModelScope.launch {
        val result=withContext(Dispatchers.IO) {
            attempt {
                val conn=URL("https://api.github.com/repos/yann359/Unora/releases?per_page=100").openConnection()
                conn.readTimeout=8000;conn.connectTimeout=8000
                val tags=JSONArray(conn.getInputStream().bufferedReader().use { it.readText() }).objects()
                    .filter { !it.optBoolean("prerelease") && !it.optBoolean("draft") }
                    .map { it.optString("tag_name") }.filter { it.matches(Regex("""android-v\d+\.\d+\.\d+""")) }
                tags.firstOrNull() ?: ""
            }
        }
        tell(when(result) {
            null->"检查失败，请检查网络"
            ""->"暂无 Android 正式发布"
            else->"最近发布的 Android 版本 "+result.removePrefix("android-v")
        })
    }
    fun setAccount(source:String,cookie:String) = app.appScope.launch(Dispatchers.Main.immediate) {
        app.accountLock.withLock {
            if(cookie.isNotEmpty() && library.state.value.get("enhanced")!=1) return@withLock
            val ok=attempt { Bridge.request("cookies.save","cookies" to obj(source to cookie)) }
            if(ok==null) tell("未能更新授权") else {
                app.accounts.value=if(cookie.isBlank()) connected-source else connected+source
                tell(if(cookie.isBlank()) "本次连接已断开" else "已获得本次会话，会员及逐曲权限另验")
            }
        }
    }
    fun switchMode(mode:Int) {
        account=null
        closeDetail()
        searchJob?.cancel()
        refreshJob?.cancel()
        app.appScope.launch(Dispatchers.Main.immediate) {
            app.accountLock.withLock {
                if(mode==0 && connected.isNotEmpty()) {
                    val ok=attempt { Bridge.request("cookies.save","cookies" to JSONObject(connected.associateWith { "" })) }
                    if(ok==null) { tell("未能断开会话，请重试");return@launch }
                    app.accounts.value=emptySet()
                }
                library.set("enhanced",mode).join()
                library.state.first { it.get("enhanced")==mode }
            }
            refresh()
            search()
        }
    }
}
private fun JSONArray?.objectsCount()=this?.length() ?: 0
