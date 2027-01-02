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
import android.net.Uri
import android.graphics.Bitmap
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.lifecycle.viewModelScope
import coil.imageLoader
import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import org.json.JSONObject
import java.io.File

val modes=listOf("顺序","随机","单曲","列表循环")
val themes=listOf("跟随系统","浅色","深色")
private val quality=listOf("最高可用","标准","高品质")

@Composable fun ProfileScreen() {
    val vm=LocalModel.current
    val shelf=LocalShelf.current
    val enhanced=shelf.get("enhanced")==1
    val export=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) {
        it?.let { vm.backup(it,false) }
    }
    val restore=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) {
        it?.let { vm.backup(it,true) }
    }
    Heading("我的")
    LazyColumn(contentPadding=PaddingValues(bottom=bottomSpace())) {
        item {
            Section("音乐与账号")
            Group {
                MenuRow(icons.Layers,"音乐服务",end=if(enhanced) "Coda 增强" else "经典") { vm.sheet="音乐服务" }
                if(enhanced) MenuRow(icons.AccountCircle,"音乐平台账号","扫码连接与个人歌单") { vm.sheet="音乐平台账号" }
                MenuRow(icons.GraphicEq,"音源管理",end="${vm.enabled().size} 个平台") { vm.sheet="音源管理" }
            }
            Section("偏好设置")
            Group {
                MenuRow(icons.Contrast,"外观与字体",end=themes.getOrElse(shelf.get("theme")) { "" }) { vm.sheet="外观与字体" }
                MenuRow(icons.Tune,"播放与音质",end=modes.getOrElse(shelf.get("mode")) { "" }) { vm.sheet="播放设置" }
                MenuRow(icons.Storage,"缓存管理") { vm.sheet="缓存管理" }
            }
            Section("资料与版本")
            Group {
                MenuRow(icons.FileUpload,"备份音乐库","在线歌单、收藏与历史，不含账号和本地音频") { export.launch("Unora-library.json") }
                MenuRow(icons.FileDownload,"合并备份","保留已有曲目，按平台和歌曲编号去重") {
                    restore.launch(arrayOf("application/json","text/plain"))
                }
                MenuRow(icons.Info,"关于 Unora",end=BuildConfig.VERSION_NAME) { vm.sheet="关于 Unora" }
                MenuRow(icons.Update,"检查 Android 更新") { vm.checkUpdate() }
            }
        }
    }
}
@Composable private fun Choice(title:String,key:String,options:List<String>) {
    val vm=LocalModel.current
    val shelf=LocalShelf.current
    Text(title,Modifier.padding(vertical=10.dp),fontWeight=FontWeight.Medium)
    Picker(options,shelf.get(key)) { vm.library.set(key,it) }
}
@OptIn(ExperimentalMaterial3Api::class)
@Composable fun Options(name:String) {
    val vm=LocalModel.current
    val shelf=LocalShelf.current
    val now=LocalNow.current
    val song=vm.selected
    fun close() { vm.sheet="" }
    ModalBottomSheet(onDismissRequest={ close() },sheetState=rememberModalBottomSheetState(skipPartiallyExpanded=true),
        containerColor=colors.surface,contentWindowInsets={ WindowInsets.safeDrawing }) {
        Text(name,Modifier.padding(horizontal=22.dp,vertical=8.dp),fontWeight=FontWeight.Bold,fontSize=23.sp)
        if(name=="播放队列") {
            val state=rememberLazyListState(now.index)
            LazyColumn(state=state,modifier=Modifier.fillMaxHeight(.72f)) {
                items(now.queue.size) { SongRow(now.queue,it,true) }
            }
        } else key(name) {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal=20.dp,vertical=12.dp),
                verticalArrangement=Arrangement.spacedBy(4.dp)) {
                when(name) {
                    "播放设置" -> {
                        Choice("播放模式","mode",modes)
                        Choice("非计费网络 · Wi-Fi","wifi",quality)
                        Choice("计费网络 · 移动数据","cell",quality)
                        Hint("多轨音频按最高可用、128 或 320 kbps 上限选择。单一音频流保持平台原始音质，不转码。")
                        MenuRow(icons.Timer,"定时关闭") { vm.sheet="定时关闭" }
                    }
                    "定时关闭" -> {
                        if(now.until>0) Hint("剩余约 ${((now.until-android.os.SystemClock.elapsedRealtime())/60000+1).coerceAtLeast(1)} 分钟")
                        listOf(15,30,45,60,90,0).forEach { minutes ->
                            MenuRow(icons.Timer,if(minutes==0) "取消定时" else "$minutes 分钟") {
                                vm.service?.sleep(minutes); close()
                            }
                        }
                    }
                    "音乐服务" -> {
                        Text("经典模式使用内置公开来源。Coda 增强模式提供平台账号连接，不运行远程脚本。",color=muted)
                        Spacer(Modifier.height(8.dp))
                        Picker(listOf("经典","Coda 增强"),shelf.get("enhanced")) { mode ->
                            if(mode==0) vm.connected.forEach { vm.setAccount(it,"") }
                            vm.library.set("enhanced",mode)
                            vm.account=null;vm.closeDetail();close()
                        }
                        Hint("切回经典时断开临时登录，保留当前播放进度和队列。")
                    }
                    "外观与字体" -> {
                        Choice("外观","theme",themes)
                        Choice("界面字号","font",listOf("标准","较大","大"))
                        Choice("歌词字号","lyric",listOf("标准","较大","大","特大"))
                        Choice("歌词显示","mono",listOf("双语","只看原文"))
                    }
                    "音源管理","筛选音源" -> {
                        val edit=name=="音源管理"
                        if(!edit) MenuRow(icons.Public,"全部音源") { vm.search(source="");close() }
                        (if(edit) vm.sources else vm.enabled()).forEach { src ->
                            val active=if(edit) src.id !in shelf.disabled else vm.filter==src.id
                            val note=when(src.id) {
                                "apple"->"仅在平台提供试听时播放"
                                "spotify"->"未配置官方授权"
                                else->listOf("search" to "单曲","album" to "专辑","playlist" to "歌单")
                                    .filter { it.first in src.flags }.joinToString(" · ") { it.second }
                            }
                            MenuRow(if(active) icons.CheckCircle else icons.RadioButtonUnchecked,src.name,note) {
                                if(edit) vm.changeSources(src.id) else { vm.search(source=src.id);close() }
                            }
                        }
                    }
                    "音乐平台账号" -> if(shelf.get("enhanced")==1) {
                        Hint("登录仅在当前进程内有效，关闭进程后需要重新扫码。会员和曲目权限由平台确认。")
                        vm.enabled().filter { "qr_login" in it.flags }.forEach { src ->
                            MenuRow(icons.AccountCircle,src.name,if(src.id in vm.connected) "已取得会话" else "使用官方客户端扫码") {
                                vm.account=src; vm.sheet="平台授权"
                            }
                        }
                        Hint("其他平台暂未接入 Android 登录。")
                    }
                    "平台授权" -> if(shelf.get("enhanced")==1) vm.account?.let { Authorization(it) }
                    "个人歌单" -> {
                        val src=vm.account
                        var items by remember { mutableStateOf<List<Track>?>(null) }
                        LaunchedEffect(src) {
                            if(src!=null && src.id in vm.connected) items=withContext(Dispatchers.IO) {
                                attempt { Bridge.request("user_playlists","source" to src.id).rows("playlists") }.orEmpty()
                            }
                        }
                        if(items==null) Skeleton() else if(items.isNullOrEmpty()) Hint("未获取到歌单，请确认登录和资料库权限")
                        items?.forEach { item ->
                            MenuRow(icons.QueueMusic,item.name) {
                                close();vm.open(item.name) { Bridge.detail(item,"playlist") }
                            }
                        }
                    }
                    "歌曲操作" -> if(song!=null) {
                        Labels(song.name,song.artist,Modifier.padding(12.dp),true)
                        MenuRow(icons.FavoriteBorder,if(shelf.liked(song)) "取消收藏" else "收藏歌曲") {
                            vm.library.change { it.toggle(LIKES,song) }; close()
                        }
                        MenuRow(icons.PlaylistAdd,"添加到歌单") { vm.sheet="添加到歌单" }
                        val detail=vm.page
                        if(detail?.fromLibrary==true && !vm.full) MenuRow(icons.RemoveCircleOutline,"从此列表移除") {
                            vm.library.change { s->s.put(detail.title,s.lists[detail.title].orEmpty().filterNot { it.key==song.key }) }
                            close()
                        }
                        if(!song.local) MenuRow(icons.Search,"在其他音源搜索") {
                            vm.full=false;vm.closeDetail();vm.tab=1;vm.search(song.name+" "+song.artist,"song","");close()
                        }
                        MenuRow(icons.Tune,"播放与音质") { vm.sheet="播放设置" }
                        MenuRow(icons.TextFields,"歌词字号与双语") { vm.sheet="外观与字体" }
                    }
                    "添加到歌单" -> if(song!=null) {
                        MenuRow(icons.Add,"新建并添加") { vm.sheet="新建并添加" }
                        shelf.lists.filterKeys { it!=HISTORY && it!=LIKES }.forEach { (name,list) ->
                            MenuRow(icons.QueueMusic,name) {
                                vm.library.change { it.put(name,list+song) };close()
                            }
                        }
                    }
                    "新建歌单","编辑歌单","存为歌单","新建并添加" -> {
                        val old=vm.page?.title?.takeIf { name=="编辑歌单" }
                        var title by remember { mutableStateOf(old ?: if(name=="存为歌单") vm.page?.title.orEmpty().take(80) else "") }
                        var confirm by remember { mutableStateOf(false) }
                        OutlinedTextField(title,{ title=it.take(128) },label={ Text("歌单名称") },singleLine=true,
                            modifier=Modifier.fillMaxWidth(),shape=RoundedCornerShape(16.dp))
                        Spacer(Modifier.height(12.dp))
                        Button({
                            val rows=when(name) {
                                "新建并添加"->listOfNotNull(song)
                                "存为歌单"->vm.page?.rows.orEmpty()
                                else->shelf.lists[old].orEmpty()
                            }
                            if(vm.editList(old,title.trim(),rows)) close()
                        },Modifier.fillMaxWidth(),enabled=title.isNotBlank() && title!=old && title.trim() !in shelf.lists) { Text("保存") }
                        if(old!=null) TextButton(onClick={
                            if(confirm) {
                                vm.library.change { it.copy(lists=it.lists-old) }
                                vm.closeDetail();close()
                            } else confirm=true
                        }) { Text(if(confirm) "确认删除歌单（保留原文件）" else "删除歌单",color=colors.error) }
                    }
                    "缓存管理" -> CacheSettings()
                    "关于 Unora" -> {
                        val ctx=LocalContext.current
                        Labels("Unora Android","${BuildConfig.VERSION_NAME} · Build ${BuildConfig.VERSION_CODE} · 测试签名")
                        Hint("基于 guohuiyuan/go-music-dl 开发，遵循 GNU AGPL v3。音频和歌词权益归相应权利人。")
                        MenuRow(icons.Code,"对应源码") {
                            runCatching { ctx.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(
                                "https://github.com/yann359/Unora/tree/"+BuildConfig.REVISION))) }
                        }
                        MenuRow(icons.Description,"开源许可与署名") { vm.sheet="开源许可" }
                    }
                    "开源许可" -> {
                        var notices by remember { mutableStateOf(listOf<String>()) }
                        LaunchedEffect(Unit) {
                            notices=withContext(Dispatchers.IO) {
                                vm.app.assets.open("ThirdPartyNotices.txt").bufferedReader().use { it.readText() }.chunked(2600)
                            }
                        }
                        LazyColumn(Modifier.height(460.dp)) { items(notices) { Text(it,fontSize=12.sp) } }
                    }
                }
                Spacer(Modifier.height(22.dp))
            }
        }
    }
}
@Composable private fun CacheSettings() {
    val vm=LocalModel.current
    val app=vm.app
    val folder=app.filesDir.resolve("bridge/data/cache/native-lyrics")
    var size by remember { mutableStateOf("正在计算") }
    var revision by remember { mutableIntStateOf(0) }
    LaunchedEffect(revision) {
        size=withContext(Dispatchers.IO) {
            val total=(app.imageLoader.diskCache?.size ?: 0)+folder.listFiles().orEmpty().sumOf { it.length() }
            "%.1f MB".format(total/1048576.0)
        }
    }
    Hint("封面与在线歌词 · $size\n播放仅使用临时缓冲，不保存在线音频。")
    Button({
        vm.viewModelScope.launch {
            withContext(Dispatchers.IO) {
                app.imageLoader.memoryCache?.clear()
                app.imageLoader.diskCache?.clear()
                folder.listFiles().orEmpty().filter { it.extension=="json" }.forEach { it.delete() }
            }
            revision++
        }
    },Modifier.fillMaxWidth()) { Text("清理缓存") }
}

@Composable private fun Authorization(source:Source) {
    val vm=LocalModel.current
    val id=source.id
    var text by remember { mutableStateOf("正在向平台申请二维码") }
    var code by remember { mutableStateOf<Bitmap?>(null) }
    var revision by remember { mutableIntStateOf(0) }
    val connected=id in vm.connected
    LaunchedEffect(id,revision,connected) {
        code=null
        if(connected) {
            val profile=attempt { Bridge.request("accounts.profile","source" to id) }
            text=profile?.optString("name")?.takeIf { it.isNotBlank() } ?: "会话已连接，个人资料未验证"
            return@LaunchedEffect
        }
        text="正在向平台申请二维码"
        val ok=attempt {
            val result=Bridge.request("qr.create","source" to id)
            code=withContext(Dispatchers.Default) {
                val matrix=QRCodeWriter().encode(result.getString("url"),BarcodeFormat.QR_CODE,560,560)
                Bitmap.createBitmap(IntArray(560*560){ if(matrix[it%560,it/560]) android.graphics.Color.BLACK else -1 },
                    560,560,Bitmap.Config.ARGB_8888)
            }
            text="使用${source.name}官方客户端扫码确认"
            repeat(48) {
                delay(3500)
                val poll=Bridge.request("qr.check","source" to id,"key" to result.getString("key"))
                when(poll.optString("status")) {
                    "success" -> {
                        ensureActive()
                        if(vm.library.state.value.get("enhanced")==1) vm.setAccount(id,poll.getString("cookie"))
                        return@attempt true
                    }
                    "waiting" -> Unit
                    "scanned" -> text="已扫码，请在官方客户端确认"
                    else -> return@attempt false
                }
            }
            false
        }
        code=null
        if(ok!=true) text="二维码失效或需要额外验证，请重试"
    }
    Hint(text)
    if(connected) {
        if("user_playlists" in source.flags) MenuRow(icons.QueueMusic,"读取个人歌单") {
            vm.sheet="个人歌单"
        }
        MenuRow(icons.LinkOff,"断开连接") { vm.setAccount(id,"");vm.sheet="" }
    } else {
        code?.let { Image(it.asImageBitmap(),"登录二维码",Modifier.fillMaxWidth().height(260.dp)) }
        TextButton(onClick={ revision++ }) { Text("刷新二维码") }
    }
}
