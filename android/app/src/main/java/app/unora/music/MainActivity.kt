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

import android.os.Bundle
import android.os.Build
import android.app.ActivityManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.*
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.ui.text.style.TextAlign
import kotlinx.coroutines.flow.MutableStateFlow

val LocalModel=staticCompositionLocalOf<MusicModel> { error("Model") }
val LocalShelf=compositionLocalOf { Shelf() }
val LocalNow=compositionLocalOf { Now() }
val LocalMotion=staticCompositionLocalOf { true }
val colors @Composable get()=MaterialTheme.colorScheme
val icons get()=Icons.Rounded
val muted @Composable get()=colors.onSurfaceVariant
private val day=lightColorScheme(primary=Color(0xFF17483C),onPrimary=Color.White,
    background=Color(0xFFF7F8F3),surface=Color.White,onBackground=Color(0xFF171C18),
    onSurface=Color(0xFF171C18),onSurfaceVariant=Color(0xFF606962),surfaceVariant=Color(0xFFE9EDE5),
    secondaryContainer=Color(0xFFE2EEE4),onSecondaryContainer=Color(0xFF153E35))
private val night=darkColorScheme(primary=Color(0xFFC2EFCD),onPrimary=Color(0xFF0E3329),
    background=Color(0xFF0D1412),surface=Color(0xFF16201D),onBackground=Color(0xFFF2F6EF),
    onSurface=Color(0xFFF2F6EF),onSurfaceVariant=Color(0xFFA8B7B0),surfaceVariant=Color(0xFF263630),
    secondaryContainer=Color(0xFF28423A),onSecondaryContainer=Color(0xFFC2EFCD))

class MainActivity:ComponentActivity() {
    private val model by viewModels<MusicModel>()
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val rich=Build.VERSION.SDK_INT>=31 && !getSystemService(ActivityManager::class.java).isLowRamDevice
        setContent {
            val shelf by model.library.state.collectAsStateWithLifecycle()
            val dark=when(shelf.get("theme")) { 1->false;2->true;else->isSystemInDarkTheme() }
            LaunchedEffect(dark) {
                val bars=if(dark) SystemBarStyle.dark(0) else SystemBarStyle.light(0,0)
                enableEdgeToEdge(bars,bars)
            }
            val density=LocalDensity.current
            val idle=remember { MutableStateFlow(Now()) }
            val now by (model.service?.now ?: idle).collectAsStateWithLifecycle()
            CompositionLocalProvider(LocalModel provides model,LocalShelf provides shelf,LocalNow provides now,
                LocalMotion provides rich,LocalDensity provides Density(density.density,
                    density.fontScale * (1f+.09f*shelf.get("font")))) {
                MaterialTheme(colorScheme=if(dark) night else day) {
                    Surface(Modifier.fillMaxSize(),color=colors.background) { Root() }
                }
            }
        }
    }
}
@Composable fun Glyph(icon:ImageVector,label:String,mod:Modifier=Modifier,
    tint:Color=colors.primary,click:()->Unit) {
    IconButton(onClick=click,modifier=mod) { Icon(icon,label,tint=tint) }
}
@Composable fun Art(track:Track,size:Modifier,radius:Int=12) {
    val palette=when((track.name.hashCode() and 3)) {
        0->0xFF629089 to 0xFF1B404A
        1->0xFFC16B52 to 0xFF502A3C
        2->0xFF7C7FAE to 0xFF363966
        else->0xFFBD9D60 to 0xFF503C36
    }
    Box(size.clip(RoundedCornerShape(radius.dp)).background(Color(palette.first))) {
        Canvas(Modifier.matchParentSize()) {
            for(f in listOf(.21f,.36f,.51f,.66f)) drawCircle(Color(palette.second),this.size.width*f,
                Offset(this.size.width*.78f,this.size.height*.19f),
                style=androidx.compose.ui.graphics.drawscope.Stroke(this.size.width*.066f))
        }
        if(track.cover.isNotBlank()) AsyncImage(track.cover,null,Modifier.matchParentSize(),contentScale=ContentScale.Crop)
    }
}
@Composable fun Labels(title:String,subtitle:String,mod:Modifier=Modifier,bold:Boolean=false) {
    Column(mod,verticalArrangement=Arrangement.spacedBy(3.dp)) {
        Text(title,fontSize=16.sp,fontWeight=if(bold) FontWeight.Bold else FontWeight.Medium,
            maxLines=1,overflow=TextOverflow.Ellipsis)
        if(subtitle.isNotBlank()) Text(subtitle,color=muted,fontSize=12.sp,maxLines=1,overflow=TextOverflow.Ellipsis)
    }
}
fun Modifier.glass(surface:Color,shape:Shape=CircleShape):Modifier =
    shadow(10.dp,shape,ambientColor=Color(0x30102520),spotColor=Color(0x44102520))
        .clip(shape).background(surface.copy(alpha=.93f))
        .border(.75.dp,Brush.linearGradient(listOf(Color.White.copy(.4f),Color.White.copy(.06f))),shape)

@OptIn(ExperimentalSharedTransitionApi::class,ExperimentalLayoutApi::class)
@Composable fun Root() {
    val vm=LocalModel.current
    val now=LocalNow.current
    val snack=remember { SnackbarHostState() }
    LaunchedEffect(vm) { vm.notices.collect { snack.currentSnackbarData?.dismiss();snack.showSnackbar(it) } }
    LaunchedEffect(now.error) { if(now.error.isNotEmpty()) vm.tell(now.error) }
    BackHandler(vm.full || vm.page!=null || vm.tab!=0) {
        when {
            vm.full && vm.lyrics -> vm.lyrics=false
            vm.full -> vm.full=false
            vm.page!=null ->vm.closeDetail()
            else ->vm.tab=0
        }
    }
    val song=now.song
    Box(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal))) {
        SharedTransitionLayout {
            AnimatedContent(vm.full && song!=null,transitionSpec={
                (fadeIn(tween(270))+slideInVertically(spring(stiffness=380f)) { if(targetState) it/6 else 0 })
                    .togetherWith(fadeOut(tween(180)))
            },label="播放页") { expanded ->
                val shared=if(song==null) Modifier else Modifier.sharedElement(
                    rememberSharedContentState("art-"+song.key),this,
                    boundsTransform={ _,_ -> spring(dampingRatio=.86f,stiffness=370f) })
                if(expanded && song!=null) PlayerScreen(song,shared)
                else Box(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding()) {
                    Column(Modifier.fillMaxSize()) {
                        val detail=vm.page
                        if(detail!=null) DetailScreen(detail) else when(vm.tab) {
                            0 -> DiscoverScreen()
                            1 -> SearchScreen()
                            2 -> LibraryScreen()
                            else -> ProfileScreen()
                        }
                    }
                    if(!WindowInsets.isImeVisible) Column(Modifier.align(Alignment.BottomCenter)
                        .widthIn(max=580.dp).fillMaxWidth().padding(horizontal=16.dp,vertical=8.dp),
                        verticalArrangement=Arrangement.spacedBy(9.dp)) {
                        if(song!=null) Mini(song,shared)
                        Nav()
                    }
                }
            }
        }
        SnackbarHost(snack,Modifier.align(Alignment.TopCenter).statusBarsPadding().padding(8.dp))
        if(vm.sheet.isNotEmpty()) Options(vm.sheet)
    }
}
@Composable fun Nav() {
    val vm=LocalModel.current
    Row(Modifier.fillMaxWidth().glass(colors.surface).padding(5.dp)) {
        listOf(icons.Dashboard to "发现", icons.Search to "搜索",icons.LibraryMusic to "音乐库",
            icons.Person to "我的").forEachIndexed { i,(ic,name) ->
            val active=vm.tab==i
            val bg by animateColorAsState(if(active) colors.surfaceVariant else Color.Transparent,label="导航")
            val tone=if(active) colors.primary else colors.onSurface
            Column(Modifier.weight(1f).clip(CircleShape).background(bg).clickable {
                vm.closeDetail();vm.tab=i
            }.padding(vertical=6.dp),horizontalAlignment=Alignment.CenterHorizontally) {
                Icon(ic,null,Modifier.size(24.dp),tint=tone)
                Text(name,fontSize=11.sp,fontWeight=FontWeight.SemiBold,color=tone,maxLines=1)
            }
        }
    }
}
@Composable fun Mini(song:Track,shared:Modifier) {
    val vm=LocalModel.current
    val now=LocalNow.current
    Row(Modifier.fillMaxWidth().glass(colors.surface,RoundedCornerShape(25.dp))
        .clickable { vm.full=true }.padding(9.dp),verticalAlignment=Alignment.CenterVertically) {
        Art(song,shared.size(44.dp),11)
        Labels(song.name,now.error.ifEmpty { song.artist.ifEmpty { vm.name(song.source) } },
            Modifier.weight(1f).padding(horizontal=10.dp),true)
        if(now.loading) CircularProgressIndicator(Modifier.size(17.dp),strokeWidth=2.dp)
        Glyph(if(now.playing || now.loading) icons.Pause else icons.PlayArrow,"播放或暂停") { vm.service?.toggle() }
        Glyph(icons.SkipNext,"下一首") { vm.service?.skip(true) }
    }
}
@Composable fun bottomSpace()=if(LocalNow.current.song!=null) 172.dp else 98.dp
@Composable fun Heading(name:String,action:(@Composable ()->Unit)?=null) {
    Row(Modifier.fillMaxWidth().padding(start=20.dp,end=12.dp,top=15.dp,bottom=9.dp),
        verticalAlignment=Alignment.CenterVertically) {
        Text(name,Modifier.weight(1f),fontSize=31.sp,lineHeight=37.sp,letterSpacing=(-.8).sp,fontWeight=FontWeight.Bold)
        action?.invoke()
    }
}
@Composable fun Section(text:String) {
    Text(text,Modifier.padding(start=20.dp,end=20.dp,top=21.dp,bottom=12.dp),
        fontSize=20.sp,fontWeight=FontWeight.Bold)
}
@Composable fun Hint(text:String) {
    Text(text,Modifier.fillMaxWidth().padding(24.dp),color=muted,fontSize=14.sp,textAlign=TextAlign.Center)
}
@Composable fun Skeleton() {
    val anim=rememberInfiniteTransition(label="加载")
    val alpha by anim.animateFloat(.48f,.94f,infiniteRepeatable(tween(780),RepeatMode.Reverse),label="呼吸")
    val bg=colors.surfaceVariant
    Column(Modifier.padding(20.dp).graphicsLayer { this.alpha=alpha },verticalArrangement=Arrangement.spacedBy(16.dp)) {
        repeat(4) { Row(horizontalArrangement=Arrangement.spacedBy(14.dp)) {
            Box(Modifier.size(56.dp).background(bg,RoundedCornerShape(12.dp)))
            Column { Box(Modifier.padding(top=6.dp).fillMaxWidth(.68f).height(17.dp).background(bg,CircleShape))
                Box(Modifier.padding(top=8.dp).fillMaxWidth(.4f).height(12.dp).background(bg,CircleShape)) }
        } }
    }
}
