# Fbooks roadmap

更新于 2026-12-15。P1、P2 暂缺验证环境，保留原优先级。当前按 P3、P4 的顺序推进，设备具备后补验。
具体任务、启动条件和验收要求统一维护在[阅读器剩余清单](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 方向 | 选择依据 |
| --- | --- | --- |
| P1 | [播放可靠性](../tasks/reader-feature-backlog.md#p1-播放可靠性) | 优先验证长时间锁屏和真实中断，降低播放意外停止或进度丢失的风险 |
| P2 | [文件交接与桌面兼容](../tasks/reader-feature-backlog.md#p2-文件交接与桌面兼容) | 有对应的文件提供方或系统环境时补验跨平台行为 |
| P3 | [按样本或方案评估](../tasks/reader-feature-backlog.md#p3-按样本或方案评估) | 按兼容样本控制呈现范围，查词限本机系统词典，暂不接入在线翻译 |
| P4 | [长期规划](../tasks/reader-feature-backlog.md#p4-长期规划) | 先验证固定版式的单页样本，再明确同步边界。AI 暂缓，CJK 竖排仍放最后 |

## 跨阶段依赖

- 不接入 SFTP、FTPS、FTP。SMB 与 WebDAV 保持只读，保留完整下载入口。
  EPUB 保持完整下载。若重启按章读取评估，先验证拆分全书正文预处理对导航和定位的影响。
- 远端写入需单独评审。跨设备同步统一由 LATER-02 规划，先确定后端、
  内容版本与位置映射，再约定冲突、删除传播和离线恢复规则。
- Kavita 是否抽离为插件留待评估。有声书专用 NAS 连接、按轨下载与缓存、版本关联
  仍属后续范围，尚未排期。
- RTF／DOCX／ODT 已取消，CBR／CBT／CB7 暂缓。仅在有新需求时重新评估。

<a id="书籍版本管理与批注安全迁移"></a>
<a id="kavita-服务器接入"></a>

## 历史记录

- [2026-12-15 收听与远程阅读完成后的快照](roadmap-archive-20261215-4efadc5a.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215-4efadc5a.md) · [CBZ 性能对照](validation/remote-cbz-performance-20261215.json)
- [2026-12-15 roadmap 快照](roadmap-archive-20261215.md) · [任务与验收索引](../tasks/reader-feature-backlog-archive-20261215.md)
- [2026-12-09 roadmap 快照](roadmap-archive-20261209.md) · [任务清单](../tasks/reader-feature-backlog-archive-20261209.md)
