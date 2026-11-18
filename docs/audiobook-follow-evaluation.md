# 有声书与跟读评估

2026-11-17 按阅读清单完成兼容性与恢复原型评估。正式应用已提供系统 TTS，
本地配对音频与 EPUB Media Overlays 已接入，Audiobookshelf 本地契约来源已接入，真实实例验收待补。

## 配对方式

| 内容来源 | 音频与电子书的关联 | 可提供的正文跟随 |
| --- | --- | --- |
| 独立本地音频 | 用户显式选择电子书，关联持久化的书籍与音轨身份 | 分别续播与续读，有额外时间映射后再定位正文 |
| Audiobookshelf | 服务器实例、library item 与该条目的 ebookFile，外部电子书仍需用户绑定 | 音频时间和电子书位置独立恢复，有额外时间映射后再定位正文 |
| EPUB Media Overlays | OPF 的 media-overlay 指向 SMIL，text.src 指向包内正文锚点 | 按出版物给出的词、句或段粒度同步 |

采用显式配对可避免同名作品、不同译本、删节版及不同音轨顺序造成错误绑定。
音频进度保存实际音轨身份和轨内时间，文字继续保存格式专属 locator。标题与
完成百分比可用于展示候选书籍，精确跟随消费经过校验的时间和正文映射。

## 初始评估中的本地播放与资源托管

`just_audio` 可作为 Android/iOS/macOS 本地音频候选，提供文件加载、播放列表、
暂停、seek 与位置流。Windows/Linux 需要额外的平台实现和解码库，仍需选库及
真机验收。正式接入优先验证 MP3、AAC/M4A 与 M4B 的实际容器、章节和解码能力，
完成验证后再扩展文件选择器。[just_audio 文档](https://github.com/ryanheise/just_audio/tree/minor/just_audio)

本地音频需复制到托管存储，保留原始资源提示，音轨身份独立于列表顺序。恢复前
核对资产修订、音轨存在性和时间边界，修复音频时保留书籍配对及旧进度供确认。
正文修订失效时可继续独立播放，并保留失效映射供重建。托管、备份、删除及修复
复用现有应用用例，正式接入时补充显式数据库迁移及备份格式兼容。

## 初始评估中的 EPUB Media Overlays

SMIL 的 par 将 text.src 对应的正文片段与 audio.src、clipBegin、clipEnd 绑定。
seq/par 的文档顺序决定播放顺序，音频时间区间使用前闭后开边界。正文片段可按
作者制作粒度对应词、句、段，映射之间允许存在未配音内容。时间值需要覆盖标准
允许的时分秒和单位表示，缺省边界按规范及实际音频时长解析。[EPUB 3.3 Media Overlays](https://www.w3.org/TR/epub-33/#sec-media-overlays)

现有 epub_pro 保留 manifest 的 mediaOverlay 属性，应用尚未消费 SMIL。现有
resolveFlowLink 可将唯一 XHTML 锚点转换为带修订的规范正文光标，正式适配器
还需提取目标元素的完整正文范围，并校验其与 FlowTextIndex 一致。重复或缺失
锚点、越界时间、无法解码音轨和不支持的 SVG 正文应给出明确失败或独立播放状态。

包内音频按需解包到可丢弃的文件缓存，避免向播放器交付整本 ZIP 的驻留字节。
缓存身份包含出版物修订与资源路径，正文页码、字号和阅读模式变化继续由稳定
文字范围处理。固定版式和竖排沿用当前呈现边界。

## Audiobookshelf

已核对条目播放会话、audioTracks、chapters、ebookFile 和 MediaProgress。
POST /api/items/{id}/play 返回会话与音轨，POST /api/session/{id}/sync 接收
currentTime、duration 和实际收听增量。当前源码分别保存 ebookLocation、
ebookProgress。上述信息可恢复音频及电子书进度，句段跟随还需要对应正文的
时间映射。[播放与进度 API](https://github.com/audiobookshelf/audiobookshelf-api-docs)
[当前进度模型](https://github.com/advplyr/audiobookshelf/blob/master/server/models/MediaProgress.js)

正式来源身份应包含服务器实例与条目 ID，电子书文件身份进一步包含资源信息。
凭据复用安全存储，下载进入托管文件库，离线进度先落本地。用户已降低跨设备
同步优先级，服务端进度合并、冲突及上传策略随同步范围另行讨论。

本轮完成文档与源码契约核对，尚未连接真实 Audiobookshelf 实例。认证、流媒体
Range/HLS、离线下载、断线续播和真实服务端同步仍需实例验收。

## macOS 恢复原型

在隔离验收宿主临时加入 just_audio，使用八秒 AAC/M4A 静音资源和包含两个正文
锚点的 EPUB 3/SMIL 样本。原型沿用正式 LocalFlowReadingSessionFactory、
resolveFlowLink、FlowTextIndex 及 ReadingLocatorCodec，未扩展正式导入格式。

已验证的结果如下。

- 真实播放器识别时长 8000 ms，seek 到 4200 ms 后落入第二个音频区间。
- 第二段对应规范正文范围 [21, 43)，第一段为 [0, 21)。
- 播放时钟从 4200 ms 推进到 4685 ms，暂停后联合保存音频时间和文字范围。
- 结束原进程后，新进程恢复为暂停，时间仍为 4685 ms，正文范围仍为 [21, 43)。
- 主动继续与再次暂停通过，原型播放器已释放。原验收书库仍为 40 本，既有 PDF 保留。

原型通过服务扩展驱动静音播放，覆盖真实 macOS 解码、时钟和进程恢复。结果位于
/tmp/fbooks-audio-eval-results.jsonl、/tmp/fbooks-audio-eval-check.json 与
/tmp/fbooks-audio-eval-cold-results.jsonl。移动真机、Windows/Linux、正式后台媒体
仲裁、多音轨持久化、损坏与修订恢复仍属于正式接入验收。

## 后续接入顺序

建议先接本地音频和显式书籍配对，再接已有 SMIL 对齐的 EPUB，最后接
Audiobookshelf 来源。继续复用当前全局媒体会话，TTS 与音频文件播放应共享单一音频
所有者及传输控制，避免再次初始化 audio_service。时间映射作为能力提供给正文
跟随，普通配对保留独立的阅读与音频位置。

## 正式本地配对播放验收

2026-11-17 已接入现有书籍的 MP3/M4A/M4B 多音轨导入、托管、独立时钟、倍速、
前后轨与自动续轨，提供阅读器面板和全局迷你播放器。schema 12、音频修订及备份
契约见[架构说明](architecture.md)。本阶段使用显式电子书配对入口，独立音频书库
继续单独规划。普通 M4B 按文件播放，容器内嵌章节尚未解析。

macOS 原生验收以三段一分钟的生成静音资源执行真实解码、播放和时钟检查，
文件选择通过可替换 picker 注入，媒体回调通过插件通道注入。覆盖拖动、1.5×、
自动下一轨、TTS 双向互斥、数据库只读失败重试、删除/改写托管音轨后重导入修复、
实际 ZIP 导出和独立库恢复。删除生成源音频后结束原进程，新 PID 47616 恢复
20043 ms 的暂停状态并成功续播。书库保持 45 本和 2 本 PDF，保留用户 PDF。
390/800/1280 三尺寸及深色书库、macOS 左侧自绘按钮检查通过。

静态分析、全量 1133 项测试、macOS Release、Android Debug 与 iOS 未签名 Debug
构建通过。移动真机媒体控制及 Windows/Linux 运行验收待补。M4B 文件实际可解码
的容器与编码取决于平台。验收日志保存在仓库外 /tmp/fbooks-audio-*.jsonl，
截图在独立验收容器中，生成样本无需进入仓库。

## 正式 EPUB Media Overlays 验收

2026-11-17 已接入书内配音面板、全局迷你播放器、原生片段裁剪、全文段规范范围
与可关闭的活动窗格跟随。实现覆盖本地 `seq/par` 的单 text/audio 结构，具体时间
与定位契约见[流式核心](flow-reading-core.md)。逐词映射按章建立一次锚点索引，
音频按需提取到内容校验的可丢弃缓存。普通本地配对仍独立保存阅读与音频位置。

JSON v2 按书保存配音时钟和偏好，兼容早期单书 v1。关闭播放器保留历史，重新
选择该书可续播。保存失败、缺失文件、源修订及无效时间轴保留可诊断状态。
来源改变时拒绝沿用旧时钟，恢复相同 EPUB 后继续，或由用户明确从头播放新版本。

macOS 生成样本以 60 秒 M4A 的 [0, 20) 与 [20, 40) 秒片段驱动正文第 0 与第 60
段。实际验证片段切换、1.5×、seek、三方媒体互斥、通道注入媒体操作、同章第 5 页
跳转与规范范围 [4790, 4870) 高亮。关闭跟随后保留当前页，重新开启跟随当前段。
三尺寸、源修订拒绝、普通 Repair 恢复、缓存损坏修复和独立库 ZIP 恢复通过。
删除生成源 EPUB/M4A 并损坏缓存后，新 PID 3760 恢复 25453 ms 的暂停状态及 1.5×，
从托管 EPUB 重建缓存并续播，最终在 40000 ms 完成。书库保留 46 本和既有两本 PDF。

静态分析与全量 1165 项测试通过，macOS Release、Android Debug 与 iOS 未签名
Debug 构建通过。原生驱动使用 UI 回调、受控帧与插件通道，移动真机和 Windows/Linux
运行验收待补。独立音频书库已接入，M4B 内嵌章节及 Audiobookshelf 继续单独推进。

## 独立有声书实现与验收

2026-11-17 已将 MP3/M4A/M4B 接入通用导入、下载和系统文件入口，新增音频书筛选
与专用播放页。主文件直接引用托管资产，schema 13 独立保存轨道与资产身份，普通修复
保留进度。音频专属 locator 和多轨累计比例同步进入书库，额外轨道沿用既有面板。

自动化覆盖迁移、无重复复制、主轨修复、修订更新、失败清理、旧备份兼容和三尺寸页面。
静态分析、1177 项测试、macOS Release、Android Debug 和 unsigned iOS Debug 构建通过。
macOS 隔离验收覆盖三格式实际解码、播放和倍速、多轨恢复、主文件缺失修复、修订保护、
显式重启、真实 SQLite 只读失败恢复、ZIP 导出与独立库恢复，以及三尺寸明暗主题。
验收通过 RPC 调用正式界面回调，文件选择使用可替换入口。移动真机和 Windows/Linux
运行验收继续保留。Audiobookshelf 按用户决定使用本地测试服务推进。

删除本轮生成源文件后，新进程 PID 24618 恢复额外轨道 23476 ms、1.25× 暂停状态，
实际续播推进至 24526 ms。隔离库保留 49 本书和两本 PDF，暗色主题及左侧窗口按钮正常。

## Audiobookshelf 本地契约接入

2026-11-17 按用户确认的本地测试服务方案完成首版来源。接口依据官方 API 文档
以及服务端 `ApiRouter.js`、`LibraryItemController.downloadLibraryFile` 核对，使用
`GET /api/libraries`、书库 items/search、expanded item 及按 inode 的 file/download。
Token 保存在平台安全存储，下载权限由服务器校验。音频全部校验后事务入库，断流、
取消、内容变化、持久化失败和并发删除保留可恢复状态。详情和离线续播沿用稳定书籍身份。

本地 HTTP 契约覆盖认证、路径前缀、文件顺序、紧凑搜索、格式过滤、重定向拒绝、
多轨修复、断流清理、凭据回滚与并发删除。三尺寸 Widget 覆盖浏览、重试和分页。
macOS 使用实际安全存储与正式应用组件，验证三格式下载播放、失败重试、修复、ZIP、
三尺寸明暗主题，以及停服后新进程 PID 40578 的 24902 ms、1.25× 暂停恢复和离线续播。
全工作区静态分析与 1196 项测试通过，macOS Release、Android Debug 和 unsigned
iOS Debug 构建通过。真实服务端、移动媒体专项、服务端播放会话和 ebookFile 配对
继续保留后续验收范围。跨设备同步沿用已延期决定。

## Android 真机专项

2026-11-17 在独立验收包与独立数据库目录中完成 MP3/M4A/M4B 实际解码、seek、
倍速、附加轨道、系统前后轨和播放/暂停、后台时钟、锁屏运行、自动跨轨与队列结束。
页面复用 `FbooksApp` 和正式播放器，首轮通过控件回调驱动，系统媒体命令使用 ADB
注入真实 Android 媒体键。暂停保持期间的多次采样位置一致，恢复后时钟继续推进。
手机实际暗色播放页已检查。

锁屏期间 Flutter 调试连接断开，随后使用 Android `dumpsys media_session` 核对状态，
并由验收入口将启动检查直接写入隔离数据目录。安全锁屏下的后台冷启播放请求被系统
拒绝音频焦点，保留 6536 ms 旧时钟；解锁后从正式页面继续播放成功。再次以新进程
恢复 7489 ms、1.25× 暂停，实际续播至 10959 ms。正式冷启动约定为暂停。

Audiobookshelf 使用本地契约服务与 ADB USB 端口转发。手机实际安全存储、认证书库、
分页首批 30 本、搜索和整本三轨下载通过，下载后的主轨实际解码并以 1.5× 播放。
停止服务并移除端口转发后，新进程 PID 8990 恢复 22206 ms 暂停，离线续播推进到
26419 ms。此段验收自动调用正式客户端、导入和播放用例，并将结果落盘。

结果在仓库外 `/tmp/fbooks-audio-device-*.jsonl`、`/tmp/fbooks-audio-device-cold-foreground-auto.json`、
`/tmp/fbooks-abs-device-result.json` 与 `/tmp/fbooks-abs-device-offline-result.json`。
物理耳机插拔、真实来电、长时间省电限制、iOS 及 Windows/Linux 继续单独验收。
本轮只更新验收记录，仓库业务代码沿用现有实现。

## Android 朗读与配音自动验收

2026-11-18 按用户选择继续自动化验收。复用独立宿主、独立数据库、正式 `FbooksApp`
与 Provider 装配。手机系统语音引擎为 `com.xiaomi.mibrain.speech`，应用取得四个系统
报告为离线可用的语音。实际完成和取消回调、暂停恢复、后台段落推进，以及 Android
系统媒体播放/暂停/下一段均通过。通过手机实际点击打开 TXT 后，规范范围 [723, 783)
与正文蓝色高亮、自动跟随对应。

EPUB 样本包含两个 20 秒 M4A 配音片段，实际完成裁剪播放、系统前后片段、片段内
seek、倍速和自动推进。第 2 片段映射规范范围 [4790, 4870)，手机实际视口与蓝色
高亮对应；关闭跟随保留原视口，重新开启时正确定位。朗读、音频文件和书内配音交接
的采样均保持单一运行引擎。

新进程 PID 10681 恢复朗读范围 [723, 783) 暂停，以及配音第 2 片段 27729 ms、
1.25×、关闭跟随的状态。两者均可显式续播，配音推进至 28438 ms。
最终锁屏轮次同时检查 `dumpsys window policy` 的实际锁定/休眠状态和应用 `paused`
生命周期，采用系统媒体键与应用内落盘记录验证两种媒体的暂停、恢复与进度推进。
配音在锁屏恢复后从 22148 ms 推进到 26528 ms，两种媒体最终均暂停。

首次熄屏指令后的采样仍处于前台，修正验收同步条件后重新执行并通过系统锁定断言。
每轮先清理本轮结果文件，避免读取上一轮数据。验收代码、生成样本与结果保留在仓库外，
主要结果为 `/tmp/fbooks-android-media-cold-result.json`、`/tmp/fbooks-android-media-lock-result.json`，
以及 `/tmp/fbooks-android-media-*.jsonl`。朗读/配音截图分别为
`/tmp/fbooks-android-speech-follow.png` 与 `/tmp/fbooks-android-overlay-highlight.png`。

隔离 Android Debug 包构建通过。本轮完成真机验证和文档更新，物理耳机、真实来电、
iOS、其他桌面系统及长时省电限制保留后续验收。现有媒体会话采样和应用落盘方式可复用，
无需新增技能。
