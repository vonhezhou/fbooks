# 有声书与跟读评估

2026-11-17 按阅读清单完成兼容性与恢复原型评估。正式应用已提供系统 TTS，
本地音频导入、Audiobookshelf 来源与 EPUB Media Overlays 播放仍属于后续接入范围。

## 配对方式

| 内容来源 | 音频与电子书的关联 | 可提供的正文跟随 |
| --- | --- | --- |
| 独立本地音频 | 用户显式选择电子书，关联持久化的书籍与音轨身份 | 分别续播与续读，有额外时间映射后再定位正文 |
| Audiobookshelf | 服务器实例、library item 与该条目的 ebookFile，外部电子书仍需用户绑定 | 音频时间和电子书位置独立恢复，有额外时间映射后再定位正文 |
| EPUB Media Overlays | OPF 的 media-overlay 指向 SMIL，text.src 指向包内正文锚点 | 按出版物给出的词、句或段粒度同步 |

采用显式配对可避免同名作品、不同译本、删节版及不同音轨顺序造成错误绑定。
音频进度保存实际音轨身份和轨内时间，文字继续保存格式专属 locator。标题与
完成百分比可用于展示候选书籍，精确跟随消费经过校验的时间和正文映射。

## 本地播放与资源托管

`just_audio` 可作为 Android/iOS/macOS 本地音频候选，提供文件加载、播放列表、
暂停、seek 与位置流。Windows/Linux 需要额外的平台实现和解码库，仍需选库及
真机验收。正式接入优先验证 MP3、AAC/M4A 与 M4B 的实际容器、章节和解码能力，
完成验证后再扩展文件选择器。[just_audio 文档](https://github.com/ryanheise/just_audio/tree/minor/just_audio)

本地音频需复制到托管存储，保留原始资源提示，音轨身份独立于列表顺序。恢复前
核对资产修订、音轨存在性和时间边界，修复音频时保留书籍配对及旧进度供确认。
正文修订失效时可继续独立播放，并保留失效映射供重建。托管、备份、删除及修复
复用现有应用用例，正式接入时补充显式数据库迁移及备份格式兼容。

## EPUB Media Overlays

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
