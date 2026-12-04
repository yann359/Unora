# Unora 品牌与交互

Music without boundaries. 音乐，不设边界。

新图标将音叉的开口 U 和一个八分音符的符尾画成连续轮廓。较短的左臂留出负空间，右臂在上方收成符尾。在默认外观使用深玉底色和雾绿前景，深色外观压低底色亮度，着色外观使用相同轮廓的灰阶稿。系统负责主屏幕遮罩。图标使用现有资产目录以兼容最低支持的 iOS 18。[矢量主稿](unora-mark.svg) · [三个正式外观](../../ios/MusicDL/Assets.xcassets/UnoraIcon.appiconset)

以下是上一版设计时比较过的构形。[历史设计对照](icon-studies.svg)

| 探索方向（从左至右） | 小尺寸与单色观察 | 选择 |
| --- | --- | --- |
| 共鸣 U | U 的开口和右侧斜切同时保留。29 像素时仍能辨认轮廓。 | 上一版采用，字母直接关联 Unora。 |
| 空间环 | 椭圆形的负空间带来纵深，缩小时轮廓容易读成 O。 | 保留为探索稿。 |
| 流动波峰 | 不对称的单个波峰能传达声音，缩小后与通用波形较接近。 | 保留为探索稿。 |

浅色强调色为深玉绿 #173E38，深色为雾芽色 #DBF2D3。用户已选的主题继续生效。画布、分隔线和次要文本随系统外观切换。播放与导航使用原生触控目标，列表优先展示封面、曲名、作者。播放控件与封面下文字使用稳定底色。标题、正文和来源采用系统语义字号，辅助字号允许增加行数并调整排列方向。

发现页的第一张歌单承载主视觉。可继续浏览同次请求返回的其余歌单、歌曲与榜单。空来源、离线状态和正在加载的内容各自给出明确反馈。搜索页在原生导航中使用 searchable，类型与音源分开选择。底部播放栏、全屏播放器与歌词沿用同一播放会话。

设计参考 Apple 的 [App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)、[Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) 与 [SwiftUI search](https://developer.apple.com/documentation/swiftui/performing-a-search-operation)。
