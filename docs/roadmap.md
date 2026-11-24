# Fbooks roadmap

This is the source of truth for product progress and the order of work. Before
starting a new milestone, review this document together with
`docs/architecture.md`; update the checkbox, acceptance criteria, and commit
reference when the milestone is complete.

## Prioritized reader backlog

See the [prioritized reader feature backlog](../tasks/reader-feature-backlog.md)
for outstanding tasks, dependencies, and acceptance criteria. The 2026-11-19
cleanup removes completed entries from that working list; this roadmap and Git
history retain completed capabilities and acceptance evidence.

2026-11-20 用户确认调整架构方向：先定义 Fbooks 内部文档的有限支持边界，
通过输入解析、清洗和归约转换接入阅读器；评估复用 calibre，长期导入范围
以其原生可转换输入格式及限制为参照，不持续扩展阅读器以追求浏览器级兼容。
已有兼容能力及临时 HTML 适配器保留，原工作区方向关键词修复已独立提交。
下一步任务已整理为
支持规范、calibre 复用验证、EPUB 转换闭环、产物生命周期、旧定位兼容、正式
切换和分批格式扩展。用户随后授权按清单自动持续推进 A 组；
[内部文档支持规范 v1](internal-document-profile.md)（A1）已落地，明确结构／样式
矩阵、资源边界、旧定位保护和 A2～A6 验收条件。[calibre 9.18.0 复用验证](calibre-conversion-evaluation.md)
（A2）完成真实 CLI 成功／错误、四阶段和 Plumber API 核对。
[A3 独立原型](epub-conversion-pipeline.md) 已打通真实 EPUB→语义块→现有阅读器，
定向规则与三尺寸明暗交互通过；[A4 编码与发布核心](flow-conversion-artifacts.md)
已实现版本、原件指纹、资源去重、锚点／脚注快照、原子发布与失败／取消恢复。
[A5 兼容预检](flow-reading-compatibility.md) 已完成显式旧键追溯、整书正文及锚点比较、
整批定位校验和不写库的旧身份视图。[A6 受控正式路径](flow-conversion-reading.md)
已接入首次打开的懒转换、存量记录预检、兼容原因和配音委托；通过的书使用
语义树，其余保留旧会话。macOS 三类隔离样本的三尺寸明暗、重排及新进程恢复
通过；Android 16 模拟器另通过约 411 宽度的三类样本明暗、重排与新进程恢复。
移动真机、iOS 原生与大书性能仍待验，不将模拟器或 Widget 结果视为真机发布验收。

2026-11-21 [五本公开 EPUB 回归](epub-corpus-validation.md)通过真实转换、缓存命中、
正式打开与重开；修复分隔线编码与合法 nav token 列表，原件与属性保持不变。
《白鲸》144 章、约 100 万规范字符通过桌面测试；移动大书性能仍待独立验收。

2026-11-22 用户要求先推进无需真机的项目；[原生专项](epub-offline-native-validation.md)
通过 macOS 真实 TTS／配音后端的暂停、完成、错误恢复与新进程恢复，以及 Android 16
模拟器单书首转、缓存重开、最长章布局／滚动、旧书签及 Java／Dart 跨进程文件锁。
Debug 单轮观测不等于 Release／真机性能，系统操作与移动真实播放仍待验。
新格式与既有延期保持原优先级，不因无需真机而提前扩展。

2026-11-21 用户确认新格式支持不着急，当前优先收尾 EPUB 清洗与正式转换阅读：
标准 IDPF 字体混淆已补齐并通过真实 OTF 成对样本及 macOS 字体验收；正文加密、
旧 Adobe／未知算法和其他兼容回退仍保留。更多真实样本、大书性能、设备及新路径
实际播放验收继续待补。旧缓存／崩溃暂存已接入
[7 天宽限期及租约保护的自动回收](flow-conversion-artifacts.md#自动回收与并发保护)，
独立进程锁与进程退出恢复在 macOS 通过，Android 模拟器后补独立进程锁。
2026-11-23 [门锁争用专项](flow-conversion-artifacts.md#2026-11-23-门锁争用专项)补齐
回收不等待门锁、异常租约保守保留、重叠租约与失败恢复；Android 模拟器 ART／Dart
跨进程保留 stage／head、释放后回收通过，静态分析及全量 4218 项测试通过。
随后用户解锁 Android 16 真机，同一缓存锁专项通过；iOS 26.5 模拟器也通过
[缓存锁专项](flow-conversion-artifacts.md#ios-模拟器缓存锁补验)，外部持锁方为 Mac 主机进程。
[iPhone 12 Profile 单书专项](epub-ios-native-validation.md)随后通过《白鲸》144 章、
约 100 万规范字符首转、缓存新进程恢复、最长章语义树布局与旧书签，以及本
isolate 的租约／暂存回收。iOS 真机跨进程争用、更多真机来源、实际触摸／播放
和稳定 Release 性能仍待验。iPhone 12 随后补齐 TTS／配音真实后端、坏音频／
缺失语音拒绝及精确暂停状态的新进程恢复；[Android 真机 Profile](epub-android-native-validation.md)
也通过大书与中文真实播放／暂停恢复。iOS 控制中心两引擎暂停、恢复、前后段与
锁定后时钟通过，锁屏 UI 自动定位未通过并保留边界。A7 探针保留，入口和执行位置决策后移，
不阻塞 EPUB 工作。“无需真机”仅用于识别执行条件，不能替代任务优先级和
结束条件。其余真实来源／原生专项继续保留，后续源管理、插件与已延期扩展
保持原优先级。导航仍为书库／书单／浏览／搜索／设置，书源管理归入设置。
Mansou 管理协议与分阶段验收见[源管理待办](../tasks/mansou-source-management.md)。

随后[移动公开样本补验](epub-mobile-corpus-validation.md)在 iPhone 与 Android
完成其余四本首转／不同进程缓存重开，最长章正式布局与旧书签有效，原件不变。
原始／混淆 OTF 三份字体字节与原生量度一致，两端五本固定公开来源均已覆盖。
[系统媒体专项](epub-mobile-media-validation.md)通过两引擎后台操作与配音锁屏
时钟／系统事件；iOS 控制中心是真实 UI，锁屏为 HID，锁屏卡片 UI 仍未通过。
实际原生触摸、进度／批注交互恢复和稳定 Release 性能继续待验，不将 A6 整体勾完。
随后[真机触摸专项](epub-mobile-touch-validation.md)通过两端《白鲸》最长章三次
系统滑动、正式防抖持久化及新进程精确进度／视口恢复；选文与批注 UI 仍待验。
TTS 锁屏真实完成推进与系统媒体键也已在两端补验通过，iOS 锁屏卡片 UI 仍未通过。
随后[Release 模式观测](epub-mobile-release-validation.md)取得 iPhone 一次首转与
五个缓存重开进程的数据，缓存读取中位数 770 ms；Android 经 USB 重接后，新
隔离目录六轮也通过，缓存读取中位数 853 ms，受中断的 541 秒报告单独保留。
两端原生长按高亮、规范范围与完整批注／最终进度新进程恢复也通过；iOS 人工
锁屏复验中短标题卡片在暂停后熄屏／亮屏仍保留，播放已由 UI 与原生确认；此前无卡片观察受探针退出干扰，暂停基线的原长标题前后段 UI 随后通过，两次保持暂停；未因历史假设更改标题策略。性能未设定达标阈值，A6 仍未整体完成。
随后两端模拟器通过笔记实际输入、取消不落库、蓝色笔记保存与新进程精确恢复；共享 UI 验收优先模拟器，真机输入法与选区拖动不因此记为通过。
随后两端模拟器通过原生长按后拖动扩展选区、保存多词高亮与新进程精确恢复。
真实触摸轨迹和单词→多词状态验证了输入，不靠脚本动作名称；端点手柄仍未推广为通过。
随后修复句柄关闭后租约目录删除失败导致活跃计数残留、维护永久跳过的问题；真实 POSIX 故障回归先红后绿，43 项定向、静态检查与全量 4220 项通过，其他活跃租约保护不变。

2026-11-23：两端模拟器通过[已有笔记编辑](epub-mobile-touch-validation.md#模拟器已有笔记编辑)：
原生输入与颜色取消不改记录，保存保持 ID／原文范围／创建时间并更新文本、颜色
和更新时间，新进程精确恢复。Android 一轮取消后再次选文拒绝已固定视口复现：实际只选中空格，产品拒绝正确；
仅修正探针的稳态等待与真实字形触摸目标，失败证据保留。共享 UI 继续使用模拟器；A6 未整体完成。
随后两端模拟器通过[独立端点手柄拖动](epub-mobile-touch-validation.md#模拟器独立端点手柄拖动)：
长按后松手，分别拖动尾端与起端，另一端点偏移不变；实际菜单保存高亮并在
新进程精确恢复。范围为 LTR 单章滚动模式，RTL／跨页端点另行保留。
两端模拟器随后通过[书内搜索与书签交互](epub-mobile-touch-validation.md#模拟器书内搜索与书签跳转)：
无结果／命中输入、实际结果跳转、书签取消／保存、新旧书签往返与新进程恢复
均通过；两端命中相同规范范围，输入范围仍限 ASCII。
两端模拟器再通过[公开 EPUB 脚注引用](epub-mobile-touch-validation.md#模拟器公开-epub-脚注点击与返回)
的真实点击、准确弹窗、关闭保留位置、正文查看、返回与精确重开。iOS 初轮
同名遮罩／按钮定位失败已保留，仅修正主机并复验 iOS，产品逻辑未变。
用户提供的[本地中文大书](epub-local-chinese-validation.md)随后通过两端模拟器
兼容阅读、中文采样识别与进度／书签精确恢复；新转换触发既有 100 万编码节点
预算，原失败保留，新语义路径仍未通过。公开下载 503 不再阻塞本地样本验证。
用户指出网文／十余 MB 普通 EPUB 的规模需求后，已补[文档编码 v2](epub-codec-v2-scale-validation.md)：
不可变样式按值共享、省略固定默认字段、统一写读计数，保留旧格式解码和安全
上限。同一中文书降至 696182 个值，正式语义路径通过；旧定位和书签保留，
合成超过 10 MiB 原始文本、五本公开样本与全量 4226 项回归通过。


2026-11-23，[增量转换 S1](epub-incremental-conversion.md)完成逐章快照输出、独立
章节编码与不保留正文树／资源的章头索引，全量 4232 项通过。消费者背压、取消、
写入失败及晚期脚注校验失败有针对性回归。正式转换／会话仍为整书，S2 继续
接入分章仓储、共享资源、会话租约与按需读取；S3 再收敛输入及超大单章。
随后 S2a 提供显式会话租约：空闲保持保护，关闭拒绝新操作并排空在途读取，
重复关闭与清理失败不重复释放；主机真实仓储及独立进程验证通过。正式分章
仓储、资源共享和懒读取接线仍待推进，未将该原语视为 S2 整体完成。
本轮 28 项定向、静态分析和全量 4238 项通过。
S2b 随后补齐独立外置资源封装 v1，章节通过摘要引用字体／图片等资源，
原整书 v2 与自包含章节协议不变。本地中文书逐章及随机读取通过；正式
共享资源仓储、原子发布和懒读取会话仍待接入，未宣称端到端流式完成。
本轮全量 4244 项、静态分析及中文书外置资源落盘检查通过。
S2c 随后接入[正式分章仓储](epub-chapter-storage.md)：轻量索引与封装 v3、
原子发布、资源共享、固定快照读取、两章缓存和会话租约，保留完整旧定位预检
及失败回退。全量 4257 项、静态分析、五本公开书及本地中文大书通过；两端独立
模拟器补验已通过控件滚动和两个 OS 进程的精确恢复，非原生手势验收；输入／
源码与全书兼容文字证明当时仍属于 S3；后续真机观测见下文，未承诺单章峰值或性能达标。
2026-11-24 [分章真机 Profile 观测](epub-chapter-storage.md#2026-11-24真实硬件-profile-观测)
完成每端一轮首转及五次缓存新进程恢复：iPhone 12 为 13011／2399 ms（缓存
中位数），Android 16 为 17953／2634 ms；原件与规范位置不变。进程 RSS 和
观测限制独立记录，不将 Profile／单次首转视为 Release 达标或稳定冷基准。

2026-11-24 S3a 将兼容预检统一为逐章对全文证明，保留锚点、旧记录和配音保护，
不再额外累计整书 before/target 文字。42 项定向、全量 4262 项、静态分析、
五本公开书新旧接口及中文长篇通过；ZIP／源码按需读取与超大单章分块继续待办。

S3b 随后接入源码作用域：正式 worker 按章／脚注重读清洗源码，释放源码条目
解压缓存，不累计整书清洗后 HTML；32 项定向、全量 4268 项、静态分析及中英文
样本通过。完整 ZIP、CSS／资源与超大单章仍待收敛，未宣称全链路流式或性能改善。

2026-11-24 两端[模拟器原生输入](epub-chapter-storage.md#2026-11-24模拟器原生输入自动验收)
自动补验通过：iOS WDA／XCTest 与 Android ADB 三次滑动、实际位移、最长章完整、
新 OS 进程精确恢复均已验证，无需人工滑动或真机解锁；不推广为硬件性能或人工视觉验收。

S3c 缓存查询改为流式原件指纹，未命中才读取并校验完整转换快照；原件变化或
取消在暂存前拒绝。26 项定向、全量 4270、静态分析及中英文新旧接口通过；
冷转换仍持有完整 ZIP，不宣称全链路流式。

S3d 随后释放 CSS／图片／字体条目的 ZIP 解压缓存，小资源不持有流的预留
缓冲区；30 项定向、全量 4272、静态分析及中英文新旧接口通过。冷 ZIP 与
资源映射仍持有；文件流 Archive 公开入口的最小依赖补丁原型通过，该阶段当时仍待
第三方补丁维护取舍确认；随后用户批准并由下述 S3e 接入。

S3e 按确认方案固定 epub_pro 5.6.0+fbooks.1 的最小 Archive 输入补丁，正式转换
改用有界磁盘快照和 worker 文件流，保留原件／预算／发布保护；目录 token 恢复
不再重打包。33 项定向、全量 4284、静态分析及中英文新旧接口通过，两端模拟器
原生输入和精确恢复通过且输入无残留。旧兼容输入、资源映射和超大单章仍待收敛。

S3f 再将 CSS／二进制映射改为按需读取，源缓存按 2 MiB／8 MiB 有界淘汰，
保留诊断、SVG、搜索样式和旧记录；43 项定向、全量 4288、静态分析和中英文
新旧接口通过。用户确认后，S3g 已接入普通段落／标题的 32768 规范单位目标
窗口、封装 v4／存储 v2 和展示三窗正文带；完整章接口与 v1 全局定位保留，
显式全选和旧像素记录兼容读取完整章。159.97 万字符单章在两端模拟器通过
原生跨窗滑动、淘汰和新进程精确恢复；跨窗选文／批注与搜索／朗读坐标另有
自动化回归。复杂原子结构、跨未加载正文带的超长连续拖选和旧兼容输入继续
保留边界，不宣称全链路流式或真机性能达标。


[A7 首批探针](calibre-input-matrix.md) 已读取 calibre 9.18.0 实际 49 项输入能力，
完成 RTF／DOCX／ODT 到临时 EPUB、Fbooks 清洗与内部树编码往返；中文、粗体、
表格、正文顺序与稳定范围通过，损坏 DOCX 明确失败。产品格式入口不变，正式
执行位置、运行隔离及平台部署仍待确定，不把上游插件列表视为本应用支持列表。

2026-11-18 验收优先级调整：用户将第三方云盘提供方与长期省电策略验收降为
低优先级，保持未完成且不阻塞当前交付。此调整覆盖下文系统分享、云盘资源目录、
系统朗读、本地有声书与 EPUB 配音中的对应待验项；其他未延期专项继续按清单推进，
既有延期项保持原安排。

- [x] 未加密 MOBI/KF7/KF8 导入、修复、OPDS、受控语义块阅读及稳定范围定位。
  复用搜索、书签、批注、单书偏好、计时、双书和备份。2026-11-13 七份公开
  样本解析与全部目录校验通过，macOS 三份样本的三尺寸、图片字体、搜索重排、
  SQLite 失败重试及进程重启恢复通过。静态分析、全量 844 项测试与 Release
  构建通过，移动真机待验收。整书内存解析及固定依赖边界见
  [流式核心](flow-reading-core.md)。实现提交 `8c368a5`。

- [x] FB2、FBZ 与单书 FB2 ZIP 支持导入、修复、OPDS、目录、内嵌图片、脚注和
  稳定范围，复用搜索、批注、统计和备份。2026-11-13 已覆盖声明编码、章节
  重排、坏文件清理、备份恢复，以及 macOS 三份样本的三尺寸、脚注、SQLite
  失败重试和全新进程恢复。静态分析、全量 851 项测试与 macOS Release 构建
  通过，移动真机待验收。

- [x] Markdown/受限 HTML 采用文件夹导入并选择入口，引用章节、图片、CSS 与字体
  托管为文档包，复用阅读、搜索、稳定范围及备份。2026-11-13 已验证三尺寸、
  脚注、原目录删除、修复、SQLite 失败重试、ZIP 恢复及新进程续读。静态分析、
  全量 879 项测试及 macOS Release 构建通过。首次打开整包读取，
  移动真机与系统双面板操作待验收，
  详细资源/定位契约及注入范围见[流式核心](flow-reading-core.md)。

- [x] 为 TXT/EPUB 增加版本化文本范围与规范正文坐标，兼容旧像素、段落和在线
  章节进度。覆盖章节重排、重开、字号/窗口变化、分页/滚动切换和定位失效后的
  进度保护。2026-11-12 已检查 390/800/1280 宽度明暗主题提示截图，物理真机
  交互验收待补。实现提交 `bf4c161`，定位契约见[流式核心](flow-reading-core.md)。

- [x] 为本地 CBZ 增加目录修订检测与页面内容指纹恢复，覆盖插页、改名、中部
  内容改变及重复页面。恢复失败保留旧进度，Mansou 离线映射保留内容身份。
  漫画、TXT/EPUB 与 PDF 增加后台刷新、关闭刷新及最新失败位置重试。
  2026-11-12 已完成单元与 Widget 回归，漫画恢复提示已检查 390/800/1280
  宽度的横向/纵向渲染截图。macOS 原生独立实例已验证四格式后台保存、真实
  SQLite 写入失败重试、关闭重开、进程重启续读及漫画插页/重复页/缺页保护；Android/iOS
  生命周期验收待补。本轮静态分析通过、全量 640 项测试通过。实现提交 `c6f846d`。

- [x] TXT/EPUB 全书正文与 PDF 文本层搜索，包含摘要、上下个命中、精确跳转、
  取消、重新搜索及失败重试。按章节/页逐步提取并返回结果，匹配在工作 isolate
  执行，最多显示 1000 个命中。macOS 原生三格式搜索及三尺寸面板验收通过，
  移动端软键盘与真机操作验收待补。实现提交 `461b4e1`。

- [x] 四格式书签新增、命名、重命名、删除和列表跳转，schema 8 显式迁移保留
  既有书库。macOS 四格式原生重开、进程重启定位、SQLite 失败重试和三尺寸
  面板验收通过，静态分析无问题、全量 667 项测试通过。实现提交 `cd47d75`，
  移动端真机验收待补。

- [x] EPUB 同章/跨章精确锚点、脚注弹窗、脚注内链接及返回引用位置。
  缺失或重复锚点保留当前位置，根行内内容按原始顺序包装以维持规范坐标。
  呈现配置更新为 v2，macOS 完整流程和三尺寸弹窗验收通过，静态分析无问题，
  全量 674 项测试通过。实现提交 `52881ea`，移动端真机交互验收待补。

- [x] TXT/EPUB 稳定选文高亮与笔记，支持四色、编辑、删除、原文跳转和
  schema 9 显式迁移。macOS 真实选词、重排、模式切换、重开及进程重启，
  以及 SQLite 失败恢复验收通过。窄窗口共用单行阅读操作菜单。
  静态分析与全量 693 项测试通过，
  移动端真机验收待补。

- [x] PDF 单页/跨页稳定范围批注，逐页文本修订校验、四色笔记管理、精确跳转、
  导出与备份恢复，兼容旧页码定位。仿真翻页选文开关避免手势冲突。
  macOS 真实拖选、笔记/颜色/删除、SQLite 失败重试、三尺寸与新进程恢复通过，
  跨页选区由实际控制器注入。静态分析与全量 1094 项测试通过，移动真机待验收。

- [x] 单书批注颜色/笔记筛选与 Markdown/JSON v1 导出，保留书籍元信息、原文、
  笔记及可恢复 locator。覆盖空列表、特殊字符、取消、失败与面板内重试。
  静态分析、全量 705 项测试、macOS Debug/Release 构建与签名权限检查通过。
  macOS 原生保存面板取消、用户确认后的实际 JSON 落盘、筛选内容、完整定位与
  成功提示已通过，移动端系统导出入口待真机验收。

- [x] TXT/EPUB 正文字体、独立缺字后备与本地 TTF/OTF 托管导入，支持去重、
  失败重试、损坏提示和重导入修复。静态分析及全量 715 项测试通过；macOS
  真实字体注册、中英混排、换字体位置、重开与进程重启以及三尺寸设置检查通过。
  系统文件选择确认、移动真机及 Windows/Linux 系统字体映射待验收。

- [x] TXT/EPUB 精细排版与单书偏好快照，支持段距、可见首行缩进、对齐、字距、
  上下边距及恢复当前全局默认值。版本化单值偏好兼容旧设置，选择片段坐标修复
  保持批注原文与稳定位置。静态分析和全量 728 项测试通过，macOS 原生重排、
  实际选文创建批注、模式切换、恢复全局、新进程恢复和三尺寸设置检查通过。
  移动端触摸与软键盘待真机验收。

- [x] 桌面文件与文档文件夹拖放，保留 macOS 访问授权直到托管复制结束，复用
  去重与失败清理。静态分析、全量 888 项测试、macOS 三尺寸原生通道验收与
  Release 构建通过，Finder 实拖及 Windows/Linux 原生操作待补，详见[架构](architecture.md)。

- [x] 系统文件打开按单文件直接阅读、已有书籍续读、多文件回书库处理。macOS/iOS
  文件交接及桌面启动参数入口接通，手工导入和系统批次串行，失败可重新打开。
  macOS 真实系统冷启动、运行中打开、去重、SQLite 失败重试、进程续读、多文件
  冷启动及跨主页面回库通过，12 种已声明扩展名的应用匹配已核对。当前对话框
  完成后再处理系统请求，保留未保存草稿。静态分析、全量 904 项测试和 macOS
  Release、iOS 模拟器构建通过，移动设备和 Windows/Linux 原生操作待验收。
  2026-11-18 River iPhone 12 的系统“文件”App TXT 打开通过 XCUITest：真实
  “打开方式”选择独立主应用，冷启动直读，实际翻页保存位置 354，结束进程后
  再次打开保留同一书籍、第 2 页及规范位置。未操作默认应用设置；其他类型、多文件
  直接打开和目录授权继续验收，Windows/Linux 保留待环境。
  其他导入渠道继续推进。

- [x] iOS 分享扩展与 App Group、Android 单任务分享接收及持久化待导入队列。
  复制完成后原子发布，失败和取消保留文件，重复分享恢复既有书籍，进程重启可
  继续导入。两端模拟器的真实 TXT 单文件/多文件分享、去重、SQLite 失败保留
  与新进程恢复通过。静态分析、913 项 Flutter 测试、8 项 iOS 原生队列测试及
  Android Debug、iOS 模拟器、macOS Release 构建通过。物理设备、第三方提供方
  和移动端文档资源目录选择待验收，详见[架构](architecture.md)。
  2026-11-18 River iPhone 12 的真实系统分享已通过 XCUITest：同组签名授权、
  取消、TXT/EPUB、改名重复文件、发送原文件删除及发送进程退出均已核对。
  SQLite 只读故障时三本旧书与一条队列保留，新进程自动恢复为四本可读书籍、
  零队列。使用独立 Profile/AOT 宿主和真实系统来源装配；Android 真机分享和
  第三方文件提供方仍待专项，原签名与正式书库保持不变。
  2026-11-18 按用户要求暂停 Android 真机，改用独立 API 36 ARM64 模拟器，通过
  系统面板与真实 `content://` 授权验收取消、单/多文件、改名去重和连续分享。
  真实手势保存位置 418，原 ID 和位置在去重、来源删除及更新安装后保留。
  SQLite 只读故障明确进入 `defer` 后，新进程自动消费队列；最终五本书可读、队列 0。
  同时修复 TXT 章节标题显示托管 UUID 的问题，改用书库标题；规范范围保持有效。
  Android ARM64 Debug 构建、静态分析及全量 1244 项测试通过。iOS 文档文件夹
  专项结果见后文；第三方提供方继续保留。
  同日用户恢复真机验收，Xiaomi 23117RK66C / Android 16 的真实系统面板通过取消、
  TXT 冷启动、实际滑动、改名去重、TXT＋EPUB 多文件及单任务连续接收。位置 451
  与原书籍 ID 保留。删除来源、撤销 URI 授权和发送进程退出后，新进程可读；
  SQLite 只读故障明确延后批次，新进程自动恢复为四本可读书籍、队列 0。
  使用两个独立验收包，结束后均退出；正式书库与系统安装安全设置未更改。
  第三方云盘/外部提供方及其他厂商、长期省电策略仍待专项。
- [x] HTTP(S) 书籍直链流式下载、取消、来源去重及缺失托管文件修复。首次入库
  原子保存持久化来源，认证信息脱敏，账号摘要隔离缓存，修复时更新内容身份。
  静态分析、全量 936 项测试与 macOS Release 构建通过。macOS 原生 TXT 下载、
  HTTP/SQLite 失败重试、认证、取消、三尺寸和明暗主题，以及服务关闭后新进程
  离线打开与文本锚点恢复通过。其他格式由导入回归覆盖，移动设备待验收。
  手工链接导入完成后留书库。
- [x] 网页剪藏按用户选择提取正文与正文图片，通过原有链接入口保存静态 HTML/XHTML。
  文章语义/文本密度提取、延迟图片、相对资源、重定向与编码处理后复用托管文档包，
  同 URL 去重及缺失文件修复保留书籍身份。静态分析、全量 957 项测试与 macOS
  Release 构建通过。macOS 原生图文剪藏、图片/SQLite 失败重试、取消、真实选文批注、
  搜索目录、三尺寸和明暗主题通过，停服后的全新进程恢复锚点 524 和正文图片，
  ZIP 恢复后的图片与批注范围有效。公开英文文章实际剪藏与阅读通过，MDN/中文
  周刊完成提取核对。SVG、动态网页和平台验收边界见[架构](architecture.md#网页正文剪藏)。
- [x] 受控 SVG 图形覆盖 EPUB、托管 HTML/Markdown、网页剪藏与本地 SVG 封面，
  支持包内栅格引用托管。SVG 固有视口在解码前确定，图形文字排除于正文坐标，
  EPUB 阅读、搜索及链接位置保持一致。静态分析、全量 970 项测试与 macOS Release
  构建通过。macOS 原生三类入口的图形、真实选文批注、搜索、三尺寸及 ZIP 恢复通过，
  删除源样本和关闭 HTTP 服务后，新进程恢复三本书的 SVG 与原文本锚点。
  配置与失败边界见[呈现配置 v9](epub-rendering-profile.md#svg-图形)，移动真机待验收。
- [x] 受控 Presentation MathML 覆盖 EPUB、托管文档及网页剪藏，公式使用离线字体，
  行内/独立公式与表格矩阵共用组件。公式内部暂不参与普通选文、搜索和稳定范围，
  周围正文保持映射，未知结构显示失败提示。实际鼠标选文覆盖 Flutter 两种段落
  偏移表示，规范正文与引文继续要求唯一对应。静态分析、全量 986 项测试和 macOS
  Release 构建通过。macOS EPUB/HTML 的三尺寸、真实高亮、搜索、字号重排、ZIP
  恢复和删除源样本后的冷启动通过，两书均恢复到锚点 1388，移动真机待验收。
  范围与预算见[呈现配置 v9](epub-rendering-profile.md#mathml-公式)。
- [x] 横排 RTL 读取 EPUB 原始页序声明，按单书显式设置、书内声明、全局默认解析，
  保留缺省/default 回退。双页位置、卷曲/横滑贴图、左右键和边缘点击采用相同
  方向，逻辑页码继续递增，明确段落方向保留混排。macOS 三尺寸、方向设置、
  阿拉伯语/LTR 实际高亮、搜索、字号/模式重排和 ZIP 恢复通过。删除源样本后
  新进程恢复 RTL 双页、两条批注和锚点 1231。静态分析、1003 项测试及 macOS
  Release 构建通过，移动真机待验收。
- [x] 固定版式与 CJK 竖排的兼容性评估及降级提示。EPUB 包/单项声明和受控 CSS
  级联提供章节特性，阅读页说明可重排/横排呈现的边界。静态分析、1022 项测试和
  macOS Release 构建通过。原生三尺寸、真实高亮、搜索、重排、ZIP 恢复及删除源
  样本后的冷启动已验收，三本 EPUB 和一本 HTML 恢复锚点 1330/1342。移动真机待验收。
  2026-11-17 用户将完整固定版式与 CJK 竖排均降低优先级，排在核心功能之后
  推进。固定版式与竖排均以纯 Flutter 自研呈现为基线，按支持范围分阶段实现。范围见
  [呈现配置](epub-rendering-profile.md#固定版式与竖排评估)。
- Wi-Fi 传书已按用户要求排在其余清单功能之后，临时局域网 HTTP 上传与队列复用
  方案见[架构](architecture.md)。

### 2026-11-18 iOS 格式与链接专项

- [x] River 的 iPhone 12 / iOS 27.2 独立 Debug 包使用正式导入与阅读器，验证
  自生成 MOBI6、普通 FB2、含图片的 Markdown/HTML 文档包、现有受限 SVG 与
  MathML EPUB，以及链接 EPUB。七组真实触摸长按批注、搜索正文一致性、
  20→22pt 重排锚点保留、关闭重开通过。SVG 图形、公式/矩阵与不支持结构的
  降级提示已视觉核对，未扩展现有兼容范围。
- [x] 更新安装后的新进程 2225 恢复规范锚点：MOBI 829、FB2 第 2 章 669、
  Markdown 796、HTML 792、SVG 769、MathML 860、链接 EPUB 850。七条批注
  均 resolved，保留暗色偏好与隔离库 16 本测试书，沙盒迁移后的资源继续可读。
- [x] 通过 Flutter 触摸事件打开脚注与嵌套脚注，同章链接精确落到规范位置
  7780，跨章与返回引用位置通过；缺失/重复锚点及缺失章节保持原位置。
- [ ] 本项注入导入候选路径和分页/设置 UI 回调，未覆盖系统目录/入口文件面板、
  分享扩展、全部公开 MOBI/KF8 与 FBZ/ZIP 样本，以及其他移动端专项。用户选择
  配置 Xcode 团队账号后继续 iOS 分享扩展真机验收；Windows/Linux 保留待环境。

- [x] 2026-11-18 根据真机安全区反馈，文字/PDF/漫画改用共享 `ReaderSurface`，
  在背景铺满的同时，为正文与控制层消费设备边距。新增竖屏、横屏、分页/滚动
  手势与双书顶栏回归。River iPhone 12 实际 47/34 pt 安全区内，连续滚动、
  横滑及仿真翻页真实触摸推进通过。静态分析及全量 1240 项测试通过。默认模式
  不变，先前 UI 回调验收未覆盖的安全区和真实拖动已补；横屏物理旋转、PDF/漫画
  真机专项仍保留。

## Product boundary

Fbooks is a local-first reader for comics and ebooks.

- Reading experience comes before TTS and AI.
- Local files and OPDS are equal library sources.
- A format must not be offered for import or OPDS download until it can be
  opened by a reader.
- System TTS uses extracted content and stable `ReadingLocator` identities.
  Contextual AI remains deferred and will use the same content and location contracts.

## Current state

### Completed foundation

- [x] Clean Flutter implementation, dependency boundaries, and migratable
  SQLite metadata store (`d0f7e13`).
- [x] Local structured diagnostics with rolling files, global error capture,
  and privacy-safe operational context.
- [x] Persistent local library, importing, and duplicate detection
  (`2e708ed`, `3a723a1`).
- [x] Read local CBZ comics with natural page ordering and persisted page
  progress (`02fe5fe`, `746836a`).
- [x] Read local EPUB and TXT as reflowable text; restore chapter and scroll
  position (`76341e0`, `97e520b`, `d84293d`).
- [x] Browse OPDS 1 / OPDS 2 catalogs and download readable acquisitions
  (`41b62c4`, `11e5db9`).
- [x] Reader navigation controls and library-side resume labels
  (`6af659d`, `af88c30`).
- [x] Persisted comic reading modes: left-to-right, right-to-left, vertical
  paging, and horizontal double-page spreads (`be95020`).

### Current supported formats

| Source | Readable now | Deliberately not offered yet |
| --- | --- | --- |
| Local import | CBZ, EPUB, PDF, TXT, unencrypted MOBI/KF7/KF8, FB2, Markdown/HTML folders | CBR, CBT, CB7 |
| OPDS acquisition | CBZ, EPUB, PDF, TXT, MOBI/KF8, FB2, single-file Markdown/HTML when detectable | Unrecognised formats |

## Design implementation (active)

The original visual reference was the user-owned Figma Make project **PC 阅读软件**.
Its early component structure informed the library, collections, readers and settings.
The current Flutter navigation follows confirmed product decisions; the user
cancelled further page-by-page Figma comparison on 2026-11-19.

- [x] Establish a responsive desktop library shell with a persistent sidebar,
  library toolbar, and compact-window fallback (`095ebda`).
- [x] Add shared desktop-sidebar and mobile-bottom navigation for Library,
  Collections, Plugins, and Settings (`b132425`).
- [x] Replace the Collections, Plugins, and Settings UI placeholders with
  real, scoped product capabilities while keeping Library wired to real data.
  Collections are persisted locally and can contain library books; Plugins
  manages local imports and configured OPDS catalogs. Settings persists the app
  theme.
- [x] Connect Plugins to local import and filtered local-library navigation.
  List configured OPDS catalogs with browse, add, edit, connection-test, and
  remove actions. Reuse configuration flows from Library and catalog pages,
  restore credentials if a database write fails, and retain the existing guard
  against removing catalogs referenced by library books.
- 2026-11-19 用户取消逐页对照 Figma Make 的待办；不再作为界面交付前置条件。
  保留响应式尺寸、明暗主题及实际交互回归。

## Next: finish basic reading experience

This is the active product milestone. Each checked item should have its own
focused commit and pass `flutter analyze` plus `flutter test`.

- [x] Make the vertical comic mode a continuous vertical scroll. It preserves
  a page-level reading position while users scroll and can return to a chosen
  page from the reader controls.
- [ ] Validate comic layouts on real phone, tablet, and desktop windows.
  The default policy is full-page `contain` for horizontal reading and
  width-fitted, uncropped images for vertical scroll. Keep alternative
  fit/crop settings for a later reader-preferences milestone; confirm
  right-to-left spread order with sample manga.
- [x] Add viewport-based text pagination for TXT and EPUB: default to horizontal
  page navigation, retain continuous scrolling, adapt body width to the window,
  and restore paragraph/character anchors with legacy pixel-offset fallback.
- [x] Add text-reading preferences: font size, line height, margins, and
  light/dark/sepia appearance. Persist them locally and retain the reading
  position when they change.
- [x] Integrate the validated paper-curl model into TXT/EPUB horizontal pages:
  bounded real page textures, forward/backward dragging, cancellation and release
  takeover, lazy chapter previews, and progress commits only after a completed
  turn. Keyboard/buttons/page jumps remain direct navigation; continuous reading
  retains its existing scrolling behavior.
- [ ] Validate the integrated paper curl on physical Android/iOS hardware,
  including actual display frame timing and system-back edge arbitration.
  Android emulator interaction checks do not replace this acceptance step.
- [x] Improve the text reader's EPUB presentation: preserve paragraph breaks
  and basic emphasis rather than flattening every spine item into one text
  string.
- [x] Give every reader a clear loading, missing-file, corrupt-file, and empty
  content state.
- [x] Cover comic mode changes, position restoration, and double-page page
  mapping with widget and unit tests.

### Definition of done for basic reading

- CBZ, EPUB, and TXT can be imported, reopened, and resumed reliably.
- Comics support left-to-right, right-to-left, and continuous vertical reading;
  horizontal modes support optional spreads without losing the current page.
- Text is comfortably readable and its appearance can be adjusted without
  losing the current text anchor. Horizontal pages are the default; continuous
  scrolling remains available in reading settings.
- The app has been manually checked at phone, tablet, and desktop sizes in
  addition to automated analysis and tests.

## After basic reading: library and OPDS quality

- [x] Library management: card/list display choice; title, author, last-read,
  and added-time sorting in both directions; single and batch collection
  actions. System collections are Read later, Favorites, and Finished.
  2026-11-19 复核既有展示/排序并补齐真实事务失败恢复：整批成员变更原子提交，
  中途失败不保留部分更新；空批次不写入，缺失书籍/书单明确失败，系统书单创建
  随事务回滚。删除自定义书单原子清理关系且保留书籍，失败后重试再次确认。
  读取失败禁用勾选并可重试，写入失败保留原状态与目标。静态分析及 1315 项测试
  通过。macOS 390/800/1280 明暗、卡片/列表、四类双向排序、实际 SQLite 故障及
  冷启动归属保留通过；使用正式控件回调与受控帧调度，移动原生专项未新增。

- [x] 2026-11-18 书籍评分与元数据编辑。详情页支持可清除的 1–5 星、书名、作者、
  简介、出版日期、标签、出版社、语言、ISBN/GTIN、丛书与序号；书库支持评分双向
  排序，未评分始终排末。用户修改独立于书源值，未修改字段跟随刷新，已修改字段
  可逐项恢复来源；明确清空与跟随来源分别保存。取消不落盘，失败保留草稿并可重试，
  并发编辑冲突不覆盖新值。资产修复、封面替换和来源追加保留字段所有权。
  先验证显式迁移再升级 schema 13→14；ZIP 包含新字段且兼容旧版备份。静态分析
  无问题，全量 1265 项测试通过。隔离 macOS 正式根组件与真实 SQLite 验收通过
  390/800/1280 三尺寸、明暗主题、失败重试、来源刷新、逐字段恢复、实际 ZIP 和
  新进程恢复；驱动使用正式控件回调与受控帧调度。本轮未做 Android/iOS 原生验收。
- [x] 2026-11-18 分享书籍文件和有效元数据 JSON，桌面导出副本及文件定位。
  普通书籍复制实际阅读资产，Markdown/HTML 托管包导出为保留相对路径的资源 ZIP，
  多轨有声书按播放顺序编号打包。元数据不含内部路径、来源地址或凭据。详情页
  区分原始本地文件、托管文件和未下载状态；不以来源或封面替代缺失主文件。
  移动端使用系统分享，桌面提供另存副本，Linux 使用导出替代不支持的文件分享。
  macOS 通过 NSWorkspace 定位，Windows/Linux 参数边界有回归，原生运行待环境。
  分享取消清理，已交接/未知结果保留临时副本供接收方读取，后续导出清理七天前
  的自有缓存，活动任务不被清理。分析与 1276 项测试通过。macOS 独立窗口三尺寸
  明暗、真实目录取消和系统分享取消、实际文件与资源 ZIP 校验通过；成功导出注入
  隔离目标目录。Finder 原生定位通道调用通过，最终选中状态未自动读取。
- [x] 2026-11-18 Android 模拟器实际分享接收。正式详情菜单经系统分享面板选择
  独立本地接收应用，TXT 8529 字节逐字节一致，元数据 JSON 白名单与 MIME/文件名
  正确，CBZ 三页与自然路径完整。接收方延迟读取成功；真实取消清理本次临时目录
  （2→3→2），已交接副本保留。发送应用新进程六本书均可读，漫画进度第 2 页保留。
- [x] 2026-11-18 iOS 专用模拟器系统文件保存。正式详情菜单经原生分享面板
  “存储到文件”，TXT 与托管原文逐字节一致，元数据 JSON 标题及字段校验通过。
  真实文件保存在专用模拟器本地 File Provider；未使用云盘或向外部联系人发送。
- [ ] macOS 书籍导出系统目录确认、Finder 最终选中及 Windows/Linux 文件操作
  的原生运行继续验收；第三方云盘提供方按用户决定保持延期。

- [x] Publication details: cover, authors, description, source, format, and
  last-opened state.
- [x] Remove a publication while clearing its reading state and collection
  memberships; users explicitly choose whether to retain or delete an
  app-managed OPDS download. Original local files are always retained.
- [x] Repair a missing local file without losing its metadata, collection
  memberships, or reading state.
- [x] Search titles and authors; filter local and OPDS publications by source
  and format; sort the library alphabetically.
- [x] OPDS catalog management: edit/remove an unused catalog, retry catalog
  requests, and authenticate with Basic Auth credentials held in system secure
  storage rather than SQLite.
- [x] Show download progress and allow cancelling an OPDS acquisition without
  creating a library record or leaving a temporary file behind.
- [x] Refresh downloaded metadata from the matching OPDS acquisition without
  creating duplicates, redownloading its local file, or changing its ID.

## Later: format expansion

No format enters the import picker or OPDS acquisition flow before this work is
complete.

- [x] Add lightweight image-directory import: recursively package a selected
  local image directory into an app-managed CBZ while preserving ordinary files
  and relative paths, then reuse the CBZ import and reader flow. The original
  directory remains unchanged; do not introduce direct `comicDirectory`
  reading as a long-term format.
  2026-11-18 已接入文件夹类型选择、递归图片快照、自然页序和后台 CBZ 打包；
  相对路径与图片内容摘要去重，重复导入保留书籍身份及进度。修复替换旧摘要，
  取消/失败释放目录授权并清理临时包，原目录不改写。静态分析与 1284 项测试通过。
  Android/iOS 隔离模拟器真实目录选择、重复、实际拖动、来源删除后的冷启动阅读
  与取消通过。macOS 三尺寸明暗、实际 ZIP 恢复和冷启动通过，目录成功路径使用
  注入隔离目录；真机、第三方目录提供方与 Windows/Linux 运行保留待验收。
- [x] PDF reader with an independent page locator and progress persistence,
  using cross-platform `pdfrx` rendering.
- [ ] Defer additional comic containers (CBR, CBT, CB7). CBZ is the primary
  comic format for now; revisit this only after selecting supported,
  maintained decoding libraries per target platform.
- [x] EPUB table of contents extraction and chapter jumps from navigation
  documents.
- [x] Use the maintained `epub_pro` Dart package for EPUB container, spine,
  and navigation parsing instead of a hand-written ZIP/OPF parser.
- [x] Follow internal EPUB hyperlinks by jumping to their target chapter.
- [x] Render embedded EPUB spine images from packaged resources.
- [x] Render EPUB tables as horizontally scrollable table blocks.
- [x] Render EPUB XHTML with linked packaged stylesheets while preserving
  reader-controlled typography and appearance preferences.
- [x] Define the bounded [EPUB reading rendering profile](epub-rendering-profile.md)
  and its lazy, discardable derived-cache policy.

## Next: reading performance

- [x] Load EPUB chapters on demand: a session-owned isolate retains the EPUB
  container, opens navigation first, parses chapters only when needed, and
  caches loaded chapters without blocking the main isolate.

## Next: EPUB presentation fidelity

- [x] Resolve stylesheet `@import` and `url(...)` resources from the EPUB
  package, then add runtime loading for embedded fonts where the Flutter HTML
  renderer can apply them. Keep unsupported CSS explicit rather than silently
  claiming browser-level fidelity.
  2026-11-13 已实现包内导入图、相对 URL、TTF/OTF 族名映射与变体注册；多章共用
  字体字节，默认继承出版物，显式用户字体优先。范围与降级见呈现配置 v9。
  静态分析、全量 735 项测试及 macOS Debug/Release 构建通过，原生实际字体、
  选词批注、三尺寸、重开及进程重启验收通过。移动端真机验收待补。

- [x] 2026-11-18 packaged CSS list images support inside/outside placement, nested
  lists and RTL indentation. Raster markers stay at 1em before and after decode,
  with ordinary-marker fallback and no network access. Decoration stays outside
  canonical text and selection. macOS acceptance verified actual packaged images,
  a resolved selection annotation and stable positions through three window sizes.
  Advanced fonts and further SVG/MathML remain backlog work.
  HTML list start/value numbering is not yet supported by the HTML renderer.
  Analysis and all 1211 tests passed. Reopening retained canonical offset 1516;
  the acceptance library retained its original 50 books and both PDFs.

- [x] 2026-11-18 packaged single-layer CSS backgrounds use the shared bounded
  cascade for ordinary block/list boxes. Cover/contain/auto, tiling, keyword or
  percentage positions and common shorthand are supported. Unsupported geometry
  and resources keep readable content; failed decode preserves layout. Raster
  bytes are shared between blocks, and dark reading dims decorative images.
  Pixel tests and before/after text geometry, pagination and selection passed.
  macOS actual packaged resources, list composition, dark appearance, selection
  annotations, three window sizes and reopened canonical offset 2063 passed.
  The original 50 books and both PDFs were retained. Semantic HTML/Markdown block
  backgrounds, multilayer/gradient and fixed-background behavior remain outside
  this bounded EPUB rendering profile. Analysis and all 1230 tests passed.
  On 2026-11-18 the user prioritized remaining cross-platform acceptance and
  moved advanced fonts and further SVG/MathML compatibility to low priority.
  iPhone 17 / iOS 26.5 simulator and River's physical iPhone 12 / iOS 27.2
  acceptance then covered actual packaged list/background images, decode
  fallback, Flutter touch long-press annotations and dark/22pt reflow. A new
  physical-device process after another installation/container move restored
  canonical offsets 1146/1232 with both annotations resolved. UI checks required
  the actual resumed lifecycle. The isolated host injected picker paths and
  callbacks; system panels and the share extension were not covered here.

## Local backup and restore

- 2026-11-18 Apple runtime acceptance isolated an `objective_c 9.6.3` Debug
  validity-check failure while reading existing preferences on the arm64 iOS
  simulator. A reader-free probe reproduced the failure. Updating only the
  transitive lock to 9.6.4 fixed the probe; upstream corrects simulator class
  pointer masking. See the [official changelog](https://pub.dev/packages/objective_c/changelog).
  Analysis, all 1230 tests and macOS existing-library/preferences/annotations
  smoke acceptance passed. Full iOS recovery then exposed stored absolute paths
  after sandbox relocation; the database now atomically rebases verified owned
  references before any library/backup access, keeping schema 13. Missing targets,
  existing originals, external paths and symlinks remain untouched. Audio clocks,
  source hints, annotations and metadata dates are preserved. Failure/retry and
  backup-cleanup regression tests passed. A subsequent simulator update changed
  the container again; a new process recovered both canonical offsets 1222/1335,
  dark appearance, 22pt and valid touch-created annotations. Physical-device
  acceptance is tracked separately. Analysis and all 1235 tests passed; database
  code generation was rerun without schema/generated changes.

- [x] Versioned ZIP v1 covers library tables, permitted settings, fonts
  and covers, with optional local book files. Validate checksums, references
  and settings before a confirmed merge. Keep local records on conflicts and
  remap conflicting source identities consistently across repeated restores.
- [x] Rewrite local assets to independently owned managed copies. Preserve
  source hints for unpackaged files and reuse the library Repair action.
- [x] Explicit schema 9→10 migration adds a durable restore journal. Database
  failures roll back the merge. Settings/font failures preserve committed
  library data and resume through retry or the next launch.
- [x] Automated coverage includes real file round trips, metadata-only repair,
  duplicate content ownership, conflict handling, malformed archives, prepared
  file changes, transaction rollback, pending recovery, migration, selection
  boundary cancellation and failure cleanup, and responsive UI confirmation.
  On 2026-11-13, analysis and all 767 tests passed. macOS Release built.
  Native acceptance verified actual directory selection, exported ZIP bytes,
  file selection and restore preview, confirmed merge, all four readers,
  bookmarks/annotations, fonts and a new process, at three window sizes.
- [x] 2026-11-18 Android 16 / API 36 模拟器通过正式备份界面的系统分享与 ZIP
  文件选择。独立外部接收端复制实际导出文件，ZIP 内 schema 13、五本书、三条批注、
  三个书签及七份托管文件核对通过。系统分享/选文件取消不报告成功；删除一本文字
  测试书后，真实 ZIP 预览与只读写入失败保持旧库，同一计划恢复可写后重试成功。
  新进程五本书均可读，被恢复书的批注、书签与位置 100 保留。样本设置通过正式
  用例准备，文件面板由 ADB UI 自动化操作，未替换真实备份或平台交换实现。
- [x] 2026-11-18 iOS 26.5 / iPhone 17 模拟器通过真实分享“保存到文件”、ZIP
  选择与预览、删除测试书后只读失败保护和同计划重试恢复，五本书均可读；文字书
  的批注、书签与位置 100 恢复。新进程元数据保留。JSON/Markdown 批注通过实际
  系统面板保存并读取中文笔记与定位，下滑取消返回未导出。控件入口由正式回调
  驱动，系统面板由 XCTest 操作；独立包和书库与正式数据隔离。
- [ ] Android/iOS 真机备份系统面板专项继续补验。

## Reading assistance and input

- [x] Shared CBZ/TXT/EPUB/PDF assistance includes continuous auto scrolling,
  a movable reading ruler, a focus band, configurable keys and chords, conflict
  detection, disable/reset, and versioned settings included in local backups.
- [x] Manual navigation, panels, backgrounding, viewport reflow and mode changes
  pause scrolling. Resuming requires an explicit start. Text can advance across
  chapters; comics pause at the end of the current chapter. Text fields and
  panels keep their keys, existing zoom shortcuts remain available, and custom
  navigation preserves its meaning across RTL changes.
- [x] Automated coverage includes real text scrolling, chapter boundaries,
  suspension, end/error handling, input isolation, priority, rebindings,
  conflicting aliases, settings failures and responsive layouts. Analysis and
  all 785 tests passed on 2026-11-13. macOS Release built. Native acceptance
  covered four formats, three sizes, background/panel/reflow pauses and a new
  process. Chords used full Flutter key dispatch injection; single-key events
  also used Cocoa injection.
- [x] Android volume-key page turning is opt-in, shared across reader formats,
  and follows the active pane. Release capture for panels, editing, background
  and the library. Consume repeats and matching key-up for one page per press.
  Versioned settings retain compatibility and backup support. Android physical
  device acceptance uses ADB key injection and actual touch, checking page counts,
  system volume, background return and process restart. Analysis, all 1107 tests
  and the Android Debug build passed.
- [ ] Remaining mobile touch, iOS and external page-turner acceptance is pending.

## Reading statistics

- [x] CBZ/TXT/EPUB/PDF share continuous active-time accounting with a default
  five-minute configurable idle timeout and a visible timer state. User input
  resumes idle timing; manual pause requires explicit resume. Closing settles
  the current session. Background, panels and loading suspend counting.
- [x] Settings show history, totals and per-book approximate remaining time.
  Page visits qualify after three seconds; spreads count visible pages. Text
  page counts follow the current layout. Schema 10→11 explicitly adds sessions
  and a local clear generation. Checkpoints retry after the reader closes;
  clearing rejects delayed writes. Backups include statistics and preferences,
  remap the clear generation and accept older schema 9/10 ZIP v1 backups.
- [x] macOS isolated acceptance covered four readers, real SQLite failures and
  retry after closing, a new process, idle boundaries and clear generations.
  Final status bars and statistics panels were checked at 390/800/1280 widths.
  Idle boundary checks use a controlled monotonic clock; final layout checks
  also inject foreground lifecycle state. Auto-scroll activity and manual
  pause are covered by a repeatable widget regression beyond five minutes.
  On 2026-11-13, analysis and all 816 tests passed; macOS Release built.
- [x] 2026-11-18 Android API 36 模拟器通过手动暂停后实际翻页不恢复、一分钟
  可配置闲置边界与实际输入恢复、真实退到系统桌面后的暂停及返回后继续。闲置
  使用受控单调时钟，前后台采用真实系统生命周期。关闭并新进程启动后累计时长保留。
  另通过 SQLite 只读写入失败保留、恢复可写后重试落盘，以及清除后新进程不恢复旧记录。
- [x] 2026-11-18 iOS 模拟器通过手动暂停后实际触摸不恢复、配置一分钟闲置及
  实际触摸恢复。真实 Home 后停计时，返回等待操作；新进程历史累计 154654 ms
  保留。闲置使用受控单调时钟，后台采用真实系统生命周期。
- [ ] Android/iOS physical-device lifecycle and touch acceptance remain pending.

## Parallel reading

- [x] 2026-11-13 用户确认双书模式仅为当前操作窗格计时，焦点切换转移计时，各书
  独立保存记录。四格式共用工作区，宽度达到 900 时并排，窄窗切换并保留实例。
  隔离导航、设置与进度，关闭其中一本保留另一本。正文设置持久化为单书快照并
  纳入备份。默认独立导航，后续联动记录见下项。
- [x] 2026-11-17 新增可关闭的全书相对位置联动。活动窗格驱动跨格式翻页、正文
  滚动与导航，目标侧保留本书定位和 PDF 缩放。焦点切换与关闭取消过期请求，
  仅活动侧计时。比例映射为近似对照，语义对应需额外映射。macOS EPUB/PDF、
  漫画/PDF 双向翻页、连续滚动、停用和窄窗跟随通过，静态分析与 1100 项测试通过。
- [x] 静态分析、全量 825 项测试与 macOS Release 构建通过。macOS 隔离验收覆盖
  TXT/EPUB、漫画/PDF、双漫画、双 PDF 三尺寸，焦点计时、手动暂停、独立设置、
  SQLite 失败恢复、关闭一侧与新进程恢复。驱动注入 UI 回调、生命周期、单调帧
  调度与时间偏移。
- [x] 2026-11-18 Android 平板尺寸模拟器通过仅活动侧计时、焦点转移、手动暂停
  保留和窄屏双书切换。修复右侧仿真翻页误判系统边缘：全局坐标使用整个 Flutter
  视图宽度判断，不使用被窗格覆写的 `MediaQuery.size`。三项新增回归先复现失败，
  修复后通过；实际右侧拖动联动两书至规范位置 646，关闭一侧和新进程均保留位置。
  Android Debug 构建、静态分析和全量 1247 项测试通过。真机边缘手势与帧耗时保留。
- [x] 2026-11-18 iPad Air 11 英寸 / iOS 26.5 模拟器横屏双书通过真实右窗格拖动，
  联动两书至位置 687；仅活动侧计时、焦点转移后手动暂停保留、关闭一侧和新进程
  进度保留通过。系统触摸由 XCTest 驱动，配对/设置入口复用正式控件回调。
- [ ] Android/iOS 真机触摸与生命周期验收待补。

## Next: shared reflowable reading core

- [x] 2026-11-19 正式 EPUB HTML 列表支持 `ol start`／`li value` 和倒序。
  复用现有计数和标记样式，支持零、负数、嵌套、非法值回退及列表图片失败回退；
  不改写规范正文、版本 1 范围或 EPUB 后端。长列表的选文、分页与三尺寸重排通过，
  真实 EPUB worker 保留旧修订、引文及链接范围，编号实现提交 `abee976`。
  呈现边界见[配置 v10](epub-rendering-profile.md#html-显式列表编号2026-11-19)。

- [x] Extract the first format-neutral flow-document/session model and shared
  Flutter reader entry for TXT and EPUB. EPUB still uses a contained
  `transitionalHtml` adapter; the next step is semantic block conversion, not
  expanding HTML support or adding a WebView.
- [ ] Keep parsing, sanitization, resource resolution and format-specific
  progress mapping in adapters while replacing EPUB's temporary HTML adapter
  with controlled flow blocks.
  2026-11-20 最新实施口径：先确定内部文档支持规范与转换／降级规则，验证
  calibre 可复用边界及各平台执行位置，再打通 EPUB 转换闭环和旧定位兼容。
  下文 CSS 实现与验证保留为历史能力；未支持的输入差异先按转换规则分类，
  不再一律作为扩展渲染器或正式切换的前置任务。当前仅整理待办，等待用户选择。
  2026-11-13 开始为新格式补齐受控语义块与原生排版。MOBI 候选 unseal 1.3.0 的
  独立 MOBI 入口已验证七份公开样本；其渐进会话入口需要 XML 7，当前 EPUB
  使用 XML 6，HTML 渲染器同时固定 html 0.15.6。兼容实验放在隔离目录，
  新格式通过语义模型接入，沿用原有正文范围与定位契约。
  2026-11-19 复核完整 EPUB 迁移条件：现有语义块的 CSS 字段少于 EPUB HTML
  路径，尚未承载背景/列表图片和完整间距等已交付能力；语义列表标记还参与
  `flowBlocksText`，与 EPUB v1 的 DOM 正文坐标有差异。迁移前须补齐呈现模型和
  标记/正文边界，并证明规范文本、旧范围、锚点与配音位置保持一致，不能直接切换。
  本轮未改变 EPUB 呈现后端，也未将此项标为完成。
  2026-11-19 已实现列表标记边界前置能力：`FlowListMarkerMode` 保留旧格式默认
  坐标，同时支持装饰标记不进入正文、锚点及选文。独立测量边界保留分页尺寸。
  静态分析与 1325 项测试通过；macOS 真实 EPUB 投影、三尺寸日夜配色、指针选文、
  实际批注、重排及来源删除冷启动通过，旧偏移 9 和两条范围保留。正式 EPUB
  适配器和 CSS 呈现尚未切换，此整项继续保持未完成。
  2026-11-19 已补语义列表图片：受控字节模型、内外标记、级联／继承／简写重置、
  资源复用与安全回退；轻量搜索和旧默认格式不读取这些装饰。HTML 与语义块共用
  固定 1em 解码控件，外置标记锚定同一行框，RTL 真实跨段选区保持连续。真实
  EPUB worker 投影保留规范修订、旧范围与链接锚点，三尺寸明暗和图像解码后的
  截图检查通过；静态分析与全量 1402 项测试通过。间距等兼容仍待补，
  未切换正式 EPUB 后端。
  2026-11-19 已补显式语义背景容器：跨段／嵌套分组、受控缩放和平铺、资源复用、
  暗色调制与损坏回退，HTML 和语义路径共用纯绘制层。真实 EPUB worker 组合投影
  保留规范修订、旧引文和链接范围；三尺寸明暗截图、RTL/LTR 拖选、高亮、分页和
  重排回归通过；静态分析与全量 1424 项测试通过。间距、边框及其余 CSS 兼容
  仍待补，完整迁移保持未完成。
  2026-11-19 已补受控物理边内边距：常用绝对／相对长度、级联与显式继承、空白盒，
  背景包含 padding，子块按实际剩余宽度排版；body 仍由阅读偏好控制。真实 EPUB
  worker 组合投影保留旧范围；三尺寸明暗、实际链接点击、跨段选文和重排回归通过。
  静态分析与全量 1450 项测试通过；逻辑边、外边距折叠、边框及其余 CSS 兼容
  仍保留，正式 EPUB 后端尚未切换。
  2026-11-19 已补横排逻辑内边距：与物理边共同比较级联顺序、保留逻辑继承来源，
  父子反向时读取正确的父级逻辑边；两种根方向结果随阅读偏好即时选择，无须重新
  解析章节。三尺寸明暗 Widget、注入链接点击／选文、重排及阅读方向切换回归
  通过；静态分析与全量 1467 项测试通过。外边距折叠、边框和其余 CSS 兼容
  继续待补，完整迁移仍未完成。
  2026-11-19 已补语义背景色与物理边框：受控色值／相对边宽、级联、重置和计算值
  继承；透明无效装饰不生成冗余盒。背景覆盖 padding box，边框宽度参与子块排版。
  EPUB CSS 清理与投影共用保留 RGBA 词法的打印器。三尺寸明暗像素与截图、失败
  回退、实际链接／选文注入、重排及旧范围回归通过；损坏列表图片的多位编号已
  修复裁切，保留原 1em 盒和坐标。外边距、逻辑边框、列表／行内／单元格样式及
  其余 CSS 兼容继续待补，未切换正式 EPUB 后端。静态分析与全量 1532 项测试通过。
  2026-11-19 已补语义逻辑边框：与物理边共同级联，宽度／样式／颜色分别继承
  正确的父级对应边；同一缓存声明按每个元素方向映射。内边距与边框共用方向
  解析器，根阅读方向变化时选择预先解析的物理结果。真实 EPUB worker 的 alpha
  及旧范围、三尺寸明暗 Widget 的链接／Alt 选文、重排和方向切换回归通过。
  静态分析与全量 1549 项测试通过；外边距、列表／行内／单元格样式及其余 CSS
  兼容继续待补，完整迁移仍未完成。
  2026-11-19 已补常用语义编号：字母／拉丁别名、罗马、前导零、常见符号与 none，
  支持 type 提示、CSS 级联／简写／继承与图片优先。超出有效范围按规则回退；默认
  text 模式保留旧标记正文。none 的零宽行框修复 RTL 跨段不连续选区，实际字体与
  多行高几何不变；真实 worker 的旧范围、三尺寸明暗选文／高亮和重排通过。
  静态分析与全量 1615 项测试通过；其余计数样式、列表位置／默认盒、外边距及
  行内／单元格样式仍待补，未切换后端。
  2026-11-19 进一步补齐预定义数字替换（含中文逐位数字）、希腊及日文／iroha
  字母序列，处理规范后缀、负数回退和最小整数。真实 worker 的旧范围、三尺寸
  明暗实际字体、选文与重排通过；累加式／复杂数词及自定义计数器仍待补。
  静态分析与全量 1687 项测试通过，正式 EPUB 后端未切换。
  2026-11-19 补齐亚美尼亚／格鲁吉亚／希伯来累加式及中文天干地支固定序列，
  明确范围、特殊值和越界回退；真实 worker 旧坐标及三尺寸明暗选文／重排通过。
  静态分析与全量 1742 项测试通过。
  2026-11-19 补齐复杂东亚数词及 ethiopic-numeric：按各语言处理补零、省略、
  前缀、后缀与范围回退；连续空分组和最小／最大整数边界有回归。真实 worker
  旧范围及三尺寸选文／重排通过，自定义计数器和列表盒排版仍待补。
  三尺寸明暗实际字体（含 Kefa 的埃塞俄比亚字形）已核对；静态分析与全量
  1798 项测试通过。
  2026-11-19 自定义计数器先补清理前置：共享解析层保留顶层 @counter-style
  的独立身份、大小写和导入顺序，不读取图片符号 URL，不参与普通元素级联；
  修复转义引号导致后续规则丢失的问题。尚未接入自定义求值，整项仍待补。
  静态分析与全量 1803 项测试通过。
  2026-11-19 自定义文字计数接入六种基础系统、精确前后缀、范围与循环安全回退，
  支持大小写、整体替换和最后有效描述；极端整数与重复字符在生成前受限。真实
  worker 旧范围及三尺寸明暗选文／重排通过；pad、extends 和其余语法仍待补。
  静态分析与全量 1844 项测试通过。
  2026-11-19 自定义 pad 按 Unicode 扩展字符簇处理表示与负号宽度，保留空符号／
  多字符份数及生成预算。直接复用锁定的 characters 1.4.1，无依赖版本升级；
  组合附标／emoji、真实 worker 及三尺寸明暗选文／重排通过，extends 等继续待补。
  静态分析与串行全量 1854 项测试通过。
  2026-11-19 自定义 extends 支持前向引用、显式重置、未知父级及继承环；预定义
  样式共用算法和元数据，所有支持类型的表示一致性通过。三尺寸明暗与真实
  worker 旧范围回归通过；未声明名称和其余语法继续待补。
  静态分析与串行全量 1865 项测试通过。
  2026-11-19 合法未声明名称（含大小写错配）按规范覆盖先前样式并回退十进制，
  无效语法仍保留先前有效声明。真实 worker 及三尺寸明暗选文／重排通过，转义名
  与其余语法继续待补。
  静态分析与串行全量 1872 项测试通过。
  2026-11-19 计数名称共用 CSS 标识符消费与安全序列化，规则头、extends／fallback、
  长简写及行内样式支持转义与注释边界。按位置恢复 AST，避免结构字符注入和
  内部名字泄漏；真实 worker 旧范围及三尺寸明暗选文／重排通过。
  静态分析与串行全量 1896 项测试通过。
  2026-11-19 外边距值与共享盒边级联前置具备：物理／逻辑边、负值、auto、继承
  及相对单位延迟解析；padding 复用规则并保持非负边界。尚未接入外边距布局和
  折叠，整项继续推进。
  静态分析与串行全量 1911 项测试通过。
  2026-11-19 相邻正负外边距、父子／兄弟及空块折叠模型和原生盒组件具备，
  空块边框位置与流高度分别计算，负溢出点击、背景语义隔离及三尺寸明暗已验证。
  静态分析与串行全量 1929 项测试通过。尚未接入语义投影或正式 EPUB，继续推进集成。
  2026-11-19 外边距按 opt-in 语义组保留，同盒背景／边框／内边距共用容器；
  嵌套、空块、列表与表格投影及真实 EPUB worker 保持规范修订、旧范围和锚点。
  静态分析与串行全量 1935 项测试通过；阅读器布局、段间距覆盖和负溢出末页范围继续推进。
  2026-11-19 受控 margin 接入原生语义盒树，父子／兄弟／空块折叠、正负逻辑
  边距、段间距覆盖及原始块语义隔离具备；文档根覆盖视觉溢出末尾范围。
  三尺寸明暗实际字体、损坏背景、链接、高亮、字号／方向重排，以及分页／滚动
  末尾可达性通过。正式 EPUB 仍用 transitionalHtml，其余 CSS 关卡继续推进。
  静态分析与串行全量 1960 项测试通过。
  2026-11-19 装饰文字标记接入作者显式 inside／outside／initial、继承及长简写；
  零宽有效行框保留基线与正文选择，实际字体宽度预留避免长编号裁切。
  三尺寸明暗、长补零编号、跨段高亮、分页／字号重排和 RTL 多行续行对齐通过；
  真实 worker 保持旧范围。缺省位置随列表默认盒继续迁移，正式 EPUB 尚未切换。
  字体晚加载后预留宽度与正文起点同步更新；静态分析与串行全量 1999 项测试通过。
  2026-11-19 普通 UA 默认声明的独立来源与作者级联前置具备，margin／padding
  共用属性过滤、简写展开与逻辑边继承；有效作者声明覆盖默认值，初始值显式重置。
  尚未启用列表默认盒，继续推进样式和语义容器接入。
  静态分析与串行全量 2007 项测试通过。
  2026-11-19 完整装饰块投影接入 ol／ul 默认盒与嵌套层级，逻辑 40px 起侧、
  一 em 顶层间距、嵌套归零和默认 outside；作者覆盖及裸 li／内层 p 间距分别处理。
  三尺寸明暗、长编号、实际字体和正反跨层拉丁／阿拉伯文高亮通过；修复 RTL
  无标点段落的垂直选择边界，旧字形、行高及移动 Widget 长按回归通过。
  正式 EPUB 尚未切换，继续补其余 CSS 与原生对照关卡。
  静态分析与串行全量 2028 项测试通过。
  2026-11-19 受控行内九档字重、相对继承与 normal 显式重置具备，标题／强调／
  表头 UA 默认可覆盖，标记所属字重与内层文字独立。小数字重在共享清理入口
  规范化，超出配置的声明单独移除，避免 csslib 丢弃整份样式；真实 worker 保持旧范围。
  三尺寸配对普通／粗体字形、高亮及字号重排通过，继续补其余行内／表格 CSS。
  静态分析与串行全量 2073 项测试通过。
  2026-11-19 行内 normal／italic／oblique、默认斜体标签及继承重置已具备，
  标记与内层文字独立，oblique 为原生斜体近似，角度与可变字体轴仍待支持。
  真实 worker 保持旧范围，三尺寸明暗四种真实字体 face、高亮与重排检查通过。
  正式 EPUB 尚未切换；静态分析与串行全量 2091 项测试通过。
  2026-11-19 font 简写的受控字重／形态展开具备，完整值才提交省略项重置，
  继承、重要性与源顺序统一处理。共享解析隔离非 px 绝对行高的依赖断言，
  相对行高及相邻声明保持；真实 worker 旧范围和三尺寸明暗高亮／重排通过。
  用户字号继续优先，字体族简写、变体等及正式 EPUB 切换仍待补。
  静态分析与串行全量 2130 项测试通过。
  2026-11-19 字体族长简写的有序列表、继承与初始值具备，默认等宽字体可覆盖，
  标记与内层文字分别取字体。真实 worker 旧范围及三尺寸明暗默认／用户字体
  检查通过，缺字子集的实际后备字形宽度与目标字体一致；用户正文字体优先，
  切换字体保持旧锚点。完整缺失字体的原生回退及正式 EPUB 切换继续待补。
  静态分析与串行全量 2174 项测试通过。
  2026-11-19 独立 macOS 宿主已验证完全缺失字体回退及用户字体覆盖，实际字形
  宽度分别与 Georgia／Arial 目标完全一致。正文缓存补齐 fontId，固定主题的
  三尺寸明暗切换回归通过；其他平台仍需原生补验，未切换正式 EPUB。
  静态分析与串行全量 2174 项测试通过。
  2026-11-19 基本装饰线长简写具备，UA 覆盖、所属计算值与祖先线延伸分别处理，
  内层 none 不清除祖先线，独立行内盒边界和 display:contents 分别核对。
  真实 worker 旧范围及三尺寸明暗字体、组合线、表格、标记隔离、高亮／重排通过。
  线型／颜色及对应 CSS 盒布局仍待补，正式 EPUB 尚未切换。
  静态分析与串行全量 2210 项测试通过。
  2026-11-19 单元格内边距、边框／背景、对齐和方向已进入独立语义样式矩阵，
  保留显式零值与空单元格，真实 worker 的正文、修订、搜索、旧锚点／范围通过。
  共享 left／right 与 start／end 分开，三尺寸明暗实际字形及用户覆盖通过；
  修复颜色函数与图片共存时丢背景图片的问题。单元格盒布局和正式 EPUB 切换仍待补。
  静态分析与串行全量 2240 项测试通过。
  2026-11-19 原生单元格盒、最终逻辑表宽百分比内边距、行高／基线、背景恢复
  与横向溢出滚动已接入，UA 表头／单元格默认值及 HTML 对齐提示来源分开。
  RTL 跨格选文按源码顺序，处理 Scrollable 无穷端点避免坐标变换产生 NaN。
  十二项几何及七项章节交互、三尺寸明暗真实字体与无本机字体检查通过；移动
  原生触摸、合并边框／间距、跨行列与其余表格 CSS 仍待补，正式 EPUB 尚未切换。
  静态分析与串行全量 2269 项测试通过。
  2026-11-19 嵌套屏幕媒体类型条件已贯通计数规则、普通声明与 EPUB 资源清理，
  支持列表、only／not、嵌套交集及原文顺序；未匹配组不读取资源，嵌套导入不升级。
  真实 worker 旧范围／锚点及三尺寸明暗字体、选文／重排通过。媒体特征、supports
  条件与图像符号仍待补；正式 EPUB 尚未切换。静态分析及全量 2300 项测试通过。
  2026-11-20 分离边框表格的水平／垂直及外围间距已承载，UA 默认、CSS 初始值、
  属性提示与作者覆盖分别级联；相对长度随字号重排，百分比间距保持无效。
  固有／干／实际尺寸、首行基线及百分比内边距引用一致；真实 worker 的旧范围
  和三尺寸明暗字体、背景恢复、跨格高亮／重排通过，原生触摸仍待补。
  静态分析及全量 2317 项测试通过；合并边框、跨行列及其余表格 CSS 继续待补。
  2026-11-20 跨行列属性、行组与空 tr 已投影为独立布局元数据，原正文矩阵和
  锚点不变，行零保留组末含义，超长值在整数解析前限幅。21 项边界与真实 worker
  通过，原生合并布局仍待接入。静态分析及全量 2338 项测试通过。
  2026-11-20 跨行列原生布局已接入：行组内零跨度、内部间距、跨行高度和基线
  分别处理；4096 列预算、重叠／异常结构保留原矩阵正文。RTL 跨行盒的当前
  与框架重放端点均按命中格和源码顺序映射，正反选文通过。七项槽位、八项
  新增几何及十四项章节检查、普通／合并十二张三尺寸明暗真实字体预览通过。
  公式最终无裁剪，依赖的保守干高度估算与精确基线待补分别记录；合并边框、
  其余表格 CSS 及移动原生触摸仍待验，正式 EPUB 尚未切换。
  静态分析及全量 2360 项测试通过。
  2026-11-20 空单元格的 show／hide、继承／重置与可见内容分类已接入，隐藏
  仅影响背景／边框绘制，跨行和全空行的几何保持。修复语义正文的保留空白
  未计入选文偏移；HTML 代理继续使用其片段归并契约。八项级联、十三项投影、
  真实 worker、六项三尺寸明暗真实字体与正反向精确范围通过，六张预览已核对。
  原 HTML 公式等回归保持，正式 EPUB 尚未切换。静态分析及全量 2387 项测试通过。
  2026-11-20 十种边框线型身份已保留，visible 由线型派生，旧布尔构造保持
  solid／none 兼容；hidden 与 none 的逻辑继承和空单元格投影经真实 worker 保持。
  新增十四项、定向 84 项检查通过；当前绘制策略未改变，合并边框冲突与共享边
  几何仍待接入。静态分析及全量 2401 项测试通过。
  2026-11-20 共享边冲突独立规则已具备，隐藏／none、宽度、线型和六类所属元素
  按规范比较，平局保持块／行内起侧顺序。25 项正反候选检查通过；隔离浏览器
  跨行／跨列同级色边对照确认较早行获胜。候选收集及原生共享边绘制仍待接入。
  静态分析及全量 2426 项测试通过。
  2026-11-20 边框模式、表格／行／行组／列／列组所属盒已进入独立元数据，
  列组 span／实际 col、空行与紧凑轨道范围分别保留，旧正文及 caption／列锚点
  不变。八项模式、四项所属盒及真实 worker 共 18 项检查通过；模式与声明列
  尚未切换实际布局。静态分析及全量 2438 项测试通过。
  2026-11-20 六级所属盒的逻辑共享边段已具备，跨格内部线遮挡、逐段冲突、RTL
  与有界扫描分别验证。新增 20 项及既有七项网格检查通过；隔离浏览器确认
  同一跨行侧边可按行采用不同获胜宽度／颜色。尚未改变页面，原生几何及绘制
  继续待接入。
  静态分析及全量 2458 项测试通过。
  2026-11-20 单元格半边宽和表格外围尺寸已独立推导，外围按所有行列的最大
  半宽计算，与当前 Edge 隔离样本一致；查询不展开跨度。九项定向检查通过；
  仍未切换原生调用，实际几何及共享边绘制继续待补。
  静态分析及全量 2467 项测试通过。
  2026-11-20 受控合并边框已接入原生语义章节：半边宽参与固有／干／实际布局，
  共享交点避免透明重复叠色，间距／自身 padding／empty-cells 按合并模式处理。
  caption、外层作者盒及表格背景失败恢复分别保留。实际网格不因未覆盖的尾部
  声明列扩张，空行零轨道高度与浏览器样本一致。批注从同一单层委托读取实时
  文本和范围，修复 RTL 回调缓存滞后，严格坐标校验保持。19 项新增、49 项定向
  及十二张真实字体三尺寸明暗预览通过；线型仍为实线近似，其余尺寸规则及正式
  EPUB 切换继续待补。
  静态分析及全量 2486 项测试通过。
  2026-11-20 supports 声明条件的 not／and／or 与嵌套已具备有界求值前置，
  29 项语法、重要性、透明颜色、畸形／循环结构及预算检查通过。属性能力由
  调用方判定，尚未连接页面规则和资源清理，不将其记为完整 @supports 支持。
  静态分析及全量 2515 项测试通过。
  2026-11-20 supports 首批六类字体／表格声明能力与实际级联共用值校验，
  未评估属性保留独立状态，不经 not 误判。十项新增及共 81 项定向检查通过；
  其余属性判定和正式规则／资源接入继续待补，当前页面行为保持。
  静态分析及全量 2525 项测试通过。
  2026-11-20 supports 的内外边距、背景色与物理／逻辑边框声明能力已与实际
  展开器共用，规范化颜色、数量限制和失败回退分别核对。九项新增及共 102 项
  定向检查通过；其余属性与正式级联／资源接入继续待补。
  静态分析及全量 2534 项测试通过。
  2026-11-20 已评估 supports 条件已接入普通级联、计数器与 EPUB 资源，按原序
  与媒体嵌套求交，未知条件继续忽略。原始组边界隔离损坏头，逻辑词法分隔、
  小数字重、位置恢复及克隆均验证，不匹配资源在读取前排除。19 项新增、相关
  定向 97 项及六张实际字体三尺寸明暗预览通过，旧坐标和正反批注范围保持。
  呈现配置更新为 v11，仍为受控子集；完整条件、其余 CSS 与语义适配器切换待补。
  静态分析及全量 2553 项测试通过。
  2026-11-20 方向、文字／垂直对齐和列表长简写条件已复用实际展示声明展开，
  计数器名称语法与注册表查找分开，列表图片查询不读取探测资源。十一项新增、
  相关定向 69 项、六张实际字体三尺寸明暗预览与正反精确批注通过；旧正文与
  修订保持，未知属性及扩展语法继续待补。
- [x] 受控语义块与原生渲染基础，覆盖标题、段落、列表、引用、代码、图片、表格、
  行内样式和锚点链接。原生块沿用现有规范坐标、选文与重排位置，图片保留自然尺寸。
  2026-11-13 三尺寸 Widget 与 macOS 原生排版、正文完整对应、字体重排和模式
  切换已验证，原生驱动采用指针注入与受控帧调度。静态分析、全量 829 项测试和
  macOS Release 构建通过。EPUB 适配器转换与新格式接入继续推进。
  2026-11-19 修复 RTL 普通段落及旧 text 列表跨段选文：起点零宽有效行框保留
  连续选择，旧数字正文与范围不变。三尺寸明暗、实际字体多语种／附标字形对照、
  Alt 拖选与 Android/iOS Widget 长按通过；静态分析及全量 1626 项测试通过。
  移动原生触摸仍单独待验。
- [x] Evaluate a maintained, cross-platform parser for unencrypted MOBI/KF7/KF8
  only after the flow core can represent its extracted reflowable content.

## After performance: extensible book sources

- [x] Integrate the Mansou server in `../venera/venera_web` as an API-backed
  source. Configure a server URL and an optional Bearer API Token, with the token
  stored in secure storage. Verify an authenticated business endpoint when
  testing access because the health endpoint is public.
- [x] Start Mansou integration with completed server downloads. Comics require
  `POST /api/v1/downloads/{taskId}/cbz` to prepare an export, followed by
  `GET /api/v1/downloads/{taskId}/cbz`. Novels expose
  `GET /api/v1/novels/downloads/{id}/epub` and `/txt`. Download the exported file
  into managed local storage and preserve its server/task identity for retries
  and deduplication. Imported files use existing readers and the managed-file
  removal choice. Failed transfers, cancellation, and failed persistence clean
  their new assets before retry. API contract tests and phone/tablet/desktop
  widget coverage verify the first slice. On 2026-11-12, the existing NUC
  instance passed live export, Drift persistence, deduplication, and offline
  reader checks for a 23-page CBZ, a two-chapter EPUB, and a 6,019-character TXT.
  Verification used temporary files and an isolated database. Physical-device
  UI acceptance remains pending. Contract references are the Mansou repository's
  `doc/auth.md`, `apps/server/src/routes/downloads.ts`,
  `apps/server/src/routes/novels.ts`, and `packages/contracts/src/openapi.generated.ts`.
- [x] 统一书源导航与实例管理，提供本地导入、OPDS 浏览和 Mansou 内部源入口。
- [x] 新增独立「浏览」Tab，书源管理移入设置、书源卡片进入连接配置，统一书库添加书籍与 Wi-Fi/
  链接导入入口，将 OPDS 添加和浏览操作归位。2026-11-19 用户确认一级导航顺序为
  「书库／书单／浏览／搜索／设置」，平板和桌面沿用；浏览保留管理书源快捷入口。OPDS／Audiobookshelf 目录使用独立
  导航栈保留上下文，远程详情进入完整窗口；来源配置更新／删除后返回来源列表。
  文件、文档／图片文件夹、链接和 Wi-Fi 共用添加面板，接收运行入口关闭面板后仍可访问。
  三尺寸明暗截图检查与 Widget 交互、取消／失败恢复通过；静态分析及全量 1341 项
  测试通过，另补真实 EPUB worker 兼容回归通过。真实来源和真机专项仍单独保留。
- [x] 2026-11-19 Mansou 第一阶段日常内部源管理。设置内书源卡片菜单提供独立
  管理页，完整保留禁用／能力受限源、收藏、版本和服务端健康／质量。支持类型、
  名称、启用及收藏筛选，单源启停／收藏、可见项全选与批量启停，失败仅按原目标
  重试失败项。成功后刷新搜索可用源，提示失效选择，不自动扩大单源搜索范围。
  三尺寸明暗、320 项滚动、长名称与键盘占用、认证失败、部分重试及退出取消有
  Widget 回归；真实 Provider 与隔离 HTTP 服务验证凭据分离、事务批量、返回状态
  核对及多客户端刷新。正式管理客户端只读解析 NUC 的 323 个源；未写真实 NUC。
  静态分析及全量 1367 项测试通过。精确部署版本、NUC 写入及移动原生验收继续保留，
  安装／更新／账号仍按 P3 延期。
- [x] 全局搜索覆盖书库、可搜索 OPDS 与 Mansou 漫画/小说，支持独立失败、
  分页、取消、重试与返回状态恢复。
- [x] 本地保存最近 20 条去重搜索关键词，支持历史重搜、清除、跨页面恢复与
  存储失败重试。筛选条件变化沿用已提交关键词，实现提交 `e2b4099`。
- [x] 共用远程作品详情与加入书库操作，支持 Mansou 在线章节阅读、稳定续读、
  服务端下载任务创建及完成后下载到本机。验证旧书库与本地阅读兼容性。
- [ ] 对统一书源界面与在线阅读进行真实 OPDS/Mansou 实例、手机和平板真机验收。
  当前已完成可控 HTTP 契约、失败恢复和 390/800/1280 宽度的明暗主题渲染检查。
  2026-11-12 已完成 macOS 深色 Debug 窗口回归，覆盖详情布局、搜索历史与清除、
  NUC 指定小说的前两章预览、续读及返回搜索。NUC 更新后预览接口返回 200，
  手机、平板及其他来源的验收继续保留。详见[带截图的验收报告](../output/pdf/fbooks-macos-ui-acceptance-2026-11-12.pdf)。
- [x] Define the built-in book-source adapter registration interface so local
  libraries and OPDS remain first-class sources. 2026-11-19 新增可替换注册表及能力声明，
  本地、OPDS、Mansou 与 Audiobookshelf 各自独立适配。未支持操作在 I/O 前失败，
  拒绝错误来源与取消后的迟到结果，不重开不可读格式。沿用现有配置/安全凭据、
  来源身份和 schema 14；真实 Provider/SQLite 与三类认证隔离通过。静态分析及
  全量 1303 项测试通过，无 UI 或宿主改动。此项只覆盖随应用编译的适配器接口，
  外部插件 ABI、运行时加载和通用配置协议继续保留后续范围。
- [ ] Provide source plugin configuration, credential handling, failure states,
  and an availability policy without exposing unreadable formats to users.

## Later distinctive features

### M4A/M4B embedded chapters

- [x] 2026-11-18 内嵌章节目录与跳转。支持 Nero chpl 与 QuickTime text/tx3g
  章节轨，完整目录优先，中文标题、64 位偏移与扩展 box 长度有回归。后台仅按需
  读取元数据和章节样本，不加载整本音频；有界读取和严格时间/字节边界拒绝损坏。
  章节派生自原音频，跳章沿用既有时钟、播放/暂停状态与备份，无数据库结构变更。
  目录失败独立重试，旧面板不操作切换后的音轨。静态分析及 1295 项测试通过；macOS
  三尺寸明暗、正式控件回调、真实 ZIP 恢复、来源删除后的新进程 7000 ms 暂停
  恢复及实际解码续播通过。Android/iOS 专用模拟器真实目录点击、来源删除、
  冷启动 7000 ms 暂停恢复、实际解码续播与自然结束均通过。复杂编辑与无独立
  Nero 的碎片化目录映射仍未实现，其他编码继续待样本；边界补验记录如下，
  不恢复已延期的真实中断专项。

2026-11-19 补齐两份自生成边界样本与可复现脚本。碎片化 MP4 的 Nero
独立目录可正确返回 0／3000／7000 ms；隐藏 Nero 后，fragment 章节样本不被
猜测为普通样本表。有效双段 QuickTime 编辑列表包含一秒空编辑，以实际 movie
时基生成；当前安全返回空目录，再读取普通文件仍可用。两份文件经 FFprobe 识别
及 FFmpeg 实际音频解码通过，读取不改写原文件。本项补样本与降级回归，不代表
已实现 fragment 或复杂编辑的目录映射，也不替代原生播放／真机跳章验收。
静态分析及全量 1369 项测试通过。2026-11-19 入口整理及 Mansou 管理版本
（`482b467`）的 macOS Release 与 iOS Simulator Debug 构建通过；隔离 iPhone 17
模拟器正式入口进程正常，空库 schema 14 且无启动错误。未覆盖实际触摸或系统面板；
第三方插件产生既有编译警告，未变更宿主或依赖锁。

### Background TTS

- [x] System offline speech for the shared flow reader, with a persistent book
  queue, passage cursor, installed voice and rate. Restart restores paused state.
  Commands cancel stale work, writes are serialized, and content revisions,
  missing books/voices and storage errors retain a retryable queue.
- [x] Android/iOS/macOS background media controls and mobile audio focus.
  Calls, audio interruptions and headphone removal pause playback until an
  explicit resume. Windows has in-app controls; Linux reports speech unavailable.
- [x] Sentence/passage mapping uses canonical `TextRange` identities and
  temporary blue highlighting. Optional following targets the active pane only.
  Automatic playback retains the existing reading-statistics idle policy.
- [x] 2026-11-17 macOS acceptance covered actual TXT, EPUB and HTML speech,
  pause/resume, media callback dispatch, chapter and book advancement, completion,
  three window sizes and new-process paused-position recovery. A malformed
  generated EPUB retained its queue, then resumed after the normal Repair use
  case. Source sample removal preserved managed playback. The dark library,
  left window controls, 40 books and the existing PDF were checked.
  Analysis and all 1049 tests passed. macOS Release, Android Debug and unsigned
  iOS Debug builds passed.
- [x] 2026-11-18 Android physical-device acceptance used the installed Xiaomi
  speech engine and its reported offline voices. Native utterance completion and
  cancellation, background passage advancement, system media play/pause/next,
  canonical-range following and actual blue highlighting passed. A new process
  restored range [723, 783) paused and resumed explicitly. Locked-screen system
  pause/resume passed with both system lock and paused lifecycle verified.
- [x] 2026-11-18 River's iPhone 12 / iOS 27.2 Debug acceptance covered native
  speech completion/cancellation, background passage advancement, canonical-range
  following/highlighting and media-handler callbacks. A new process restored
  range [121, 181) paused and explicitly resumed it.
- [ ] Physical headset/call interruptions, extended power-saving conditions
  and Windows/Linux runtime acceptance remain pending. macOS media callbacks used
  plugin-channel injection. On 2026-11-18 the user chose to continue automation
  and lowered physical headset insertion/removal and real-call acceptance to
  low priority. Continue other backlog work before those cooperative checks.

### Audiobooks and synchronized reading evaluation

- [x] Evaluate local audio, Audiobookshelf and EPUB Media Overlays, with explicit
  book pairing and independent audio/text progress unless a validated timeline
  maps audio to text. The isolated macOS M4A/SMIL prototype restored 4685 ms and
  canonical text range [21, 43) in a new process. The production import picker
  continues to expose supported reading formats. Scope, source contracts and
  pending runtime checks are in the [evaluation](audiobook-follow-evaluation.md).

### Local paired audio playback

- [x] MP3/M4A/M4B import from the reader toolbar explicitly pairs managed tracks
  with an existing book. Ordered tracks retain independent clocks, speed and
  paused restart recovery. SHA-256 deduplication, batch rollback and reimport
  repair preserve track identities and progress. Schema 11→12 is explicit.
- [x] TTS and audio share one media handler and mutually exclusive engines.
  Playback supports seeking, speed, track navigation and automatic advancement.
  Versioned ZIP backups retain audio files and clocks, accept schema 9–11 ZIPs,
  and preserve local pairings for existing publications.
- [x] 2026-11-17 macOS acceptance covered actual MP3/M4A/M4B decoding and playback,
  seek/speed, shared TTS ownership, injected media callbacks, missing/corrupt file
  repair, SQLite failure recovery, real ZIP restore and three window sizes.
  A new process restored 20043 ms paused and resumed after source files were
  removed. The 45-book library, two PDFs, dark theme and left window controls
  were preserved. Analysis and all 1133 tests passed. macOS Release, Android
  Debug and unsigned iOS Debug builds passed.
- [x] 2026-11-17 Android physical-device acceptance covered MP3/M4A/M4B decoding,
  seek/rate, ordered extra tracks, real system previous/next/play/pause, background
  timing, locked-screen controls, automatic track advancement and queue completion.
  New-process recovery restored 7489 ms paused at 1.25× and resumed to 10959 ms.
  Test files were bundled in an isolated host and imported through the normal use cases.
- [x] 2026-11-18 iOS physical-device acceptance covered actual MP3/M4A/M4B,
  seek/rate, automatic track advancement, background timing and media-handler
  callbacks. New-process recovery restored the second track at 16477 ms paused,
  1.25×, then explicitly resumed playback.
- [ ] Physical headset/call interruptions, extended power-saving conditions
  and Windows/Linux runtime acceptance remain pending. File selection was injected
  through the picker port during native acceptance. Standalone audio-library
  and Audiobookshelf acceptance are recorded below.

### Standalone audiobooks

- [x] Add MP3/M4A/M4B to ordinary import and download entry points with a dedicated
  audio publication type and player. Reuse the existing managed-file lifetime,
  audio decoder, paired tracks and ZIP support. Retain stable track clocks when
  the primary file is repaired, with an explicit audio reading locator.
- [x] Separate track identity from asset identity through schema 12→13, retaining
  existing paired-audio data. Opening an audio publication prepares its primary
  track without starting playback. Additional tracks use the existing panel.
- [x] Verify import, missing-file repair, failure recovery, library filtering,
  source entry points, native playback and new-process restoration.

- [x] 2026-11-17 analysis, all 1177 tests, macOS Release, Android Debug and
  unsigned iOS Debug builds passed. macOS acceptance covered actual three-format
  decoding, seek/rate, additional tracks, missing-file Repair, content revisions,
  explicit restart, SQLite write failure/retry, ZIP restore and three sizes in
  both themes. A new process restored 23476 ms paused at 1.25× after generated
  source files were removed. All 49 books and both PDFs were retained.
- [x] Android physical-device playback, background/locked system controls and
  new-process paused clock/rate recovery passed on 2026-11-17, sharing the local
  audio acceptance above. Locked-screen VM disconnection was handled with native
  media-session sampling and app-written checkpoints, followed by foreground resume.
- [x] 2026-11-18 River's iPhone 12 passed standalone three-format playback,
  actual background timing and paused new-process clock/rate recovery, sharing
  the local audio acceptance above.
- [ ] Physical headset/call interruptions, extended power-saving conditions
  and Windows/Linux runtime acceptance remain pending.
  Native file selection used the replaceable picker boundary. M4B embedded chapter
  navigation remains separate.

### Audiobookshelf source

- [x] API-token source configuration with secure storage and credential rollback,
  authenticated connection tests, library browsing with pagination, search and
  shared item details. Preserve reverse-proxy path prefixes and source/library/item
  identities. Download supported MP3/M4A/M4B tracks into managed local storage.
- [x] Validate all files before one database transaction. Partial downloads,
  cancellation, decoding and persistence failures retain retryable metadata and
  clean staged files. Re-download repairs missing files while preserving clocks.
  Revised audio/track lists retain prior downloads, and concurrent deletion or
  repair invalidates stale transfers. Reuse the existing offline player and ZIPs.
- [x] 2026-11-17 用户确认无现成实例，使用本地测试服务推进。macOS 验收通过正式
  编辑器与实际安全存储验证 Token、认证失败恢复、浏览搜索、三格式多轨下载、
  中途失败重试、缺失轨道修复、ZIP 和三尺寸明暗界面。停止服务后新进程恢复
  24902 ms、1.25× 暂停并成功离线续播，保留 50 本书与两本 PDF。
  静态分析通过，当前工作区全量 1196 项测试通过，macOS Release、Android Debug
  和 unsigned iOS Debug 构建通过。界面驱动通过 RPC 调用正式控件回调。
- [x] 2026-11-17 Android physical-device acceptance used the local contract server
  through an ADB USB port forward. Actual secure credentials, authenticated library
  browsing/search, three-track downloads and playback passed. After stopping the
  server and removing the forward, a new process restored 22206 ms paused at 1.5×,
  then played offline to 26419 ms. Checks called production use cases and wrote
  their results inside the isolated app, while the earlier player checks used UI
  callbacks and real Android media keys.
- [x] 2026-11-18 River's iPhone 12 used the local contract server over the
  actual LAN. Secure-token configuration, authenticated browsing/search,
  three-track downloads and playback passed. With the server stopped, new
  process 2211 restored 20939 ms paused at 1.5× and played offline to 23943 ms.
  The isolated host called production use cases; no real ABS server was available.
- [ ] Real Audiobookshelf server acceptance remains pending. Search returns up to 100 matches per library. Playback sessions,
  ebookFile pairing and server progress synchronization remain later extensions.
  跨设备同步继续按用户决定延期。

### EPUB Media Overlays

- [x] Packaged SMIL narration uses the EPUB worker, explicit per-book clocks and
  native audio clipping. Full canonical element ranges drive temporary passage
  highlighting and optional active-pane following. Nested seq/par, clock forms,
  missing end bounds, encoded paths and bad-source failures are covered.
- [x] TTS, local audio and narration share one system media handler. Per-book
  JSON v2 history retains clocks after switching books or closing the player,
  accepts the earlier v1 checkpoint and is included in ZIP settings backups.
  Revised EPUBs retain old clocks until repair or an explicit narration restart.
- [x] 2026-11-17 macOS acceptance covered actual M4A clipping and advancement,
  seek/rate, follow on/off, same-chapter page jumps, temporary highlights, shared
  media callbacks, source revision rejection and the ordinary Repair use case,
  cache corruption recovery, ZIP restore and three window sizes. A new process
  restored 25453 ms paused at 1.5× and rebuilt corrupt cache after source files
  were removed, retaining range [4790, 4870). The library retained 46 books and
  both PDFs. Analysis, all 1165 tests, macOS Release, Android Debug and unsigned
  iOS Debug builds passed.
- [x] 2026-11-18 Android physical-device acceptance covered actual clipped M4A,
  system previous/next cues, seek/rate, automatic cue advancement, follow on/off
  and visible highlighting of range [4790, 4870). TTS, local audio and narration
  retained one active media owner. A new process restored cue 1 at 27729 ms,
  1.25× with follow disabled, then resumed. Locked-screen system pause/resume
  passed using app-written checkpoints and verified lock/lifecycle state.
- [x] 2026-11-18 River's iPhone 12 passed native M4A clipping, automatic cues,
  previous/next, seek/rate, follow on/off and visible range [4790, 4870).
  Actual UIKit background state and Dart paused lifecycle accompanied progressing
  clocks in all three engines, with one active owner across hand-offs. A new
  process restored cue 1 at 27729 ms paused, 1.25×, follow disabled, then resumed
  and rebuilt the canonical range. The isolated Debug host used injected picker
  paths, UI/controller callbacks and the audio_service method channel; actual
  Control Center/lock-screen buttons and long-duration power saving were not tested.
- [ ] Physical headset/call interruptions, extended power-saving conditions
  and Windows/Linux runtime acceptance remain pending. Narration uses supported
  text/audio par structures. Standalone audio and Audiobookshelf are recorded above.

- [x] 2026-11-18 iPhone 17 模拟器通过系统“文件 → 打开方式”冷启动 PDF、EPUB、
  CBZ，对应阅读器与正式系统交接通过。其余文件类型及多文件直接打开继续保留。

### iOS document-folder acceptance

- [x] 2026-11-18 River iPhone 12 / iOS 27.2 系统目录与入口选择验收发现插件会将
  入口复制到临时目录，导致目录边界校验拒绝。iOS 改用原位系统选择器，并在导入、
  重复、修复和失败/取消后释放访问权；桌面保留原选择器。
- [x] XCUITest 从真实系统面板导入 Markdown 和 HTML，包含关联章节、图片及 HTML
  CSS。删除发送端专用样本目录后，新进程保留七本隔离书籍且正文可读；从设备取回
  的两个实际托管包包含引用资源并排除无关文件。连续两次取消目录选择后仍可重试，
  书库保持不变。Profile 签名构建、静态分析及全量 1244 项测试通过。
- [x] 2026-11-18 iPhone 17 模拟器通过目录与入口两阶段取消、重新导入、缺失
  文档修复与源目录删除后的冷启动，系统面板由 XCTest 操作。
- [x] Android API 36 模拟器发现入口缓存副本被目录边界拒绝，改用 SAF 授权目录
  按引用读取并复用文档打包。实际 Markdown、链接 HTML、SVG 和 CSS 入包，排除
  无关文件；两阶段取消、错误格式拒绝、缺失文档修复、源删除后的冷启动通过。
  取消与失败清理、越界路径拒绝及资源读取回归通过；分析与全量 1250 项测试通过。
- [ ] 第三方文件提供方继续延期。Windows/Linux 保留待环境验收。

### Wi-Fi book transfer

- [x] Manual IPv4 listener with an ephemeral port and an eight-digit session
  code, bilingual browser upload, progress and cancellation. One upload at a
  time, with a 2 GiB file limit. Durable versioned batches reuse managed import,
  content deduplication, the import coordinator and retry after failure.
- [x] Mobile backgrounding stops reception and cleans unfinished uploads.
  Returning to the foreground requires explicit activation. Desktop reception
  remains active until stopped. Apple hosts declare local-network usage and
  the macOS Release sandbox allows inbound connections.
- [x] 2026-11-17 macOS/Edge acceptance covered three native window sizes,
  multi-file transfer, deduplication and actual database-failure recovery in a
  new process. Physical Android acceptance covered computer-to-phone TXT/EPUB
  transfer, normal readers, an empty file, cancellation after 81,920 bytes,
  background interruption after 512 KiB and a durable failed-batch cold restart.
  Analysis and all 1072 tests passed. macOS Release, Android Debug and unsigned
  iOS Debug builds were verified.
- [x] 2026-11-18 River's iPhone 12 accepted actual computer-browser uploads
  over the LAN: wrong-code rejection, two TXT files, one EPUB and duplicate
  content passed. All three readers returned the expected source text. Switching
  to system Settings after receiving 512 KiB stopped the receiver during the
  actual paused lifecycle; foreground return did not restart it. A new process
  retained all three texts and no active receiver/pending batch. The existing
  network authorization state worked; a fresh permission prompt was not tested.
- [ ] Fresh iOS permission grant/denial, Windows/Linux runtime, AP isolation and
  full-disk acceptance remain pending. Receiver services were stopped after
  acceptance. On 2026-11-18 the user confirmed no Windows/Linux environment;
  native runtime checks remain pending an available machine or VM.

### Contextual AI questions

- [ ] Extracted-content index keyed by publication revision and locator.
- [ ] Context selection, citations, and jump-to-passage behavior.
- [ ] Provider abstraction, credential storage, privacy policy, and offline
  behavior.

## Working agreement

2026-11-20 跨机器交接：保留的方向关键词修复已提交为 `146ad31`，交接前
静态分析及全量 4089 项测试通过；现有兼容实现均保留。剩余任务已按有限内部
文档与转换架构重新整理，建议从 A1 支持规范和 A2 calibre 复用验证开始。
后续用户已授权自动持续推进；A1～A5 核心完成，当前推进 A6，详见顶部最新状态。

2026-11-20：表格纵向 UA 默认已归属行组 middle、行／单元格 inherit，作者
行／行组对齐、提示、单元格覆盖和重置保持；旧实现失败样本已复现。新增
两项数据与六项布局回归，30 项数据、45 项集成、37 项默认字体布局、15 项
ZIP／真实字体、静态分析及全量 4086 项通过。三尺寸明暗六张局部优化图目检
通过，规范范围与真实链接保持。无新领域协议、依赖、缓存或技能，配置与
清单同步至 v88，正式 EPUB 后端切换和其余表格 CSS 继续待补。

2026-11-20：any-link／link／visited 已按 HTML、SVG／XLink 和 MathML 的实际
属性识别；不记录访问历史，visited 恒不命中。新增六项，27 项定向、16 项
资源／ZIP／默认字体、15 项 ZIP／真实字体、静态分析及全量 4078 项通过。
真实链接解码、搜索修订与旧范围保持，沿用已有绘制和视觉基线。配置及清单
同步至 v87；无新领域协议、依赖、存储或技能，其余交互状态和正式 EPUB
受控后端迁移继续待补。

2026-11-20：非嵌套 is／where 已共用完整关系匹配和有界参数；普通匹配按宽容
列表丢弃坏成员，能力查询要求每个成员完整受支持，is 取有效成员最高权重，
where 恒为零。新增八项，182 项定向、94 项资源／ZIP／默认字体、14 项 ZIP／
真实字体、静态分析及全量 4072 项通过。规范坐标及资源门控保持，复用视觉
基线。无新领域协议、依赖、缓存或技能，配置与清单同步至 v86；嵌套逻辑、
of-selector 和正式 EPUB 后端切换继续待补。

2026-11-20：单格式字体提示已保留解码身份，TTF／OTF 按 ASCII 大小写及同义
格式处理；不支持／未知提示在 I/O 前跳过，有效覆盖、无提示字节校验及同列表
失败恢复保持。三项新增，81 项定向、98 项资源／实际 ZIP／真实字体及静态分析
通过；全量 4064 项通过。注册字节、旧范围及三尺寸重排保持，复用视觉基线。
无新领域协议、依赖或技能，配置与清单同步至 v85，tech／其他字体及正式 EPUB
后端切换继续待补。

2026-11-20：文字标题与网格已复用分组共用自动宽度和横向滚动，换行／不可
分词下限、作者方向与对齐、干／实际布局及旧坐标保持。三项新增，33 项布局／
数据、21 项默认字体整章及 54 项真实字体完整范围通过，静态分析及全量 4061 项
通过。普通六图和折叠三尺寸三图已裁剪压缩目检。无新领域协议、依赖、缓存
或技能，配置与清单同步至 v84；标题位置／盒样式／图片排版、显式表格尺寸及
正式 EPUB 后端切换继续待补。

2026-11-20：标题 UA 居中与表头条件默认已补齐，父级非初始对齐正常继承，
自身作者／提示覆盖保持。两项新增，按规范及独立原生证据更正三处旧居中预期，
45 项直接／ZIP／真实字体回归通过；静态分析及修正后全量 4058 项通过。300px 列宽
确保对齐样本有实际空白，六张三尺寸明暗裁剪图已目检。无新依赖或技能，配置
与清单同步至 v83；标题包裹宽度／位置及正式 EPUB 后端切换继续待补。

2026-11-20：表格标题已承载作者对齐和方向，逻辑 start／end、继承／重置及
标题独立方向覆盖保持。九项新增，43 项定向通过，实际 ZIP／旧坐标、三尺寸
明暗真实字体、选文及字号重排通过；静态分析及全量 4056 项通过。六张新画面
已从保留原图裁剪压缩后目检，无裁切。无新依赖或技能，配置与清单同步至 v82，
标题位置／盒样式、表格整体尺寸与正式 EPUB 后端切换继续待补。

2026-11-20：字体 src 已按完整顶层项读取，损坏尾词／未知函数不泄露 URL，
有效顺序、前值、local 覆盖及读取／字体校验失败后的候选恢复保持。四项新增，
78 项定向、95 项资源／实际 ZIP／真实字体及静态分析通过；全量 4047 项通过。
三尺寸明暗、用户覆盖及旧范围保持，复用视觉基线。无新依赖或技能，配置与
清单同步至 v81；格式／技术能力与正式 EPUB 后端切换继续待补。

2026-11-20：字体族描述符及普通／简写／行内改写已共用完整解码身份，无效
列表／保留词／通用族不读取字体或抹去有效前值；引号关键词、空字符串和内部
空白保持。四项新增，110 项定向、93 项资源／实际 ZIP／真实字体及静态分析
通过；全量 4043 项通过。三尺寸明暗、用户覆盖及旧范围保持，复用视觉基线。
无新依赖或技能，配置与清单同步至 v80，正式 EPUB 后端未切换。

2026-11-20：字体／计数描述符的重要声明已在原生解析与 I/O 前忽略，大小写、
转义、EOF 及有效前值保持，普通重要样式及字符串字面值不变。三项新增，94 项
定向、84 项资源／实际 ZIP／真实字体及静态分析通过；全量 4039 项通过。规范范围、
字体注册与用户覆盖保持，复用视觉基线。无新依赖或技能，配置与清单同步至 v79，
正式 EPUB 后端未切换。

2026-11-20：优先级已按完整 token 统一普通声明与查询，大小写／转义 important
生效，转义感叹号、注释拆词、NBSP、URL 路径及坏字符串恢复保持身份。四项
新增，75 项定向、82 项资源／ZIP／真实字体及静态分析通过；全量 4036 项通过。
三尺寸明暗、选文、重排与旧范围保持，复用视觉基线。无新依赖或技能，配置与
清单同步至 v78，正式 EPUB 后端未切换。

2026-11-20：字重已共用严格 CSS 数值与空白边界，坏小数、NBSP／细空格不再
变成合法字重，声明／简写／查询一致，有效优先级、相对字重及结构检查保持。
三项新增，114 项定向、81 项资源／ZIP／真实字体及静态分析通过，全量 4032 项通过；三尺寸明暗、用户覆盖、选文、重排与旧范围保持，复用视觉基线。
无新依赖或技能，配置与清单同步至 v77，正式 EPUB 后端未切换。

2026-11-20：长度单位转义已单次解码，数值与单位分离，转义 e／% 不改词法身份，
NBSP 不裁为空白，声明与查询共用完整 token 保护／有类型恢复。四项新增，30 项
定向、81 项资源／ZIP／真实字体及静态分析通过，全量 4029 项通过；三尺寸明暗、
用户覆盖、选文、重排和旧范围保持，复用视觉基线。无新依赖或技能，配置与清单
同步至 v76，正式 EPUB 后端未切换。

2026-11-20：Q／q 绝对长度已共用换算和有类型恢复，4Q = 1mm，盒／边框／表格／
字体及查询保持一致，有限数与负值限制不放宽。三项新增，26 项定向、78 项资源／
ZIP、13 项实际字体／阅读器及静态分析通过，全量 4025 项通过；三尺寸明暗、用户
字号覆盖及旧范围保持，复用视觉基线。无新依赖或技能，配置与清单同步至 v75，
正式 EPUB 后端未切换。

2026-11-20：科学计数已共用有类型数值 AST 恢复，字体简写的字号、行高及九档
字重生效，普通级联／查询／打印复用；负值和溢出不重置原样式，计数器整数
约束不放宽。三项新增，139 项定向／资源／ZIP、19 项真实字体／阅读器及静态
分析通过，全量 4022 项通过；三尺寸明暗、用户覆盖、选文、重排和旧范围保持，
复用视觉基线。无新依赖或技能，配置与清单同步至 v74，正式 EPUB 后端未切换。

2026-11-20：简单盒／表格长度已按完整 token 校验，坏数字不再收缩成伪零或
吞掉后续样式，原有效值保持，函数等复杂值不前置改写。查询保留已评估失败
与未评估属性区别，普通资源预取及旧范围保持。四项新增，95 项定向／集成
及静态分析通过，全量 4019 项通过；复用视觉基线，无新依赖或技能，配置与
清单同步至 v73，正式 EPUB 后端未切换。

2026-11-20：顶层声明的科学计数百分比已按源码位置保护／恢复，查询与实际
一致，普通零值不误替换，损坏数字、重复百分号及非有限值不复活声明，后续
样式保持。四项新增，82 项定向／资源／ZIP、28 项实际字体／阅读器及静态
分析通过，全量 4015 项通过；三尺寸明暗选文与重排保持，复用视觉基线。
无新依赖或技能，配置与清单同步至 v72，正式 EPUB 后端未切换。

2026-11-20：科学计数维度长度已接入共享解析与连续源码项打印恢复，单位、
符号限制、有限值和溢出保护保持，查询与实际盒／表格一致。科学计数百分比
因依赖丢失百分号及后续规则而继续拒绝。五项新增，137 项定向／本地资源／ZIP
集成及静态分析通过，全量 4011 项通过；无新可见布局，复用视觉基线。已有
source_span 1.10.2 显式声明为直接依赖，原源离线锁定校验通过，包版本未变。
无新技能，配置与清单同步至 v71，正式 EPUB 后端未切换。

2026-11-20：坏字符串后的样式已按共享扫描恢复，未转义 LF／CR／CRLF／FF
不再吞掉后续声明及规则，损坏规则头按完整边界剔除，有效续行不变。五项新增，
95 项词法／级联／本地资源和实际 ZIP worker 回归通过，静态分析及全量 4006 项通过；不涉及布局变化，无新增截图或真机验收。复用原扫描与恢复器，无新
依赖或技能，配置与清单同步至 v70，正式 EPUB 后端未切换。

2026-11-20：td／th 内容最小宽度已接入，内边距和实际边框另计，跨列及无列
提示时的受限分配保留下限和溢出。四项新增，40 项定向、28 项 ZIP／真实字体／
阅读器集成及静态分析通过，全量 4001 项通过；三尺寸明暗、RTL、选文和字号
重排保持。六张 160px 高局部图已核对，共 20696 字节；复用既有尺寸与布局，
无新依赖或技能，配置与清单同步至 v69，正式 EPUB 后端未切换。

2026-11-20：列／列组最小宽度已接入，组缺省逐列应用且显式列优先，跨度与
内容可撑宽，受限分配保留下限及溢出，异常网格不错误套用列宽。五项新增，37
项定向、30 项 ZIP／真实字体／阅读器集成及静态分析通过，全量 3997 项通过。
三尺寸明暗、RTL、选文和重排通过，六张 160px 高局部图已核对，共 20608 字节。
无新依赖或技能，配置与清单同步至 v68，正式 EPUB 后端未切换。

2026-11-20：td／th 内容最小高度已共用行高度解析与原生自然尺寸计算，内边距
和实际边框另计，内容及基线继续撑高。两项新增，32 项定向、55 项 ZIP／字体／
阅读器集成、静态分析及全量 3992 项通过；三尺寸明暗、跨行选文、滚动、重排
及合并背景恢复通过。六张局部图已核对，本项冻结原图并裁剪无损压缩至 41448
字节。无新依赖或技能，配置及清单同步至 v67，正式 EPUB 后端未切换。

2026-11-20：tr 最小高度已从 CSS／HTML 提示投影至原行模型，共享干／实际测量，
内容和跨行继续撑高，空行及异常网格回退保留归属。六项新增，37 项定向、21 项
ZIP／真实字体／阅读器集成、静态分析及全量 3990 项通过；三尺寸明暗、双向
选文、滚动及字号重排通过，六张局部图已核对，裁剪无损压缩后共 42888 字节。
无新依赖或技能，配置及清单同步至 v66；无新增真机验收，正式 EPUB 未切换。

2026-11-20：分号型 at-rule 的原始非打印头已单独剔除，import／namespace／
charset 不吞掉后续样式；合法注释导入保持，损坏导入不读取。两项新增，97 项
定向／资源／ZIP／阅读器检查、静态分析及全量 3984 项通过。复用原分号
边界判断，无新依赖或技能，配置与清单同步至 v65；复用有效视觉基线，无新截图
或真机验收，正式 EPUB 后端未切换。

2026-11-20：@media 复用 supports 的条件头保护，原始媒体条件以类型节点保留，
展开共用原求值函数；空头不变为无条件，损坏头不丢后续规则。三项新增、61 项
逻辑回归、91 项资源／ZIP／阅读器集成、静态分析及全量 3982 项通过。复用
既有机制，无新求值器、依赖或技能，清单及配置同步至 v64，无新截图或真机验收；
媒体特征及其余已知头恢复待补，正式 EPUB 后端未切换。

2026-11-20：未知 at-rule 按完整分号或块边界忽略，保留相邻声明及后续规则，
不作为变量节点处理；圆括号／方括号／字符串／注释及转义保持，未知块不读取
导入、字体或图片。五项新增，20 项输入回归、四项本项单测、91 项资源／ZIP／
阅读器集成、静态分析及全量 3979 项通过。复用原规则扫描，无新依赖或技能；
清单及配置同步至 v63，复用有效视觉基线，无新截图或真机验收。正式 EPUB 未切换。

2026-11-20：普通选择器头的原始非打印 token 已在保护前按完整规则剔除，列表
整条忽略，media／supports 组内邻居及字符串／注释／转义边界保持，坏规则不
读取资源。四项新增，17 项输入回归、72 项资源／ZIP 集成、静态分析及全量
3974 项通过。清单及配置同步至 v62，无新依赖或技能，复用有效视觉基线，无新
截图或真机验收；at-rule 头及其他损坏结构待补，正式 EPUB 后端未切换。

2026-11-20：CSS 原始 NUL 在样式表／选择器／能力查询的词法消费前共用替换为
U+FFFD，长度与源码坐标保持。四项新增、14 项定向及本地资源／阅读器检查通过；
worker 初因新样本缺少 OPF 清单项失败，补全后七项模块通过。静态分析及全量
3970 项通过。共用输入替换，无新依赖或技能；清单及配置同步至 v61，复用有效
视觉基线，无新截图或真机验收，正式 EPUB 后端未切换。

2026-11-20：非打印 token 检查已覆盖属性名，复用同一声明恢复边界。两项新增
回归先失败后通过，本地资源与 ZIP／阅读器样本同步加入坏属性名。96 项定向／
本地集成、静态分析及全量 3966 项通过。复用有效视觉基线，无新截图、依赖或技能；文档及清单
同步至 v60，规则头与 NUL 预处理仍待补，正式 EPUB 未切换。

2026-11-20：共享 CSS 入口移除含原始非打印 token 的声明值，避免依赖截断值和
后续规则；字符串、注释及转义保持。十项新增、88 项定向和 129 项本地字体／
资源／ZIP／阅读器集成、静态分析及全量 3964 项通过。复用有效视觉基线，无
新截图或真机验收；无新依赖或技能，清单与配置同步至 v59，正式 EPUB 未切换。

2026-11-20：相邻／后续兄弟及首尾／同类型结构条件共用已有 nth 父节点索引，
避免线性兄弟访问器的重复查找；索引扫描纳入同一查询预算。1918 项逻辑与
27 项本地 ZIP／阅读器／预算集成、静态分析及全量 3954 项通过。本机 16000
兄弟的相邻关系合成样本，三次解析中位约 1.060→0.090 秒；无全局 DOM 缓存、
新依赖或技能。文档与清单已同步，复用有效视觉基线；能力仍为 v58。

2026-11-20：文档级 :scope 已按整章 Document 的实际根身份接入匹配、权重、
关系及 not，未开放局部作用域。五项新增回归、118 项定向、25 项本地 ZIP／
阅读器集成与静态分析通过，全量 3952 项通过。复用有效三尺寸明暗基线，无新
人工截图或真机验收。复用既有根匹配，无新依赖或技能，清单及配置同步至 v58；
正式 EPUB 后端未切换。

2026-11-20：not 参数中的四种复杂关系已复用外层关系编译与匹配，先规范化源码，
完整回溯后取反；参数最高权重、非宽容列表和整条预算保持。18 项新增，215 项
兼容、232 项定向与 100 项本地集成通过，静态分析与全量 3947 项通过，配置 v57。
本项不改布局，复用三尺寸明暗基线及像素／范围回归；无新人工截图或真机验收。
无新依赖或技能，清单与文档已同步；嵌套及其他逻辑函数、声明上下文等仍待补，
正式 EPUB 后端未切换。

2026-11-20：未保护选择器源码按 AST 一次保留，避免名字校验反复重构整段字符串，
沿用现有封装，不增加全局缓存，能力仍为 v56。本机合成样本的 1024 条件、20 次
解析中位耗时约 1.086→0.093 秒；328 项相关回归与静态分析通过。本项不改变公共
契约，未重复全量，上一功能基线全量 3929 项通过；复用有效视觉基线。无新依赖
或技能，相关文档和清单已同步。

2026-11-20：not 复合条件与非宽容参数列表已接入独立真实 AST，任一完整成员
匹配才取反为假；最高参数权重涵盖全部成员，内部节点与匹配共用现有预算。
60 项新增、250 项兼容复核、361 项定向与 141 项最终集成通过，六张实际字体
预览已复核；静态分析与全量 3929 项通过，配置 v56。复用原子匹配、字段与 nth，
无新依赖或技能；复杂关系／嵌套、其他逻辑函数及声明上下文仍待补，正式 EPUB
后端未切换。

2026-11-20：通配前缀属性已按完整本地名扫描所有候选，任一值命中才成立，
not 取反完整结果；HTML 名字、无命名空间默认值、带命名空间敏感值与 i／s
覆盖已验，并由独立 WebKit 离线探针复核边界。56 项新增，249 项首轮及 334 项
最终定向／集成通过，六张实际字体预览已复核；静态分析与全量 3869 项通过，
配置 v55。复用既有描述、值比较和预算，无新依赖或技能；具名前缀与声明上下文
及其他逻辑函数继续待补，正式 EPUB 后端未切换。

2026-11-20：显式空前缀属性 [|名字] 已共用完整字段保护和无命名空间匹配，
不命中 xml:lang；存在／六种值操作符、i／s、转义、not、打印／克隆及权重保持。
36 项新增、297 项定向与 80 项集成通过，六张实际字体预览已复核；静态分析与
全量 3813 项通过，配置 v54。仅扩展词法入口与保护判定，无新依赖或技能；
通配／具名前缀属性与声明上下文等继续待补，正式 EPUB 后端未切换。

2026-11-20：全部已支持选择器统一有界匹配，普通／转义类型与类不再走不同语义。
HTML 类型按规范只折叠选择器名 ASCII，保留 DOM 本地名；普通类采用 CSS 空白词表，
非 ASCII 与 SVG 调整后名字保持。44 项新增、223 项定向、79 项集成与最终 7 项
真实 ZIP worker 复核通过，六张实际字体预览已复核；静态分析与全量 3777 项通过，
配置 v53。移除分流并复用既有匹配，无新依赖或技能；文档和教训已修正，命名空间
声明／属性及其他未评估条件仍待补，正式 EPUB 后端未切换。

2026-11-20：类／伪类标点后的合法 token 间注释已承载，修正此前过宽拒绝范围。
类整体保护、结构名字和 not／nth 头共用注释消费，直接／取反、打印／克隆、
权重和规范范围保持；hash／名字／函数 token 内注释及实际空白仍拒绝。
25 项新增、263 项定向与 78 项集成通过，六张实际字体预览已复核；静态分析
与全量 3733 项通过，配置 v52。复用既有保护与名字解析，无新依赖或技能；
未知状态、其他逻辑函数和命名空间声明等仍待补，正式 EPUB 后端未切换。

2026-11-20：空／通配命名空间类型 token 间注释已显式消费，真实空白不被删掉，
名字不拼接。直接／not、打印／克隆与权重保持，注释中的反斜杠／冒号／假括号／
URL 保持文本身份。20 项新增、183 项定向与 77 项集成通过，六张实际字体预览
已复核；静态分析与全量 3708 项通过，配置 v51。复用现有描述与匹配，无新依赖
或技能；具名／默认声明、命名空间属性及其他节点注释待补，正式 EPUB 后端未切换。

2026-11-20：非命名空间属性统一有界匹配，属性名仅在 HTML 元素上做 ASCII
小写；其他命名空间保持大小写，SVG viewBox 已恢复正确匹配。HTML 指定值默认
ASCII 比较与显式 i／s 覆盖已接入，Unicode 保持。49 项新增、202 项首轮及
124 项最终定向／集成通过，六张实际字体预览已复核；静态分析与全量 3688 项
通过，配置 v50。复用现有属性与 case 模块，无新依赖或技能；命名空间声明／
属性和 XML 文档模式等仍待补，正式 EPUB 后端未切换。

2026-11-20：单个空／通配命名空间类型已可作为 not 参数，补集、转义名字与
真实通配身份、参数权重及规范坐标保持。未知前缀与坏参数不反转为全匹配。
23 项新增、142 项首轮及 219 项最终定向／集成通过，六张实际字体预览已复核；
静态分析与全量 3639 项通过，配置 v49。仅扩展既有参数允许集合并复用描述校验，
无需新依赖或技能；具名／默认声明、命名空间属性等仍待补，正式 EPUB 后端未切换。

2026-11-20：空／通配命名空间类型及其通配类型已接入有界匹配和能力查询，
转义名字、字面星号、HTML／其他命名空间大小写、权重与条件组合保持。具名／
默认声明、命名空间属性及命名空间类型 not 参数继续待补，未评估条件不经取反激活。
23 项新增、473 项定向与 74 项资源／真实 ZIP worker／三尺寸明暗集成通过，六张
实际字体预览已复核；静态分析与全量 3616 项通过，配置 v48。复用既有匹配与
名字解码，无新依赖或技能；正式 EPUB 后端仍未切换。

2026-11-20：not 函数名转义已通过完整函数头等长保护接入，参数 AST／坐标与
后续规则边界保持，原始名字和左括号邻接才生效；未知名及坏参数不被修复。
30 项新增，120 项定向、73 项资源／真实 ZIP worker／三尺寸明暗集成及六张
实际字体预览通过，静态分析与全量 3593 项通过，配置 v47。复用现有保护和
单参数校验，无新依赖或技能；其他逻辑函数、命名空间等继续待补，正式 EPUB
后端仍未切换。

2026-11-20：八种非函数结构伪类关键词转义已复用完整 token 与单次名字解码，
直接／not、规范打印和权重保持；未知状态、伪元素、坏 token 与非 ASCII 相似
关键词仍拒绝。21 项新增，348 项定向及 72 项资源／真实 ZIP worker／三尺寸明暗
集成通过，六张实际字体预览已复核；静态分析与全量 3563 项通过，配置 v46。
复用既有访问器和匹配映射，无新依赖；函数型逻辑关键词转义及内部注释继续待补，
正式 EPUB 后端仍未切换。

2026-11-20：非命名空间类型转义已共用完整名字身份，转义 *／|／标点不变为
结构，直接与 not 匹配及类型权重保持。HTML 类型比较后续由 v53 修正为仅
折叠选择器名，保留 DOM 名字；其他
命名空间保留大小写，显式命名空间组合仍未评估；扫描按完整 token 前进。
45 项新增，310 项首轮定向、71 项集成与 382 项最终复核通过，六张实际字体
预览已复核；静态分析与全量 3542 项通过，配置 v45。其他伪类关键词转义及
内部注释继续待补，正式 EPUB 后端仍未切换。


2026-11-20：类名／ID 转义已由完整 token 保护／恢复和单次名字解码承载，数字
开头与标点不变为结构，权重、not 和属性／nth 组合保持。类名按 CSS 空白词表
匹配，NBSP 保持；选择器保护排除 at-rule 前导，未加引号 import 与相对图片
路径已验。59 项新增、202 项定向及 70 项资源／真实 ZIP worker／三尺寸明暗
批注重排通过，六张实际字体预览已复核；静态分析与全量 3497 项通过，配置
v44。其他节点转义及命名空间等继续待补，正式 EPUB 后端仍未切换。


2026-11-20：四类 nth-* 函数名转义已由查询／样式表共享整体保护承载，原始
名字与参数一并恢复，语义按完整源码边界及 ASCII 解码名核对；不依赖占位
头部长度。26 项新增、247 项定向与 68 项资源／真实 ZIP worker／三尺寸明暗
批注重排通过，六张实际字体预览已复核；静态分析与全量 3438 项通过，配置
v43。of-selector 与其他选择器能力继续待补，正式 EPUB 后端仍未切换。


2026-11-20：nth-* 公式标识符／维度单位支持共享单次转义解码，关键词与 n-数字
按值识别，转义数字仍是标识符，不能变成数值系数／尾数／分离符号。42 项新增，
189 项定向与 67 项资源／真实 ZIP worker／三尺寸明暗批注重排通过，六张实际
字体预览已复核；静态分析与全量 3412 项通过，配置 v42。函数名转义、of-selector
等继续待补，正式 EPUB 后端仍未切换。


2026-11-20：四类 nth-* 的 An+B 按有界 CSS token 识别，注释不合并数字／维度／
标识符，符号与真实空白约束保持；复用 BigInt、4096 字符上限及兄弟索引。完整
配平扫描忽略注释内假右括号，直接／取反、打印／克隆及资源清理已验。45 项
新增，238 项定向和 66 项资源／真实 ZIP worker／三尺寸明暗批注重排通过，
六张实际字体预览已复核；静态分析与全量 3370 项通过，配置 v41。公式转义、
of-selector 等继续待补，正式 EPUB 后端仍未切换。


2026-11-20：:not() 参数前后注释间隙已接入基本／属性／四类 nth-* 条件，函数
原始邻接、参数完整跨度和基本 token 完整性保持；. skip、# a、: empty 等
原生恢复不生效。56 项新增，197 项定向与 65 项资源／真实 ZIP worker／三尺寸
明暗批注重排通过，六张实际字体预览已复核；静态分析与全量 3325 项通过，
配置 v40。其余节点／公式内部注释、复合／列表参数继续待补，正式 EPUB 后端
仍未切换。


2026-11-20：属性字段 token 间注释已接入存在、六种操作符、标志、转义和单属性
not 参数；操作符内部区分注释与真实空白，不拼接名字／值，完整字段预算保持。
命名空间探测跳过有效字段，|/**/= 不误报，注释中的 URL 不读取。47 项新增，
263 项首轮定向与 108 项词法／资源／真实 ZIP worker／三尺寸明暗批注重排通过，
六张实际字体预览已复核；静态分析与全量 3269 项通过，配置 v39。其他节点内部
注释继续待补，正式 EPUB 后端仍未切换。


2026-11-20：:not() 已接受四类 nth-* 的单个参数，完整公式跨度、源码保护与真实
参数编译映射保持，复用 BigInt An+B、兄弟索引和预算；未知公式不反转为全匹配。
27 项新增、152 项定向和 63 项资源／真实 ZIP worker／三尺寸明暗批注重排通过，
2000 个兄弟的取反索引复用已验，六张实际字体预览已复核。静态分析与全量
3222 项通过，配置 v38；其他函数、复合／列表参数继续待补，正式 EPUB 后端
仍未切换。


2026-11-20：非命名空间属性名字、未加引号标识符值和 i／s 标志支持转义，完整
字段等长保护并从同一解析结果匹配，存在条件和 not 参数保持。转义竖线与
命名空间区分，HTML 名字及标志只折叠／识别 ASCII，非 ASCII 身份不被改变。
59 项新增，217 项定向与 62 项资源／真实 ZIP worker／三尺寸明暗批注重排通过，
六张实际字体预览已复核；静态分析与全量 3195 项通过，配置 v37。真实字段
注释、其他节点转义和命名空间继续待补，正式 EPUB 后端仍未切换。


2026-11-20：:not() 单属性参数已接入 i／s 与引号值转义，共用解码操作数和标志；
未知字段不取反，注释规范化打印保留完整恢复源码。33 项新增、140 项定向和
61 项资源／真实 ZIP worker／三尺寸明暗批注重排通过，六张实际字体预览已复核；
静态分析与全量 3136 项通过，配置 v36。复合／列表／函数参数及标识符转义继续
待补，正式 EPUB 后端仍未切换。


2026-11-20：普通属性引号值已支持单次 CSS 转义解码，六种有值操作符及 i／s
保持解码身份，完整字段拒绝裸换行。引号内注释标记和 URL 字样保留为数据，
共享字符串边界修正 CRLF 续行／十六进制终止空白；打印、克隆与资源清理已验。
29 项新增，60 项资源／worker／三尺寸明暗批注及字号重排通过，六张实际字体
预览已复核；静态分析与全量 3103 项通过，配置 v35。标识符与 not 参数内转义
仍待补，正式 EPUB 后端仍未切换。


2026-11-20：:not() 已支持单个受控基本选择器与非函数结构条件，参数完整验证后
才取反，未知／函数／嵌套参数不变为全匹配，权重只计参数。28 项新增、162 项
资源／worker／三尺寸明暗正反批注和字号重排通过；静态分析与全量 3074 项
通过，配置 v34。复合／列表参数、参数内 i／s、命名空间和转义继续待补，
正式 EPUB 后端仍未切换。

2026-11-20：普通逗号选择器列表按完整源码校验，空成员、尾逗号、遗漏或不受控
成员使整条规则忽略，打印保留坏列表与恢复的 nth／标志。按唯一元素汇总最高
成员权重并去重规范文本，异常不产生部分级联。22 项新增，154 项集成和142 项
权重检查通过，真实 ZIP worker 与十八项三尺寸明暗批注／重排保持旧范围。
静态分析与全量 3046 项通过，配置 v33；selector() 列表参数仍不开放，正式
EPUB 后端仍未切换。

2026-11-20：无注释选择器也校验类型／通配符位置及真实组合符间隙，修正
`[data-x]p`、`p.foo*` 和前导组合符意外匹配正文。打印保持已验证源码或原文，
防止错误恢复 AST 重新变为有效关系；普通四类组合和通配命名空间保持。
21 项新增、77 项资源／worker／三尺寸明暗正反批注和字号重排通过；静态分析
与全量 3024 项通过，配置 v32。正式 EPUB 后端仍未切换。

2026-11-20：属性 i／s 标志已接入等长源码保护、恢复、打印和实际匹配，六种有值
操作符共用 ASCII 折叠／严格比较；Unicode、空值、nth 组合和未知标志已验。
50 项新增、139 项定向、真实 ZIP worker 及十八项三尺寸明暗正反批注／字号
重排通过，六张实际字体预览已复核。另修复旧背景像素测试的 MemoryImage
字节身份预加载，保留原像素断言，25 项重跑通过。静态分析与全量 3003 项通过，
配置 v31；命名空间、内部注释、转义及正式 EPUB 切换继续待补。

2026-11-20：四类 nth-* 已接入完整参数保护／恢复、BigInt An+B、打印克隆及实际
匹配；解决大整数触发可选样式表整体丢失，负号与偏移保持。父元素一次建立
正反／类型索引，2000 项长列表计数通过。35 项新增，166 项定向、真实 ZIP
worker 及十八项三尺寸明暗正反批注／字号重排通过，六张实际字体预览已复核。
静态分析与全量 2953 项通过，配置 v30；of-selector、内部注释、转义函数名、
其他函数／状态条件和正式 EPUB 切换继续待补。

2026-11-20：nth-* 的 An+B 公式基础已独立实现，BigInt 保留系数／偏移与非负
倍数语义，支持奇偶、整数、负系数及规范化打印。二十项新增、静态分析与全量
2918 项通过。尚未接入参数恢复、选择器匹配或绘制，配置仍 v29；依赖函数跨度
与参数节点不完整，下一阶段从完整选择器源码恢复并校验，不能提前宣称 nth-* 支持。

2026-11-20：根／空元素与三种 of-type 伪类已接入受控匹配、查询、打印和资源
清理。根按文档首元素身份，同类型比较命名空间和本地名；:empty 明确采用
CSS3 非空文本（含空白）规则。19 项新增及真实 worker、十八项三尺寸明暗
正反批注与字号重排通过，六张实际字体预览已复核。静态分析与全量 2898 项
通过，配置 v29；nth-*、其他函数／状态条件及正式 EPUB 切换继续待补。

2026-11-20：词与子串属性匹配修正 CSS 空白／NBSP、空操作数及祖先／兄弟回溯，
开放 ~=／^=／$=／*= 查询。单选择器迭代匹配按节点、关系及扫描长度限制工作量，
耗尽不产生部分级联。32 项新增单元／资源回归，真实 worker 及十八项三尺寸明暗
正反批注和字号重排通过；静态分析与全量 2879 项通过，配置 v28。i／s 标志、
命名空间查询和其他结构伪类继续待补。

2026-11-20：背景横纵 repeat／no-repeat 双值已接入长简写、共享查询和既有四种
绘制模式；继承、重置、无效分量、资源条件和真实 ZIP worker 已验。21 项新增，
包括八项明暗像素和六项三尺寸语义界面，正文矩形／修订保持；六张实际字体
预览逐张检查。静态分析与全量 2847 项通过，配置 v27。space／round、多层和
扩展几何仍未支持，正式 EPUB 后端仍未切换。

2026-11-20：selector() 已开放属性 |= 查询，完全相等或紧接连字符时匹配，空值、
缺失属性、大小写与带符号字符串的边界已验。九组原始／打印／克隆级联矩阵和
一项资源回归新增通过；真实 ZIP worker 及十八项三尺寸明暗、正反批注与字号
重排沿该路径通过。静态分析与全量 2826 项通过，配置 v26。其余操作符继续待补。

2026-11-20：计数器 prefix／suffix／negative／pad 的 URL 图像已复用有类型算法和
混合装饰，保留继承、预定义算法、空值重置与字素预算。资源失败不复活旧文字，
零补位获胜声明保留，各样式表相对来源正确。二十项新增、六张三尺寸明暗预览、
正反批注及字号重排通过；静态分析与全量 2816 项通过，配置 v25。
其他图像函数未开放，正式 EPUB 后端仍未切换。

2026-11-20：计数器 URL 符号已投影为本地字节并接入受控语义混合装饰，文字与
一 em 图像槽同行，内外位置／RTL、整体解码失败及恢复保持尺寸和基线；超宽
标记用完整文字回退，系统缩放只应用一次。另修复两倍字号暴露的默认页码栏
横向溢出，页码文字弹性换行且保留按钮。24 项新增及投影／worker／三尺寸明暗
定向 46 项及 18 张实际字体预览逐张核对；静态分析与全量 2796 项通过，配置
v24。扩展图像描述符与正式 EPUB 后端切换继续待补。

2026-11-20：计数器 symbols／additive-symbols 的 URL 与文字混合解析、六类系统、
继承及回退已接入。逐规则仅获胜且系统相关的图像描述符可读取包内资源，失败
保留图像身份，不复活旧符号；无效／保留规则不因清理变有效。包根越界在读取前
拒绝，字面路径和单次解码保持。二十项新增、计数／资源／worker／三尺寸明暗
定向 233 项及六张实际字体预览通过，静态分析和全量 2772 项通过，配置 v23；
混合装饰和图片绘制继续推进。

2026-11-20：文字／图像引用已具备不可变混合符号表示，相邻文字合并后度量字素，
图像计一单元并保留身份；六种系统、文字描述符复制与纯文字入口回退已验。
十一项新增与 175 项计数定向通过，静态分析和全量 2752 项通过；CSS 解析、资源
和绘制继续推进，配置仍为 v22。

2026-11-20：六类计数系统已提取可复用的有类型算法，纯文字适配沿用原 API、
负号／字素补位和 60 单元预算；不使用占位字符或访问资源。十项新增及 164 项
计数定向通过，静态分析和全量 2741 项通过；图像符号解析、混合表示和实际
绘制继续推进，呈现配置仍为 v22。

2026-11-20：:first-child／:last-child／:only-child 已接入真实级联与 selector()，
只按元素兄弟计数，大小写规范化、类权重及打印清理保持。八项新增、选择器／
资源／worker／三尺寸明暗定向 84 项及六张实际字体预览通过，配置 v22。其他
结构／状态伪类与伪元素继续待补。静态分析和全量 2731 项测试通过。

2026-11-20：属性字符串内的冒号、方括号与选择器符号不再误作结构，级联权重
改按 AST 节点计数，同权重顺序和通配零权重保持；未解析命名空间前缀忽略，
原通配匹配保留。十项新增、资源／worker／三尺寸明暗定向 76 项及六张实际
字体预览通过，静态分析与全量 2723 项通过，配置 v21；查询上下文及其他选择器
扩展继续待补。

2026-11-20：选择器节点间注释不再被误当后代间隔，真实空白和显式组合符保留，
不拼接类型词；级联、权重、查询与打印共用，克隆／资源清理身份保持。十三项
新增、资源／worker／三尺寸明暗定向 66 项及六张实际字体预览通过，配置 v20。
节点内部注释、其他选择器能力和正式 EPUB 迁移继续待补。静态分析和全量
2713 项测试通过。

2026-11-20：selector() 的标签／类／ID、复合／四类组合关系及属性存在／等值
查询已用真实 DOM 级联验证，不依赖当前元素命中。共用原源码限制，完整消费、
名称／组合符、命名空间未知及独立预算已验。19 项新增、116 项定向、31 项
条件／worker／三尺寸明暗检查及六张实际字体预览通过，配置 v19；伪类、转义、
注释、命名空间和其他属性操作符继续待补。静态分析和全量 2700 项测试通过。

2026-11-20：不呈条件形状的括号型扩展已按合法未知为假处理，覆盖空值、未知词、
字符串、数字、at-keyword、hash 及配平块；声明和布尔结构不做失败后扩展恢复。
21 项新增、97 项条件／资源定向及 13 项 worker／三尺寸明暗检查通过，六张
实际字体预览逐张核对；静态分析及全量 2681 项通过，配置 v18。复杂条件形状
扩展与其他能力继续待补。

2026-11-20：@supports 函数型 general-enclosed 已具备受控前向兼容。
源码布尔结构与声明值解析分开，合法未知函数为假，损坏字符串／URL／块保持
整组忽略；未评估声明仍传播未知，不引入完整 selector()/字体能力或媒体特征。
25 项新增、93 项条件／资源定向及 33 项 worker／三尺寸明暗检查通过，六张
实际字体预览逐张核对，旧规范范围与交互保持；静态分析及全量 2660 项通过，
配置 v17。括号型扩展仍待补。

2026-11-20：background 单层简写的图片／颜色分量与查询已共用，补省略图片后
几何、scroll／受控盒、auto auto、负位置色值和引号内括号，保留分量降级。
十一项新增、实际资源／worker／三尺寸定向 48 项及 12 张明暗预览通过；旧范围
保持，全量 2635 项通过，配置 v16。多层、双值重复及扩展几何继续未支持。

2026-11-20：background-image 查询与列表／背景单 URL 共享语法；大写和转义
函数名、带引号 URI 在共享边界规范化一次，克隆／打印保留身份，包内导入／
字体／图片及远程拒绝已验。十一项新增、87 项定向、12 张实际字体三尺寸明暗
预览及全量 2624 项通过；配置 v15，background 简写查询继续未评估。

2026-11-20：groove／ridge／inset／outset 已具备受控明暗面，合并模型仅绘制时
映射 inset→ridge、outset→groove，原冲突排序与旧范围保持。九项新增、52 项
边框及 27 项章节检查、24 张三尺寸明暗预览通过；全量 2613 项通过，配置 v14。

2026-11-20：单层背景长写／简写的 inherit／initial／unset 已按父计算值处理，
默认不继承，子元素可修复父级不支持几何。八项新增、26 项背景及 20 项真实
worker／三尺寸检查通过，六张实际图片预览已验；全量 2604 项通过，配置升级 v13。

2026-11-20：背景尺寸／重复／位置／attachment／origin／clip 的能力查询与实际
投影共用规则，并修正大写关键词被拒绝。八项新增、背景定向 18 项及资源／真实
worker／三尺寸定向 35 项通过；图片与简写查询、扩展几何继续未评估。

2026-11-20：分离表格单元格和普通矩形装饰盒已复用虚线／圆点／双线，保持
Border 尺寸、背景、空单元格及正文坐标；八项新增、45 项定向、18 张三尺寸
明暗预览及全量 2588 项通过。圆角／圆形及极小矩形沿用原生实线降级。

2026-11-20：合并表格边框补虚线、圆点与双线的受控实际绘制，保持共享边冲突、
半宽尺寸、透明交点和正文范围。图案按裁剪与 8192 总标记预算限制，呈现配置
升级 v12；十项新增栅格、三尺寸明暗与旧跨格批注通过，全量 2580 项通过。
分离边框及 groove／ridge／inset／outset 保留近似。

2026-11-20：text-decoration-line 查询复用实际装饰线规则，补转义关键词保护及
按源码位置恢复；三尺寸明暗、实际下划线、真实 worker 与旧范围兼容已验。
装饰颜色／线型／厚度和简写条件继续未评估。

2026-11-20：背景投影先检查受控几何，再调用图片回调／解码 data URI；有效与缺失
资源缓存、无效声明恢复已验。此项不改变 EPUB 预处理的提前 URL 读取策略。

1. Keep a meaningful commit after each independently reviewable milestone.
2. Run `flutter analyze` and `flutter test` before each feature commit.
3. Record any new product decision or scope change here before implementing a
   substantial follow-up.
4. Prefer domain ports and format-specific locators over UI-specific state.
5. When a decision materially changes reading behavior (for example a default
   page direction or crop policy), ask for confirmation rather than guessing.

2026-11-24，S3h 已将兼容／配音 worker 的完整 ZIP 内存输入替换为受租约保护
的磁盘快照与文件流；保留旧输入范围，正式转换的 64 MiB 预算不变。并发请求
编号与退出通知共用端口，关闭等待实际回收，原件变化仍使配音 revision 失效，
已打开会话继续读取原快照。36 项定向、静态分析、全量 4306 项、中英文样本
和两端模拟器成功／损坏 ZIP 契约通过。旧解析缓存、完整章 DOM、复杂结构和
超长连续端点仍保留边界；真机 Release 新基准及性能验收标准尚未完成。

S3i 真机 Release 观测准备已完成：当前分章探针支持不可调试 Release 的只读
回环报告，iOS 已签名、Android 已核对不可调试；静态、全量 4308 与 6 项定向
通过，Android 模拟器实际 Release 首转／缓存新进程及精确恢复通过。用户解锁
后已完成两端各一次首转／五次缓存的真实 Release 观测，详见下述结果。


S3i 随后完成[真实 Release 观测](epub-mobile-release-validation.md#2026-11-24分章文件输入后的真机-release-观测)：
189 章／147.6 万规范 UTF-16 单位中文长篇，iPhone 12 首轮准备／预检 13248 ms、
五次缓存中位数 2300 ms；Android 16 为 20395／3676 ms。每端六进程，原件、
正文和定位均通过，无回退／框架错误，端点与进程清理完成。首次进程峰值约
170.2／334.8 MiB，非净正文内存。未控制热状态、未重复稳定冷转换，尚无发布
性能标准；这些实测数值不用于宣称达标或与不同模式／样本直接比较。


2026-11-24， [S3j 全章选区回归](epub-incremental-conversion.md#s3j全章全选与长范围端点回归2026-11-24-完成)
发现并修复完整布局加载后过早全选导致仅选旧正文带的竞态。两种平台 Widget
验证实际全部选文、长范围结束手柄、精确批注与重建后的全局位置／窗口读取，
56 项模块、静态与全量 4310 项通过。原生超长端点、RTL／跨页和活动选区扩展
未加载窗口仍保留边界，不将此前 Release 观测推广为本次修复的硬件验收。


2026-11-24， [S3k 兼容章缓存](epub-incremental-conversion.md#s3k兼容会话正文缓存有界化2026-11-24-完成)
将旧兼容／配音会话的无界完整章持有改为两章 LRU；在途请求独立合并，失败
可重试，关闭后不重新缓存。真实文件／worker 验证淘汰重读、定位／链接／搜索
一致、并发排空与失败恢复，20 项模块、静态与全量 4313 项通过。未改存储／
定位协议和固定依赖补丁，ZIP 解压缓存、字体与单章 DOM 峰值仍保留边界。


2026-11-24 用户确认：开书性能优化后移，先完成功能与功能验收，再制定统一
性能指标并集中优化。此前 ≤1 秒提议不作为发布门槛；未来体验指标测量点击
书籍封面至上次阅读位置的可读正文显示，准备／预检观测只作为分阶段数据。


2026-11-24， [RTL 语义路径端点](epub-mobile-touch-validation.md#2026-11-24-rtl-语义路径移动控件端点回归)
补齐 Android／iOS Widget 变体的真实长按、独立起止手柄、窄屏高亮菜单与精确
v1 引文；真实字体相关模块 16 项通过。此为控件回归，不代表原生或跨页验收。
兼容原始 HTML 的移动 RTL 选区建立另有未解决失败，已保留为功能修复项。


2026-11-24，兼容 HTML 的[首次选区登记](epub-mobile-touch-validation.md#2026-11-24-兼容-html-首次选区登记修复)
已定位为正文嵌套登记后外层更新缺少下一帧调度，并修复为仅在 `hasContent`
变化时调度。两端旧实现的就绪断言先红，修复后兼容 HTML／语义路径的首次
长按、起止端点和精确高亮通过，真实字体相关模块 74 项、静态与全量 4317 项通过。
没有修改偏移协议、阅读默认值或 SDK；原生和跨页验收边界保留。


2026-11-24，[两端模拟器 RTL 原生输入](epub-mobile-touch-validation.md#2026-11-24-两端模拟器-rtl-原生端点与新进程恢复)
补齐正式语义／兼容 HTML 各两进程，共八进程的原生长按、独立起止手柄、可见
高亮菜单与完整 locator／批注身份精确恢复。合成夹具不含用户书籍，源摘要与
规范范围不变；框架错误／转换警告为空，静态与全量 4317 项通过。两端均为
Debug 功能验收，不计硬件性能或 Profile 构建通过；跨页、原生超长端点、更广
双向组合和真机输入继续保留。性能优化按用户确认后置。


2026-11-24，[同章单页分页拖选](epub-mobile-touch-validation.md#2026-11-24-单页分页手柄页边停留跨页)
已支持独立手柄页边停留连续翻页、松手／取消停止，沿用 LTR／RTL 方向，范围
限于已加载正文。64 项跨页 Widget、2 项超高首块空白页回归和实际阿拉伯字体
相关模块 140 项通过；两端模拟器的语义／兼容 HTML 四组 RTL 原生跨两页与精确
高亮通过。原生全选后超长端点、未加载窗口扩展、双页／跨章和性能指标继续
保留；不推广为真机、所有双向混排或本轮新进程持久化通过。

本轮静态分析无问题，全量 4383 项通过；专用模拟器及探针已关闭。
