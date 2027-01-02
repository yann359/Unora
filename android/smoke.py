"""Exercise the packaged APK using system UI and locally generated non-musical test signals."""
from pathlib import Path
import re, subprocess, time, wave, math, struct, xml.etree.ElementTree as ET

pkg = "app.unora.music"
out = Path("review")
out.mkdir(exist_ok=True)

def adb(*args):
    return subprocess.check_output(["adb",*map(str,args)],timeout=40)

def sh(*args):
    return adb("shell", *args).decode("utf8","replace")

def shot(name):
    time.sleep(.8)
    (out/(name+".png")).write_bytes(adb("exec-out","screencap","-p"))

def nodes():
    for _ in range(4):
        sh("uiautomator","dump","/sdcard/ui.xml")
        xml=adb("exec-out","cat","/sdcard/ui.xml")
        items=list(ET.fromstring(xml).iter("node"))
        if any(n.get("text","").startswith(("Pixel Launcher isn","Quickstep isn")) for n in items):
            tap(next(n for n in items if n.get("text")=="Wait"))
            continue
        return items
    raise AssertionError("Launcher stuck")

def find(label,wait=12,partial=False):
    deadline=time.monotonic()+wait
    while True:
        for n in nodes():
            for prop in ("text","content-desc"):
                value=n.get(prop,"")
                if label == value or (partial and label in value):
                    return n
        if time.monotonic()>deadline:
            raise AssertionError("Missing "+label)
        time.sleep(.5)

def tap(node):
    x,y,u,v=map(int,re.findall(r"\d+",node.get("bounds")))
    sh("input","tap",(x+u)//2,(y+v)//2)
    time.sleep(.8)

def click(label,**kwargs):
    tap(find(label,**kwargs))

def back():
    sh("input","keyevent",4)
    time.sleep(.9)

def session():
    result=sh("dumpsys","media_session")
    # A paused session may be listed after Android's own media sessions.
    owner=""
    line=""
    for row in result.splitlines():
        if row.strip().startswith("package="):
            owner=row.strip().split("=",1)[1].split()[0]
        if "PlaybackState {" in row and "position=" in row:
            print("Session",owner,row[:260],flush=True)
            if owner==pkg or (not owner and pkg in result and result.count("PlaybackState {")==1):
                line=row
    if not line:
        entries=[s for s in result.splitlines() if "PlaybackState {" in s and "position=" in s]
        if len(entries)==1 and pkg in result:
            line=entries[0]
        print("Session inventory",[s.strip()[:90] for s in result.splitlines()
              if pkg in s or "metadata:" in s][:14])
    return line

def playing():
    state=session()
    assert re.search(r"state=(?:PLAYING|Playing|3)",state,re.I),state[:70]
    return int(re.search(r"position=(\d+)",state).group(1))

def launch():
    print(sh("am","start","-W","-n",pkg+"/.MainActivity")[:150],flush=True)
    time.sleep(2)

def prepare():
    time.sleep(14)
    sh("settings","put","system","screen_off_timeout","600000")
    sh("settings","put","secure","show_ime_with_hard_keyboard","0")
    sh("input","keyevent","KEYCODE_WAKEUP")
    sh("wm","dismiss-keyguard")
    print(adb("install","-r",next(Path("dist").glob("*universal.apk"))).decode(),flush=True)
    sh("pm","grant",pkg,"android.permission.READ_MEDIA_AUDIO")
    for i,hz in enumerate((330,550),1):
        name=f"Unora Test {i}.wav".replace(" ","_")
        with wave.open("/tmp/"+name,"wb") as w:
            w.setparams((1,2,16000,0,"NONE",""))
            tone=b"".join(struct.pack("<h",round(1400*math.sin(2*math.pi*hz*n/16000))) for n in range(16000))
            w.writeframes(tone*180)
        adb("push","/tmp/"+name,"/sdcard/Music/"+name)
        sh("am","broadcast","-a","android.intent.action.MEDIA_SCANNER_SCAN_FILE","-d","file:///sdcard/Music/"+name)
    Path("/tmp/unora.lrc.txt").write_text("[00:00.00]测试信号开始\n[00:03.00]播放进度检查\n[00:10.00]本地歌词同步\n[00:20.00]点击文字跳转\n[01:00.00]一分钟\n")
    adb("push","/tmp/unora.lrc.txt","/sdcard/Download/unora.lrc.txt")

    sh("am","broadcast","-a","android.intent.action.MEDIA_SCANNER_SCAN_FILE","-d","file:///sdcard/Download/unora.lrc.txt")

def test():
    prepare()
    launch()
    find("音乐库",wait=30)
    time.sleep(9)
    shot("01-discover")
    click("搜索")
    tap(next(n for n in nodes() if n.get("class")=="android.widget.EditText"))
    sh("input","text","Beethoven")
    sh("input","keyevent",66)
    time.sleep(13)
    shot("02-search")
    print("Public search returned rows:",sum(n.get("content-desc")=="更多操作" for n in nodes()),flush=True)
    if not any(n.get("text")=="音乐库" for n in nodes()): back()
    click("我的")
    shot("03-profile")
    click("音乐库")
    shot("04-library")
    click("本地音乐")
    click("存为歌单")
    click("保存")
    time.sleep(1)
    click("Unora_Test_1",partial=True)
    find("播放或暂停")
    time.sleep(2)
    shot("05-mini")
    playing()
    play=find("播放或暂停")
    x,y,u,v=map(int,re.findall(r"\d+",play.get("bounds")))
    sh("input","tap",x//2,(y+v)//2)
    time.sleep(1)
    find("收起播放器")
    shot("06-player")
    click("收藏")
    find("取消收藏")
    click("下一首")
    find("Unora_Test_2",partial=True)
    playing()
    click("播放队列")
    shot("07-queue")
    back()
    click("上一首")
    find("Unora_Test_1",partial=True)
    playing()
    sh("input","keyevent",3)
    time.sleep(2)
    playing()
    for command in ("pause","play","next","previous"):
        sh("cmd","media_session","dispatch",command)
        time.sleep(1.4)
        print("System command",command,flush=True)
        state=session()
        if command=="pause":
            assert re.search(r"state=(?:PAUSED|Paused|2)",state,re.I)
        else:
            assert re.search(r"state=(?:PLAYING|Playing|3)",state,re.I)
        dump=sh("dumpsys","media_session")
        titles=re.findall(r"metadata:.*?(Unora_Test_\d)",dump)
        print("Current title",titles[:1])
        assert titles[:1]==["Unora_Test_2" if command=="next" else "Unora_Test_1"],command
    notification=sh("dumpsys","notification")
    print("Notification service has Unora:",pkg in notification)
    sh("cmd","statusbar","expand-settings")
    time.sleep(2)
    if not any("Unora" in n.get("text","") for n in nodes()):
        sh("cmd","statusbar","collapse")
        time.sleep(.6)
        sh("input","swipe",520,4,520,1940,480)
        time.sleep(1.5)
    shot("09-media")
    sh("cmd","statusbar","collapse")
    sh("input","keyevent",223)
    time.sleep(4)
    playing()
    sh("input","keyevent",224)
    sh("wm","dismiss-keyguard")
    launch()
    if not any(n.get("content-desc")=="收起播放器" for n in nodes()):
        play=find("播放或暂停")
        x,y,u,v=map(int,re.findall(r"\d+",play.get("bounds")))
        sh("input","tap",x//2,(y+v)//2)
        time.sleep(1)
    if any("Unora_Test_2" in n.get("text","") for n in nodes()):
        click("上一首")
    find("Unora_Test_1",partial=True)
    shot("before-lyrics")
    click("歌词")
    click("添加本地 LRC 歌词")
    try:
        click("unora.lrc",partial=True,wait=6)
    except AssertionError:
        sh("input","tap",75,170)
        click("Downloads")
        click("unora.lrc",partial=True)
    find("本地歌词同步")
    shot("08-lyrics")
    # Pause before reading coordinates to avoid targeting a moving lyric.
    click("播放或暂停")
    find("一分钟")
    click("一分钟")
    click("播放或暂停")
    time.sleep(1)
    assert 59500<=playing()<66000
    sh("am","force-stop",pkg)
    sh("cmd","uimode","night","yes")
    launch()
    find("播放或暂停",wait=20)
    restored=session()
    play=find("播放或暂停")
    x,y,u,v=map(int,re.findall(r"\d+",play.get("bounds")))
    sh("input","tap",x//2,(y+v)//2)
    find("收起播放器")
    shot("restored")
    def timeline():
        return next(n.get("text") for n in nodes() if re.fullmatch(r"\d+:\d\d",n.get("text","")))
    t1=timeline()
    time.sleep(1.3)
    t2=timeline()
    print("Paused timeline on restore",t1,t2)
    assert t1==t2 and t1>="1:00", "lost paused position"
    click("收起播放器")
    restored=session()
    click("音乐库")
    find("本地音乐",partial=True)
    assert sum("本地音乐"==n.get("text") for n in nodes())>=2, "playlist persistence"
    click("我喜欢的音乐")
    find("Unora_Test_1",partial=True)
    shot("10-dark")
    click("播放或暂停")
    time.sleep(1.5)
    assert playing()>=59500
    click("播放或暂停")
    sh("svc","wifi","disable")
    sh("svc","data","disable")
    time.sleep(2)
    click("播放或暂停")
    time.sleep(2)
    playing()
    shot("11-offline")
    assert re.search(r"state=(?:PAUSED|Paused|2)",restored,re.I)
    assert int(re.search(r"position=(\d+)",restored).group(1))>=59500, "lost session position"
    print("Passed APK install, launch, real local playback, queue, seek, media keys, background, screen-off, restart and favorite",flush=True)

try:
    test()
finally:
    shot("last")
    print("Visible controls",[(n.get("text","")[:26],n.get("content-desc","")[:22]) for n in nodes() if n.get("text") or n.get("content-desc")][:30])
    print("Foreground process",sh("pidof",pkg) if pkg in sh("ps","-A") else "absent")
    crashes=sh("logcat","-b","crash","-d")
    print("\n".join(line[:300] for line in crashes.splitlines() if "Exception" in line or "app.unora.music" in line or "Fatal signal" in line or "Caused by:" in line)[:2500])
    if pkg in crashes:
        raise AssertionError("Android crash")
