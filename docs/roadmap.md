# Fbooks roadmap

更新于 2026-12-19。Flutter 普通竖排和 EPUB 双引擎已接入。iOS、macOS、Android 可核对的整章支持原文接续，《草枕》已验证竖排接续，下一步补验混合版式与真机资源开销。设备验收按环境恢复，不阻塞功能评估。
具体测试条件见[阅读器剩余任务](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 方向 | 首个交付结果 |
| --- | --- | --- |
| P1 | [阅读排版与双引擎](../tasks/reader-feature-backlog.md#p1-阅读排版与双引擎) | [普通竖排](epub-rendering-profile.md#竖排正文)已扩展，iOS、macOS、Android 已接入原版阅读、引擎设置、整章原文接续和原版批注。继续验证混合版式与真机交互及开销 |
| P2 | [线上朗读](../tasks/reader-feature-backlog.md#p2-线上朗读) | 复用现有朗读分段和定位，验证能否通过 `../tts_flow` 使用 Edge TTS，断网后保留位置并可切回离线朗读 |
| P3 | [当前书籍问答](../tasks/reader-feature-backlog.md#p3-当前书籍问答) | 验证回答能引用当前书籍并返回原文，评估可配置的 LLM API 和 iOS 端侧模型 |

### P1 交付范围

- [双引擎](architecture.md#epub-双引擎规划)先覆盖 EPUB。普通横竖排优先 Flutter，复杂竖排和需要精确还原的版式优先 WebView。
  引擎、文字排版和翻页方向独立设置。切换须保护原文定位、书签和批注。
  两套引擎以可支持内容上的功能对等为目标。原版已接入目录、书签、全文搜索及 Apple 系统查词，可在能核对正文的整章内直接点高亮编辑。
  书内跳转和嵌套脚注复用标准阅读的链接解析。原版支持朗读和 EPUB 同步音频跟随。
  后续按[阅读器清单](../tasks/reader-feature-backlog.md#普通竖排与-epub-原版阅读)接入图片查看、独立音视频与主题。
- [跨格式扩展](../tasks/reader-feature-backlog.md#跨格式扩展)已支持 TXT、MOBI 和 FB2 的普通文字章手动竖排，默认关闭。
  后续评估 KF8／AZW3 与本地 HTML 的原版阅读。传统 MOBI、FB2 和 TXT 暂不接入 WebView。
- 保留[固定版式补验](../tasks/reader-feature-backlog.md#固定版式补验)，逐词多图页继续显示可重排正文。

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

- [2026-12-18 桌面平台、WebDAV 同步、EPUB 呈现与系统查词验收](../tasks/reader-feature-backlog-archive-20261218.md)
- [2026-12-15 收听与远程阅读完成后的快照](roadmap-archive-20261215-4efadc5a.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md) · [CBZ 性能对照](validation/remote-cbz-performance-20261215.json)
- [2026-12-15 roadmap 快照](roadmap-archive-20261215.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215.md)
- [2026-12-09 roadmap 快照](roadmap-archive-20261209.md) · [任务清单](../tasks/reader-feature-backlog-archive-20261209.md)
