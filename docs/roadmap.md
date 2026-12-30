# Fbooks roadmap

更新于 2026-12-30。具体验收步骤和环境要求见[阅读器剩余任务](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 方向 | 交付状态与剩余条件 |
| --- | --- | --- |
| P1 | [阅读排版与双引擎](../tasks/reader-feature-backlog.md#p1-阅读排版与双引擎) | EPUB 与可重排 KF8 已支持按章选择、整书原版阅读与位置接续。[收尾验收](validation/epub-cross-engine-position-20261220.md#2026-12-30-双引擎收尾验收)与硬件补验分开记录 |
| P2 | [线上朗读](../tasks/reader-feature-backlog.md#p2-线上朗读) | 验证真机网络切换、音频中断和后台续播，分发前核实许可 |
| P3 | [当前书籍问答](../tasks/reader-feature-backlog.md#p3-当前书籍问答) | 实现当前书籍内的检索、回答与引用跳转，验证切书隔离及端侧模型不可用时的处理 |

EPUB 与可重排 KF8 的标准阅读聚焦常用 CSS、文字分页和图文音视频混排。自动模式按
[章节重排后的可读性](epub-rendering-profile.md#按章选择引擎的目标)选择引擎。两种格式均不支持执行书籍 JavaScript。

## 等待环境

按[环境清单](../tasks/reader-feature-backlog.md#等待环境)优先验证物理耳机和来电中断恢复。
Windows、Linux 的浏览器收书与硬件出声，以及第三方文件交接可分项补验。

EPUB 和可重排 KF8 的标准阅读已支持段内图片、左右浮动环绕和正文音视频。
Windows 和 Linux 的 [EPUB 原版阅读页](validation/desktop-original-20261224.md#2026-12-25-正式阅读页交互补验)已通过自动拖选、高亮保存与重开、跨章链接、菜单分页和窗口缩放验证。
两端还通过了 [KF8 整书跳转、两种格式高亮重开、跨引擎位置接续与失败恢复](validation/desktop-original-20261224.md#2026-12-30-双引擎工作区验收)。
仍需用实体鼠标复验，并检查跨显示器缩放和标准阅读页的音画同步。
书内音视频已通过[静音播放验证](validation/flow-inline-media-20261224.md)，硬件出声和音画同步待人工复验。

## 范围与暂缓事项

- 未加密、可重排的 KF8／AZW3 已在 iOS、Android、macOS 和 [Windows、Linux](validation/desktop-original-20261224.md) 接入[整书原版阅读](architecture.md#epub-双引擎规划)，默认标准阅读。[早期双端真机验收](validation/kf8-original-preview-20261223.md#双端真机验收)仅覆盖单章。后续[移动双端跨章与冷启动](validation/epub-cross-engine-position-20261220.md#2026-12-29-epub-与-kf8-真机重开)已通过。传统 MOBI／KF7 和本地 HTML 仍只用标准阅读。
- 系统离线朗读保持默认。Edge 须手动启用，重启后恢复离线。端侧问答不可用时不得自动转发到云端。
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
