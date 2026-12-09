# Fbooks roadmap

更新：2026-12-09。本文维护阶段方向和跨阶段依赖；具体任务、验收细节及执行状态
统一维护在[阅读器剩余清单](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 阶段目标 | 关键依赖 | 执行入口 |
| --- | --- | --- | --- |
| P1 | 收敛真实开书、持续阅读与重开体验 | 功能验收已结束，先约定端到端指标，再按瓶颈优化 | [性能任务](../tasks/reader-feature-backlog.md#p1性能与发布体验收敛) |
| P2 | 内容更新后批注可靠可用，原始证据可恢复 | 先安全状态与版本保护，再迁移和位置互通 | [版本与批注任务](../tasks/reader-feature-backlog.md#书籍版本管理与批注安全迁移) |
| P3 | 扩大可用服务、书源与输入范围 | 先可读闭环，再扩展协议及同步；保留选型条件 | [来源与格式任务](../tasks/reader-feature-backlog.md#p3服务书源及格式扩展) |
| P4 | 补环境相关能力及长期扩展 | 环境、样本或方案明确后再启动，竖排仍排最后 | [延期任务](../tasks/reader-feature-backlog.md#p4待环境与长期延期) |

优先级用于下一轮选题；原有“仅规划”“先讨论”“待环境”和延期条件继续有效。

## 关键阶段与依赖

### 性能与发布体验收敛

下一步建议先建立用户可感知的阅读体验基线，再确定优化项。已有首期转换和帧预算
继续作为回归依据；完整开书体验的测量口径、目标及结束条件由[性能任务](../tasks/reader-feature-backlog.md#p1性能与发布体验收敛)维护。

### 书籍版本管理与批注安全迁移

先保护原始数据，再提升内容更新后的批注可用性。这是未来内容变更与位置同步的
基础，具体方案与验收见[版本与批注任务](../tasks/reader-feature-backlog.md#书籍版本管理与批注安全迁移)。

### Kavita 服务器接入

先连接与内容获取，再页面流和双向进度同步；实现形式在实施前讨论。进度同步
依赖可靠的位置与内容身份映射，详见[Kavita 任务](../tasks/reader-feature-backlog.md#kavita-服务器接入)。

### 格式扩展

先决定转换执行及分发方案，再接正式可读闭环。Mansou 后续管理、外部插件
和 Audiobookshelf 扩展也按各自条件选题，统一见[服务与格式任务](../tasks/reader-feature-backlog.md#p3服务书源及格式扩展)。

### 远程文件来源

保持 P3，排在当前 P1 性能和 P2 数据安全工作之后；协议内优先 SMB 2/3，随后评估
HTTPS WebDAV，补充无需部署书库服务的 NAS／文件共享取书场景。先做只读目录浏览、
下载及本地离线阅读，复用托管导入与阅读器；具体选型、范围及验收见
[远程文件任务](../tasks/reader-feature-backlog.md#远程文件来源)。

SFTP 保留 P4 条件性评估，FTP／FTPS 暂缓；远程直接阅读及同步另行评审，
启动条件见[远程协议延期项](../tasks/reader-feature-backlog.md#远程协议与直接阅读)。

## 最近完成的里程碑

上一轮已授权的转换、阅读功能和原生验收范围完成，C 组 14 项已收尾；该次验收
快照的完整静态检查及 5554 项测试通过，见[交付审计](validation/checklist-final-scope-audit-20261209.json)。
两条计时首击异常按用户确认保留为未定因记录，复发时接续定位，见[验收结论](validation/text-input-user-accepted-closure-20261209.json)。
产品能力与支持边界见 [README](../README.md) 和[架构](architecture.md)。

## 历史记录

- [整理前 roadmap](roadmap-archive-20261209.md)
- [整理前任务清单](../tasks/reader-feature-backlog-archive-20261209.md)

历史过程和验收证据保留在归档及专项文档中，当前任务进度统一回写执行清单。
