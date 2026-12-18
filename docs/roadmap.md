# Fbooks roadmap

更新于 2026-12-18。P1 等待实机条件，P2 已在 Linux 和 Windows x64 验证基础阅读、续读、含书备份恢复与虚拟音频。
Windows 浏览器直连收书和硬件出声因缺少环境暂缓。P3 本期验收已完成。各阶段保留原优先级，按可用环境推进。
具体任务、启动条件和验收要求统一维护在[阅读器剩余清单](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 方向 | 选择依据 |
| --- | --- | --- |
| P1 | [播放可靠性](../tasks/reader-feature-backlog.md#p1-播放可靠性) | 优先验证长时间锁屏和真实中断，降低播放意外停止或进度丢失的风险 |
| P2 | [文件交接与桌面兼容](../tasks/reader-feature-backlog.md#p2-文件交接与桌面兼容) | Ubuntu 已验 deb 和文件关联，Windows 已验便携包、安装及文件关联、原生窗口与拖放、系统字体选择、播放器控件、WebDAV 下载后离线续读及 NAT 映射收书。两平台待补局域网浏览器直连收书和硬件出声，另待验第三方文档提供方 |
| P3 | [按样本或方案评估](../tasks/reader-feature-backlog.md#p3-按样本或方案评估) | 已完成本期 EPUB 样本和 iOS、macOS 系统离线查词验收，暂不接入在线翻译 |
| P4 | [长期规划](../tasks/reader-feature-backlog.md#p4-长期规划) | 固定版式可预览单行或分组正文、单图、受限内联 SVG、图文页、封面和带悬挂缩进的多栏页。支持 2 至 16 张静态 PNG 的叠图单页。仅符合条件的整页单张位图可在横屏手动切换双页。WebDAV 手动同步覆盖本地 EPUB、TXT、PDF 和 CBZ 的同版本进度和书签位置，进度可按书开启自动同步。EPUB 和 TXT 还可手动合并高亮。明确声明竖排的章节可手动预览，预览默认连续滚动，支持可见区域跨列选取，切换分页后可选取同章相邻两页的文字。正文默认横排。完整竖排阅读模式暂缓 |
| P4 | [线上朗读与当前书籍问答](../tasks/reader-feature-backlog.md#p4-长期规划) | 通过同级项目 `../tts_flow` 接入线上 TTS，优先支持 Edge TTS（`edge_tts`）。通过 LLM API 根据当前书籍正文回答问题并引用原文，同时评估平台自带的 AI API，优先评估 iOS 的 Foundation Models |

## 跨阶段依赖

- 不接入 SFTP、FTPS、FTP。SMB 与 WebDAV 文件来源保持只读，保留完整下载入口。
  EPUB 保持完整下载。若重启按章读取评估，先验证拆分全书正文预处理对导航和定位的影响。
- LATER-02 在独立 HTTPS WebDAV 目录手动同步同一原件的阅读进度与书签位置，支持主动保存一组连接。
  [同步流程](architecture.md#独立-webdav-目录的阅读进度书签与高亮同步)支持手动恢复损坏的本机同步记录。
  位置不同时需明确选择，远端缺失时停止恢复。
  EPUB 已在 Mac 与 Redmi 真机上验证双向冲突选择、冷启动定位和断开同步通道后续读。
  两端默认信任链验收通过。TXT、PDF 和 CBZ 已在 Mac 通过公网往返。PDF 有选区时停止，
  CBZ 核对页序和指纹，远程直读不参与。
  [手动合并书签](architecture.md#手动合并书签)保留本机名称，不传播删除。
  EPUB 和 TXT 可[手动合并高亮](architecture.md#手动合并高亮)，仅同步范围和颜色，
  冲突时手动选色，笔记和摘录留在本机。Mac 与 Redmi 已验证 EPUB 书签和高亮的
  [双向合并与冷启动复查](../tasks/reader-feature-backlog.md#历史记录)。
  [自动进度同步](architecture.md#按书自动同步进度)默认关闭。打开时检查，关闭窗格后按需上传，
  冲突由用户选择。Mac 与 Redmi 已验证同一 EPUB 在不同分页下的双向自动续读和冲突保护。
  书签和高亮保持手动。[WebDAV 手动加密备份](architecture.md#webdav-手动加密备份)
  使用独立目录和口令，包含私人笔记及摘录，不含书籍原件。按编号下载，解密校验后预览并确认合并。
- LATER-04 暂不接入[逐词定位的多图页](epub-rendering-profile.md#固定版式与竖排评估)。
  替换字体可能造成词框重叠，手机横屏整页显示时容易误选。保留可重排正文。
- Kavita 是否抽离为插件留待评估。有声书专用 NAS 连接、按轨下载与缓存、版本关联
  仍属后续范围，尚未排期。
- RTF／DOCX／ODT 已取消，CBR／CBT／CB7 暂缓。仅在有新需求时重新评估。

<a id="书籍版本管理与批注安全迁移"></a>
<a id="kavita-服务器接入"></a>

## 历史记录

- [2026-12-15 收听与远程阅读完成后的快照](roadmap-archive-20261215-4efadc5a.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md) · [CBZ 性能对照](validation/remote-cbz-performance-20261215.json)
- [2026-12-15 roadmap 快照](roadmap-archive-20261215.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215.md)
- [2026-12-09 roadmap 快照](roadmap-archive-20261209.md) · [任务清单](../tasks/reader-feature-backlog-archive-20261209.md)
