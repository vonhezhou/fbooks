# Fbooks roadmap

更新于 2026-12-31。具体验收步骤和环境要求见[阅读器剩余任务](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 方向 | 交付状态与剩余条件 |
| --- | --- | --- |
| P1 | [阅读排版与双引擎](../tasks/reader-feature-backlog.md#p1-阅读排版与双引擎) | EPUB 与可重排 KF8 已完成[功能收尾](validation/epub-cross-engine-position-20261220.md#2026-12-30-双引擎收尾验收)，桌面体验与硬件补验单独跟踪 |
| P2 | [线上朗读](../tasks/reader-feature-backlog.md#p2-线上朗读) | 功能收尾。通过 `tts_flow` 接入实验性 Edge TTS 和小米 MiMo。已验证[真实服务、桌面播放、移动真机后台续播与中断恢复](../tasks/reader-feature-backlog.md#2026-12-31-流式朗读验收)。[Android 整机切网](../tasks/reader-feature-backlog.md#redmi-k70-pro-整机切网)已通过 Edge 默认自动重试及两种来源的显式重试。iPhone 切网待补验，分发前复核许可 |
| P3 | [当前书籍问答](../tasks/reader-feature-backlog.md#p3-当前书籍问答) | 实现当前书籍内的检索、回答与引用跳转，验证切书隔离及端侧模型不可用时的处理 |

EPUB 与可重排 KF8 的标准阅读聚焦常用 CSS、文字分页和图文音视频混排。自动模式按
[章节重排后的可读性](epub-rendering-profile.md#按章选择引擎的目标)选择引擎。两种格式均不支持执行书籍 JavaScript。

## 等待环境

按[环境清单](../tasks/reader-feature-backlog.md#等待环境)优先验证物理耳机和来电中断恢复。
Linux 已通过[浏览器代理传书](validation/desktop-original-20261224.md#浏览器传书)和[远程音频复验](validation/flow-inline-media-20261224.md#2026-12-30-linux-远程音频复验)。
Windows、Linux 仍需验证浏览器直连收书。第三方文件交接另行补验。

EPUB 和可重排 KF8 的标准阅读已支持段内图片、左右浮动环绕和正文音视频。
Windows 和 Linux 已验证[整书跳转、跨引擎位置接续与失败恢复](validation/desktop-original-20261224.md#2026-12-30-双引擎工作区验收)，
并用两种格式[复验原版拖选、高亮重开、点图和窗口缩放](validation/desktop-original-20261224.md#2026-12-30-桌面输入与缩放复验)。
标准阅读页已通过[段内图文、音视频播控、离屏停止和数字音频回环](validation/flow-inline-media-20261224.md#2026-12-30-标准阅读页与数字音频回环)验证。
两端远程桌面均有卡顿，[实体鼠标复验](../tasks/reader-feature-backlog.md#实体鼠标复验)待操作流畅时再做。
跨屏 DPI 仍待检查。当前测试主机无物理声卡，硬件出声、实际听感与音画同步暂缓。

## 范围与暂缓事项

- 未加密、可重排的 KF8／AZW3 已在 iOS、Android、macOS 和 [Windows、Linux](validation/desktop-original-20261224.md) 接入[整书原版阅读](architecture.md#epub-双引擎规划)，默认标准阅读。[早期双端真机验收](validation/kf8-original-preview-20261223.md#双端真机验收)仅覆盖单章。后续[移动双端跨章与冷启动](validation/epub-cross-engine-position-20261220.md#2026-12-29-epub-与-kf8-真机重开)已通过。传统 MOBI／KF7 和本地 HTML 仍只用标准阅读。
- 系统离线朗读保持默认。Edge 和 MiMo 分别按会话授权，重启后恢复离线。MiMo 密钥仅存本机安全存储，其他线上源暂缓接入。端侧问答不可用时不得自动转发到云端。
- 不接入 SFTP、FTPS、FTP。桌面端暂未开放 SMB 入口。SMB 与 WebDAV 文件来源保持只读，保留完整下载入口。
  EPUB 保持完整下载。若重启按章读取评估，先验证拆分全书正文预处理对导航和定位的影响。
- 查词只使用系统离线词典，暂不接入在线翻译。线上朗读和书籍问答均需用户明确启用。
- Kavita 是否抽离为插件留待评估。有声书专用 NAS 连接、按轨下载与缓存、版本关联
  仍属后续范围，尚未排期。
- RTF／DOCX／ODT 已取消，CBR／CBT／CB7 暂缓。仅在有新需求时重新评估。

## 历史记录

- [2026-12-23 阅读器验收与预验记录](../tasks/reader-feature-backlog-archive-20261223.md)
- [2026-12-19 双引擎、竖排、固定版式及省电模式验收](../tasks/reader-feature-backlog-archive-20261219.md)
- [2026-12-18 桌面平台、WebDAV 同步、EPUB 呈现与系统查词验收](../tasks/reader-feature-backlog-archive-20261218.md)
- [2026-12-15 收听与远程阅读完成后的快照](roadmap-archive-20261215-4efadc5a.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md) · [CBZ 性能对照](validation/remote-cbz-performance-20261215.json)
- [2026-12-15 roadmap 快照](roadmap-archive-20261215.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215.md)
- [2026-12-09 roadmap 快照](roadmap-archive-20261209.md) · [任务清单](../tasks/reader-feature-backlog-archive-20261209.md)
