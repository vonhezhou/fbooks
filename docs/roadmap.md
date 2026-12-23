# Fbooks roadmap

更新于 2026-12-22。EPUB 双引擎共用播放器、原版图片查看和阅读背景已接入。[混合版式自动选择与返回位置](validation/epub-mixed-layout-20261219.md)已验收。
[跨引擎书签与批注定位](validation/epub-cross-engine-position-20261220.md)已通过 macOS 实机和模拟器验收。
[原版交互验收](validation/epub-original-interactions-20261220.md)已核对选词、工具、朗读和同步音频跟随。移动真机补验重点包括 iOS 词典命中和 Android 播放连续性。
[双引擎性能与原版恢复](validation/epub-original-performance-recovery-20261220.md)已完成 Mac 首帧和分进程内存采样，并验证 Mac 失败回退和 iPhone 模拟器旋转恢复。
[普通竖排实书节选](validation/epub-vertical-books-20261220.md)已在 Mac 和 iPhone 模拟器验收，修复了弯双引号、乘号和水平线导致整章回退横排的问题。
[原版横排分页](validation/epub-original-pagination-20261222.md)已在 iPhone 12 mini 和 Redmi K70 Pro 真机核对翻页、跨章、书签、字号、旋转与返回标准阅读。
具体验收条件见[阅读器剩余任务](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 方向 | 首个交付结果 |
| --- | --- | --- |
| P1 | [阅读排版与双引擎](../tasks/reader-feature-backlog.md#p1-阅读排版与双引擎) | 两套引擎都能点按播放书内音视频，资源不可用时仍可继续阅读 |
| P2 | [线上朗读](../tasks/reader-feature-backlog.md#p2-线上朗读) | 复用现有朗读分段和定位，验证能否通过 `../tts_flow` 使用 Edge TTS，断网后保留位置并可切回离线朗读 |
| P3 | [当前书籍问答](../tasks/reader-feature-backlog.md#p3-当前书籍问答) | 验证回答能引用当前书籍并返回原文，评估可配置的 LLM API 和 iOS 端侧模型 |

### P1 交付范围

1. [共用播放器](../tasks/reader-feature-backlog.md#双引擎共用播放器)待补移动真机交互和有声素材验收。[原版图片与主题](../tasks/reader-feature-backlog.md#原版图片与主题)已在 macOS 实机及 Android、iOS 模拟器验证。
2. [双引擎与竖排补验](../tasks/reader-feature-backlog.md#普通竖排与-epub-原版阅读)已在两台真机核对[工具栏与资源失败恢复](validation/epub-original-pagination-20261222.md#工具栏竖排与失败恢复)。继续核对跨章批注、普通竖排的原书选区、粘贴、词典、进度和字体覆盖。
   [固定页相邻小词](validation/epub-fixed-word-selection-20261220.md)已通过 Mac 和 iPhone 模拟器自动点按与缩放验收，[字体与人工误选率](../tasks/reader-feature-backlog.md#固定版式补验)待真机复核。
3. [KF8／AZW3 与本地 HTML 原版阅读评估](validation/kf8-html-original-evaluation-20261220.md)已完成。建议优先试做 KF8 手动单章预览，HTML 保持标准阅读。
   [首标题与列表定位](validation/kf8-html-original-evaluation-20261220.md#列表定位补验)在 Mac 与 iPhone 模拟器通过。两种 iPhone 模拟器另验[插图前后定位](validation/kf8-html-original-evaluation-20261220.md#插图两侧定位补验)。[首次失败原因与移动真机](../tasks/reader-feature-backlog.md#跨格式扩展)仍待复核。原版入口仍限 EPUB。

### P2 线上朗读

系统离线朗读保持默认。Edge 实验入口须在朗读面板明确启用，重启后恢复离线。
[Mac 与 iPhone 17 模拟器](validation/tts-flow-offline-20261220.md#edge-面板与原生播放验收)已验证真实播放、暂停续播、模拟断流和切回系统语音。
[Android 模拟器](validation/tts-flow-offline-20261220.md#android-模拟器断网与恢复)另验断网及重新联网后的手动续播。移动真机与发布许可仍待复核。

### P3 当前书籍问答预验

[模拟器本地检索与端侧模型检查](validation/book-qa-local-20261221.md)已完成。原文范围可以验证章节与修订，问答还须单独核对书籍 ID。
端侧生成、用户明确启用的云端问答及引用跳转仍待实现。

## 等待环境

[补验顺序](../tasks/reader-feature-backlog.md#等待环境)按播放中断或进度丢失的风险排列。
条件具备时优先恢复物理耳机与真实来电中断测试。桌面收书、硬件出声和第三方文件交接可分别补验。

## 范围与暂缓事项

- 不接入 SFTP、FTPS、FTP。桌面端暂未开放 SMB 入口。SMB 与 WebDAV 文件来源保持只读，保留完整下载入口。
  EPUB 保持完整下载。若重启按章读取评估，先验证拆分全书正文预处理对导航和定位的影响。
- 查词只使用系统离线词典，暂不接入在线翻译。线上朗读和书籍问答均需用户明确启用。
- Kavita 是否抽离为插件留待评估。有声书专用 NAS 连接、按轨下载与缓存、版本关联
  仍属后续范围，尚未排期。
- RTF／DOCX／ODT 已取消，CBR／CBT／CB7 暂缓。仅在有新需求时重新评估。

## 历史记录

- [2026-12-19 双引擎、竖排、固定版式及省电模式验收](../tasks/reader-feature-backlog-archive-20261219.md)
- [2026-12-18 桌面平台、WebDAV 同步、EPUB 呈现与系统查词验收](../tasks/reader-feature-backlog-archive-20261218.md)
- [2026-12-15 收听与远程阅读完成后的快照](roadmap-archive-20261215-4efadc5a.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md) · [CBZ 性能对照](validation/remote-cbz-performance-20261215.json)
- [2026-12-15 roadmap 快照](roadmap-archive-20261215.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215.md)
- [2026-12-09 roadmap 快照](roadmap-archive-20261209.md) · [任务清单](../tasks/reader-feature-backlog-archive-20261209.md)
