package app.unora.music

import androidx.compose.animation.*
import androidx.compose.animation.core.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.*
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import kotlinx.coroutines.*
import coil.compose.AsyncImage

import android.content.Intent
import androidx.lifecycle.viewModelScope
import android.os.Build
import android.provider.Settings
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.interaction.collectIsDraggedAsState
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.style.TextAlign
import androidx.core.graphics.drawable.toBitmap
import coil.imageLoader
import coil.request.ImageRequest

private fun clock(ms:Long):String {
    val secs=ms.coerceAtLeast(0)/1000
    return "%d:%02d".format(secs/60,secs%60)
}
@Composable fun Atmosphere(song:Track) {
    val rich=LocalMotion.current
    val ctx=LocalContext.current
    val bg=colors.background
    val playing=LocalNow.current.playing
    var tint by remember(song.key) { mutableStateOf(Color(0xFF729B87)) }
    LaunchedEffect(song.cover) {
        if(song.cover.isNotEmpty()) {
            val drawable=ctx.imageLoader.execute(ImageRequest.Builder(ctx).data(song.cover).size(48,48)
                .allowHardware(false).build()).drawable
            if(drawable!=null) tint=withContext(Dispatchers.Default) {
                val bitmap=drawable.toBitmap(5,5)
                val samples=(0..24).map { Color(bitmap.getPixel(it%5,it/5)) }
                samples.maxBy { c -> maxOf(c.red,c.green,c.blue)-minOf(c.red,c.green,c.blue) }
            }
        }
    }
    val tone by animateColorAsState(tint,tween(900),label="封面主色")
    val drift=remember { Animatable(0f) }
    LaunchedEffect(playing,rich) {
        if(playing && rich) while(isActive) {
            drift.animateTo(1f,tween(11000))
            drift.animateTo(0f,tween(11000))
        }
    }
    Box(Modifier.fillMaxSize().background(bg)) {
        if(rich && song.cover.isNotEmpty()) AsyncImage(song.cover,null,
            Modifier.fillMaxWidth().fillMaxHeight(.68f).graphicsLayer {
                alpha=.18f; scaleX=1.32f;scaleY=1.32f;translationX=(drift.value-.5f)*size.width*.18f
            }.blur(55.dp),contentScale=ContentScale.Crop)
        Canvas(Modifier.fillMaxSize()) {
            drawRect(Brush.radialGradient(listOf(tone.copy(alpha=.27f),Color.Transparent),
                center=Offset(size.width*(.22f+.48f*drift.value),size.height*.23f),radius=size.width*.97f))
            drawRect(Brush.verticalGradient(listOf(bg.copy(.16f),bg.copy(.3f),bg,bg)))
        }
    }
}
@Composable fun PlayerScreen(song:Track,shared:Modifier) {
    val vm=LocalModel.current
    val state=LocalNow.current
    val shelf=LocalShelf.current
    val ctx=LocalContext.current
    val mode=shelf.get("mode")
    val playing=state.playing
    val scale by animateFloatAsState(if(playing) 1f else .89f,spring(.84f,290f),label="呼吸封面")
    val threshold=with(LocalDensity.current) { 78.dp.toPx() }
    Box(Modifier.fillMaxSize()) {
        Atmosphere(song)
        BoxWithConstraints(Modifier.fillMaxSize().safeDrawingPadding()) {
            val short=maxHeight<580.dp
            val frame=if(short) Modifier.verticalScroll(rememberScrollState()).height(584.dp) else Modifier.fillMaxHeight()
            Column(frame.widthIn(max=570.dp).fillMaxWidth().align(Alignment.Center).padding(horizontal=24.dp)
                .pointerInput(vm.lyrics) {
                    var x=0f;var y=0f
                    detectDragGestures(onDragStart={ x=0f;y=0f },onDragEnd={
                        if(kotlin.math.abs(x)>threshold && kotlin.math.abs(x)>kotlin.math.abs(y))
                            vm.service?.skip(x<0)
                        else if(y>threshold) vm.full=false
                    }) { _,delta -> x+=delta.x;y+=delta.y }
                },horizontalAlignment=Alignment.CenterHorizontally) {
                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                    Glyph(icons.KeyboardArrowDown,"收起播放器") { vm.full=false }
                    Column(Modifier.weight(1f),horizontalAlignment=Alignment.CenterHorizontally) {
                        Text(if(vm.lyrics) "歌词" else "正在播放",fontSize=12.sp,color=muted)
                        Text(vm.name(song.source)+(if(song.preview) " · 试听" else ""),fontWeight=FontWeight.Bold,fontSize=14.sp)
                    }
                    Glyph(icons.MoreHoriz,"播放选项") { vm.selected=song;vm.sheet="歌曲操作" }
                }
                Box(Modifier.weight(1f).fillMaxWidth().padding(vertical=10.dp),
                    contentAlignment=Alignment.Center) {
                    if(vm.lyrics) LyricPane(song)
                    else Art(song,shared.aspectRatio(1f,matchHeightConstraintsFirst=false)
                        .graphicsLayer { scaleX=scale;scaleY=scale }
                        .shadow(18.dp,RoundedCornerShape(23.dp),spotColor=Color.Black.copy(.43f))
                        .clickable { vm.lyrics=true },23)
                }
                Row(verticalAlignment=Alignment.CenterVertically,modifier=Modifier.padding(top=10.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text(song.name,fontSize=24.sp,lineHeight=30.sp,fontWeight=FontWeight.Bold,maxLines=1,
                            modifier=Modifier.basicMarquee())
                        Text(song.artist.ifBlank { song.album },color=muted,fontSize=17.sp,maxLines=1,
                            modifier=Modifier.basicMarquee())
                    }
                    val liked=shelf.liked(song)
                    Glyph(if(liked) icons.Favorite else icons.FavoriteBorder,if(liked) "取消收藏" else "收藏") {
                        vm.library.change { it.toggle(LIKES,song) }
                    }
                }
                if(state.error.isNotBlank()) Text(state.error,fontSize=12.sp,color=colors.error)
                Timeline(state)
                Row(Modifier.fillMaxWidth().padding(vertical=if(short) 5.dp else 15.dp),
                    horizontalArrangement=Arrangement.SpaceEvenly,verticalAlignment=Alignment.CenterVertically) {
                    Glyph(icons.SkipPrevious,"上一首",Modifier.size(58.dp)) { vm.service?.skip(false) }
                    Box(Modifier.size(76.dp).clip(CircleShape).background(colors.primary)
                        .clickable(onClickLabel="播放或暂停") { vm.service?.toggle() },contentAlignment=Alignment.Center) {
                        if(state.loading) CircularProgressIndicator(Modifier.size(48.dp),color=colors.onPrimary,strokeWidth=2.dp)
                        Icon(if(playing || state.loading) icons.Pause else icons.PlayArrow,"播放或暂停",
                            Modifier.size(42.dp),tint=colors.onPrimary)
                    }
                    Glyph(icons.SkipNext,"下一首",Modifier.size(58.dp)) { vm.service?.skip(true) }
                }
                Text(if(state.format.isEmpty()) "音质与定时" else state.format,
                    Modifier.clip(CircleShape).clickable { vm.sheet="播放设置" }.padding(horizontal=18.dp,vertical=9.dp),
                    color=muted,fontSize=12.sp,maxLines=1)
                Row(Modifier.padding(top=7.dp,bottom=14.dp).glass(colors.surface).padding(horizontal=6.dp),
                    horizontalArrangement=Arrangement.SpaceEvenly,verticalAlignment=Alignment.CenterVertically) {
                    Glyph(icons.Lyrics,"歌词",tint=if(vm.lyrics) colors.primary else muted) { vm.lyrics=!vm.lyrics }
                    Glyph(listOf(icons.ArrowForward,icons.Shuffle,icons.RepeatOne,icons.Repeat)[mode.coerceIn(0,3)],
                        "播放模式") {
                        val next=(mode+1)%4
                        vm.library.set("mode",next);vm.tell(modes[next])
                    }
                    Glyph(icons.Speaker,"音频输出") {
                        runCatching {
                            if(Build.VERSION.SDK_INT<34 || !android.media.MediaRouter2.getInstance(ctx).showSystemOutputSwitcher())
                                ctx.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                        }.onFailure { vm.tell("请从系统媒体面板选择输出设备") }
                    }
                    Glyph(if(state.until==0L) icons.Timer else icons.TimerOff,"定时关闭") { vm.sheet="定时关闭" }
                    Glyph(icons.QueueMusic,"播放队列") { vm.sheet="播放队列" }
                }
            }
        }
    }
}
@OptIn(ExperimentalMaterial3Api::class)
@Composable fun Timeline(state:Now) {
    val vm=LocalModel.current
    val service=vm.service ?: return
    val position by service.position.collectAsStateWithLifecycle()
    var drag by remember(state.song?.key) { mutableStateOf<Float?>(null) }
    val end=state.duration
    val value=drag ?: position.toFloat()
    Slider(value.coerceIn(0f,end.coerceAtLeast(1).toFloat()),{ drag=it },
        onValueChangeFinished={ drag?.let { service.seek(it.toLong()) };drag=null },
        valueRange=0f..end.coerceAtLeast(1).toFloat(),enabled=end>0,
        thumb={ Box(Modifier.size(if(drag==null) 14.dp else 21.dp).shadow(3.dp,CircleShape).background(colors.primary,CircleShape)) },
        track={
            Box(Modifier.fillMaxWidth().height(5.dp).clip(CircleShape).background(muted.copy(.19f))) {
                Box(Modifier.fillMaxWidth((value/end.coerceAtLeast(1)).coerceIn(0f,1f)).fillMaxHeight().background(colors.primary))
            }
        })
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
        Text(clock(value.toLong()),color=muted,fontSize=12.sp)
        Text(if(end==0L) "--:--" else "−"+clock(end-value.toLong()),color=muted,fontSize=12.sp)
    }
}
@Composable fun LyricPane(song:Track) {
    val vm=LocalModel.current
    val svc=vm.service ?: return
    val shelf=LocalShelf.current
    val size=(22+3*shelf.get("lyric")).sp
    val bilingual=shelf.get("mono")==0
    val tick=svc.position.collectAsStateWithLifecycle()
    var lines by remember(song.key) { mutableStateOf(listOf<Line>()) }
    var status by remember(song.key) { mutableStateOf("正在读取歌词…") }
    var retry by remember(song.key) { mutableIntStateOf(0) }
    LaunchedEffect(song.key,retry) {
        status="正在读取歌词…"
        val content=withContext(Dispatchers.IO) {
            attempt {
                val text=if(song.local) vm.app.filesDir.resolve("lyrics-"+song.id).takeIf { it.isFile }?.readText().orEmpty()
                    else Bridge.request("lyric","song" to song.json(),"direct" to true).optString("text")
                parseLyrics(text)
            }
        }
        lines=content.orEmpty()
        status=when {
            content==null->"加载失败，点按重试"
            lines.isEmpty() && song.local->"添加本地歌词文件"
            lines.isEmpty()->"纯音乐或暂无歌词"
            else->""
        }
    }
    val picker=androidx.activity.compose.rememberLauncherForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.OpenDocument()) { uri ->
        if(uri!=null) vm.viewModelScope.launch {
            val ok=withContext(Dispatchers.IO) {
                attempt {
                    val stream=vm.app.contentResolver.openInputStream(uri)!!
                    val text=stream.bufferedReader().use { reader ->
                        val buf=CharArray(256*1024)
                        var n=0
                        while(n<buf.size) {
                            val count=reader.read(buf,n,buf.size-n)
                            if(count<0) break
                            n+=count
                        }
                        require(n<buf.size)
                        String(buf,0,n)
                    }
                    require(parseLyrics(text).isNotEmpty())
                    vm.app.filesDir.resolve("lyrics-"+song.id).writeText(text)
                }
            }
            if(ok==null) vm.tell("无法读取歌词文件") else retry++
        }
    }
    if(lines.isEmpty()) {
        if(song.local) TextButton({ picker.launch(arrayOf("text/*","application/octet-stream","application/x-subrip")) }) { Text("添加本地 LRC 歌词") }
        else if(status.startsWith("加载失败")) TextButton({ retry++ }) { Text(status) }
        else Hint(status)
        return
    }
    val state=rememberLazyListState()
    val dragged by state.interactionSource.collectIsDraggedAsState()
    var manual by remember { mutableStateOf(false) }
    LaunchedEffect(dragged) { if(dragged) manual=true else if(manual) { delay(3200);manual=false } }
    val index by remember(lines,tick) { derivedStateOf { lines.current(tick.value) } }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val pad=maxHeight*.32f
        LaunchedEffect(index,manual,song.key) {
            if(index>=0 && !manual) {
                val visible=state.layoutInfo.visibleItemsInfo.firstOrNull { it.index==index }
                if(visible==null) state.animateScrollToItem(index)
                else {
                    val delta=visible.offset.toFloat()
                    var previous=0f
                    animate(0f,delta,animationSpec=spring(.88f,180f)) { value,_ ->
                        state.dispatchRawDelta(value-previous);previous=value
                    }
                }
            }
        }
        LazyColumn(Modifier.fillMaxSize(),state,contentPadding=PaddingValues(top=if(lines.first().time==null) 0.dp else pad,bottom=maxHeight*.55f)) {
            itemsIndexed(lines) { i,line ->
                val active=i==index
                val zoom by animateFloatAsState(if(active) 1f else .92f,spring(.82f,300f),label="歌词缩放")
                Column(Modifier.fillMaxWidth().graphicsLayer { scaleX=zoom;scaleY=zoom;transformOrigin=TransformOrigin(0f,.5f) }
                    .clickable(enabled=line.time!=null) { line.time?.let { svc.seek(it);manual=false } }
                    .padding(vertical=11.dp)) {
                    val tone=colors.onSurface
                    val word=active && line.words.isNotEmpty()
                    Box {
                        Text(line.text,color=tone.copy(if(active && !word || line.time==null) 1f else .42f),
                            fontSize=size,fontWeight=FontWeight.Bold,lineHeight=size*1.32f)
                        if(word) {
                            var layout by remember(line) { mutableStateOf<TextLayoutResult?>(null) }
                            Text(line.text,color=tone,fontSize=size,fontWeight=FontWeight.Bold,lineHeight=size*1.32f,
                                onTextLayout={ layout=it },modifier=Modifier.drawWithContent {
                                    val result=layout ?: return@drawWithContent
                                    val path=Path()
                                    val ms=tick.value
                                    for(segment in line.words) {
                                        if(ms<segment.start) break
                                        val fraction=segment.end?.let { ((ms-segment.start).toFloat()/(it-segment.start)).coerceIn(0f,1f) } ?: 1f
                                        val length=(segment.to-segment.from)*fraction
                                        for(k in segment.from until segment.to) {
                                            val box=result.getBoundingBox(k)
                                            val portion=(length-(k-segment.from)).coerceIn(0f,1f)
                                            if(portion>0) path.addRect(box.copy(right=box.left+box.width*portion))
                                        }
                                    }
                                    clipPath(path) { this@drawWithContent.drawContent() }
                                })
                        }
                    }
                    if(bilingual && line.translation.isNotBlank())
                        Text(line.translation,fontSize=size*.73f,color=muted,modifier=Modifier.padding(top=6.dp))
                }
            }
        }
    }
}
