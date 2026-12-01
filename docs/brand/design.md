# Unora 品牌与交互

Music without boundaries. 音乐，不设边界。

图标的三组构形见 [设计对照](icon-studies.svg)。采用不等高的开口 U：两侧形成立体听感的方向差，连续、宽阔的底部曲线在小尺寸仍有独立轮廓。三个外观共用一份轮廓，避免依赖颜色辨识。不绘制系统圆角。正式资产见 [UnoraIcon](../../ios/MusicDL/Assets.xcassets/UnoraIcon.appiconset)。

| 探索方向（从左至右） | 小尺寸与单色观察 | 选择 |
| --- | --- | --- |
| 共鸣 U | U 的开口和右侧斜切同时保留。29 像素时仍能辨认轮廓。 | 采用，字母直接关联 Unora。 |
| 空间环 | 椭圆形的负空间带来纵深，缩小时轮廓容易读成 O。 | 保留为探索稿。 |
| 流动波峰 | 不对称的单个波峰能传达声音，缩小后与通用波形较接近。 | 保留为探索稿。 |

浅色强调色为深玉绿 #173E38，深色为雾芽色 #DBF2D3。用户已选的主题继续生效。画布、分隔线和次要文本随系统外观切换。播放与导航使用原生触控目标，列表优先展示封面、曲名、作者。播放控件与封面下文字使用稳定底色。标题、正文和来源采用系统语义字号，辅助字号允许增加行数并调整排列方向。

发现页的第一张歌单承载主视觉。可继续浏览同次请求返回的其余歌单、歌曲与榜单。空来源、离线状态和正在加载的内容各自给出明确反馈。搜索页在原生导航中使用 searchable，类型与音源分开选择。底部播放栏、全屏播放器与歌词沿用同一播放会话。

设计参考 Apple 的 [App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)、[Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) 与 [SwiftUI search](https://developer.apple.com/documentation/swiftui/performing-a-search-operation)。
