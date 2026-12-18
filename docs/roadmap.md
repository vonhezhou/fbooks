# Fbooks roadmap

更新于 2026-12-18。下一步优先评估线上朗读。设备验收按环境恢复，不阻塞功能评估。
具体测试条件见[阅读器剩余任务](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 方向 | 首个交付结果 |
| --- | --- | --- |
| P1 | [线上朗读](../tasks/reader-feature-backlog.md#p1-线上朗读) | 复用现有朗读分段和定位，验证能否通过 `../tts_flow` 使用 Edge TTS，断网后保留位置并可切回离线朗读 |
| P2 | [当前书籍问答](../tasks/reader-feature-backlog.md#p2-当前书籍问答) | 验证回答能引用当前书籍并返回原文，评估可配置的 LLM API 和 iOS 端侧模型 |
| P3 | [EPUB 完整呈现](../tasks/reader-feature-backlog.md#p3-epub-完整呈现) | 有新样本时评估固定版式，阅读行为确认后再评估完整竖排模式 |

## 等待环境

[补验顺序](../tasks/reader-feature-backlog.md#等待环境)按播放中断或进度丢失的风险排列。
条件具备时优先恢复手机电池供电长测和真实中断测试。桌面收书、硬件出声和第三方文件交接可分别补验。

<a id="跨阶段依赖"></a>

## 范围与暂缓事项

- 不接入 SFTP、FTPS、FTP。桌面端暂未开放 SMB 入口。SMB 与 WebDAV 文件来源保持只读，保留完整下载入口。
  EPUB 保持完整下载。若重启按章读取评估，先验证拆分全书正文预处理对导航和定位的影响。
- 查词只使用系统离线词典，暂不接入在线翻译。线上朗读和书籍问答均需用户明确启用。
- Kavita 是否抽离为插件留待评估。有声书专用 NAS 连接、按轨下载与缓存、版本关联
  仍属后续范围，尚未排期。
- RTF／DOCX／ODT 已取消，CBR／CBT／CB7 暂缓。仅在有新需求时重新评估。

<a id="书籍版本管理与批注安全迁移"></a>
<a id="kavita-服务器接入"></a>

## 历史记录

- [2026-12-18 桌面平台、WebDAV 同步、EPUB 呈现与系统查词验收](../tasks/reader-feature-backlog-archive-20261218.md)
- [2026-12-15 收听与远程阅读完成后的快照](roadmap-archive-20261215-4efadc5a.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md) · [CBZ 性能对照](validation/remote-cbz-performance-20261215.json)
- [2026-12-15 roadmap 快照](roadmap-archive-20261215.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215.md)
- [2026-12-09 roadmap 快照](roadmap-archive-20261209.md) · [任务清单](../tasks/reader-feature-backlog-archive-20261209.md)
