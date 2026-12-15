# Fbooks roadmap

更新：2026-12-15。具体任务、启动条件及验收要求见[阅读器剩余清单](../tasks/reader-feature-backlog.md)。
当前没有可直接启动的 P3 任务。P4 按环境和需求选题，保留各项暂缓和先讨论的约束。

## 阶段顺序

| 优先级 | 方向 | 启动条件 |
| --- | --- | --- |
| P3 | [Audiobookshelf 服务端播放会话](../tasks/reader-feature-backlog.md#p3服务书源及格式扩展) | 暂缓，恢复前明确收听历史上报与离线恢复策略 |
| P4 | [设备、平台及文件提供方](../tasks/reader-feature-backlog.md#设备平台及文件提供方) | 按可用设备补验电池供电、省电模式、真实中断、文件交接及桌面平台 |
| P4 | [远程协议与直接阅读](../tasks/reader-feature-backlog.md#远程协议与直接阅读) | 有明确服务需求后评估协议、缓存和恢复策略 |
| P4 | [产品能力与复杂呈现](../tasks/reader-feature-backlog.md#产品能力与复杂呈现) | 先明确方案或兼容样本，CJK 竖排保留最后优先级 |

## 跨阶段依赖

- 远程直接阅读与远端写入分开评估。跨设备同步统一由 LATER-02 规划，先确定后端、
  内容版本与位置映射，再约定冲突、删除传播和离线恢复规则。
- Kavita 是否抽离为插件留待评估。有声书专用 NAS 连接、按轨下载与缓存、版本关联
  仍属后续范围，尚未排期。
- RTF／DOCX／ODT 已取消，CBR／CBT／CB7 暂缓。仅在有新需求时重新评估。

<a id="书籍版本管理与批注安全迁移"></a>
<a id="kavita-服务器接入"></a>

## 历史记录

- [2026-12-15 roadmap 快照](roadmap-archive-20261215.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215.md)
- [2026-12-09 roadmap 快照](roadmap-archive-20261209.md) · [任务清单](../tasks/reader-feature-backlog-archive-20261209.md)
