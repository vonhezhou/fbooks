# Fbooks roadmap

This is the source of truth for product progress and the order of work. Before
starting a new milestone, review this document together with
`docs/architecture.md`; update the checkbox, acceptance criteria, and commit
reference when the milestone is complete.

## Prioritized reader backlog

2026-11-27 [桌面原生文字滑块预检](validation/reader-text-sliders-desktop-unavailable-20261127.json)
当前独立macOS构建成功，原10书及文字偏好保持。屏幕录制权限缺失且原生目标不可信，
未发送鼠标输入，保留未验证；下一批真机的设备目标也需确认，不提前延期功能。

2026-11-27 [iPad元数据与书单正式完整导航](validation/library-ipad-full-navigation-20261127.json)
补齐书库菜单到详情编辑、ASCII草稿取消、四星/标题保存与冷启动恢复、正式恢复来源值；
批量双书新建、书单页成员与冷启动归属、删除取消及准确确认通过。已清理测试书单，
两书业务字段及完整位置保持；未新增产品修改，真机中文输入法仍待验。

2026-11-27 [独立 iPad OPDS 原生专项](validation/opds-ipad-native-20261127.json)完成模拟器
横竖屏五分类、下载状态、目录翻页及新进程完整940 locator恢复，正文摘要一致。
平板实机、输入法、平板离线／取消仍未验，整项保持未完成。

随后[iPad Mansou在线专项](validation/mansou-online-ipad-native-20261127.json)补齐正式连接、
单源中文输入读回与搜索、准确书目、1654章目录和前两章969/936字正文；新进程完整
locator及原EPUB位置保持。仅模拟器，未代替真实平板、输入法、下载或离线验收。

同一独立实例补齐[iPad八项文字滑块](validation/reader-text-sliders-ipad-native-20261127.json)：
连续拖动、屏幕与最终保存、新PID本书偏好与完整位置恢复通过；正式关闭本书覆盖后
全局／本书文字偏好均空。仅横屏模拟器，不替代真实平板或桌面验收。

2026-11-27 [独立 Android OPDS 原生专项](validation/opds-android-native-20261127.json)
完成正式配置、真实五分类／最新列表、公开EPUB下载、目录与原生下一页；保存492。
关闭本轮模拟器Wi-Fi／数据且无默认网络，PID4159→6531恢复完整locator、正文和局部
像素；网络已恢复。受控两时机Cancel、.part清理、503及1440字节恢复通过，测试书／源
已清理；真实单源搜索辨认两条同名目录项，已有EPUB识别且未重复获取。最终1书／1源
归档和SQLite检查通过，仅本轮实例关闭。共用源码分析及全量5353项保持；量具批次／
标签／就绪失败分别保留。平板与真机另验，下一项接续平板模拟器，不提前延期功能。

2026-11-27 [OPDS 下载取消与原生恢复](validation/opds-download-cancellation-20261127.json)
修复取消只检查新数据块、导致等待响应头／停滞正文不能中止的问题；接入单请求
HTTP abort，统一领域取消并复核文件完成到提交前的取消，保留共用客户端与提交边界。
35项直接、分析及全量5353项通过；本机真实HTTP成功／404与取消后清理和恢复通过。
独立iOS原生两次取消均在固定5秒内关闭连接，桩503与恢复准确TXT通过；本轮书／源
正式清理，原两书／两源和完整位置保持。仅受控手机模拟器与本机服务，Android接续，
不替代真机、平板、公开来源故障或真实网络切换。无需新技能，边界已同步架构。

2026-11-27 [OPDS 下载后详情状态修复](validation/opds-public-details-state-20261127.json)
接续原生发现的状态缺陷：详情现在兼容同一书源的获取URL，下载后显示已下载与
查看书库作品，保留来源隔离及历史身份。3项三尺寸先红回归、18项直接、分析与
最终全量5347项通过；最终iOS包PID28190准确状态和书库入口通过，未重新下载。
该修复不改变原生离线契约中的转换/下载实现，旧静态提示记录保留并链接本次修复。

2026-11-27 [独立 iOS 公开 OPDS 原生专项](validation/opds-public-ios-native-20261127.json)
完成正式配置、五分类／最新列表、公开EPUB下载与书库本地阅读；第一幕跳转后下一页
保存437。PID22701→25031在临时主isolate HTTP拒绝边界下恢复完整locator及正文，
原在线书377保持；正常包已恢复PID26278，2本／2源及SQLite quick_check通过。
仅手机模拟器与受控网络边界，不等同真机断网；Android／平板、取消与404仍待验。
原全部模拟器关闭、谓词编码和即时旧树分别保留；详情静态未下载提示的差异另列，
未用书库成功隐藏该观察。产品503文件摘要不变，沿用本轮分析与全量5344项。

2026-11-27 [公开 OPDS 导航修复与真实契约](validation/opds-public-navigation-contract-20261127.json)
找到 Ebooks libres et gratuits 可用目录，修复 Atom entry 内分类链接被误作书籍、
导致根目录无可点击入口的问题。获取条目优先，完整元数据 type=entry 不作目录。
真实5个分类、100本列表／分页、OpenSearch及一本 EPUB 下载通过；下载文件11章、
202853规范字符的正式分章转换、完整兼容预检和两次缓存重开通过，原件摘要保持。
2项新增回归、10项直接、分析与全量5344项通过。连接关闭及302后量具守卫拒绝保留，
不算预期404通过；原生浏览、持久化导入、下载取消与离线UI另验，不勾完真实来源整项。

2026-11-27 [独立 Android Mansou 在线阅读](validation/mansou-online-android-independent-native-20261127.json)
补齐正式设置、本机单源范围、中文无障碍输入读回、搜索按钮及准确书名作者选择。
原生目录显示1654章，前两章969／936字与真实预览逐字一致；第二章实际水平翻页
保存431，PID3748→7393重开后完整locator、范围及正文保持，正文局部像素摘要相同。
5项适配器单测通过，503个产品源码与已验收APK保持，沿用全量5342项及分析基线。
320小说／3漫画源名称、启停和收藏保持；ADB中断、空SQLite副本与归档编码失败
分别保留。仅独立手机尺寸模拟器，不替代真机输入法、平板、下载／取消或离线验收。

2026-11-27 [Android 八项文字滑块与系统边缘修复](validation/reader-text-sliders-android-native-20261127.json)
完成独立空库自有 TXT 的原生拖动、屏幕／落盘及 PID5652→7027 完整位置恢复。
发现最小值滑柄68px落入78px系统返回区，段距拖动关闭面板；共用面板按系统手势
inset增加必要留白后，83px／997px两端起拖通过。3项三尺寸回归、95项模块、分析与
全量5342项通过；手机／800dp／1280dp受控窗口截图已检查。原失败、QEMU崩溃及
量具错误保留；真机、实际平板／桌面平台拖动及其他格式仍待验，不勾完文字阅读整项。

2026-11-27 [macOS 批量拖放与系统打开](validation/macos-batch-drop-open-native-20261127.json)
补齐Finder两个新TXT同时拖入、重复及新旧混合批次；目录真实入口确认与两章快照
字节一致，8本新PID身份保持。系统LaunchServices实收单请求双URL，新增／重复均
完成并留库，10本新PID身份恢复；专用浮动窗口已关闭。首次目录取消后专用进程退出
的触发者未定；系统日志确认正常退出，独立取消组连续5秒存活／状态更新／10本保持。
量具语法、选择与窗口守卫拒绝分别保留，不将后续成功覆盖旧退出。无产品
Dart修改，沿用全量5339项及分析；Python15项、脚本语法、Swift编译／无事件拒绝通过。

2026-11-27 [独立 iOS 三项边距](validation/reader-text-margins-ios-native-20261127.json)
继续通过上32px、下24px和水平40px原生输入、屏幕／落盘及PID62329→62877恢复，
完整377 locator与936字正文保持。正式关闭覆盖后文字偏好空、批注0；本组无新增
失败。结合前两组补齐8个文字滑块的取样与恢复，不代替其他平台、真机或各档位穷举。

2026-11-27 [独立 iOS 四项排版与覆盖关闭](validation/reader-text-layout-ios-native-20261127.json)
补齐行高1.9、段距8px、首行缩进2字及字距1px，屏幕／最终持久化和新PID恢复一致；
本轮完整locator保持377，缩进段落投影还原936字与冻结正文完全一致。正式关闭本书
覆盖后键移除、全局偏好仍空，测试偏好已清理。早前设置未打开即滚动而进入正文选区、
浮点和最长Text断言失败保留；本轮不扩大为剩余边距、真机或其他平台验收。

2026-11-27 [文字偏好滑块修复与独立 iOS 复验](validation/reader-text-slider-commit-ios-native-20261127.json)
完成：拖动期间本地预览，松手一次提交，避免异步保存禁用控件截断手势。
3项先红回归、阅读器模块82项、分析与全量5339项通过。独立实例实际显示并保存26pt，
PID60370→61865重开后字号、第二章完整locator及936字正文摘要保持，全局偏好未变。
原生立即读plist可能滞后，旧断言与坐标／正文量具失败保留，不将即时值当最终落盘值。
本轮未覆盖Android原生、平板／桌面实际拖动或真机，不勾完文字阅读整项。

2026-11-27 [独立 iOS 名称筛选补验](validation/mansou-name-filter-ios-independent-native-20261127.json)
通过原生输入／读回、空结果及清空恢复；WDA clear 返回404但字段实际已清空，后续
只读核对原生空值、占位名和3行恢复，未重复输入。原在线locator和323源状态保持，
旧失败组保留，真机输入法与认证／漫画写入仍未验。

2026-11-27 [独立 iOS 原生在线阅读](validation/mansou-online-ios-independent-native-20261127.json)
继续补齐：全新专用实例复用同 SHA 安装包及独立控制端口，正式设置后只选非凡看书
单一源；原生搜索、键盘提交、4 次滚动精确选书、第一章／目录跳第二章及新 PID
书库重开通过。969／936 字正文与独立真实预览一致，完整 text-range locator 保持；
40 份观察及优化截图包含实际恢复正文，量具失败单列。没有产品 Dart 修改，真机、
平板、下载／取消及离线仍待验；此前共用前台中断和接口失败不被本组覆盖。

2026-11-27 [公开 OPDS 预检](validation/opds-live-preflight-unavailable-20261127.json)因
Standard Ebooks 401 与 Project Gutenberg 官方入口 503 未取得成功目录。既有 OPDS
5 项直接单测通过，客户端未改；认证／服务响应与原生前台未就绪分别保留，不勾完。

2026-11-27 [Mansou 在线真实契约](validation/mansou-online-live-contract-20261127.json)
补齐正式适配器的限定单源成功／流内错误、1654 章完整目录、两章预览与原始接口
字节对照、目录／预览 404；5 项单测与 15 项量具回归通过。上游 PARSE_MISMATCH
原失败保留，未改书源。两端模拟器前台被其他测试应用并发占用，原生在线阅读未执行；
前台包隔离已加入输入量具，临时输入 JAR 清理，323 源状态及原书库保持。

2026-11-27 两端 [Android](validation/mansou-settings-android-native-20261127.json)／
[iOS](validation/mansou-settings-ios-native-20261127.json)正式设置导航补齐本机免认证配置、
管理页类型／状态／收藏筛选、新 PID 恢复及移除取消／确认；仅本机配置，未写服务器。
临时配置均清理，323 远程源与原书库音轨保持。Android 名称空结果也通过，iOS 名称
查询因 WDA HTTP 404 未取得输入确认，继续待验。iOS 独立有声书
[控制中心尝试](validation/audiobook-control-center-ios-unavailable-20261127.json)因当前
模拟器无媒体控件及控件库无法打开而未验证，已退出编辑态，未推断产品根因。

2026-11-27 [Android FB2 原生阅读补验](validation/reader-fb2-android-native-20261127.json)
通过目录／脚注返回、跨章搜索点击、书签取消／保存／跳转，以及真实长按、结束手柄
扩选、笔记取消／保存／更新和三个 OS 进程恢复。SQLite 引用与 text-range、原书签／
进度、十本身份及来源字节核对通过。本阶段无产品修改，沿用全量 5336 项及分析基线；
53 份观察记录包含驱动定位／快捷键／布局假设失败与后续接续。软键盘可见，ASCII
为原生文本事件输入；逐键触摸、中文输入法、其余格式和字体字形仍不计入通过。
随后 [Android 字体专项](validation/reader-font-android-native-20261127.json)补齐坏字体拒绝、
Georgia 真实面板导入／来源副本删除后恢复，以及中文／emoji 缺字和托管字体不可用
降级。四个 OS 进程、cmap 与局部视觉、裁剪字节对照、字体 SHA／偏好和原书签笔记
保持通过；托管字体已恢复。仅此手机尺寸模拟器样本，不扩大为所有字符／格式或真机。
[Android 阅读辅助按键](validation/reader-assistance-android-native-20261127.json)继续补齐
音量翻页的默认关闭／启用／新 PID 恢复、明确跨章快捷键、搜索编辑与桌面往返范围；
原书签笔记保持，测试开关已关闭。首个 PageDown 后全书页码与正文未见导航，
原因待补键路由和章内状态联合观测；不认定产品根因，也不称全部键场景通过，真实
外设仍待验。分页框为全书页码，滚动模式与书库续读提示才使用章节号，证据按此区分。
随后 [Android 四格式搜索](validation/reader-format-search-android-native-20261127.json)
通过 MOBI6／KF8／Markdown／HTML 实际命中点击、稳定范围保存与新进程重开，四份
locator 精确保持；KF8 正文以第三进程实际就绪结果为准。十本身份、11 份来源字节
及原 FB2 书签笔记保持；误开隔离 TXT、布局前快照和原生树恢复均单列，未改产品。

当前产品源码的[EPUB首期性能专项已验收](validation/epub-first-phase-performance-acceptance-20261126.json)：
两端三样本缓存6/6与首转6/6的耗时、开书RSS门槛通过；12阅读场景360次原生输入的帧P95通过，
6场景120次同进程重开的恢复契约通过，30个冻结产物与lib／vendor／资源／原生输入已审计。
产品代码沿用5293项通过版本；量具返回动画与首轮拒收处理另有3项Widget、9项Python及全局分析通过。
A6受控接线与A6-S3首期收尾完成。窗口交接长帧仍在，RSS争取下降20%未普遍实现；
更多设备、长期热负载与新格式继续后置，未来共享转换目录的iOS多进程部署仍需单独验证。
以下保留各先前版本的原始结果与失败，不能作为当前源码的完整验收。

2026-11-27 继续清单中的[元数据与书单移动交互](validation/library-mobile-native-20261127.json)：
Android／iOS 隔离模拟器各 26 次原生操作及两个 OS 进程，验证 ASCII 软键盘输入、
元数据取消／只读失败重试、评分与来源保留、双书书单加入、删除取消／失败再次确认、
新建成功及精确归属恢复。已有产品代码的这组基线全局分析与全量 5294 项通过。
原生输入与传输驱动失败保留，实际事件、键盘高度及 SQLite 快照作为通过依据；
不替代真机中文输入法、完整导航及全部书单入口。随后发现并单独修复双书管理中新建
书单的非原子提交与失败关闭草稿；EPUB 性能记录仍对应原冻结包，阅读源码未因书单修复修改。
[新建失败恢复修复](validation/library-collection-create-recovery-20261127.json)完成：
新增显式创建事务和失败保留草稿弹窗，4 项仓储规则、3 项三尺寸 Widget、7 项真实字体
模块及全量 5301 项通过。iOS 完整 27 操作，Android 已验证前段后仅接续新建 6 操作，
两端原生只读失败／重试与不同 OS 进程恢复通过。Android 原生组的过早读取、键盘重排
误点及接续入口遗漏分别保留，未改截止、未重放输入或将失败整组计为通过。
三尺寸真实字体弹窗已逐图核对；平板／桌面实际系统输入、真机中文输入法和其他书单入口继续待验。

同日继续 [Mansou 第一阶段部署补验](validation/mansou-live-administration-20261127.json)：
NUC 当前 `mansou:novel-b0b79d6` 的不可变镜像及 `none` 认证模式已确认。两个唯一
小说测试源经正式客户端验证启停、收藏和 404／无效身份批量失败，原规则身份核对后
已删除；原有 320 个小说源和 3 个漫画源的名称、启停、收藏状态一致。10 项本机／mock
及 1 项真实契约通过。漫画写入、需认证真实部署与移动原生仍待补，未修改已有源或部署。
随后[两端模拟器原生管理页](validation/mansou-mobile-native-20261127.json)各 11 次操作通过，
补齐长列表滚动、ASCII 软键盘筛选、共享修改提示、两源启停／收藏与桩 503 原目标重试。
成功清空选择、回弹旧矩形和屏外目标的三组驱动失败分别保留，所有测试源均已清理，
原有 323 源状态保持；2 项网络前写入保护、全局分析与全量 5303 项通过。完整设置导航、
更多筛选、真机输入法、漫画写入和需认证真实部署继续待验。下一项继续 B3 M4B 章节映射。

[写回后的源码谱系审计](validation/epub-current-product-source-audit-20261126.json)已区分新旧版本：
前次写回时Android超长章与中文两组的410个lib文件匹配当时工作区；本轮写回后重新归类，最终资格以当前谱系为准。
iPhone中文[匹配缓存内存组](validation/epub-open-local-matched-memory-ios-cache-20261126.json)已完成20+20新进程，
两组全程统一测量外15秒间隔，无拒收：当前P95为831.415ms，开书RSS峰值P95为174.469MiB，
较重建基线177.469MiB下降1.690%，两门槛通过。两端超长章及首转内存继续补验。
Android超长章[20+20缓存组](validation/epub-open-windows-matched-memory-android-cache-20261126.json)完成：当前P95为859.838ms通过；
RSS峰值P95为358.309MiB，较335.832MiB上升6.693%，**内存未通过5%门槛**。
[六场景缓存矩阵](validation/epub-matched-cache-memory-matrix-20261126.json)已完成5/6组；旧超长章RSS失败与旧中文耗时失败保留，本轮中文已通过，其余当前源码资格继续补齐。
[索引复用隔离候选](validation/epub-reuse-chapter-index-android-cache-candidate-20261126.json)20进程P95为833.149ms；
RSS P95仍高于基线6.421%，未解决内存超标，不写回工作区，继续细粒度诊断。
[超长单章调度修改](validation/epub-open-windows-deferred-current-android-cache-20261126.json)20进程通过：P95为856.456ms，
RSS峰值P95为347.980MiB，较335.832MiB上升3.617%，通过5%门槛，尚未达到争取下降20%。
两处产品修改和3项新回归已精确写回，全局分析与全量5283项通过；Android中文及其他最终源码场景继续复验。
新版Android中文[20进程复验](validation/epub-open-local-deferred-current-android-cache-20261126.json)完成：
P95为1060.813ms，仍未通过1秒；RSS峰值P95为304.820MiB，较297.453MiB上升2.477%，内存通过。
原1092.387ms记录保留；[元数据worker隔离候选](validation/epub-snapshot-metadata-candidate-progress-20261126.json)的reader分析和93项相关回归已通过，20进程P95为1040.282ms，仍未通过1秒，不单独写回；继续验证完整原文相等时省去重复规范化的组合候选。
Android中文[匹配缓存内存对照](validation/epub-open-local-matched-memory-android-cache-20261126.json)已完成20+20新进程：
当前耗时P95为1092.387ms，**未通过1秒目标**；开书RSS峰值P95为302.496MiB，
相对重建基线297.453MiB上升1.695%，通过允许5%波动。保留40份报告，原因待定位，
不以此前另一冻结包958.600ms覆盖本次失败；其他样本及首转内存继续补验，A6-S3不勾完。

2026-11-26 两端三主样本[20次同PID重开](validation/epub-reopen-current-matrix-20261126.json)
完成，共120次重开／126份报告，规范位置、排版与原件保持；同进程耗时和RSS为描述性记录。
[原清单500个源码文件](validation/epub-original-open-recorded-source-recovered-20261126.json)随后全部精确找回，
原APK仍未找回；固定当前UI／量具的重建旧核心与当前核心对照已补
[Android《白鲸》缓存组](validation/epub-open-moby-matched-memory-android-cache-20261126.json)：
20+20新进程，当前P95为607.236ms、开书采样RSS P95下降0.504%，通过允许5%波动的不回升目标。
随后[iPhone《白鲸》匹配缓存组](validation/epub-open-moby-matched-memory-ios-cache-20261126.json)也完成：
各20个正常状态新进程，当前P95为446.220ms、开书RSS峰值P95下降0.279%，通过允许5%波动的不回升目标。
来源URI点击前拒绝与一次热状态变化单独保留，暂停恢复与节奏差异明确记录，不作因果收益声明。
其余样本及首转内存、最终构建一致性继续验证，A6-S3保持进行。

2026-11-26 三主样本的当前产品源码阅读矩阵已补齐：
[Android](validation/epub-reading-current-android-matrix-20261126.json)和
[iPhone](validation/epub-reading-current-ios-matrix-20261126.json)各六组、共360次原生输入，
分页／滚动P95均通过各设备帧预算，超长章实际跨窗退出通过。
《白鲸》滚动为独立短行程，原Android章末行程不足的失败保留；窗口交接仍有长帧。
匹配的原始开书内存、同进程和最终构建一致性继续核对，A6-S3未整体完成。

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
  Release 构建通过。2026-11-27 [Finder 实际鼠标专项](validation/finder-drop-native-20261127.json)
  再补两 TXT 分别拖入、去重、不支持格式拒绝及恢复、原件／托管副本一致；修复
  /tmp 与 /private/tmp 来源别名导致跨入口重复入库，保留所选文件名识别格式。
  四项先红后绿、21 项直接、全量 5331 项及真实别名冷启动同 ID／正文恢复通过。
  历史重复记录未合并，同时多文件／目录拖放与 Windows/Linux 原生运行仍待补。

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
- [x] 2026-11-27 macOS [真实系统文件面板专项](validation/desktop-files-native-20261127.json)：
  只读失败无残留、可写导出与原件 80 字节／SHA-256 一致；Finder 同轮最终选中、
  自定义字体真实选择拒绝／恢复和新 PID 可用通过。跨工具读取旧选中的失败保留，
  不宣称所有窗口状态稳定；本轮字体字形未视觉检查，完整导航及 Finder 拖放仍独立。
- [ ] Windows/Linux 文件操作原生运行待环境；第三方云盘提供方按用户决定保持延期。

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

## 书籍版本管理与批注安全迁移

2026-12-03 用户确认纳入后续规划，全部保持待实施；对应
[阅读器任务清单](../tasks/reader-feature-backlog.md#书籍版本管理与批注安全迁移)。
本项独立于 Kavita 接入，不改变其他任务的既定优先级，也不启动代码或 schema 修改。

目标是用户更新书籍后，大部分未受修改影响的标注仍可继续使用，且不静默挂到错误
文字上；不以整章批注失效替代迁移能力。自动迁移必须可解释、可撤销，不能只追求
恢复数量。现有同版本定位、跨章批注和转换路径兼容校验不等同于跨书籍版本迁移。

### 实施阶段

- [ ] **阶段一：统一批注解析与安全状态**。高亮绘制、点击跳转、转换迁移及导出
  使用一致的解析结果；批注不沿用阅读进度的宽松恢复。统一核对章节身份、内容修订、
  范围和保存的引文，保留跨章全部分段的对应关系。将严格的内容身份校验与排版使用的
  规范文本分开，不能因忽略空白而将 `a part` 与 `apart` 等语义不同的文字视为相同。
  明确有效、待确认、无法定位及原因；后两者仍可查看、编辑笔记和导出，但不绘制成
  已确认高亮，不假装跳转成功。不得将正常迁移流程简化为永久拒绝所有新版位置。
- [ ] **阶段二：版本保留与原始证据保护**。更新建立可识别的新书籍版本，保留旧版
  可读原件、引文、章节身份及原始锚点；源文件／章节的强摘要、上下文和定位协议版本
  按职责记录。新位置及迁移依据单独保存，原锚点不被覆盖。用户主动清理旧版前可切回
  查看全部批注；清理需明确仍受影响的引用，不由派生缓存回收隐式删除旧版原件。
  提供迁移预览、确认和撤销；更新、迁移及撤销过程保持事务一致性和失败恢复。
- [ ] **阶段三：内容差异映射与可靠自动迁移**。先确定章节对应关系，再比较段落
  顺序与文本变化；结合选文、前后文及来源身份映射未修改范围，支持前文插入／删除、
  章节改名／重排和局部修订。内容未变或对应明确的范围自动恢复；选文被改、原文被删
  或多个候选无法消歧时展示新旧对照，等待用户确认，不取旧章节序号、全文首个同句
  或最高匹配分数直接绑定。跨章批注必须完整验证全部分段，不将部分成功冒充整条成功。
  每章共享差异映射以处理大量批注，不为每条批注重复扫描整书；保留原引文和迁移来源。
- [ ] **阶段四：EPUB CFI 互通**。建立原始 EPUB 节点／字符位置、CFI 和 Fbooks
  文本范围之间的双向映射，支持阅读位置和批注范围交换，明确无法无损转换的情况。
  保留旧 locator 与数据兼容，不预先整体替换现有位置存储。CFI 是互通及辅助定位能力，
  不能替代版本身份、引文校验和新旧内容迁移，也不能视作直接兼容服务端自定义位置。

### 验收边界

- [ ] **正确性**：覆盖增加前言、章内前文增删、选文字词修改／删除、章节改名／
  重排、重复句子及上下文、空白语义差异、跨章批注；未修改范围应继续可用，修改或
  歧义范围不能静默误挂。更换字体、字号、模式和窗口不破坏同版本批注；缓存重建或
  转换器升级不能绕过原有身份及引文校验。
- [ ] **原始数据与生命周期**：迁移预览不改原记录，确认后可撤销；取消、异常、
  并发变更或进程中断不得留下部分映射／半次版本切换。重启、备份及恢复后，新旧版本、
  原始锚点、确认状态和迁移关系保持，仍可在旧版查看全部批注；不以清库修复迁移。
- [ ] **验证方式**：先用受控新旧正文样本做纯逻辑单测，覆盖匹配、消歧和范围转换；
  使用本地存储集成测试验证事务、失败恢复和并发边界。无需外部服务即可验证本地迁移，
  后续涉及远端协议时另做成功／错误路径的最小契约冒烟。手机、平板及桌面补迁移预览、
  新旧对照、确认／撤销、失效提示、原文跳转与旧版查看的正式交互验收。
- [ ] **批量体验**：以含数百条批注的新旧书籍样本验证，分别记录自动恢复、待确认、
  无法定位及误挂数量，并记录时间和内存开销。受控样本要求无误挂，未受修改影响的
  范围不得仅因整章修订变化而成批失效；不预先承诺真实书籍的固定恢复比例。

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

### Kavita 服务器接入

2026-12-03 用户确认纳入后续规划，全部保持待实施；对应
[阅读器任务清单](../tasks/reader-feature-backlog.md#kavita-服务器接入)。
**采用插件形式还是代码内置，留到实现时讨论决定**；当前不据此引入插件运行时、
新增依赖或确定适配器归属，也不改变其他事项的既定优先级。

- [ ] **服务器连接与内容发现**：配置服务器与 Auth Key、安全凭据存储、连接测试、
  书库／作品／卷章浏览、搜索、分页、封面与详情。保持反向代理路径前缀及远端资源
  身份，凭据和带密钥 URL 不进入普通持久化记录或日志。
- [ ] **下载、在线阅读与离线恢复**：保留普通 OPDS 整本下载；接入已支持格式的
  获取、取消、失败重试、缺失文件修复及离线续读。评估漫画／PDF 逐页内容 API 与
  EPUB 内容接口的适用边界，复用现有阅读器和格式专属 locator，保留原始可读文件。
- [ ] **双向阅读进度同步**：通过 Kavita 的进度查询／保存接口同步位置及已读状态，
  明确远端书籍 ID、漫画／PDF 页码基准、EPUB `bookScrollId` 与本地稳定位置的映射。
  制定离线待同步、跨端冲突、服务端资源变更和失败恢复规则；映射无法保证时明确
  降级，不用漫画页码或全书比例冒充 EPUB 精确定位，不覆盖尚未同步的本地进度。
- [ ] **OPDS-PS 扩展**：解析页面 URL 模板、总页数、最后阅读页／时间，评估继续
  阅读入口与标题进度图标的呈现；流式阅读与整本下载分别声明能力。预取图片不应
  上报为实际已读。实施时核查目标版本的隐式保存进度行为，不能只凭 `saveProgress`
  参数文档认定其无写入副作用；必要时使用独立内容 API 并显式提交阅读位置。
- [ ] **验证与交付**：先用 Mock 单测覆盖位置转换、权限与认证、取消、离线冲突和
  失败恢复，再对实际使用的接口做成功路径及一个错误路径的真实契约冒烟；手机、
  平板和桌面补配置、浏览、阅读、同步及重启恢复的正式流程验收。已有普通 OPDS
  支持和只读 API 核查不计为本项完成，具体兼容版本及未支持能力须明确记录。

接口依据：[官方 API 文档](https://www.kavitareader.com/docs/api/)、
[OPDS／OPDS-PS 说明](https://wiki.kavitareader.com/guides/features/opds/)。
测试环境和凭据仅使用本地环境约定，不写入本路线图。

## Later distinctive features

### M4A/M4B embedded chapters

2026-11-27 [iOS 原生章节补验](validation/audio-chapter-touch-ios-native-20261127.json)
也补齐两个样本的暂停／播放中跳章：复杂 1／4／8 秒、碎片 0／3／7 秒目录成立，
分别保存 8570／7603 ms，并在新 OS PID 恢复暂停与尾声章节；原十本 ID、轨道身份、
托管字节与既有 build-05 产物 SHA 保持。数量参数、平台数据库路径、模态框等待及
重复关闭标签的量具失败保留，按已成功前段接续，无重复交接。实际声音及真机仍待验。

2026-11-27 [Android 原生章节补验](validation/audio-chapter-touch-android-native-20261127.json)
补齐复杂样本 1／4／8 秒目录、暂停与播放中跳章、8604 ms 保存和新进程暂停恢复；
碎片样本 0／3／7 秒目录、7000 ms 保存及新 PID 暂停恢复成立。首次碎片导入空时长
失败根因未定，后续带诊断观测的原生 Retry 恢复单独采纳；复杂样本末尾前暂停失败，
实际续播至完成。旧模拟器系统异常后迁移同 APK 的隔离快照接续，非原实例恢复。
8 项量具回归通过，无新增产品修改，沿用分析与全量 5336 项基线；实际声音及真机
仍未验。原系统／量具失败与后续稳定观察分别保留，完整边界见证据。

2026-11-27 [复杂编辑与碎片章节受控映射](validation/audio-chapter-edit-fragment-20261127.json)
完成：v0/v1 电影／媒体时间换算、空前导、裁剪／重排／连续同章合并和零时长编辑，
及 text/tx3g 的 trex/tfhd/tfdt/trun 解析已接入。保持章节 DTS、随机有界读取、原件与
原生播放时钟；非正常速度和跨轨隐式基址继续明确降级。37 项直接、95 项音频模块、
全局分析与全量 5327 项通过。11 个 FFprobe 对照一致；隐式连续 run 的引擎差异单列。
两端真实音频后端各三样本、9 次暂停跳章、损坏元数据／缺失音频后的恢复通过；
不同原生时长读数保留，不将后端暂停 seek 泛化为真机手指或播放中跳章验收。
以下保留此前尚未实现时的样本与降级记录。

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
- [x] 2026-11-27 [Files 系统菜单补验](validation/system-open-ios-native-20261127.json)：
  MOBI6、KF8/AZW3、FB2、Markdown、HTML、MP3、M4A、M4B 单文件交接通过；
  五种文字实际页码／正文与重开去重、音频非零时长、资源目录真实选择和加密拒绝
  通过。后续新进程保留八本身份且打开有效 TXT。此轮不包含真机、第三方提供方或
  实际发声播放。多选两 TXT 的直接打开仅收到一个 URL，三十秒批次验收失败保留，
  不宣称 iOS 多文件直接打开通过。

- [x] 2026-11-27 [Android Files／SAF 原生补验](validation/system-open-android-native-20261127.json)：
  MOBI、KF8、FB2、Markdown、HTML 交接与正文通过；修复 HTML/Markdown MIME 声明、
  SAF 包入口校验和临时快照去重，保留显式内容版本优先级。原失败批次同 ID 恢复、
  真实取消后恢复、旧书重开、双 TXT 分享批次回库、十本新进程 ID 与 FB2 正文通过。
  M4A/M4B 新组十二秒；MP3 原驱动截止与后续一秒音频观察分开，未把失败组转绿。
  同字节音频按共享内容身份复用，历史 HTML 重复记录保留。70 项相关、全量 5336 项、
  最终分析与隔离 ARM64 构建通过；真机、字形视觉与其余输入仍待验。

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


2026-11-24，[全章原生长端点](epub-mobile-touch-validation.md#2026-11-24-全章全选后的原生长端点与慢拖修复)
补齐两端模拟器 LTR 语义长章的原生全选、结束手柄慢拖、精确高亮与组件重建
后的全局终点恢复。发现并修复 Android Material 48px 扩展手柄区透明命中导致
正文手势抢占，图形与菜单位置保持。Android 慢拖回归先红后绿，96 项模块、
三尺寸明暗六组像素比较、静态与全量 4383 项通过。章尾程序定位及组件重建
不计原生滚动／新 OS 进程持久化；RTL 全章长端点、未加载窗口扩展与跨章／
双页继续保留。性能优化按用户确认后置，专用模拟器及探针已关闭。


2026-11-24，[RTL 全章长端点](epub-mobile-touch-validation.md#2026-11-24-rtl-全章全选登记稳定与原生长端点)
已在两端模拟器补齐真实全选、结束手柄慢拖、精确高亮及组件重建恢复。原先
只对旧 2 段派发全选而 30 段随后登记的竞态，现按选择委托登记代次与实际帧
稳定解决，仍只派发一次全选。97670 规范单位样本两端最终范围同为
`[0, 97445)`；4 项 LTR／RTL 平台变体、98 项模块、静态与全量 4385 项通过。
原始缩进占位不与规范坐标混用；未加载窗口扩展、跨章／双页、更广双向混排
和真机输入继续保留，性能优化仍后置。


2026-11-24，[S3o 移动独立手柄跨窗](epub-incremental-conversion.md#s3o活动选区扩展未加载窗口2026-11-24-移动独立手柄首期完成)
首期完成同章单页分页／窗口滚动的 500 ms 边缘停留、相邻单窗读取、规范端点恢复
及提交前后取消保护；不读取完整章。修复短窗不增页误停、嵌套委托旧端点、RTL
追加视口变化与长选区菜单出屏。204 项相关模块、32 项真实字体松手恢复、三尺寸
明暗六组及两端模拟器四组原生输入通过；原生批注终点均进入原未加载窗，松手
后读取数／规范范围／阅读 source／页码稳定。[证据](validation/epub-selection-window-handles-20261124.json)
保留历史失败与判定口径，SDK 原始偏移不代替规范坐标。长按同指针／桌面鼠标、
双页／跨章与更广原生组合继续保留；合成组件探针不计数据库新进程持久化，性能仍后置。

本轮基线：`flutter analyze` 无问题，`flutter test` 全量 4491 项通过。


2026-11-24，[S3p LTR 原生补验](epub-incremental-conversion.md#s3pltr-原生跨窗与反向选区固定端2026-11-24-完成)
完成两端 LTR 单页／滚动四组，累计八组结束手柄原生跨窗。修复手柄越过另一端
后有序规范范围丢失 SDK 方向、固定端被交换的问题。新增四项旧逻辑先红后绿，
另有四项真实字体通过；208 项模块、静态与全量 4495 项通过。规范固定端与原始
空白偏移分别保留，[证据](validation/epub-selection-window-ltr-handles-20261124.json)
不改写此前 RTL 阶段事实。同指针长按／鼠标跨窗及更广原生组合继续推进，双页／跨章仍保留。


2026-11-24，[S3q 正文同指针／桌面拖选跨窗](epub-incremental-conversion.md#s3q正文同指针与桌面拖选跨窗2026-11-24-首期完成)
首期完成，同章单页／窗口滚动沿用长按／Alt 入口，恢复起始词／段身份；补 SDK
反向空矩形、滚轮后右键及窗口登记期间真实指针移动。原生 iOS 发现的帧间松手
竞态已修为页与端点同步提交，恢复后重新判断是否仍在边缘。508 项相关模块、
109 项真实字体、12 组三尺寸明暗菜单及最新两端 RTL／LTR 八组原生通过；静态
分析无问题，全量 4808 项通过，最终基线与视觉结果见
[证据](validation/epub-selection-window-body-20261124.json)。历史失败保留，不扩展为
真机／桌面系统输入／数据库新进程验收。双页／跨章与更多独立起始手柄原生组合
继续推进；性能、新格式和已延期项后置。


2026-11-25，[S3r 独立起始手柄补验](epub-incremental-conversion.md#s3r独立起始手柄原生补验与滚动前补窗锚定2026-11-25-完成)
两端 RTL／LTR 单页／滚动八组通过，固定结束端、实际高亮与松手稳定保持。
原生发现前补窗 locator 不变却上移一行，强化回归后九项先红后绿；现按旧树
标题计数与真实首字形补偿新增高度。80 项真实字体提交恢复、508 项相关模块、
静态及全量 4808 通过。局部页号重算与真实像素跳动分开判断，历史失败保留。
本期为模拟器组件输入，不扩展为新进程数据库持久化或真机性能结论；双页／跨章
继续作为功能边界，性能、新格式与延期项保持后置。

2026-11-25 [S3s 同章双页选区](epub-incremental-conversion.md#s3s同章双页共享选区整组翻页与补窗2026-11-25-完成)
已补镜像排版的唯一源范围／引文、可见页端点、两页整组翻页与单窗扩展；登记
稳定后恢复已接受范围，真实移动与框架回放分别处理。原生发现的短页裁剪和
临时折叠后手势／窗口选区租约丢失均已修复，回归先红后绿；760 项相关模块、
217 项真实字体、两端十二组原生、十二组三尺寸明暗菜单及全量 5021 项通过，
静态无问题。旧 locator、书库和历史验收摘要保持。跨章、更多混排双向内容、
桌面系统输入与真机手感仍保留，性能、新格式和延期项继续后置；不将模拟器
合成探针视为数据库新 OS 进程持久化或性能结论。

2026-11-25 [S3t 混排双向跨窗](epub-incremental-conversion.md#s3t混排双向内容的同章跨窗2026-11-25-完成)
补交替 RTL／LTR 段落、阿拉伯／拉丁／数字的同章选择矩阵，修复单前导基线
占位的范围长度契约、数字串边界光标恢复和 Android 重叠触摸区的 SDK 外层
拖动竞争。60 项混排、单字符回归、839 项模块、278 项真实字体、两端八组
原生、十二组三尺寸明暗菜单、静态及全量 5082 项通过；历史失败和 S3s 源码
摘要保留。跨章批注保存为单条多章或逐章拆分待用户确认，旧保存／导出契约
暂不变。更多双向样本、桌面系统输入和真机手感仍保留，性能与新格式继续后置。


2026-11-25 用户确认“一条跨章批注”后，
[S3u](epub-incremental-conversion.md#s3u跨章单条批注2026-11-25完成)
已接入正式阅读器：保留每章稳定范围，统一保存、编辑、删除与导出；选区树跨章
不销毁，临时正文坐标不写入书库，原章重排或任一段失效保守保留。schema 14
及旧单章编码不变。真实 ZIP、SQLite、备份／导出、60 项手势矩阵、正式页面与
真实字体 149 项、六组三尺寸明暗、两端模拟器原生跨章及 SQLite 新 OS 进程
恢复通过；当前产品源码全量 5169 项通过，之后另补前补字形像素 1 项通过。
历史源码摘要及失败记录保留，详见[证据](validation/epub-selection-cross-chapter-20261125.json)。
更多双向原生样本、桌面系统输入与真机手感仍保留；性能、新格式及延期项不提前。

同日 [S3v](epub-incremental-conversion.md#s3v跨章-rtl-双页混排原生补验2026-11-25首期完成)
再补两端 RTL 双页混排原生跨章：Android 尾柄向后、iOS 起柄向前，实际核对
RTL／LTR 字形，固定端、松手稳定、单条 SQLite 保存及新 OS 进程逐字段恢复
均通过。仅探针扩展，产品代码与 S3u 相同，静态无问题；沿用产品全量 5169
及后补像素 1 项结果。更广样本和真机／桌面输入不因此泛化为通过。

同日 [S3w](epub-incremental-conversion.md#s3w公开-epub-跨章预检与三章选区2026-11-25完成)
通过三本真实多章公开 EPUB 的单条跨章批注、正式预检、SQLite 关闭重开、只读
缓存重开与失效第二段保守回退，原件不变。另补两平台 Widget 的分页／滚动／
双页三章连续选择六项，中间整章完整保存，同模块真实字体 77 项通过；静态无
问题，仅扩展验收，产品代码与 S3u 相同，不重复或改写全量结果。

同日 [S3x](epub-incremental-conversion.md#s3x跨章长按同指针原生补验2026-11-25首期完成)
补齐 Android LTR 滚动及 iOS RTL 双页混排的原生同指针跨章：实际事件为一次
touch 按下／抬起且 pointer ID 一致，起始词、松手稳定、单条 SQLite 保存与
新 OS 进程逐字段恢复通过。仅探针扩展、静态无问题；产品代码未变，不扩大
为真机手感、桌面系统鼠标或所有输入法结论。


2026-11-25 性能专项按用户确认启动：新进程缓存开书P95≤1秒、主样本首转≤10秒、
开书采样RSS不高于同设备基线（允许5%波动，争取降20%），连续阅读build／raster
P95分别不超设备单帧预算。[指标与证据](epub-mobile-release-validation.md#2026-11-25性能专项指标与基线口径草案)
记录Android《白鲸》20次缓存基线P95为3.981秒；快照内资源缓存、同章并行及有界I/O
优化正在逐项验证，尚未宣称两端发布达标。新格式与其余延期项不因此提前。


2026-11-25 性能阶段进展：同一Android设备／《白鲸》／恢复位置／排版的20个新PID缓存
验收P95为976.168 ms（原基线3981.002 ms），最大1019.961 ms；开书采样RSS峰值P95为
297.270 MiB（原300.512 MiB）。此组达到≤1秒P95与内存不回升目标，20%内存降幅未实现。
CSS解析内复用使带诊断日志的独立首转单轮降至9.905秒；同构建5目录首转验收进行中，
iOS、中文／超长章、同进程重开与连续阅读仍未完成，不将A6-S3整体标为完成。


2026-11-25 首转后续：有界一章转换预取与串行持久化重叠后，《白鲸》同APK五个独立
目录首转6.501～6.657秒，达到≤10秒；旧串行五轮9.761～11.042秒失败批次保留。
首转RSS相对上一优化版本最大值变化+0.80%，原优化前同条件首转内存基线仍缺。
Android其余样本及两端完整验收继续推进。


2026-11-25 当前紧凑章节／线性归一化／输入摘要复用构建已重新完成《白鲸》两端缓存
20新进程验收：Android P95 782.662 ms、最大797.368 ms，iPhone P95 534.840 ms、
最大535.339 ms，均达到1秒目标。Android RSS峰值P95 295.664 MiB，较同设备原基线
下降1.61%，满足不回升；iPhone RSS P95 159.266 MiB但缺优化前同口径组，不判断内存
目标。每次完整正文与锚点预检仍保留，当前静态无问题、全量5220项通过。
证据见[Android](validation/epub-open-moby-compact-android-cache-20261125.json)与
[iPhone](validation/epub-open-moby-compact-ios-cache-20261125.json)。
中文缓存诊断仍为Android 1.405秒、iPhone前一构建1.234秒，未达1秒；认证兼容证明复用
方案涉及现有预检契约，待明确确认，尚未实现。当前五目录首转、中文／长章、同进程
重开、连续帧及完整内存比较仍保留，A6-S3和性能专项继续未完成。

随后当前同源码《白鲸》两端各五独立目录首转全部≤10秒：Android 6.164～6.548秒，
iPhone 4.550～4.982秒。组内固定二进制，首转与缓存组使用不同目录配置；首转
legacy locator的可选chapterId为空，缓存组已补齐，规范位置／排版相同，不能当作
全locator完全相同的两状态对照。两端首转缺同条件优化前RSS组，不判断内存目标。
[Android首转证据](validation/epub-open-moby-compact-android-first-20261125.json)与
[iPhone首转证据](validation/epub-open-moby-compact-ios-first-20261125.json)保留完整记录。
中文／长章、同进程重开、连续帧及完整内存比较仍未完成。

中文当前同源码两端缓存20新进程组已补，P95为Android 1593.360 ms、iPhone 1216.413 ms，
均未通过1秒目标。功能／定位／原件与完整预检通过，系统热状态前后均0；Android慢尾段
全部保留，未重试排除。两端首转各仅单轮7.748／6.120秒，五目录及优化前同口径内存
组仍缺。证据见[Android中文](validation/epub-open-local-compact-android-cache-20261125.json)与
[iPhone中文](validation/epub-open-local-compact-ios-cache-20261125.json)。认证证明复用仍待确认。

2026-11-25 普通长章分页连续阅读量具补齐：双端各30次350ms原生翻页，
Android 3207帧、build/raster P95 5.517/2.267ms（120Hz），iPhone 1673帧、
4.990/1.306ms（60Hz），均低于各自帧预算。按帧号双向完整审计，尾控制帧独立计数，
未剔除慢帧；iPhone末帧timing诊断及失败保留。
[阅读协议与限制](epub-mobile-release-validation.md#白鲸普通长章分页双端最终阅读量具)。
两端冻结时产品源码快照有9个文件不同，工作区之后仍有并行修改，不称同源码双端验收。
量具基线静态无问题、全量5226项通过，不覆盖之后修改。中文缓存两端仍未达1秒，
五目录中文首转、超长章、滚动／复杂块、同进程重开和完整内存对比继续保留，性能专项未完成。

中文Android首转五独立目录已补：固定Release二进制，五轮7.703～7.781秒，全部≤10秒。
[首转证据](validation/epub-open-local-android-first-five-20261125.json)含包与构建前后稳定源码摘要、
原始报告和热状态核对。RSS最大326.449 MiB但缺优化前同口径组；本次源码不同于旧缓存组，
缓存1秒目标仍未证明。
iPhone同源码五目录随后补齐，6.034～6.518秒全部≤10秒，RSS最大178.500 MiB。
[iPhone首转证据](validation/epub-open-local-ios-first-five-20261125.json)核对每轮包摘要、
原件、规范位置、完整预检、热状态0及低电量模式关闭。双端lib／tool源码构建前后稳定且相同，
保留全部十轮；中文缓存、超长单章、复杂块／滚动帧、同进程重开及完整内存对比仍未完成。

同进程反复开关量具新增显式repeat模式，保留App与Provider树，每轮计时与帧记录独立，
通过实际封面命中等待真实返回。Android驱动使用原生Back／tap，拒绝PID、轮次、定位、
发布版本和排版变化。23项Dart定向、8项Python报告校验、静态及全量5235项通过；
[协议与进度](epub-mobile-release-validation.md#同进程反复开关书量具待真机补验)。
Android专用包已构建冻结安装，但设备重新锁屏，等待解锁，尚无真实循环结果。
不将单测及量具完成扩大为同进程性能验收通过，A6-S3仍未完成。

iPhone同进程10轮已补：初次缓存1.212秒后同PID重开1.104～1.138秒，
[最终证据](validation/epub-reopen-local-ios-ten-cycles-20261125.json)保留原生显示工具栏／关闭／
封面输入、逐轮定位／排版／完整预检与热状态。库页初始至末轮RSS+58.766 MiB，
首次返回至末轮+9.563 MiB，含预热和量具分配，无同条件旧基线，不判断泄漏或内存目标。
隐藏工具栏与旧PID报告处理的两次量具失败保留，13项Python回归通过；不重发手势或增大30秒等待。
Android仍待已发出的解锁请求；不将此10轮组代替20进程缓存验收，性能专项继续未完成。

无锚点完整证明优化已接入：原始DOM没有非空id／旧式a[name]时直接证明唯一锚点表为空，
不再克隆树和生成空偏移；有任一候选仍沿用原清洗与范围校验，规范正文逐章完整比较保留。
34项模块、静态及全量5237项通过。中文189章结构诊断均无候选，旧iPhone预检中位900ms。
[定位与待验进度](epub-mobile-release-validation.md#不改变完整证明契约的无锚点优化)。
iPhone重装后旧专用源路径身份不符，触摸前拒绝并保留证据；不修改旧记录，换新run目录准备。
尚无新缓存组结果，不将源码优化当作1秒目标通过，认证证明复用仍未实现。

无锚点优化iPhone固定包20新进程缓存组已补：P95 1183.467ms，最大1183.664ms，
[证据](validation/epub-open-local-no-anchor-ios-cache-20261125.json)保留每轮完整定位／排版／预检／
原件、包摘要和热状态。仍未达1秒，预检中位885ms；较旧组观测低2.708%不是单变量因果证明。
RSS峰值P95 174.344 MiB但缺优化前同口径组，不判断内存目标。新包首转仅准备单轮6.053秒，
最终源码冻结后的双端缓存／五目录／其他样本仍需统一收口；性能专项保持未完成。

中文iPhone细阶段定位已补：189章16.27MB正式产物，解析合计238～251ms、对象解码223～230ms；
三种读取等待重叠，不能相加或等同worker CPU。主机结构统计确认是约3.1万组富样式节点，
未添加text-only假设分支；合成JSON扫描候选约省4ms，未接入。
[细日志与结构证据](validation/epub-open-local-ios-detailed-preflight-20261125.json)。
当前四小章共享原32K预算试验有38项模块、静态与全量5241项通过，数量／字符边界、取消排空、
失败保留旧会话已覆盖；关闭细日志的iPhone缓存20进程组正在进行，尚无达标结论。

四章共享32K候选iPhone缓存20进程已完成：P95 1164.865ms、最大1165.633ms，仍未达1秒。
[证据](validation/epub-open-local-batch-four-ios-cache-20261125.json)含固定包、完整定位／预检与热状态。
RSS峰值P95 175.422 MiB，较前两章中间组+0.618%，不是原始优化前内存基线。
38项模块、静态与全量5241项构建前通过；三个UI文件随后有并行修改，冻结包和测试结果不覆盖新改动。
保留字符预算内的小章调度，双端最终源码、复杂块／长章与完整内存指标仍待收口，A6-S3未完成。

外置章节v3逐字块文本复用已接入：仅text与完整块文本逐字相同才省去重复副本，读取时还原，
旧v1/v2及默认输出兼容，完整正文／锚点／记录证明与复杂度预算保留。parts-3键仅重建派生缓存，
原件、旧locator和用户数据库不变。[实样体积证据](validation/epub-parts-v3-derived-text-host-20261125.json)
记录189章16.27→11.79MB（-27.547%）。77项模块、最终静态与全量5249项通过；两处新增测试lint修正。
iPhone首转准备6.051秒、缓存单轮1.097秒功能通过但仍超1秒；固定包20新进程组采集中，
不将体积下降或单轮结果当作性能达标，双端最终验证仍待收口。

v3固定包iPhone中文缓存20新进程组已补：[证据](validation/epub-open-local-derived-v3-ios-cache-20261125.json)
记录P95 1101.138ms、最大1112.904ms，仍未达1秒；预检中位802ms，RSS峰值P95 174.375 MiB。
较前组P95观测低5.471%不是隔离因果证明；缺原始优化前同口径内存组。
每轮包、完整定位与排版、预检及热状态通过；新版本首转仅准备单轮6.051秒，最终双端／其他样本／
五目录首转及复杂块内存仍待收口，性能专项继续未完成，HMAC证明复用仍未实现。



2026-11-25：外置v4形状样式共享（代码基线通过，手机采样待补）


正式章节写入启用v4，将白名单内的重复样式值放入形状常量；不同正文、子节点与资源
仍独立编码，读端保留v1～v3。常量声明及每次展开均计预算，类型、范围、前向引用和
未知字段继续拒绝。缓存键parts-4只重建派生缓存，每次完整正文／锚点／最新记录证明保持。
[主机实样证据](validation/epub-parts-v4-shape-styles-host-20261125.json)记录189章回读，
章节JSON从11,787,692降至6,311,773字节（约-46.5%），不推断手机耗时或RSS。

57项直接回归、最终静态与全量5253项通过；全量包含新增的富布局／资源v4往返。
新增测试先出现可空类型编译错误、预算成功对照正文不一致，均归为本次测试夹具问题并修正，
原始失败日志保留，未跳过或放宽预算。Android同进程重开本轮在启动前被锁屏检查拦截，
未启动或注入点击，也未产生性能结果；日志保留于`/tmp/fbooks-local-reopen-android-01`。
新版手机20新进程、5目录首转及RSS矩阵尚待补，A6-S3继续进行。


v4固定包iPhone中文缓存20独立进程组已完成：
[原始报告与摘要](validation/epub-open-local-shape-v4-ios-cache-20261125.json)，
中位846.044ms、P95 861.809ms、最大879.756ms，达到本场景≤1秒目标。
RSS峰值P95 174.266MiB；仍缺中文优化前同口径基线，内存目标未判通过。
全部进程前后温度状态正常且低电量模式关闭，包哈希与冻结源码保持一致，
固定保存locator与排版一致。与v3历史组P95观测低21.735%，不视为单项因果估计。
准备首转5.668秒另列，不代替五目录验收；新版Android、复杂块与完整矩阵待补。


v4 iPhone五独立目录首转组随后完成：
[证据](validation/epub-open-local-shape-v4-ios-first-five-20261125.json)，
5.462～5.964秒，中位5.796秒，五轮均达到≤10秒。
该组与缓存组产品／量具源码相同，仅新目录编译配置不同，包摘要分开记录，
无重置既有根目录。两端统一内存、Android及复杂块阅读矩阵仍待补。


### 2026-11-25：v4 中文长章单页连续阅读补验

[30次原生翻页证据](validation/epub-reading-local-v4-ios-paged-20261125.json)
在iPhone 12当前v4产品源码下完成，1670帧、60Hz，build/raster P95为4.962/1.039ms，
最大11.665/10.325ms，无超预算帧。规范位置从20推进到9836，仍在同一20330字符长章。
帧号双向完整匹配、控制帧独立，前后温度正常且低电量关闭，原件与持久化位置校验通过。
本组仅覆盖中文最长章的单页mesh阅读，不覆盖滚动、图／表原子复杂块、超长合成章或Android。
RSS初末208.156／211.531MiB仅为本组观测，缺优化前同口径阅读基线，不据此判断泄漏或内存达标。
量具和产品源码摘要与v4缓存组一致，二进制入口配置不同，各自记录包摘要。


### 2026-11-25：v4 iPhone 同进程重开补验

[10轮原生重开](validation/epub-reopen-local-v4-ios-ten-cycles-20261125.json)已完成，
同PID3913保留App／Provider树，耗时770.115～803.803ms，P95 803.803ms、中位787.237ms。
每轮完整预检、规范位置、排版及前后硬件状态通过；全部当前包摘要核对一致。
库页RSS从首轮返回的168.953MiB到末轮190.312MiB（+21.359MiB），中途有升降；
没有优化前同口径组或已确认同进程保留内存阈值，不推断泄漏或内存通过。
该组与缓存／长章分页组产品和量具源码一致，编译入口／重复次数不同，包摘要分开保存。
滚动量具随后进入协议v3，记录纵横坐标并核对真实触摸端点；后续量具变化不回写本组冻结包。


### 2026-11-25：连续阅读量具增加滚动协议v3

`FBOOKS_READING_SCROLL=true`仅在专用量具对目标书覆盖阅读偏好，默认分页入口不变。
驱动显式`--mode scroll`，必须匹配包内实际模式，30次原生350ms纵向手势逐次等待
规范位置与真实字形可读证明。协议v3记录横纵起止点，校验实际down/up在1逻辑像素
舍入误差内；分页仍按RTL/LTR验证，拒绝模式漂移／错轴／非有限坐标。
旧v1/v2报告读端保持，完整帧号、独立控制帧和原期限不变，不靠重复手势转绿。
[协议回归证据](validation/epub-reading-scroll-protocol-v3-20261125.json)：
23项Dart直接、15项Python、静态及全量5253项通过。首次联合Python模块入口因既有
同目录测试导入路径失败，使用目录发现入口后通过，失败保留；未改测试掩盖问题。
仅量具与报告契约变化，不引入产品数据或默认阅读策略变更。


### 2026-11-25：滚动尾部行距的离屏进度锚点

量具裁剪修复后的独立复验完成9次、第10次拒绝，
[产品边界证据](validation/epub-scroll-offscreen-anchor-failure-20261125.json)：
保存字符5005的字形底部62.303px已在正文裁剪起点63px上方，段落盒仍延至66.862px。
此时只能看到段落尾部行距，旧滚动路径仍选择该段末行；分页已有anchorY保护，滚动未应用。
合成Widget先红确认保存9而非下一可见段19，修复仅将原保护同时用于滚动。
[回归证据](validation/epub-scroll-anchor-gap-regression-20261125.json)记录61项直接、静态和全量5255项通过，
包含重排恢复、分页锚点、窗口与量具；新包真机待补。
旧locator格式、规范修订、原件、数据库和默认阅读模式不变，旧记录不改写。
产品源码自此比先前v4开书包多一个滚动锚点修复文件，旧包数字不能宣称最新同源码全矩阵。


### 2026-11-25：整组保护期限与单次预算冲突

滚动锚点修复包随后完成28次可读证明，第29次手势发出后被整组120秒保护提前中止。
[原始时间线](validation/epub-reading-scroll-scene-budget-failure-20261125.json)：
第29次up在117.354秒，既有450ms等待＋4秒证明允许持续到121.804秒。
因此旧整组限时会在仍合法的单次期限内截断；该组保留为失败，不作帧性能通过。
此前承诺不改120秒整组保护在这里与既有单次协议不一致，现依据时间线明确修正。

整组保护按30×(350ms输入＋450ms等待＋4000ms证明)＋4000ms初始预算推导为148秒，
单次证明4秒、主机等待6秒、350ms输入、timing排空2秒和实际帧预算保持。
ready／报告均携带完整预算，Python独立校验，任一预算被扩大也拒绝；原失败原样保留。
24项Dart、15项Python与静态通过；产品锚点修复的5255项全量基线早于此后仅量具预算／诊断字段调整，
不把它写为覆盖随后工具状态的整体验收。新包真机完整30次仍待补。


### 2026-11-25：修复后 iPhone 中文滚动完整验收

[最终30次原生滚动](validation/epub-reading-local-v4-ios-scroll-20261125.json)完成：
5321帧，60Hz，build/raster P95 0.313/0.786ms，最大1.303/7.253ms，无超预算帧。
规范位置20→15525且同章，完整帧号双向匹配，无漏帧／额外场景帧；尾控制帧独立。
原件、实际触摸端点、完整定位、前后台进程、包摘要、温度0及低电量关闭全部通过。
本场景实际持续123.525秒，整组预算148秒由既有单次预算推导，全部预算入报告并校验。
旧120秒组的28次部分数据继续保留失败，不混入本组，也未减少30次输入或放宽单次证明。

RSS采样峰值208.250MiB，缺原始优化前滚动同口径组，不判内存目标或泄漏。
本包产品比此前v4开书／重开包多一个滚动锚点修复文件，量具差异单列，不称全矩阵同源码。
该证据只覆盖中文普通最长章滚动，不覆盖图表复杂原子块、超长合成章或Android。
Android最新只读复核仍锁屏，旧同进程包与v4待装包均保留，沿用已有解锁请求。
专用App由驱动退出，本轮WDA与USB转发已清理；最终稳定产品／工具状态静态、24项Dart量具直接、15项Python和全量5255项通过。
本轮文档与证据已补齐；现有技能可复用，无需新增技能。


### 2026-11-25：超长单章性能量具准备

复用原模拟器验收的合成1599690规范字符单章，15056字节、50窗，
[固定样本契约](validation/epub-windows-performance-sample-20261125.json)记录摘要与旧revision。
样本进入`test/fixtures/epub/million-paragraphs.epub`，不含外部书籍正文。
主机通过正式预检视图验证旧键投影，不能把原始转换的`OPS/`键直接当作旧键。
阅读起点63726为第二窗末尾63926之前200字符；读取过程必须观察旧首窗退出与新尾窗进入，
真实渲染正文带不超三窗×32768规范单位。仅页码或位置变化不足以证明跨窗。
驱动另独立检查请求样本摘要，避免错包的ready/report互相一致而误接收。
12项Dart直接、17项Python、静态和全量5256项通过；临时主机初稿的接口导入和原始键相等
错误前提已修正，日志保留。真机数据尚待补，不据主机或原模拟器结果判性能达标。


### 2026-11-25：iPhone 超长单章分页／缓存首组

[30次原生分页](validation/epub-reading-windows-v4-ios-paged-20261125.json)通过：
1599690字符单章、50窗，规范位置63726→83432；实际渲染正文带从0～95894
变为31958～127862，旧首窗退出、新尾窗进入，最大95904字符（≤三窗预算98304）。
1675帧、60Hz，build/raster P95 4.979/1.253ms达标；一帧build 89.693ms，
慢帧保留，不宣称无卡顿。采样RSS峰值216.531MiB，缺优化前同口径阅读组。

[20进程缓存开书](validation/epub-open-windows-v4-ios-cache-20261125.json)随后完成：
P95 739.734ms、最大743.125ms，达到≤1秒。全部组内相同包、完整保存locator与排版，
来源／原件／前后硬件和前台身份通过。缓存组沿用分页后保存的83432，分页及首转准备从63726开始，
跨组位置不相同，不作隔离因果耗时比较。缓存采样RSS峰值P95 241.766MiB、最大255.125MiB，
所有值保留，当前作为超长章基线，不推断原始优化前内存降幅。
首次准备仅单轮1.451秒，不能代替五目录首转。滚动／五目录／其他设备与复杂块待补。


### 2026-11-25：iPhone 超长章滚动跨窗

[30次原生滚动](validation/epub-reading-windows-v4-ios-scroll-20261125.json)通过，
5369帧、60Hz，build/raster P95 0.213/0.521ms。规范位置63726→95746，
正文带0～95894→31958～127862，最大95904字符，确认旧窗退出与新尾窗进入。
一帧build75.123ms，未剔除；P95达标不代表没有长帧。RSS采样峰值204.203MiB，
没有优化前同口径滚动基线，不与开书RSS混算。实际场景113.558秒，既有148秒整组预算入报告。
分页／滚动／缓存包的lib及tool源码和依赖摘要相同，入口／模式配置与保存位置分别记录。
该样本只有普通段落，不作为图表复杂原子结构或Android的验收证据。
同源码五目录首转包已冻结，继续五轮采样；复杂块、Android及内存比较仍缺。


### 2026-11-25：iPhone 超长章五目录首转

[同包五个全新目录](validation/epub-open-windows-v4-ios-first-five-20261125.json)
全部通过，点击至可读正文1.397～1.435秒，中位1.423秒，均≤10秒。
五个PID与根目录不同，旧目录保留，组内相同包且来源与前后硬件验证通过。
产品／量具源码和锁文件与超长章分页／滚动／20进程缓存组相同，仅新目录配置不同。
该组固定旧定位63726；缓存20进程组固定83432，分开记录，不声称全组同定位或因果对照。
没有原始优化前RSS组，不判断内存降幅。继续同进程重开组，Android及复杂块与内存比较仍待补。


### 2026-11-25：iPhone 超长章同进程十轮与阶段收口

[同PID4010十轮原生重开](validation/epub-reopen-windows-v4-ios-ten-cycles-20261125.json)
完成609.703～643.229ms，P95 643.229ms，规范位置20及排版／包／前后硬件状态一致。
首次返回书库RSS175.203MiB、末轮176.234MiB，+1.031MiB；正常缓存和Provider树保留。
没有同进程保留内存阈值与优化前同口径组，不据此证明泄漏有无或内存通过。
本组定位20、缓存20进程定位83432、分页／滚动／五目录首转定位63726，分组记录，
不把不同位置／配置混成同一观测。所有包的lib/tool源码和锁文件一致，编译入口／参数不同。
本轮验收App正常退出，WDA及两条USB转发已清理。Android仍锁屏，沿用已有解锁请求，
保留其旧同进程包和v4待装包。图表复杂原子结构、Android完整矩阵与原始内存比较继续推进，
A6-S3不标完成；普通合成超长章不代表复杂块已窗口化。
本轮无需新增技能，复用现有测试／静态分析与原生量具，样本、协议和证据归属已补文档。


### 2026-11-25：复杂图表基线与位图压力档准备

[固定样本契约](validation/epub-complex-performance-sample-20261125.json)现有两档，
正文均182148规范字符，32个带边框多子块容器、32张表格、32个图像实例。
布局档共享64×32 PNG；压力档为32幅不同2048×1024 PNG，原始位图像素实例总计67108864。
生成器固定ZIP元数据，可重建当前字节；源原件摘要不同但旧正文revision相同，各自完整预检，
不复用跨原件的兼容证明。阅读定位52435为第十组表格首个单元格，起始场景必须实际命中
可见表格和已解码图像；透明、遮挡、离屏、未解码图像不计可见。
报告另记实际解码像素实例，不将共享实例和当作独立内存字节或RSS。

当前分窗器仍只支持普通段落，复杂档完整保留整章；本轮尚未改产品分窗策略。
先建立物理Release基线，再评估完整顶层原子块之间切窗，保护边框、多子块、表格、资源及旧locator。
8项Dart直接、18项Python、最终静态与全量5259项通过。初版三项静态问题已修正并保留日志。
真机基线待补，不将主机测试、小图布局档或普通超长章数据代替图像压力内存验收。

### 2026-11-25：复杂原子块窗口实现，真机验收待补

[实现与环境证据](validation/epub-complex-atomic-windows-20261125.json)：
完整顶层容器、表格、列表可在块间切窗，内部结构与资源不拆分。两档182148字符样本
均生成7窗（每窗5个完整容器，末窗2个），重拼原始正文、旧定位正式预检及资源通过。
零正文的独立图片／分隔线按原序附着相邻文字，章首／章中／章尾均保留，不生成零长度窗口。
超过32768字符的原子块及特殊布局继续整章处理；字符窗口不代表资源／节点或进程内存上限。
缓存键进一步升至`windows-3/parts-4`，旧记录和原件不改写。
原子容器与零正文块回归先红后绿，35项直接回归、静态与全量5267项通过。
6组复杂表格组件检查覆盖三尺寸分页／滚动、正文带外位置请求和重建后的规范定位恢复，
并要求表格实际裁剪内可命中；不能推广为原生手势、硬件性能或人工视觉通过。
新增测试import位置和图片参数名两处编译错误已修正，失败日志保留。
优化前、windows-2历史包及windows-3最终压力档Release包均已冻结。
windows-3构建前后源码／依赖稳定，二进制摘要已复核，与优化前仅两处产品源码不同。
后续仅补测试：窗口组件模块19项及静态通过，新增Android／iOS两种Widget触摸变体，
从一窗正文拖过完整表格到下一窗，完整引文包含两单元格，仅一次高亮回调，且不读整章。
产品与冻结包未变；5267项全量发生在这两个新增用例之前，不宣称已执行5269项全量。
优化后复杂压力档须额外验证旧窗退出和未加载尾窗进入，不以初始图表或帧预算代替。
Android压力档分页前后Release包也已冻结，未安装、无真机样本；优化前隔离源码逐文件
匹配原冻结摘要，两阶段lib／tool分别与iPhone对应阶段一致。两包原生平台源码相同，
依赖锁仅有已归一化的源码路径差异。其余场景及真机矩阵仍待设备可用，A6-S3不标完成。

优化前压力档Release包及源码摘要已冻结并复核产物摘要，可继续用原包补采对照。
iPhone的XCTest启用自动化模式超时（exit65），未注入封面点击、无性能样本；
设备未要求密码，无专用WDA残留，两条本轮USB转发已清理，待用户检查设备提示。
Android复核仍锁屏休眠，不计性能样本。设备受阻期间继续离线实现；物理基线和
优化后RSS／帧耗时、复杂跨窗原生交互及三尺寸视觉检查均未验证，A6-S3不标完成。
评估沿用现有Widget／Dart测试与静态技能即可，无需新增技能。

### 2026-11-26：Android恢复与压力场景初始失败

历史冻结包[同PID十轮重开](validation/epub-reopen-local-android-ten-cycles-20261126.json)已补：
1.284～1.338秒，P95 1.338秒，前后Thermal Status为0，首次返回至末轮RSS增加3.559MiB。
本组只描述历史二进制，不替代新进程20轮或最新源码，不据趋势判断泄漏／内存通过。
压力档分页准备[初始场景失败](validation/epub-complex-paged-initial-failure-20261126.json)保留：
固定位置52435正文可读，32幅大图已解码，但表格在页尾、图像在下一页，未满足同帧图表要求，
未注入阅读手势。等高四行表格采样误漏已独立复现并修正为补查真实可见字形命中，排除规则和
时限不变；26项直接、静态及全量5270项通过。继续相同量具的滚动对照，分页与完整矩阵未完成。
后续[Android位图压力滚动对照](validation/epub-reading-images-android-scroll-comparison-20261126.json)
各30次原生滚动通过，规范起点52435及终点85044相同，正文带0～85265→28385～113760，
旧窗退出、新尾窗进入及三窗预算通过。build／raster P95从1.343／2.383降至1.148／2.251ms，
均通过120Hz预算；3个build长帧（最大138.4ms）保留。滚动采样RSS峰值365.688→328.762MiB，
单组下降10.098%，不是开书RSS或全矩阵通过。解码图像实例最多32→15，不当作唯一内存字节。
继续最新源码中文20新进程缓存；准备首转仅单轮7.316秒，不代替五目录验收。
该[中文20新进程缓存组](validation/epub-open-local-windows3-android-cache-20261126.json)随后完成：
P95 1066.176ms，1.016～1.072秒，仍未达1秒；完整预检／原件／位置／硬件通过，全值保留。
采样RSS峰值P95／最大302.711／303.914MiB，缺原始中文同口径优化前组。
合成SHA诊断显示archive在主机和Android均慢于现有crypto，因此未替换。
合成分块I/O诊断包已构建，因Android再次锁屏在启动前被拦住，已请求解锁，无I/O样本。
继续定位差距，不放宽目标、完整证明或缓存边界；A6-S3与全阶段内存仍未完成。

2026-11-26后续诊断：分块I/O实测未形成足够收益，未改生产缓冲或flush。
[四章补位流水试验](validation/epub-preflight-pipeline-progress-20261126.json)完成20新进程，
P95 1074.100ms，未改善稳定组1066.176ms；实现与两项试验用例已撤回，保留实现仍对应5270项基线。
资源在途合并不适用于本中文样本（无嵌入字体、8图各使用一次），同样撤回。
规范化分支分类的Android合成微基准有组件收益，但尚未修改生产实现或通过开书验收。
完整正文、锚点、最新记录证明保持，HMAC未实现；缓存1秒及完整性能矩阵仍未达标。

复核已有[iPhone稳定源码20新进程组](validation/epub-open-local-windows3-ios-cache-20261126.json)：
自动化已恢复，P95 862.283ms通过1秒目标；此为与Android稳定组相同源码的冻结包，
不覆盖后续worker候选，也不代替五目录首转与同口径优化前开书RSS。

[章节快照worker读取候选](validation/epub-snapshot-worker-progress-20261126.json)保留全部目录／普通文件类型、
句柄长度、有界读取与增长检测，摘要和完整兼容证明保持；43项直接、静态及全量5274项通过。
[Android20新进程](validation/epub-open-local-snapshot-worker-android-cache-20261126.json)P95 958.600ms，
相对稳定组1066.176ms下降10.09%，通过1秒目标；最快904.859、最慢1000.934ms（1轮超过1秒），全值保留。
开书RSS峰值最大310.859MiB，较上一稳定组303.914MiB增加约2.3%，仍在5%波动范围；
缺原始优化前同口径组，不判断总体内存目标。候选已保留，继续五目录首转与iPhone当前源码验收。

同源码[Android五目录首转](validation/epub-open-local-snapshot-worker-android-first-five-20261126.json)完成，
五个独立进程与目录，每轮7.147～8.445秒，均通过10秒目标；完整预检、原件、位置和硬件通过。
原始各轮RSS与耗时保留，尚无原始优化前同口径开书RSS组，内存总体目标继续待验。

当前worker同源码[iPhone20新进程](validation/epub-open-local-snapshot-worker-ios-cache-20261126.json)完成：
P95 830.669ms，792.867～831.527ms，通过1秒；相比稳定组862.283ms下降3.67%。
原件、完整预检、规范位置、包摘要与前后热状态通过；开书采样RSS最大176.016MiB，
相对上一稳定组增加约0.5%，不代替仍缺失的原始优化前内存基线。继续iPhone五目录首转。

同源码[iPhone五目录首转](validation/epub-open-local-snapshot-worker-ios-first-five-20261126.json)完成：
五个独立目录与进程，每轮5.518～6.050秒，均通过10秒目标；完整证明、原件、位置及硬件通过。
中文样本当前源码的两端20新进程缓存／五目录首转均通过，继续《白鲸》、超长章、阅读与内存矩阵，A6-S3不整体勾完。

当前源码[《白鲸》Android20新进程](validation/epub-open-moby-snapshot-worker-android-cache-20261126.json)完成：
P95 592.805ms，494.375～593.889ms，通过1秒；完整证明、定位、原件和硬件通过。
旧优化前组与当前完整locator一致，但正文视口高742.667→858.667dp，其余记录排版项一致；
因此不将本组RSS直接判作原始内存目标通过，原值与差异保留。五目录首转继续。

当前同源码[《白鲸》Android五目录首转](validation/epub-open-moby-snapshot-worker-android-first-five-20261126.json)
完成，每轮6.128～7.002秒，均通过10秒；原件、完整证明、定位与硬件通过。iPhone当前源码组继续。

当前源码[《白鲸》iPhone20新进程](validation/epub-open-moby-snapshot-worker-ios-cache-20261126.json)完成：
P95 445.259ms，411.549～446.467ms，通过1秒；完整证明、原件、规范定位、包身份及硬件通过。
缺匹配的原始优化前开书RSS组，不判总体内存目标。继续同源码五目录首转。

当前同源码[《白鲸》iPhone五目录首转](validation/epub-open-moby-snapshot-worker-ios-first-five-20261126.json)
完成，每轮4.428～4.880秒，均通过10秒；原件、完整证明、定位及硬件通过。
中文与《白鲸》的两端20新进程缓存／五目录首转均达标，继续超长单章窗口及阅读／内存矩阵。

[当前超长单章Android20进程组](validation/epub-open-windows-snapshot-worker-android-cache-20261126.json)未达标：
P95 1092.247ms，894.721～1147.040ms，完整证明、原件、位置及硬件通过，全20值保留。
尚无同口径Android改动前组，不归因为worker回归；未以环境故障剔除慢值。
阶段日志中最新记录校验段约0.27～0.35秒，继续核对同次开书内固定输入重读与身份计算开销，
每次全文、锚点与最新记录证明不变，HMAC未接入；超长章和A6-S3继续未完成。

[单次开书内固定输入单章复用](validation/epub-single-open-fixed-input-progress-20261126.json)保留：
仅单章且句柄已固定输入时持有已读正文到最新记录校验，之后释放；非固定输入、多章仍按原规则重读，
每次开书完整正文／锚点证明及最新记录加载、校验保持，HMAC及持久化证明未接入。
同对象身份映射另复用同一文本索引；46项直接、静态及全量5277项通过。
[超长章Android新20进程](validation/epub-open-windows-single-proof-android-cache-20261126.json)P95 854.808ms，
717.602～854.975ms，全部低于1秒；旧失败组1092.247ms保留。完整locator及全部排版／视口一致，
开书采样RSS的P95／最大较上一组均略降，不代替原始优化前内存目标。继续五目录首转及iPhone同源码。

[超长单章Android同源码五目录首转](validation/epub-open-windows-single-proof-android-first-five-20261126.json)
完成，1.776～1.876秒，均通过10秒；完整证明、原件、位置和硬件通过。继续iPhone同源码组。

[超长单章iPhone同源码20新进程](validation/epub-open-windows-single-proof-ios-cache-20261126.json)完成：
P95 582.453ms，547.965～585.061ms，全部低于1秒；完整证明、原件、位置及硬件通过。
当前缓存点20不同于历史iPhone缓存组83432，不作历史RSS／耗时降幅判定；继续五目录首转。

[超长单章iPhone同源码五目录首转](validation/epub-open-windows-single-proof-ios-first-five-20261126.json)
完成，1.234～1.251秒，全部通过10秒；完整证明、原件、定位、包身份和硬件通过。
三类样本的两端缓存20新进程／五目录首转耗时组已完成；各阶段固定源码摘要分别保留，
中文／《白鲸》来自worker阶段，超长章来自后续单章固定输入阶段，不混作同一二进制。
继续复杂图表分页、相关阅读回归及匹配的原始开书RSS比较，A6-S3保持进行。

[分页压力场景收敛](validation/epub-paged-pressure-scene-investigation-20261126.json)：原夹具起点63814仍不同帧，
其60页程序化诊断未找到同帧图表，诊断不计原生输入或性能通过。保留原件及全部失败记录。
新增独立images-paged变体，仅将各容器原有段落移至图表之后；32张原PNG逐字相同，
32张四行三列表格、全部段落与文字、182148规范字符、67108864源像素实例保持，原两夹具字节不变。
新摘要0b3175b9…，修订182148-cb040033-4838aae5，原locator不复用到不同合成书。
真机起点8的准备通过：同帧1表／1已解码图，窗口正文持有10解码实例；尚无原生阅读性能结论。
13项Dart契约、20项Python、静态及全量5278项通过。冻结当前源码整章／分窗对照包，
仅改变复杂分窗及缓存键；此对照不冒充原始优化前内存基线，原4秒与30次原生输入门槛保持。

[新分页压力30次Android对照](validation/epub-reading-images-paged-v2-android-thirty-comparison-20261126.json)完成：
整章／分窗build、raster P95分别5.333／2.248ms与5.785／2.197ms，120Hz预算通过；
RSS峰值405.930→358.047MiB，约-11.8%，全部规范步骤、视口／排版及原生坐标相同。
两组超预算记录均保留；此为当前源码受控分窗对照，不代替原始优化前开书RSS。
本组30页仍在起始两窗0～56770，未发生窗口退出；为补齐动态分页覆盖，增加独立
[90输入协议v4](validation/epub-reading-pressure-traversal-protocol-v4-20261126.json)，仅用于images-paged分页。
原v3仍严格30次；v4整组按90个原单次预算推导为436秒，350ms手势／450ms稳定／4秒证明、
4秒初始及2秒收尾不变。分窗组另强制旧窗退出、新尾窗进入及≤三窗正文带。
21项Python、11项Dart契约、静态及全量5278项通过；90次真机组尚待采集。

[分页压力Android90输入整章／分窗对照](validation/epub-reading-images-paged-v2-android-ninety-comparison-20261126.json)
完成，9440／9581帧，build/raster P95为6.268／2.631ms与5.675／2.223ms，120Hz预算通过。
91个规范位置、排版及原生坐标逐步一致，起点8、终点73415；窗口正文0～56770→28385～113760，
最大85375字符，旧首窗退出和新尾窗进入通过；最大解码实例32→15，像素实例67108864→31457280。
阅读RSS峰值403.484→368.902MiB，单组观测-8.57%，不代替开书RSS或原始全优化基线。
窗口组47个build／1个raster超预算记录保留，最大build136.010ms，不称无卡顿。
iPhone同源码两包已冻结并开始90输入对照；其原生宿主、归一化依赖及对应Android源文件摘要一致。

[分页压力iPhone90输入整章／分窗对照](validation/epub-reading-images-paged-v2-ios-ninety-comparison-20261126.json)
完成，4966／5036帧，build/raster P95为3.847／1.077ms与4.988／1.161ms，60Hz预算通过。
91个规范位置逐步一致，起点8、终点64160；正文0～56770→28385～113760、最大85375字符，
旧首窗退出与新尾窗进入通过，最大解码实例32→15。窗口组两次build超预算39.636／70.336ms，
分别在第40次补尾窗与第80次退出旧首窗的手势区间内；全部原始帧保留。
内存仍有未解决现象：分窗RSS峰值232.797MiB高于整章218.781MiB（+6.406%），
峰值在阅读129.264秒，首次观测旧首窗退出在129.750秒；末尾回落至209.5MiB，
不能用末值替代峰值，也不据此判断泄漏。此为新增测量揭示的已有窗口路径峰值，
本轮未改产品阅读路径，根因尚未确认，未归为环境故障。下一步检查窗口交接时的渲染与图像生命周期。
两端分页输入、帧P95和动态跨窗覆盖已补齐；iPhone瞬时阅读峰值、其余相关阅读及匹配的原始开书RSS继续待验，A6-S3不勾完。

2026-11-26 [原文相等判断与元数据worker组合候选](validation/epub-raw-equality-android-local-cache-candidate-20261126.json)20新进程完成：耗时P95为1034.163ms，RSS峰值P95为312.777MiB，较重建基线上升5.152%，两项均未通过，不写回。前13轮883～909ms、后段出现超过1秒读数，全组保留；仅作阶段观察，不推断温度或CPU因果。下一候选移除额外worker，仅在完整原文相等时省去重复规范化，其他全部验证保持。

2026-11-26 [仅原文相等判断候选](validation/epub-raw-only-android-local-cache-candidate-20261126.json)20新进程完成：耗时P95为1069.938ms未通过，RSS峰值P95为306.547MiB、较重建基线上升3.057%通过，不写回。96项相关回归和reader分析通过；首轮因隔离目录遗漏图标导致测试用例执行前失败，补齐精确相同资源后通过，两个日志版本均保留。正式工作区仍为5283项通过的原版本；下一步仅启用现有细粒度日志定位逐章预检，不把诊断包读数算作验收。

2026-11-26 [旧worker内部数字计时](validation/epub-legacy-internal-stage-diagnostic-20261126.json)完整捕获190次正文读取、189个不同章节，含后续记录复验的一次重复读取。单次诊断合计：读取181.009ms、HTML解析138.619ms、锚点准备13.541ms、正文清洗83.425ms；清洗子阶段嵌套在其内，不能重复相加。stderr首版没有捕获到计时，原包和日志保留；第二版通过现有消息端口回传，仅隔离诊断源码变化。archive4.6.0已经按条目缓存解压内容，后续先查完整正文读取中的字节物化、复制、UTF8及解析成本，不能未经证据认定重复解压或新增缓存。正式410个lib文件仍逐字节匹配已通过5283项的源码；本轮新证据JSON隐私字段及Git diff检查通过。无需新增技能，清单与验收记录已按授权补齐，A6-S3继续进行。

2026-11-26 [逐字节复制诊断](validation/epub-legacy-byte-copy-diagnostic-20261126.json)中，190次读取共4852090字节，普通增长列表addAll复制合计99.557ms、UTF8解码39.591ms；第二次取条目仅0.083ms，不能归因为重复解压。主机匿名AOT比较显示带类型索引的List.generate保留独立／可修改／可增长列表，成本低于通用addAll，结果仅用于选方案。[组合候选](validation/epub-grow-copy-candidate-progress-20261126.json)只在前组合候选上修改一个vendor文件，6项字节／增长／隔离／UTF8／分章与错误契约原实现通过，候选316项相关回归与分析通过；完整20进程结果见后续记录。源码资格须同时比对lib与vendor，不能仅凭410个lib文件相同判定为同一产品版本。

2026-11-26 [增长列表复制组合候选20进程](validation/epub-grow-copy-android-local-cache-candidate-20261126.json)通过两门槛：Android中文缓存P95为992.901ms，最大994.365ms；开书采样RSS峰值P95为308.219MiB，较297.453MiB重建基线上升3.619%，通过5%，未达争取下降20%。第18／19轮接近1秒的值与所有最大值保留，不声明普遍或确定因果提速。三处产品修改、4项存储与6项复制契约已精确写回；全局分析与全量5293项通过，依赖锁／包配置／生成本地化无漂移。其他最终源码缓存、首转内存、阅读／重开和冻结产物审计仍待补齐，A6-S3保持进行。

写回后的[工作区验证](validation/epub-grow-copy-workspace-validation-20261126.json)与[当前有效中文缓存结果](validation/epub-open-local-grow-copy-current-android-cache-20261126.json)已归档；[源码谱系](validation/epub-current-product-source-audit-20261126.json)现同时比较lib和vendor，1组匹配当前源码、此前25场景保留为旧源码。缓存矩阵仍完成5/6场景，但只有新中文组具备当前产品源码资格，不能以历史数值宣称最终全部通过。下一项继续iPhone超长章匹配缓存及其他最终源码验证。无需新增技能；本轮根因、契约与验收边界已补齐文档。

2026-11-26 [iPhone超长章当前源码20+20匹配缓存组](validation/epub-open-windows-grow-copy-current-ios-cache-20261126.json)完成，无拒收：当前P95为502.958ms、最大504.535ms，开书采样RSS峰值P95为227.328MiB，较243.688MiB重建基线下降6.713%，两门槛通过，尚未达到争取下降20%。两组均安装一次、分别准备缓存后20次不重装新进程，每次测量外统一间隔15秒，全程热状态正常；所有值与峰值保留。15个受控核心文件含flow_block_margin_view渲染组件，其他lib／tool字节一致，另显式控制1个vendor复制实现；“相同UI”仅指共同UI外壳与视口设置，不声称所有渲染组件源码逐字节相同。六场景缓存矩阵已完成6/6硬件场景、240份合格测量，其中2组匹配当前lib+vendor；其余4组最终源码仍需复验。下一项串行执行两端三样本各5目录首转内存匹配组，阅读／重开及冻结产物审计仍保留。

2026-11-26 [Android超长章首转5+5目录匹配组](validation/epub-open-windows-grow-copy-current-android-first-five-20261126.json)通过：当前每次1.630～1.709秒，最高开书采样RSS峰值353.012MiB，较基线五次最高357.152MiB下降1.159%，通过5%门槛，未达争取下降20%。每组5个不同进程与5个全新目录，点击前无已发布产物，50ms采样且有效采样数为正，位置、排版、输入摘要及完整来源验证保持。[首转内存矩阵](validation/epub-matched-first-memory-matrix-20261126.json)现完成1/6组；iPhone超长章同口径首转匹配包继续构建。源码谱系现3组匹配当前lib+vendor、25组历史版本保留；不由缓存或单次准备转换替代缺失的五目录验收。无需新增技能，相关实现事实与验收缺口已同步文档。

2026-11-26 [iPhone超长章五目录首转](validation/epub-open-windows-grow-copy-current-ios-first-five-20261126.json)通过：当前1.154～1.168秒，开书采样RSS五次最高212.047MiB，较244.531MiB匹配基线下降13.284%。[Android中文五目录首转](validation/epub-open-local-grow-copy-current-android-first-five-20261126.json)也通过：当前8.128～8.282秒，最高330.395MiB，较316.313MiB基线上升4.452%，通过5%允许波动，未达到争取下降20%。首转矩阵现3/6组完成。

同阶段两项中断均保留：[iPhone中文基线第五次点击前热守卫拒绝](validation/epub-grow-copy-local-ios-first-thermal-interruption-20261126.json)未启动第五次测量，原四次合格样本保留，观察到热状态恢复0后再补1基线与5当前；[Android白鲸旧核心首转30秒截止](validation/epub-grow-copy-moby-android-first-baseline-timeout-20261126.json)发生在基线第1次，未得到完整可读帧或开书RSS，当前版本尚未测量。归类为旧重建基线路径失败，具体慢阶段仍待诊断；未延长既有截止或把失败样本计为通过。

2026-11-26 [iPhone中文五目录首转](validation/epub-open-local-grow-copy-current-ios-first-five-20261126.json)恢复后完成：当前5.682～5.714秒、最高开书采样RSS174.797MiB，较182.609MiB匹配基线下降4.278%，两门槛通过。基线保留原4次，再于热状态恢复0后补1次；当前5次随后执行，全部已接纳样本前后热状态0。点击前热守卫拒绝不计为一次开书测量，原守卫与原索引快照、两个执行段源码摘要均保留；暂停节奏差异明确列出，不作因果收益结论。汇总器首版把内存中补充字段的行与原快照比较而误报，第二版直接比较原始索引，原四份报告和环境摘要逐字节一致；未重跑任何已接纳测量。首转内存矩阵现4/6组，白鲸两端继续验证；产品源码仍为5293项通过的同一版本。
