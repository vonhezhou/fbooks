# 批注迁移与恢复验收

ANN-05 在 ANN-01～04 的实现上核对恢复约束，不改变版本保留、迁移或默认阅读策略。
原注释内容和原证明保持独立；自动迁移只接受唯一且未修改的严格范围，修改和歧义
需要确认。CFI 仍须经过原件强摘要和严格引文核验。

## 已有覆盖与新增检查

| 边界 | 验证入口 | 结论范围 |
| --- | --- | --- |
| 新增前言、段内增删、选文修改、重复文字、段落重排、空白及 UTF-16 | [差异规则](../test/domain/reading/content_difference_test.dart) | 受控正文规则，不外推真实书籍恢复率 |
| 事务取消、过期预览、修改后提交、整批撤销、撤销后重分析 | [真实迁移存储](../test/data/persistence/annotation_difference_migration_test.dart) | 真实 TXT／EPUB 和 SQLite，无部分绑定 |
| 原件准备／清理中断、版本切换与进度保护 | [版本存储](../test/data/persistence/publication_versions_test.dart) | 固定输入、代次保护、原始证据保留 |
| 含书／不含书备份恢复后绑定、撤销时间、操作依据及版本状态 | [真实迁移存储](../test/data/persistence/annotation_difference_migration_test.dart) | 新数据库连接读取；不含书恢复不补造原件 |
| 独立连接持有读快照、竞争提交和旧计划 | [恢复契约](../test/data/persistence/annotation_migration_recovery_test.dart) | 提交被锁拒绝时回滚；释放竞争后新计划完整提交；旧计划失效 |
| 写入绑定后操作日志遭数据库拒绝 | [恢复契约](../test/data/persistence/annotation_migration_recovery_test.dart) | 整批回滚、原记录不变；解除受控故障后可提交 |
| 跨章迁移 CFI 的备份、路径重建和缓存重建 | [恢复契约](../test/data/persistence/annotation_migration_recovery_test.dart) | 每段严格引文、CFI 与来源摘要保持；[独立进程探针](../test/support/annotation_migration_restart_probe.dart)另读恢复库并重建缓存 |
| 预览、对照、确认／撤销和手动选择入口 | [差异页面](../test/features/library/presentation/annotation_differences_page_test.dart)、[手动确认](../test/features/reader/presentation/annotation_migration_dialog_test.dart) | 三尺寸 Widget 检查，不代替人工操作验收 |

SQLite 读连接阻止写事务提交属于真实竞争错误，调用方收到 `SQLITE_BUSY`；本轮
验收要求失败不留下绑定或操作日志。验证不采用重试、增大等待时间或跳过失败。
操作日志故障通过受控 SQLite trigger 注入，只证明事务的原子回滚；不把约束拒绝
描述成已测试磁盘满、设备掉电或文件系统损坏。

500 条批注的受控样本沿用既有规则：300 自动恢复、200 待确认、0 误挂，并记录
分析／提交耗时及 10ms 间隔采样 RSS。每轮测量输出到独立临时目录，避免覆盖历史
数据；进程 RSS 含测试运行时开销，采样峰值不等于操作系统记录的进程全生命周期峰值。

## 剩余验收

ANN-03 两端原生关键闭环已有[历史证据](validation/annotation-differences-20261210.json)。
ANN-04 的新 CFI 入口已在两端真机通过预览、取消、错误提示、确认跳章及冷恢复。
ANN-05 仍需补平板／桌面的人工预览、对照、确认／撤销、原文跳转和旧版查看，
并区分主机新进程读取与完整产品进程关闭／重启。尚未完成的范围继续留在清单。

本轮静态分析与 5812 项全量测试通过，独立子进程另通过 1 项恢复读取检查。
500 条样本为 300 自动恢复、200 待确认、0 无法定位、0 误挂；分析 930ms、提交 503ms，
仅代表本轮主机受控样本。完整记录见[恢复验收](validation/annotation-migration-recovery-20261211.json)。
经验评估：恢复契约与测试入口在本文集中说明；暂无需新增技能或通用规则。
