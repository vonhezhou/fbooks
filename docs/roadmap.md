# Fbooks roadmap

更新于 2026-12-19。下一步让 Flutter 和 WebView 阅读模式共用应用内播放器，支持 EPUB 正文中的独立音视频。
具体验收条件见[阅读器剩余任务](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 方向 | 首个交付结果 |
| --- | --- | --- |
| P1 | [阅读排版与双引擎](../tasks/reader-feature-backlog.md#p1-阅读排版与双引擎) | 两套引擎都能点按播放书内音视频，资源不可用时仍可继续阅读 |
| P2 | [线上朗读](../tasks/reader-feature-backlog.md#p2-线上朗读) | 复用现有朗读分段和定位，验证能否通过 `../tts_flow` 使用 Edge TTS，断网后保留位置并可切回离线朗读 |
| P3 | [当前书籍问答](../tasks/reader-feature-backlog.md#p3-当前书籍问答) | 验证回答能引用当前书籍并返回原文，评估可配置的 LLM API 和 iOS 端侧模型 |

### P1 交付范围

1. [共用播放器](../tasks/reader-feature-backlog.md#双引擎共用播放器)先评估跨平台视频依赖，再接入书内音视频。保留 WebView 资源隔离。随后完善原版图片查看与主题。
2. [双引擎与竖排补验](../tasks/reader-feature-backlog.md#普通竖排与-epub-原版阅读)覆盖混合版式选择、跨章定位、真机交互、可读首帧与内存开销。
   [固定版式](../tasks/reader-feature-backlog.md#固定版式补验)补验相邻小词点选和缩放。
3. EPUB 验收后再[评估 KF8／AZW3 与本地 HTML 原版阅读](../tasks/reader-feature-backlog.md#跨格式扩展)。传统 MOBI、FB2 和 TXT 暂不接入 WebView。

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
