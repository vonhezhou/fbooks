# 2026-12-15 阅读与收听功能完成后的计划快照

> 来源为提交 `4efadc5a`。当前计划见 [roadmap.md](roadmap.md)。
> 整理前原文（Git `ff17adf5` 中同名文件的归档正文）SHA-256 为 `09a334b3bc2a5141410237eb61c53edb90b649857fdeebd596995e3ff775e6ed`。
>
> 本版仅整理锚点与链接。分隔线后正文的 SHA-256 为 `a6d16ab5fef29bf859ca6f9ce02e0c778718297831ba05e089f3210c60b710f9`。

---

# Fbooks roadmap

更新：2026-12-15。具体任务、启动条件及验收要求见[阅读器剩余清单](../tasks/reader-feature-backlog.md)。
P3 的 ABS-01 已完成离线收听会话接入。P4 按环境和需求选题，保留各项暂缓和先讨论的约束。

## 阶段顺序

| 优先级 | 方向 | 启动条件 |
| --- | --- | --- |
| P3 | [Audiobookshelf 收听历史](architecture.md#audiobookshelf-离线收听会话) | 已完成，按服务器选择开启。实时播放状态不在本期范围 |
| P4 | [设备、平台及文件提供方](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md#设备平台及文件提供方) | 按可用设备补验电池供电、省电模式、真实中断、文件交接及桌面平台 |
| P4 | [SMB 与 WebDAV 直接阅读](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md#smb-与-webdav-直接阅读) | CBZ 已完成[按页读取与转下载验收](validation/remote-cbz-20261215.json)。EPUB 初评后保留完整下载 |
| P4 | [产品能力与复杂呈现](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md#产品能力与复杂呈现) | 先明确方案或兼容样本，CJK 竖排保留最后优先级 |

## 跨阶段依赖

- 不接入 SFTP、FTPS、FTP。SMB 与 WebDAV 保持只读，保留完整下载入口。
- 远端写入需单独评审。跨设备同步统一由 LATER-02 规划，先确定后端、
  内容版本与位置映射，再约定冲突、删除传播和离线恢复规则。
- Kavita 是否抽离为插件留待评估。有声书专用 NAS 连接、按轨下载与缓存、版本关联
  仍属后续范围，尚未排期。
- RTF／DOCX／ODT 已取消，CBR／CBT／CB7 暂缓。仅在有新需求时重新评估。

## 历史记录

- [2026-12-15 roadmap 快照](roadmap-archive-20261215.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215.md)
- [2026-12-09 roadmap 快照](roadmap-archive-20261209.md) · [任务清单](../tasks/reader-feature-backlog-archive-20261209.md)
