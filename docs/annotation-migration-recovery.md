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

## 原生与界面验收完成范围

ANN-03 两端手机关键闭环沿用[历史证据](validation/annotation-differences-20261210.json)，
ANN-04 的 CFI 入口另有[双端真机预览、取消、拒绝、跳章及冷恢复](validation/epub-cfi-20261211.json)。
本轮补齐 iPadOS 26.5 平板模拟器和 macOS 独立原生宿主：正式添加版本、
差异对照、未修改批注自动恢复、修改批注待确认、批量撤销、原生选词后手动确认、
手动撤销、旧版正文及原批注跳转通过。两条原记录的引文、笔记、证明和 locator
逐字段保持；两版原件及已撤销历史保留。终止并重新启动原生应用后，新 PID 读取
相同版本和绑定，规范高亮保持。平板横竖屏与桌面 800×600／1280×800 窗口也已检查。

平板按用户授权使用模拟器，未声称物理平板通过。macOS 使用实际 Flutter 原生
窗口帧进行人工视觉检查，并用系统鼠标事件操作；用户授权后系统截图预检仍未生效，
Flutter 无障碍子节点也未暴露，不宣称系统合成器截图或完整无障碍验收通过。
桌面早期缩放后打开阅读器的一次采样未稳定，原因未定，未据此修改产品或声称修复；
新增撤销后缩放的真实导航回归通过，后续宽窗口确认及冷恢复也通过。详细观察、
证据摘要和清理结果见[原生验收](validation/annotation-migration-native-20261211.json)。

本轮静态分析、5813 项全量测试和新增导航测试所在文件的 6 项定向回归通过。
全量后仅修正测试括号 lint，再次通过分析和定向回归；没有产品逻辑变化。
500 条主机受控样本为 300 自动恢复、200 待确认、0 无法定位、0 误挂；
分析 930ms、提交 503ms，完整记录见[恢复验收](validation/annotation-migration-recovery-20261211.json)。
真实掉电、磁盘满和文件系统损坏未验证；原生冷启动不替代这些故障类型。
自建平板模拟器和驱动已清理，独立桌面进程已终止，隔离桌面容器及证据保留本机。

经验评估：已补充稳定帧与报告采样顺序规则，无需新增技能。
