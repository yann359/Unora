"""Only run inside the throwaway iOS simulator checkout. No release builds."""
from pathlib import Path
import shutil
base=Path('ios/MusicDL')
shutil.copy('capture/Signal.m4a',base)
p=base/'NativeAppModel.swift'
s=p.read_text()
s=s[:s.index('            let url = FileManager.default.temporaryDirectory')]+'''            let url = Bundle.main.url(forResource: "Signal", withExtension: "m4a")!
'''+s[s.index('            self.audio = AudioEngine(files:'):]
s=s.replace('client.loadOfflinePreview()', '''let path = FileManager.default.temporaryDirectory.appendingPathComponent("studio")
            try? FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
            _ = try? await service.connect(root: path.path)
            client.loadOfflinePreview()''')
p.write_text(s)
p=base/'NativeClient.swift'
s=p.read_text()
names=['潮汐来信','琥珀色的风','星云之间','回到夏夜','未眠的岛','落日航线','慢速行星','如梦初醒']
albums=['Tidal Letters','Amber Sky','Interstellar','Midsummer','Nocturne','Pacific','Slow Orbit','Awaken']
s=s[:s.index('        [Song(id: "preview-firstlight"')]+'        ['+',\n         '.join(f'Song(id: "studio{i}", source: "local", name: "{name}", artist: "Unora", album: "{albums[i]}", cover: "http://127.0.0.1:8917/{i}.jpg", duration: 37, extra: "")' for i,name in enumerate(names))+']\n    }\n\n'+s[s.index('    /// Explicit screenshot'):]
s=s[:s.index('        collections = [NativeCollection(id: "9001"')]+'        collections = ['+',\n            '.join(f'NativeCollection(id: "{9100+i}", name: "{name}", cover: "http://127.0.0.1:8917/{i}.jpg", creator: "Unora", description: "把黄昏收进耳机", trackCount: 8)' for i,name in enumerate(['落日之后的海','暖色漫游','蓝色时刻','晚风电台','岛屿来信','南方以南']))+']\n'+s[s.index('        localSongs = previewSongs'):]
# Let the actual native service create and update the favorite collection in its temporary sandbox.
s=s.replace('guard !isOfflinePreview else { throw NativeError.message("当前为界面','guard !isOfflinePreview || action.hasPrefix("collections.") else { throw NativeError.message("当前为界面')
s=s.replace('func loadLibrary() async throws {\n        if isOfflinePreview { return }','func loadLibrary() async throws {\n        if isOfflinePreview {\n            let value = try await request("collections.list", params: ["include_imported": .bool(true)])\n            let rows = try value.decoded([NativeCollection].self)\n            collections = rows + collections.filter { $0.creator == "Unora" }\n            return\n        }')
s=s.replace('if isOfflinePreview { return NativeDetailPage(songs: previewSongs, warnings: []) }','if isOfflinePreview && (Int(id) ?? 0) >= 9100 { return NativeDetailPage(songs: previewSongs, warnings: []) }')
def ts(t):return '00:%05.2f'%t
lines=['灯火浮上海面','听见远方的风','月亮落进耳朵','你轻轻按下播放','潮水漫过长街','把城市调成夜色','我们沿着回声','走进同一片海','云从指尖散开','风又越过窗台','给明天写封信','让浪花送去远方','沿途微小的光','连成一条星河','回望每次相遇','都像初见一样','你听潮汐来信','天已经亮了']
lrc=[]
for i,line in enumerate(lines):
 start=2*i+.22
 offsets=([0,.25,.5,1,1.25,1.5] if len(line)==6 else [0,.25,.5,.75,1,1.25,1.5])
 lrc.append('['+ts(start)+']'+''.join('<'+ts(start+dt)+'>'+c for c,dt in zip(line,offsets))+'<'+ts(start+2)+'>')
s=s[:s.index('                if song.id == "preview-city"')]+ '                return ("'+r'\n'.join(lrc)+'", true)\n            }\n'+s[s.index('            if ProcessInfo.processInfo.arguments.contains("--ui-lyrics-duplicates")'):]
p.write_text(s)
p=Path("ios/UITests/NativeVisualTests.swift")
p.write_text(p.read_text().rstrip()[:-1]+Path('capture/Studio.swift').read_text()+'\n}\n')

