package app.unora.music

import android.app.PendingIntent
import android.content.Intent
import android.net.*
import android.os.*
import androidx.media3.common.*
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.*
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.session.*
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.*
import java.io.IOException

data class Now(val queue:List<Track> = emptyList(), val index:Int=0,
    val playing:Boolean=false,val loading:Boolean=false,val duration:Long=0,
    val error:String="",val format:String="",val until:Long=0L) {
    val song get() = queue.getOrNull(index)
}

@androidx.annotation.OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService(), Player.Listener {
    private val scope=CoroutineScope(SupervisorJob()+Dispatchers.Main.immediate)
    private val app get()=application as Unora
    private val library get()=app.library
    private lateinit var player:ExoPlayer
    private lateinit var session:MediaSession
    private var queue=listOf<Track>()
    @Volatile private var byId=mapOf<String,Track>()
    private var timer:Job?=null
    private var until=0L
    private var lastPlayed=""
    private var retryWhenOnline=false
    private var message=""
    private val network by lazy { getSystemService(ConnectivityManager::class.java) }
    val now=MutableStateFlow(Now())
    val position=MutableStateFlow(0L)
    inner class Local : Binder() { val service get()=this@PlaybackService }
    override fun onBind(intent:Intent?):IBinder? =
        if(intent?.action == "app.unora.LOCAL") Local() else super.onBind(intent)
    override fun onGetSession(controllerInfo:MediaSession.ControllerInfo) = session

    private fun online()=network.getNetworkCapabilities(network.activeNetwork)
        ?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)==true
    private val callback=object:ConnectivityManager.NetworkCallback(){
        override fun onCapabilitiesChanged(net:Network, caps:NetworkCapabilities) {
            if(!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) return
            scope.launch {
                quality()
                if(retryWhenOnline && player.playWhenReady) {
                    retryWhenOnline=false
                    message=""
                    player.prepare()
                }
            }
        }
    }

    // Media3 opens DataSpecs on its loader thread, including automatic transitions.
    private fun resolve(spec:DataSpec):DataSpec {
        if(spec.uri.scheme!="unora") return spec
        val track=byId[spec.uri.lastPathSegment] ?: throw IOException("曲目已离开队列")
        if(track.source in library.state.value.disabled) throw IOException("音源已停用")
        Bridge.init(applicationContext)
        val asset=Bridge.resolve(track)
        val uri=Uri.parse(asset.getString("url").secureUrl())
        if(uri.host.isNullOrBlank()) throw IOException("不可用的播放地址")
        val headers=asset.optJSONObject("headers")
        val permitted=listOf("User-Agent","Referer").mapNotNull { key ->
            headers?.optString(key)?.takeIf { it.isNotBlank() }?.let { key to it }
        }.toMap()
        return spec.withUri(uri).withAdditionalHeaders(permitted)
    }

    override fun onCreate() {
        super.onCreate()
        val upstream=DefaultDataSource.Factory(this,DefaultHttpDataSource.Factory()
            .setConnectTimeoutMs(10000).setReadTimeoutMs(14000))
        val resolving=ResolvingDataSource.Factory(upstream,ResolvingDataSource.Resolver { spec -> resolve(spec) })
        player=ExoPlayer.Builder(this).setMediaSourceFactory(DefaultMediaSourceFactory(resolving))
            .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA)
                .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).build(),true)
            .setHandleAudioBecomingNoisy(true).setWakeMode(C.WAKE_MODE_NETWORK)
            // Media3 restarts the current item after this threshold. System
            // previous must select the preceding song even late in the track.
            .setMaxSeekToPreviousPositionMs(Long.MAX_VALUE).build()
        val open=PendingIntent.getActivity(this,0,Intent(this,MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        session=MediaSession.Builder(this,player).setSessionActivity(open).build()
        addSession(session)
        player.addListener(this)
        network.registerDefaultNetworkCallback(callback)
        scope.launch {
            val saved=withContext(Dispatchers.IO) { attempt { library.restore() } }
            if(queue.isEmpty() && saved!=null) load(saved.first,saved.second,saved.third,false)
        }
        scope.launch {
            library.state.map { it.options }.distinctUntilChanged().collect {
                val mode=it["mode"] ?: 0
                player.shuffleModeEnabled=mode==1
                player.repeatMode=when(mode) {
                    2 -> Player.REPEAT_MODE_ONE
                    3 -> Player.REPEAT_MODE_ALL
                    else -> Player.REPEAT_MODE_OFF
                }
                quality()
            }
        }
        scope.launch {
            var ticks=0
            while(isActive) {
                delay(if(player.isPlaying) 100 else 450)
                if(player.isPlaying) {
                    position.value=player.currentPosition
                    if(++ticks%80==0) snapshot(false)
                }
            }
        }
    }
    private fun quality() {
        val option=library.state.value.get(if(network.isActiveNetworkMetered) "cell" else "wifi")
        player.trackSelectionParameters=player.trackSelectionParameters.buildUpon()
            .setMaxAudioBitrate(when(option) { 1->128000;2->320000;else->Int.MAX_VALUE })
            .setForceHighestSupportedBitrate(option==0).build()
    }
    private fun snapshot(full:Boolean) {
        if(queue.isEmpty()) return
        val items=if(full) queue else null
        val i=player.currentMediaItemIndex
        val ms=player.currentPosition
        app.appScope.launch(start=CoroutineStart.UNDISPATCHED) { library.save(items,i,ms) }
    }
    private fun update() {
        val format=player.audioFormat
        val info=listOfNotNull(format?.sampleMimeType?.substringAfter("/")?.uppercase(),
            format?.bitrate?.takeIf { it>0 }?.let { "${it/1000} kbps" },
            format?.sampleRate?.takeIf { it>0 }?.let { "${it/1000f} kHz" }).joinToString(" · ")
        now.value=Now(queue,player.currentMediaItemIndex,player.isPlaying,
            player.playbackState==Player.STATE_BUFFERING && player.playWhenReady,
            player.duration.coerceAtLeast(0),message,info,until)
        position.value=player.currentPosition
    }
    override fun onEvents(player:Player,events:Player.Events) {
        if (events.contains(Player.EVENT_MEDIA_ITEM_TRANSITION)) {
            message=""; retryWhenOnline=false
        }
        if(!player.playWhenReady) retryWhenOnline=false
        if(player.isPlaying) {
            message=""
            queue.getOrNull(player.currentMediaItemIndex)?.let {
                if(lastPlayed!=it.key) { lastPlayed=it.key; library.record(it) }
            }
        }
        if(events.containsAny(Player.EVENT_IS_PLAYING_CHANGED,Player.EVENT_POSITION_DISCONTINUITY,
                Player.EVENT_MEDIA_ITEM_TRANSITION)) snapshot(false)
        update()
    }
    override fun onPlayerError(error:PlaybackException) {
        retryWhenOnline=player.playWhenReady && !online() && now.value.song?.local==false
        message=when {
            retryWhenOnline -> "网络已断开，联网后重试"
            now.value.song?.local==true -> "文件无法读取，请检查授权或重新扫描"
            else -> "此曲暂不可播放，请检查权限、重试或切歌"
        }
        update()
    }
    fun play(tracks:List<Track>,index:Int) = load(tracks,index,0,true)
    private fun load(tracks:List<Track>,index:Int,ms:Long,start:Boolean) {
        if(index !in tracks.indices) return
        queue=tracks
        byId=queue.associateBy { it.key }
        retryWhenOnline=false
        message=""
        player.setMediaItems(queue.map { song ->
            val uri=if(song.local) Uri.withAppendedPath(android.provider.MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,song.id)
                else Uri.Builder().scheme("unora").authority("audio").appendPath(song.key).build()
            val metadata=MediaMetadata.Builder().setTitle(song.name).setArtist(song.artist).setAlbumTitle(song.album)
            if(song.cover.startsWith("https://")) metadata.setArtworkUri(Uri.parse(song.cover))
            MediaItem.Builder().setMediaId(song.key).setUri(uri).setMediaMetadata(metadata.build()).build()
        },index,ms)
        if(start) {
            player.prepare()
            player.play()
        } else {
            player.pause()
            // Expose a paused, seekable session on restore. Do not resolve
            // online audio before an explicit play request.
            if(tracks[index].local) player.prepare()
        }
        snapshot(true)
        update()
    }
    fun toggle() {
        if(player.playWhenReady && (player.isPlaying || player.playbackState==Player.STATE_BUFFERING || retryWhenOnline)) {
            player.pause()
            if(retryWhenOnline) message="已暂停"
            retryWhenOnline=false
        } else {
            message=""
            if(player.playbackState==Player.STATE_ENDED) player.seekToDefaultPosition()
            if(player.playbackState==Player.STATE_IDLE) player.prepare()
            player.play()
        }
        update()
    }
    fun jump(i:Int) {
        if(i !in queue.indices) return
        message=""
        player.seekToDefaultPosition(i)
        if(player.playbackState==Player.STATE_IDLE) player.prepare()
        player.play()
    }
    fun skip(next:Boolean) {
        if(queue.isEmpty()) return
        val i=if(next) player.nextMediaItemIndex else player.previousMediaItemIndex
        jump(if(i!=C.INDEX_UNSET) i else if(next) 0 else queue.lastIndex)
    }
    fun seek(ms:Long) { player.seekTo(ms.coerceAtLeast(0)); update() }
    fun sleep(minutes:Int) {
        timer?.cancel()
        until=if(minutes>0) SystemClock.elapsedRealtime()+minutes*60000L else 0
        if(minutes>0) timer=scope.launch {
            delay(minutes*60000L)
            until=0
            player.pause()
            update()
        }
        update()
    }
    override fun onDestroy() {
        snapshot(false)
        network.unregisterNetworkCallback(callback)
        scope.cancel()
        player.removeListener(this)
        session.release()
        player.release()
        super.onDestroy()
    }
}
