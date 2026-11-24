# EPUB 移动 Release 模式观测

2026-11-23，独立开发签名宿主，公开《白鲸》144 章、998537 规范字符，最长章
索引 59、36915 字。[完整证据](validation/epub-mobile-release-20261123.json)保存实际
构建模式、PID、源码摘要与每轮数据。此处只记录观测，不设定或宣称性能达标。

## iPhone 12 / iOS 27.2.1

Release 模式共六个真实进程：2117 首转，2120～2124 缓存重开。首轮无 head，
后五轮读取同一已发布缓存、禁止重写，正式预检与最长章语义布局均通过；旧书签
有效，原件不变，无框架错误或字体警告。

| 指标 | 首轮 | 五次缓存重开中位数 | 缓存重开最小～最大 |
| --- | ---: | ---: | ---: |
| 准备／读缓存 ms | 12357 | 770 | 752～796 |
| 正式全文预检与打开 ms | 1175 | 1277 | 1233～1293 |
| 最长章准备与布局 ms | 1388 | 1450 | 1392～1471 |
| 进程峰值 RSS B | 307691520 | 304693248 | 299909120～305774592 |

只有一次无缓存转换，五次重开不代表五次冷转换；各阶段独立计时，不能把布局值
当作整个冷启动。RSS 包括引擎、解析 worker 和资源，不等于单书净内存。
二十次程序跳转的帧等待另见证据，不等于真实手势或 GPU 光栅时间。真实触摸与
进度恢复由[Profile 专项](epub-mobile-touch-validation.md)单独覆盖。

## Android 16

用户重接 USB 后，最小 shell 恢复，确认停止独立包，再以新的 usb-recovered
隔离目录记录一次首转与五次缓存新进程。六份报告均为 Release，全部通过，
原件不变、无框架错误或转换警告。APK 身份与不可调试标记经 aapt 核对。

| 指标 | 首轮 | 五次缓存重开中位数 | 缓存重开最小～最大 |
| --- | ---: | ---: | ---: |
| 准备／读缓存 ms | 14585 | 853 | 836～899 |
| 正式全文预检与打开 ms | 3355 | 1477 | 1432～1594 |
| 最长章准备与布局 ms | 4291 | 1584 | 1561～1603 |
| 进程峰值 RSS B | 440311808 | 456810496 | 455192576～459194368 |

前轮 USB get-state 为 device，但 shell echo、pidof 与 logcat 均无响应，每设备
reconnect 后 offline。重接后取回 PID 11349 的 passed 报告，prepareMs 为 541521，
覆盖设备／USB 无响应期间；完整保留为受中断观测，不混入连续分布。旧目录与
缓存没有删除。断线期间的 force-stop 失败，重连后已确认成功停止。正式书库与
工程未修改。旧端口转发随断线消失，主机 forward --list 确认无残留映射。

此前独立宿主／驱动问题均保留日志：manifest 硬编码 debuggable 被 lint 拒绝；
改为可调试构建类型后，Flutter 插件选择 Debug，这份产物未部署也不计入 Release。
最终恢复不可调试 Release，通过原生 APK 检查身份后安装。报告改为仅绑定
127.0.0.1:18766，ADB 临时转发读取白名单 report-first.json、report-reopen.json
与 failure.txt；其他路径／方法返回 404，不开放写入或书库访问。正常读取、
非法路径与 POST 返回 404 的契约均通过。首次绑定缺少独立宿主的 INTERNET 声明而失败，补齐
后构建通过；该声明及其他调整仅存在仓库外验收宿主。

## 复现与限制

[探针](../tool/probe_epub_native_corpus.dart)使用
`--dart-define=FBOOKS_RELEASE_BENCHMARK=true`，隔离目录
`epub-<sample>-release-20261123`；以 --release 构建，报告 buildMode 必须为 release。
Android 本轮额外传 `--dart-define=FBOOKS_BENCHMARK_RUN=usb-recovered`，生成独立
`epub-moby-release-usb-recovered-20261123`，保留被中断的旧目录。
一次安装连续启动六次，按实际 PID 排除旧报告；第一轮无 head，随后五轮有 head。
iOS 读取开发签名验收容器，Android 使用上述回环报告端口，不为 run-as 改成 Debug。
宿主须有 INTERNET 声明；结束停止独立包并移除本轮端口转发。

尚无既定首转耗时、峰值内存或帧时间验收阈值，也未覆盖多设备、持续热负载和
商店分发签名配置。因此 A6 性能验收仍保留，不能仅因 Release 构建成功而勾完。

## 2026-11-24：分章新路径的 Release 观测准备

上面的 Moby-Dick 数值保留为旧整书阶段历史，不用旧探针代替当前分章路径。
当前[本地分章探针](../tool/probe_epub_local_sample.dart)已经准备好两端独立
Release 包，iOS 开发签名验证通过，Android aapt 确认不可调试。
[准备证据](validation/epub-chapter-release-preparation-20261124.json)记录静态分析、
全量 4308 项、6 项报告／身份定向检查及 Android 模拟器实际 Release 功能冒烟。
模拟器完成一次首转和一个缓存新进程，中文长篇正文、原件摘要和保存／入口
locator 逐字段一致；这些结果不是硬件性能数据。

启动参数为 `FBOOKS_LOCAL_RELEASE_BENCHMARK=true`、
`FBOOKS_LOCAL_CONTROLLED_SCROLL=true`、
`FBOOKS_LOCAL_PROBE_RUN=file-input-release-20261124`，并明确固定本地样本摘要。
Release 模式和程序滚动在运行时断言；基准模式记录滚动后的结构化状态即可
继续，不要求截图回执或手动滑动，未开启此参数的已有协议保持原样。

[只读报告通道](../tool/epub_probe_reports.dart)只监听 Android 的
`127.0.0.1:18766`，GET 白名单仍为两份报告和 `failure.txt`；缺失文件、其他
路径、写入方法及符号链接返回 404。身份验证和隔离目录先于绑定，主机仅在
本轮 ADB 动态转发读取，结束移除该映射。没有向网络公开书库或增加产品权限。

下一步在同一授权中文隔离样本上，各做一次首转与五个缓存新进程，校验
实际 Release 模式、原件不变、无回退和精确恢复。当前两端设备需解锁，尚未
开始这批真机观测；独立包和驱动已准备。Release 耗时与峰值观测依赖实际
CPU、存储及内存环境，模拟器只承担功能验证。`prepareMs` 不含资产解包，不是
从点击图标到可读的端到端时间；RSS 含探针、Flutter、原生和布局，不是净正文
内存。尚无发布阈值，不将准备完成或功能冒烟算作性能达标。
