# 2026-12-15 整理前历史快照

> 本文保留整理前的完整记录，旧优先级和执行状态仅供追溯。
> 当前入口：[roadmap.md](roadmap.md)。
> 整理前原文（Git `ff17adf5` 中同名文件的归档正文）SHA-256：`be9965e716e67e71879107309e5968f6155bdc84dd7a3db03ef8e088196511f4`。
>
> 本版仅整理锚点与链接。分隔线后正文的 SHA-256 为 `6a8370e9dae6514030692b36c84b3a73cbc0c2e34a3b7574bf0c597ee3ef6654`。

---

# Fbooks roadmap

更新：2026-12-14。本文维护阶段方向和跨阶段依赖；具体任务、验收细节及执行状态
统一维护在[阅读器剩余清单](../tasks/reader-feature-backlog.md)。

## 阶段顺序

| 优先级 | 阶段目标 | 关键依赖 | 执行入口 |
| --- | --- | --- | --- |
| 已完成 P1 | 收敛真实开书、持续阅读与重开体验 | 本轮约定范围完成，保留全部历史失败及边界 | [性能归档](validation/reader-performance-final-v8-20261210.json) |
| 已完成 P2 | 内容更新后批注可靠可用，原始证据可恢复 | 先安全状态与版本保护，再迁移和位置互通 | [迁移恢复验收](annotation-migration-recovery.md) |
| P3 | 扩大可用服务、书源与输入范围 | 先可读闭环，再扩展协议及同步；保留选型条件 | [来源与格式任务](../tasks/reader-feature-backlog-archive-20261215.md#p3服务书源及格式扩展) |
| P4 | 补环境相关能力及长期扩展 | 环境、样本或方案明确后再启动，竖排仍排最后 | [延期任务](../tasks/reader-feature-backlog-archive-20261215.md#p4待环境与长期延期) |

优先级用于下一轮选题；原有“仅规划”“先讨论”“待环境”和延期条件继续有效。

## 关键阶段与依赖

### 性能与发布体验收敛

两端四类 EPUB 的端到端开书、内存与持续阅读基线已采集，见[验收记录](validation/reader-experience-baseline-20261210.json)。
PERF-02 已按约定范围完成[最终验收](validation/reader-performance-final-v8-20261210.json)：两端四类开书、300 次持续翻页、采样内存及插图视觉对照通过；历史失败与未覆盖范围保留。
已有首期转换和帧预算继续作为回归依据。
本轮已确认的目标、验证范围及结束条件见[最终记录](validation/reader-performance-final-v8-20261210.json)。

### 书籍版本管理与批注安全迁移

ANN-01 的[锚点证明与三态解析](annotation-resolution.md)及 schema 15 已完成，[验收](validation/annotation-resolution-20261210.json)覆盖两端真机与持久化回归。ANN-02 的[版本保留与迁移模型](publication-versions.md)已完成，[验收](validation/publication-versions-20261210.json)覆盖双端关键闭环及 5723 项全量测试；ANN-03 的自动差异映射与批量迁移也已完成，主机与双端关键闭环通过，见[验收记录](validation/annotation-differences-20261210.json)。ANN-04 的[EPUB CFI 文本互通](epub-cfi.md)也已完成双端原生预览、确认跳章及冷恢复验收，保留旧 locator、版本身份与严格引文校验；ANN-05 已补齐存储竞争、事务回滚、备份／新进程恢复及平板模拟器／桌面原生关键流程，平台限制和历史观察见[恢复验收](annotation-migration-recovery.md)。这是未来内容变更与位置同步的
基础，具体方案与验收见[迁移恢复验收](annotation-migration-recovery.md)。

### Kavita 服务器接入

已确认先做[内置 Kavita 来源](kavita-source.md)，插件系统形成后再评估抽离。
连接与内容发现已完成[首期验收](validation/kavita-discovery-20261211.json)，
原件获取及受控 CBZ 页流已完成[页流验收](validation/kavita-page-stream-20261211.json)，
手动双向进度同步已完成[同步验收](validation/kavita-progress-sync-20261211.json)，
iPhone 12 与平板模拟器已完成[关键原生流程](validation/kavita-mobile-native-20261211.json)，
[Redmi 真机关键流程](validation/kavita-android-native-20261212.json)也已完成，分层验收收尾。
进度同步依赖可靠的位置与内容身份映射，支持范围、并发窗口及初始未定因诊断见
[来源设计](kavita-source.md)与上述记录。

### Mansou 书源账号与设置

服务端敏感存储加密已于 2026-12-13 [部署并验证](validation/mansou-storage-encryption-deployed-20261213.json)，
客户端已实现源账号、Cookie、动态设置及交互回调，完整 5941 项测试与隔离真实契约通过，
见[本轮验收](validation/mansou-source-accounts-20261213.json)。iPhone／iPad 模拟器关键流程通过；
2026-12-14 已补[桌面原生代表验收](validation/mansou-source-accounts-desktop-20261214.json)，
账号、设置、Cookie 宽窄布局及实际状态回读通过，SRC-02 完成；系统截图及额外标签采样限制保留。

### 声明式外部书源插件

已确认首期采用[HTTP/JSON 插件](source-plugins.md)，复杂脚本继续交给 Mansou。
安装、网络权限确认、独立凭据、目录／搜索、详情和 EPUB／CBZ／PDF／TXT 下载已实现，
schema 18 显式迁移、备份隔离及完整 5964 项测试通过；[手机／平板模拟器及桌面代表原生验收](validation/source-plugins-20261214.json)完成，
包含关闭服务后的新进程本地精确续读，SRC-03 首期收尾。脚本、原件历史修复与未覆盖范围见协议和验收记录。

### 格式扩展

2026-12-14 用户决定不加入 RTF／DOCX／ODT：低频需求不足以承担独立服务部署
或额外跨端解析维护成本。FMT-01 评估结束，FMT-02 已取消，新增原型与接入改动已撤销；
不开放对应入口、不部署转换服务。历史 calibre 研究仅保留参考，不自动重启该方向。
漫画容器已完成[本机路线的源码与基础探针评估](comic-container-evaluation.md)：
CBT 可复用现有 Dart 库。CBR 已在 macOS 和双端模拟器完成本机读取探针，
旧 RAR 存储成员损坏漏检，原生内存仍需独立限额，用户确认 CBR／CBT／CB7 均暂缓。
Mansou 后续管理、外部插件
和 Audiobookshelf 后续扩展按各自条件选题。已接入[手动播放进度同步](validation/audiobookshelf-progress-20261214.json)，并支持[配套电子书按需导入](validation/audiobookshelf-ebook-20261214.json)和双向跳转。两种进度独立，服务端播放会话按用户决定暂缓，见[服务与格式任务](../tasks/reader-feature-backlog-archive-20261215.md#p3服务书源及格式扩展)。

### 远程文件来源

P3 已接入 [SMB 只读共享](smb-client-evaluation.md)和 [HTTPS WebDAV](architecture.md#webdav)。
两者支持目录浏览、按需下载和本地离线阅读，沿用托管导入和缺失修复。
删除或修复本地书籍不会修改远端文件。验收范围见
[远程文件任务](../tasks/reader-feature-backlog-archive-20261215.md#远程文件来源)。

SFTP 保留 P4 条件性评估，FTP／FTPS 暂缓；远程直接阅读及同步另行评审，
启动条件见[远程协议延期项](../tasks/reader-feature-backlog-archive-20261215.md#远程协议与直接阅读)。

## 最近完成的里程碑

上一轮已授权的转换、阅读功能和原生验收范围完成，C 组 14 项已收尾；该次验收
快照的完整静态检查及 5554 项测试通过，见[交付审计](validation/checklist-final-scope-audit-20261209.json)。
两条计时首击异常按用户确认保留为未定因记录，复发时接续定位，见[验收结论](validation/text-input-user-accepted-closure-20261209.json)。
产品能力与支持边界见 [README](../README.md) 和[架构](architecture.md)。

默认封面现可在设置中分别为书籍与有声书选择水墨或彩色，并随备份保留选择。

本地多文件有声书已补明确归书、追加、分别导入与书内音轨整理，系列浏览扩展到普通电子书。
有声书主列表固定系列聚合，普通书籍可切换单本／系列视图并保存选择；聚合保持书籍和进度独立。
有声书专用的 NAS 连接、按轨下载/缓存与版本关联仍在后续范围。

有声书现支持系列浏览、显式专辑/作者归书、音轨排序与真实封面优先，
具体身份、失败恢复和支持边界见[架构说明](architecture.md#有声书元数据与封面层级)。
旧书不自动合并，章节继续复用既有内嵌目录能力；静态分析与 5584 项测试通过，
三尺寸组件交互及真实文件契约范围见[验收记录](validation/audio-series-covers-20261209.json)。

## 历史记录

- [整理前 roadmap](roadmap-archive-20261209.md)
- [整理前任务清单](../tasks/reader-feature-backlog-archive-20261209.md)

历史过程和验收证据保留在归档及专项文档中，当前任务进度统一回写执行清单。
