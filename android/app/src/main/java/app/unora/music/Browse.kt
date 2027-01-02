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

import android.Manifest
import android.os.Build
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.foundation.layout.ExperimentalLayoutApi

@Composable fun SongRow(rows:List<Track>,index:Int,queue:Boolean=false) {
    val vm=LocalModel.current
    val song=rows[index]
    val selected=LocalNow.current.song?.key==song.key
    Row(Modifier.fillMaxWidth().combinedClickable(onClick={
        if(queue) { vm.service?.jump(index);vm.sheet="" } else vm.play(rows,index)
    },onLongClick={ vm.selected=song;vm.sheet="歌曲操作" })
        .padding(start=20.dp,end=6.dp,top=7.dp,bottom=7.dp),verticalAlignment=Alignment.CenterVertically) {
        Art(song,Modifier.size(52.dp),10)
        val tags=listOf(song.artist,vm.name(song.source),
            if(song.preview) "试听" else if(song.vip) "需授权" else "").filter { it.isNotBlank() }
        CompositionLocalProvider(LocalContentColor provides if(selected) colors.primary else colors.onSurface) {
            Labels(song.name,tags.joinToString(" · "),Modifier.weight(1f).padding(horizontal=12.dp),selected)
        }
        if(selected) Icon(icons.GraphicEq,"当前曲目",Modifier.size(18.dp),tint=colors.primary)
        Glyph(icons.MoreHoriz,"更多操作",tint=muted) { vm.selected=song;vm.sheet="歌曲操作" }
    }
}
@Composable fun CollectionRow(item:Track,kind:String,feature:Boolean=false) {
    val vm=LocalModel.current
    val card=if(feature) Modifier.padding(horizontal=20.dp).clip(RoundedCornerShape(24.dp)).background(colors.surface) else Modifier
    Row(card.fillMaxWidth().clickable { vm.open(item.name) { Bridge.detail(item,kind) } }
        .padding(horizontal=if(feature) 13.dp else 20.dp,vertical=if(feature) 13.dp else 7.dp),
        verticalAlignment=Alignment.CenterVertically) {
        Art(item,Modifier.size(if(feature) 106.dp else 52.dp))
        Column(Modifier.weight(1f).padding(horizontal=14.dp)) {
            if(feature) Text(vm.name(item.source),fontSize=12.sp,color=muted)
            Text(item.name,fontWeight=if(feature) FontWeight.Bold else FontWeight.Medium,
                fontSize=if(feature) 18.sp else 16.sp,maxLines=if(feature) 3 else 1,overflow=TextOverflow.Ellipsis)
            Text(if(feature) item.artist.ifBlank { "平台推荐" } else vm.name(item.source),
                color=muted,fontSize=12.sp,maxLines=1,overflow=TextOverflow.Ellipsis)
        }
        if(!feature) Icon(icons.ChevronRight,null,tint=muted)
    }
}
@Composable fun Rail(items:List<Track>,kind:String) {
    val vm=LocalModel.current
    LazyRow(contentPadding=PaddingValues(horizontal=20.dp,vertical=12.dp),
        horizontalArrangement=Arrangement.spacedBy(12.dp)) {
        items(items,key={ it.key }) { item ->
            Column(Modifier.width(126.dp).clickable { vm.open(item.name) { Bridge.detail(item,kind) } }) {
                Art(item,Modifier.size(126.dp),15)
                Text(item.name,Modifier.padding(top=7.dp),fontSize=14.sp,lineHeight=19.sp,fontWeight=FontWeight.SemiBold,
                    maxLines=2,overflow=TextOverflow.Ellipsis)
                Text(vm.name(item.source),color=muted,fontSize=12.sp)
            }
        }
    }
}
@OptIn(ExperimentalMaterial3Api::class)
@Composable fun DiscoverScreen() {
    val vm=LocalModel.current
    val data=vm.home
    PullToRefreshBox(vm.refreshing && data.lists.isNotEmpty(),vm::refresh,Modifier.fillMaxSize()) {
        LazyColumn(contentPadding=PaddingValues(bottom=bottomSpace())) {
            item { Row(Modifier.fillMaxWidth().padding(start=20.dp,top=12.dp,end=12.dp),
                verticalAlignment=Alignment.CenterVertically) {
                androidx.compose.foundation.Image(androidx.compose.ui.res.painterResource(R.drawable.unora),null,
                    Modifier.size(34.dp).clip(RoundedCornerShape(10.dp)))
                Text("Unora",Modifier.weight(1f).padding(start=10.dp),fontWeight=FontWeight.Bold,fontSize=23.sp)
                Glyph(icons.Person,"个人设置",Modifier.background(colors.surface,CircleShape)) { vm.tab=3 }
            } }
            if(vm.homeError.isNotEmpty()) item { Hint(vm.homeError) }
            if(data.lists.isNotEmpty()) {
                item { Section("推荐歌单");CollectionRow(data.lists.first(),"playlist",true) }
                item { Rail(data.lists.drop(1),"playlist") }
            } else if(vm.refreshing) item { Skeleton() }
            if(data.hot.isNotEmpty()) {
                item { Section("热门歌曲") }
                items(minOf(5,data.hot.size),key={ data.hot[it].key }) { SongRow(data.hot,it) }
            }
            if(data.albums.isNotEmpty()) item { Section("热门歌曲中的专辑");Rail(data.albums,"album") }
            if(data.charts.isNotEmpty()) {
                item { Section("平台排行榜") }
                items(data.charts,key={ "top"+it.key }) { CollectionRow(it,"toplist") }
            }
        }
    }
}
@Composable fun Picker(labels:List<String>,selected:Int,action:(Int)->Unit) {
    Row(Modifier.fillMaxWidth().clip(CircleShape).background(colors.surfaceVariant).padding(3.dp)) {
        labels.forEachIndexed { i,text ->
            Box(Modifier.weight(1f).clip(CircleShape).background(if(i==selected) colors.surface else Color.Transparent)
                .clickable { action(i) }.padding(vertical=8.dp),contentAlignment=Alignment.Center) {
                Text(text,fontSize=14.sp,fontWeight=FontWeight.SemiBold,maxLines=1)
            }
        }
    }
}
@Composable fun SearchScreen() {
    val vm=LocalModel.current
    val data=vm.results
    val shelf=LocalShelf.current
    val keyboard=LocalSoftwareKeyboardController.current
    val types=listOf("song","album","playlist")
    val state=rememberLazyListState()
    var limit by remember(vm.kind,vm.input,vm.filter) { mutableIntStateOf(25) }
    LaunchedEffect(vm.kind,vm.input,vm.filter) { state.scrollToItem(0) }
    Heading("搜索") { Glyph(icons.Tune,"筛选音源") { vm.sheet="筛选音源" } }
    OutlinedTextField(vm.input,{ vm.search(it.take(512)) },Modifier.fillMaxWidth().padding(horizontal=20.dp),
        placeholder={ Text("歌曲、歌手、专辑或歌单链接",fontSize=14.sp) },leadingIcon={ Icon(icons.Search,null) },
        trailingIcon={ if(vm.input.isNotEmpty()) Glyph(icons.Cancel,"清空") { vm.search("") } },
        singleLine=true,shape=CircleShape,colors=OutlinedTextFieldDefaults.colors(unfocusedContainerColor=colors.surface,
            unfocusedBorderColor=Color.Transparent,focusedContainerColor=colors.surface),
        keyboardOptions=KeyboardOptions(imeAction=ImeAction.Search),
        keyboardActions=KeyboardActions(onSearch={ keyboard?.hide();vm.search(immediate=true) }))
    Row(Modifier.padding(horizontal=20.dp,vertical=14.dp),verticalAlignment=Alignment.CenterVertically) {
        Box(Modifier.weight(1f)) { Picker(listOf("单曲","专辑","歌单"),types.indexOf(vm.kind)) { vm.search(type=types[it]) } }
        TextButton(onClick={ vm.sheet="筛选音源" }) { Text(if(vm.filter=="") "全部音源" else vm.name(vm.filter)) }
    }
    LazyColumn(state=state,contentPadding=PaddingValues(bottom=bottomSpace())) {
        if(vm.input.isBlank()) {
            if(shelf.queries.isEmpty()) item { Hint("输入关键词搜索，或粘贴公开的歌单链接") }
            else {
                item { Row(verticalAlignment=Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { Section("最近搜索") }
                    TextButton(onClick={ vm.library.change { it.copy(queries=emptyList()) } }) { Text("清除记录") }
                } }
                items(shelf.queries) { q -> MenuRow(icons.History,q) { vm.search(q,immediate=true) } }
            }
        } else {
            if(data.busy && data.songs.isEmpty() && data.collections.isEmpty()) item { Skeleton() }
            if(data.hint.isNotEmpty()) item { Hint(data.hint) }
            items(data.collections.take(limit),key={ "list"+it.key }) {
                CollectionRow(it,if(data.kind=="album") "album" else "playlist")
            }
            if(data.kind=="playlist" && data.songs.isNotEmpty()) item {
                TextButton(onClick={ vm.open("导入预览") { data.songs } }) { Text("查看并导入歌曲") }
            }
            items(minOf(limit,data.songs.size),key={ data.songs[it].key }) { SongRow(data.songs,it) }
            if(maxOf(data.collections.size,data.songs.size)>limit) item {
                TextButton({ limit+=25 },Modifier.fillMaxWidth()) { Text("加载更多") }
            } else if(data.busy && data.songs.isNotEmpty()) item { LinearProgressIndicator(Modifier.fillMaxWidth()) }
        }
    }
}
@Composable fun MenuRow(icon:ImageVector,text:String,sub:String="",end:String="",action:()->Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick=action).padding(horizontal=16.dp,vertical=14.dp),
        verticalAlignment=Alignment.CenterVertically) {
        Icon(icon,null,tint=colors.primary)
        Labels(text,sub,Modifier.weight(1f).padding(horizontal=13.dp))
        if(end.isNotEmpty()) Text(end,color=muted,fontSize=13.sp)
        Icon(icons.ChevronRight,null,Modifier.size(19.dp),tint=muted)
    }
}
@Composable fun Group(content:@Composable ColumnScope.()->Unit) {
    Column(Modifier.padding(horizontal=20.dp).fillMaxWidth().clip(RoundedCornerShape(23.dp))
        .background(colors.surface),content=content)
}
@Composable fun LibraryScreen() {
    val vm=LocalModel.current
    val lists=LocalShelf.current.lists
    val context=LocalContext.current
    val permission=if(Build.VERSION.SDK_INT>=33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE
    fun scan()=vm.open("本地音乐") { localTracks(context) }
    val launcher=rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { allowed ->
        if(allowed) scan() else vm.tell("请在系统设置允许音乐访问后重试")
    }
    Heading("音乐库") { Glyph(icons.Add,"新建歌单") { vm.sheet="新建歌单" } }
    LazyColumn(contentPadding=PaddingValues(bottom=bottomSpace(),top=12.dp)) {
        item { Group {
            MenuRow(icons.FavoriteBorder,LIKES,end=lists[LIKES].orEmpty().size.toString()) { vm.open(LIKES,true){ emptyList() } }
            MenuRow(icons.History,HISTORY,end=lists[HISTORY].orEmpty().size.toString()) { vm.open(HISTORY,true){ emptyList() } }
            MenuRow(icons.FolderOpen,"本地音乐","扫描设备音频文件") {
                if(context.checkSelfPermission(permission)==PackageManager.PERMISSION_GRANTED) scan() else launcher.launch(permission)
            }
            MenuRow(icons.Link,"导入歌单","通过平台分享链接预览") { vm.tab=1;vm.search("","playlist","") }
        } }
        item { Section("我的歌单") }
        val custom=lists.keys.filterNot { it==LIKES || it==HISTORY }
        if(custom.isEmpty()) item { Hint("点右上角的加号，新建第一张歌单") }
        items(custom,key={ it }) { name ->
            Box(Modifier.padding(bottom=8.dp)) {
                Group { MenuRow(icons.QueueMusic,name,end="${lists[name]?.size} 首") { vm.open(name,true) { emptyList() } } }
            }
        }
    }
}
@Composable fun DetailScreen(detail:Detail) {
    val vm=LocalModel.current
    val rows=if(detail.fromLibrary) LocalShelf.current.lists[detail.title].orEmpty() else detail.rows
    Row(Modifier.padding(8.dp),verticalAlignment=Alignment.CenterVertically) {
        Glyph(icons.ArrowBack,"返回") { vm.closeDetail() }
        Text(detail.title,Modifier.weight(1f),maxLines=1,overflow=TextOverflow.Ellipsis,fontWeight=FontWeight.Bold,fontSize=19.sp)
        if(detail.fromLibrary && detail.title!=LIKES && detail.title!=HISTORY)
            Glyph(icons.Edit,"编辑歌单") { vm.sheet="编辑歌单" }
    }
    LazyColumn(contentPadding=PaddingValues(bottom=bottomSpace())) {
        if(detail.busy) item { Skeleton() }
        else if(rows.isEmpty()) item { Hint(detail.error.ifEmpty { "暂无歌曲" }) }
        else {
            item { Row(Modifier.padding(horizontal=20.dp,vertical=10.dp),horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                Button(onClick={ vm.play(rows,0) }) { Icon(icons.PlayArrow,null);Text("播放全部 · ${rows.size}") }
                if(!detail.fromLibrary) TextButton(onClick={ vm.sheet="存为歌单" }) { Text("存为歌单") }
            } }
            items(rows.size,key={ rows[it].key }) { SongRow(rows,it) }
        }
    }
}
