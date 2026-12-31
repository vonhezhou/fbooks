# Fbooks architecture

构建使用仓库的 `tool/flutter` 入口，在 Git 忽略的 `.toolchains/flutter/` 中准备
Flutter 3.47.9 的独立副本，应用上游 `b304cf18b686` 的语义节点发送修复和本地
`geometry-reparent-v1` 几何缓存修复；后者在祖先语义边界变化时刷新当前节点，避免
原生按钮坐标重复叠加祖先偏移，仍保留尺寸／可见性不变时的子树短路。引擎与
依赖锁不变，共享 SDK 不修改。补丁、基础提交与前后源码摘要由
[工具链清单](../tool/flutter_patches/manifest.json)固定；具体命令见 README。
`tool/flutter` 在执行分析、测试和构建前核对包配置中的 Flutter SDK 路径，旧路径残留时
要求重新执行锁定依赖解析，避免新工具入口实际加载旧框架。缓存修复的冷启动与原生点击证据见
[iPad语义几何验收](validation/comic-toolbar-semantics-geometry-ipad-20261208.json)。
SDK 包根仅接受本地文件 URI，按宿主路径规则解析，拒绝只因 path 相同而冒充本地根的远程
scheme／authority；[14项工具保护回归](validation/flutter-sdk-package-uri-boundary-20261208.json)
覆盖旧根、编码路径和远程根边界，Windows 原生运行仍按既有延期保留。
[iPhone独立Profile补验](validation/comic-toolbar-geometry-fixed-iphone-20261208.json)
已覆盖真实Files导入、原生关闭／伴读及两个冷进程，旧个别输入与独立签名诊断边界仍保留。
当前补丁 SDK 的 [iPhone 横屏 RTL 双页帧预算](validation/comic-current-sdk-frame-p95-ios-physical-20261208.json)
已补 Mesh／Shader 的同画面对照，两组共2100帧、60次完整定位通过原P95预算；
带独立签名诊断条的另组单列，Shader长帧保留，不作跨版本因果性能结论。

原生验收入口的Android身份握手还需区分服务预热与前台Activity：
[前台就绪计时专项](validation/system-open-android-foreground-ready-20261128.json)
要求先注册ready监听、保留可能先到的身份，等resumed后才计算原10秒就绪截止，
成功或失败均释放生命周期与通道监听。后台预热不会触发应用装配；正式main不使用
此验收入口。时序回归与原生正常启动分别验证，不把被系统拒绝的后台服务启动计为通过。

2026-12-02 [iPhone12既有Mansou任务导入与冷恢复](validation/mansou-existing-download-ios-physical-20261202.json)：正式main新身份独立Release，
复用现有《凡人修仙传》两章完成任务，手机正式下载页仅准确行一次导入10,251字节EPUB，
SHA与服务器及历史参考一致；来源整行/created_at保持，托管文件无.part。正式目录第二章/
下一页9→10，PID3411→3421书卡70%续读，完整text-range index1/start315/end315、比例/
来源/书籍/资产与正文sRGB裁剪精确。手机网络保持可用，不计物理断网。
在线前置另有失败：非凡看书准确搜索/1654章目录成功，第一章预览422、诊断20秒超时，
具体原因未知且首422正文未保存；在线取章UI未执行，不重试转绿。树父子/入口/角色、
托管目录及重签名字节假设失败保留，未重发已成功输入；即时/冷正文有仅根快照，
不称完整无障碍通过。137相关输入/原160包文件、六个去签名载荷匹配冻结5414基线，
4个并行备份UI/本地化差异未验，无产品修改不重复全量。原两任务完整JSON/320源核心/
订阅保持；新包/会话/驱动清理，旧VoiceOver18pt包保留且关闭，原5应用元数据保持、
私有库字节未比，主动XCTest75不算整套通过。文档同步，无需新技能；C整项保持未完成。

Fbooks is a local-first reader for comics and ebooks. A local library and an
OPDS catalog are both library sources; neither is treated as a special case by
the reader.

2026-11-23，受控 EPUB 正式路径已通过[五本公开来源的移动补验](epub-mobile-corpus-validation.md)：
两端首转／缓存新进程恢复、最长章语义布局、旧书签及原生字体通过，原始／混淆
OTF 字节与量度一致。通过预检才使用新路径，兼容回退和原件保留。

[转换缓存回收](flow-conversion-artifacts.md#自动回收与并发保护)采用默认 7 天宽限期、
短门锁和进程租约，原件与阅读记录不参与回收；维护争用立即跳过，未知标记保守
保留。Android 模拟器／真机独立 ART 与 Dart 锁契约通过，iOS 模拟器外部持锁方
为 Mac 主机。iOS 转换缓存仍在主 App 私有目录，实际真机双进程未演练，未来
共享缓存再补契约，不为测试搬迁缓存。仓储与租约由装配 isolate 编排，章节快照的
目录／类型检查及有界读取合并到仅接收路径与预算的短命 worker；摘要与正文验证保持。句柄关闭后
标记删除失败的计数残留也已修复：错误上抛、其他租约保持保护、权限恢复后可
维护，43 项定向、静态检查和全量 4220 项通过。

[系统媒体](epub-mobile-media-validation.md)覆盖真实 TTS／配音后端、暂停恢复、
后台／锁屏时钟与事件。iOS 配音卡片人工暂停、播放、暂停前后段通过；HID、
自然进段和探针退出后的卡片消失分别记录，未据历史假设修改产品标题策略。
[触摸与批注](epub-mobile-touch-validation.md)覆盖真机原生滑动／高亮与精确恢复；
共享笔记输入／编辑、取消保存、长按拖选、独立端点手柄及多词高亮恢复在两端
模拟器通过；随后补齐书内搜索、书签取消／保存、实际跳转与精确重开，以及
公开 EPUB 脚注引用的真实点击、关闭、正文查看和返回。不默认
占用真机。RTL 单章滚动原生端点与新进程恢复、单页已加载正文内的 RTL 原生
手柄跨页和精确高亮随后在两端模拟器补齐；LTR 语义长章另补原生全选／慢拖
结束手柄、精确高亮与组件重建后的全局终点恢复。
Material 手柄原有 48px 触摸区独占命中，图形位置保持，避免正文手势抢占。
RTL 全章长端点随后在两端模拟器补齐；全选按嵌套正文登记代次稳定后单次派发，
避免旧正文带全选先于完整章登记。[S3o 移动独立手柄](epub-incremental-conversion.md#s3o活动选区扩展未加载窗口2026-11-24-移动独立手柄首期完成)
已支持同章单页／窗口滚动的相邻窗扩展，单窗读取、提交后原子恢复规范端点，
松手停止且选区结束恢复三窗；两端 RTL／LTR 原生分页／滚动及三尺寸菜单通过。
[S3p 反向端点](epub-incremental-conversion.md#s3pltr-原生跨窗与反向选区固定端2026-11-24-完成)
另保留 SDK 端点方向，避免有序规范范围恢复时交换活动端与固定端；208 项模块与全量 4495 通过。
[S3q 正文指针](epub-incremental-conversion.md#s3q正文同指针与桌面拖选跨窗2026-11-24-首期完成)
已支持触摸长按同指针、桌面长按／Alt 鼠标的同章单页／滚动跨窗；词／段起始
身份与原始端点方向分别恢复。SDK 缺失的反向选择矩形由稳定帧的规范字形投影
补齐，完整正文带本地坐标缓存支持滚轮后右键。切页与活动端同步提交；窗口
登记期间仅排队真实移动意图，稳定后应用，松手保留最后输入，离边不继续切页。
[S3r 前方补窗](epub-incremental-conversion.md#s3r独立起始手柄原生补验与滚动前补窗锚定2026-11-25-完成)
另在滚动模式按旧树首字形保持精确屏幕位置；补到章首新增标题时使用旧标题
段落计数取得旧锚点。规范 locator 不变仍需核对像素，正文带前移造成的局部
页号重算与自动翻页分别判断。两端独立起始手柄八组原生补验通过。
[S3s 双页选区](epub-incremental-conversion.md#s3s同章双页共享选区整组翻页与补窗2026-11-25-完成)
用单个外层选择区聚合两份镜像正文，源范围与选文只返回一次，端点按真实裁剪
投影到可见页；整组翻页与单窗扩展保持规范快照，内外登记代次稳定后恢复。
独立手柄越过固定端短暂折叠时保留最后可见几何和窗口选区租约，raw 范围／
引文仍是真实 SDK 状态，松手／清除正常释放。两端十二组原生与三尺寸菜单通过。
[S3t 混排双向](epub-incremental-conversion.md#s3t混排双向内容的同章跨窗2026-11-25-完成)
在段落委托处统一已证明的单个前导基线占位 raw 偏移与可选内容长度；边界恢复
使用对应字形内部半幅，避免阿拉伯数字串的双向光标歧义。Android 重叠手柄
同时对内层命中和 SDK 外层 Pan 指针分区，保留原识别器回调与重建生命周期。
两端八组混排原生和三尺寸菜单通过，旧 locator／revision 不变。
[S3u 跨章单条批注](epub-incremental-conversion.md#s3u跨章单条批注2026-11-25完成)
使用 `TextMultiChapterLocator` 保存有序的原章 v1 范围，统一编辑、删除与导出；
`text-multi-range` 沿用 schema 14 的定位 TEXT 字段。正式预检逐段证明，任一
来源失效或源章重排整批保守保留。活动正文带仅持有按需读取的窗口，前补可平移
临时坐标；临时 key／revision 不进入进度或批注仓储。选区所有者保持同一棵
SelectionArea，真实阅读游标可跨章；各章绘制副本不拆分数据库记录。
随后 [S3v](epub-incremental-conversion.md#s3v跨章-rtl-双页混排原生补验2026-11-25首期完成)
补齐两端 RTL 双页混排原生手柄跨章与单条 SQLite 新进程恢复；S3w 另验证三本多章公开 EPUB 正式预检、数据库重开与失效第二段保守回退，三章选区保留中间整章；S3x 补两端长按同指针原生跨章。更多真实样本、
所有输入法和所有格式仍保留边界。

[macOS系统鼠标补验](validation/epub-selection-cross-chapter-macos-native-20261130.json)
另覆盖LTR单页双章EPUB的OS Alt鼠标跨章、右键高亮与单条SQLite新进程恢复；
两章范围/引文独立核对，冷进程两章高亮可见，完整进度和第二章正文RGB裁剪保持。
仅800×600短双章范围，无应用内pointer-ID轨迹，不推广为RTL/双页/长窗或物理手感验收。

[macOS单章窗口补验](validation/epub-selection-window-macos-native-20261130.json)另以
6窗/188400规范单位单章验证OS Alt鼠标从初始前65312单位正文带扩展至第五窗，
保存一条[0,137049)高亮；独立ZIP引文、整章revision及新进程完整进度/RGB保持。
这是初始挂载范围与实际扩展的证据，无逐次磁盘I/O/缓存未命中或应用内pointer-ID
轨迹；仅LTR单页800×600，不推广其他组合。

[Release 观测](epub-mobile-release-validation.md)保留旧公开书的两端数据及受 USB
中断的单独样本。当前分章文件输入的中文长篇补齐每端一次首转／五次缓存新进程：
iPhone 12 准备／预检为 13248／2300 ms（缓存中位数），Android 16 为
20395／3676 ms，原件和精确位置恢复通过。模式／样本不同不直接比较；尚无
发布性能上限，不将观测数据称为达标、净正文内存或稳定冷转换基准。

当前[文档编码 v4](flow-conversion-artifacts.md)保留段内混排与空间布局标志，可直接读取自包含 v1 至 v3。
旧分章缓存从原件重建，用户定位记录不变。

[文档编码 v2](epub-codec-v2-scale-validation.md)共享不可变样式、只省略固定默认值，
并统一写读逻辑值计数；仍支持解码旧 v1，旧文档缓存按版本从原件重建，用户
定位记录不改写。约 147.6 万字符的本地中文书从 v1 预算失败转为正式语义路径
通过，写读均 696182 个值，原有 100 万预算、文件／资源与深度上限不变。
合成 12000 段、原始 UTF-8 正文超过 10 MiB 的回归也通过，不将其泛化为任意
压缩 EPUB 的体积或性能承诺。

[增量转换 S1](epub-incremental-conversion.md)已提供逐章输出与独立章节编码，
等待消费者落盘后再继续，不在返回索引保留正文树与资源。整书快照复用同一流程，
[S2 正式分章仓储](epub-chapter-storage.md)现已接入原子发布、共享资源、会话租约、
固定快照按需读取、仓储两章／展示层三章缓存；正式索引不保留正文树，旧定位预检仍比较完整文字。
兼容预检按章对精确比较全文，再按记录所在章校验旧定位和配音，不额外累计整书文字证明。
正式 worker 的输入作用域现按章重读清洗源码，不累计整书清洗后 HTML；源码、CSS、图片与字体读取后释放条目解压缓存。
正式作用域按需读取 CSS／二进制，源缓存分别按 2 MiB／8 MiB 有界淘汰，小资源使用恰好长度的缓冲区。
缓存命中前流式计算原件指纹；冷转换流式写入受租约保护的磁盘快照，worker 通过固定的 `epub_pro` Archive 入口读取文件流。
输入作用域等待 worker 退出后清理，原件及原子发布保护不变。旧兼容／配音 worker 也已改用长期磁盘快照和文件流，退出后才释放输入；
当前章／输出／CSS AST／平台字体另有驻留，记录与索引仍随整书规模增长，不能宣称全链路单章峰值内存。

Android 的大原件（≥1 MiB）指纹与多章快照中的较大章节摘要使用系统 `MessageDigest` SHA-256，
复用已锁定的 JNI 1.1.2；小输入与其他平台保持纯 Dart。章节文件门槛为 8 KiB，规范正文门槛为
4096 UTF-16 单位；单章产物不因章节摘要初始化 JNI。每个摘要独立持有状态，同一 isolate 仅复用
一个 64 KiB Java 输入缓冲；输入流失败或取消时释放原生引用且不输出部分摘要。初始化不可用则
回退，自检摘要不一致则拒绝使用。完整原件复核、章节／资源／锚点校验、缓存键与旧定位协议不变。
[摘要契约](../tool/reader_sha256_contract.dart)同时用于宿主回归与要求真实 JNI 的 Android 探针。

2026-11-24， [S3g 普通长章窗口](epub-incremental-conversion.md#s3g普通线性长章窗口化2026-11-24-首期完成)
使用独立窗口对象与可选读取能力，完整 `loadChapter` 契约保留。封装 v4／存储 v2
在同一原子快照中保存窗口及共享资源，继续由会话租约保护；活动展示章最多持有
前中后三窗，v1 全章 revision 与全局规范坐标保持不变。完整兼容证明、搜索、
朗读、旧像素记录和显式全选仍可能读取整章，不把正文带边界推广为进程峰值。
后续[复杂原子窗口](validation/epub-complex-atomic-windows-20261125.json)支持完整顶层
容器、表格和列表间切分；零正文图像／分隔线保留并附着相邻文字，超长原子块与
特殊布局继续整章。派生缓存键为`windows-3/parts-4`，旧定位及完整读取契约保持。
外间距布局以块对象身份及同级重复次数作为子节点key；前窗退出时保留重叠块的文字渲染／
图像状态，不按子节点旧下标换用状态。布局、源次序与旧坐标不变，见
[两端原生对照](validation/epub-reading-margin-identity-ios-20261126.json)。
普通无外间距的语义块也按章节范围、块对象身份和同级重复次数标识子树，前窗退出时
保留重叠段落与图片状态；字号、行高和宽度变化继续更新原控件并重排。三窗缓存上限、
正文顺序及规范坐标保持原契约，回归见[普通正文身份测试](../test/features/reader/presentation/flow_block_identity_test.dart)。
普通段落各持有绘制边界，重叠段落可复用已录制的画面；通过合成器提示跳过当前绘制层的额外位图缓存，
控制同进程重开的内存开销，完整正文层仍可用于邻页截图。
分页模式向任一方向移动一窗、且新窗由超过四个无外间距普通段落组成时，先退出另一侧旧窗，
再从保留正文向外每帧最多加入四段；仍使用原窗口目录、完整章节 revision 和三窗范围。
反向读取先命中重叠窗、最后加载新前窗，再按正文顺序组装，防止三窗 LRU 提前淘汰重叠块身份。
各批次在帧开始提交，触摸、滚动或选文期间暂停，显式导航使旧代次失效。
部分窗口的邻页预览使用尚未加入的前缀或尾部，边界翻页定位到该方向的相邻规范字符，跨窗选文先补齐
当前窗口，避免跳过正文。回归见[分帧交接测试](../test/features/reader/presentation/flow_window_staging_test.dart)。

2026-12-10 [PERF-02 最终对照](validation/reader-performance-final-v8-20261210.json)完成两端四类开书与 300 次原生翻页。
流式正文的栅格图按显示边界 × 至少 1 倍设备像素比例，用 `ResizeImagePolicy.fit` 限制解码尺寸；
小原图不放大，原件不改写。元数据由 `ImageDescriptor` 读取后释放，按字节对象弱缓存；
独立布局代理仍使用原图固有尺寸与比例，保留表格 intrinsic 查询和分页几何，避免解码像素取整改变布局。
SVG 及漫画缩放路径保持原契约。图文开书量具额外要求活动正文中挂载的栅格图已拥有实际解码图像，
元数据占位／错误图标不计正文就绪；控制与候选使用相同守卫。原始数据、失败与支持边界见最终记录。

[S3h 兼容文件输入](epub-incremental-conversion.md#s3h兼容配音-worker-文件输入2026-11-24-完成)
保留原始输入范围及原件 revision 检查，不收窄兼容输入，也不放宽正式转换预算。
所有关闭等待者共享实际回收的完成信号，结果与退出同端口排序；文件 I/O 的
Widget 测试在 `tester.runAsync` 内管理真实会话生命周期。存储与定位版本不变。
[S3k 兼容章缓存](epub-incremental-conversion.md#s3k兼容会话正文缓存有界化2026-11-24-完成)
最多保留最近两章，在途请求独立合并，失败可重试，关闭后的结果不重新缓存。
这不是进程内存上限；旧 worker 的 ZIP 解压条目、字体与完整 DOM 仍有驻留。

## 批注来源证明与三态解析

[ANN-01](annotation-resolution.md)已在 schema 15 中仅新增可空 `anchor_proof`，不回填旧记录。
`AnnotationResolver` 共用原件 SHA-256、全部分段的身份／修订／范围和严格引文校验；
缺少或未知证明保守待确认，已知来源或范围不符为无法定位。两者均可查看、编辑笔记和导出，保留原锚点。
绘制只接收有效的 `ResolvedReadingHighlight`；朗读／配音使用独立 `TransientReadingHighlight`，正文带投影不改写持久化记录。
EPUB 只在固定旧输入与完成预检的产物来源相符时传递身份，缓存键提示不能单独证明来源；
TXT 和打包文本从同一批输入字节解析、计算摘要，PDF 的摘要与原生读取共用固定磁盘副本及关闭租约。
空批注的流式阅读路径不查询来源证明，窗口读取保留全章坐标、精确空白和 UTF-16 端点；额外缓存有界。
原始证明和原定位 JSON 在笔记编辑中保持，新旧备份与 JSON／Markdown 导出保留证据与解析状态。
[验收](validation/annotation-resolution-20261210.json)包含 SQLite 14→15／重开、5687 项基线、补充 EPUB 来源契约和两端真机；
手动平板／桌面、超大 PDF 性能及后续版本迁移不在本轮通过范围。

ANN-02 的[版本仓储与安全更新](publication-versions.md)在 schema 16 中独立保留原件、当前指针、每版本进度、迁移绑定和恢复日志。
版本原件不参与派生缓存回收；更新期间暂留旧原件，用户完成检查后确认清理，长期保留是可选项。
原始批注保持不变，已确认迁移仅提供复核后的目标投影；进度按打开代次与固定来源写入。
自动化及原生验收状态见[本轮记录](validation/publication-versions-20261210.json)，未验项目不由 ANN-01 的结果替代。

ANN-03 的结构差异映射由领域纯规则计算，固定原件、格式专属坐标转换和逐章摘要位于数据层，
应用层编排全段严格证明、批量 CAS 事务与取消。未修改且唯一的范围自动建立独立绑定；重复、修改、
预算不足和选文重排交用户确认。来源／目标证明及算法身份进入既有操作记录，不提升 schema，
不覆盖原批注或用户撤销决定。当前主机与双端手机原生关键闭环已通过，历史失败及其余边界见[验收记录](validation/annotation-differences-20261210.json)。


## Dependency direction

```text
presentation -> application -> domain <- data / infrastructure
```

- `domain` contains stable concepts and repository ports. It must not import
  Flutter, Drift, HTTP, file-system, or TTS/AI SDK types.
- `application` coordinates import, download, format-specific reading progress,
  and speech playback through domain ports. Contextual questions remain a later extension.
- `data` and `infrastructure` will implement those ports for SQLite, local
  files, OPDS, TTS, and AI providers.
- `features/*/presentation` contains widgets and feature-local state only.

## Product invariants

- Reading progress uses a format-specific `ReadingLocator`; a comic page number
  is never used as an EPUB position.
- The readable asset and the metadata record have independent lifecycles, so
  import and delete workflows can recover from partial failures.
- Speech playback consumes extracted content with an originating locator.
  Future AI answers will use the same boundary for citations and passage jumps.
- Database schema changes require an explicit migration before the schema
  version changes; an unimplemented migration fails loudly instead of risking
  the user's library data.

## Drift 测试连接

应用由 `localDatabaseProvider` 管理书库连接。Widget 测试替换所需的仓储或用例，避免意外打开应用数据库。
迁移测试在独立目录逐次关闭、重开文件，不初始化普通仓储的内存库。
Drift 按运行时类型检查重复实例。双端同步、备份恢复和并发读锁测试用
[PeerDatabase](../test/support/peer_database.dart) 显式创建第二个独立执行器，主库和对端各自关闭。
同一角色重复打开仍会警告，测试不关闭 Drift 的全局检查。

## 书库排序与书单成员事务

- 书库与书单共用卡片/列表和筛选控件，书名、作者、最近阅读、添加时间支持双向
  排序。最近阅读来自真实 `ReadingProgress.updatedAt`，不是元数据保存时传入的
  `Publication.lastReadAt`；添加时间沿用书籍创建记录。
- `BookCollectionRepository.setPublications` 接收书籍 ID 快照与明确的加入/移除目标，
  在单个事务内提交。空集合不写入；加入前在事务中检查书单与书籍仍存在，系统
  书单按需创建。后一本失败回滚前一本及系统书单创建，重试不产生重复成员。
  单书 add/remove 复用同一入口，schema 仍为 14，无清库或表结构变更。
- 删除自定义书单显式在事务内清理成员关系和书单记录，不删除书籍或资产；后一步
  失败会恢复成员关系。系统书单保持删除保护，不依赖运行库隐式执行级联删除。
- `createWithPublications` 在同一事务中创建书单并加入初始成员；第二本插入失败、
  成员书籍被删除或只读写入失败时，书单与此前加入的成员一起回滚。已有同 ID
  书单拒绝覆盖。双书管理中的新建弹窗等待事务完成后关闭，失败保留名称与初始
  成员目标；取消不写库，保存期间禁止重复提交或退出，控制器随弹窗销毁。
  [2026-11-27 专项](validation/library-collection-create-recovery-20261127.json)覆盖第二本
  中途失败、成员已删除、只读、重复 ID 保护、三尺寸取消／重试、两端原生创建错误
  与成功、新进程完整归属恢复。schema 保持 14，不改变已有书单或用户书库。
- 管理面板读取完成前禁用勾选；读取失败可重试。写入时防重复提交，失败保留原
  勾选状态与明确目标。重试使用原目标，避免三态勾选反向切换；异步删除保留
  `Future<void>` 回调并捕获失败，重试再次请求删除确认，取消后保持记录。
- 2026-11-19 真实 SQLite 中途插入/删除故障、只读、依赖删除、空批次和重复重试
  通过；三尺寸 Widget 覆盖读取失败、写入失败与恢复，另有删除失败/再次确认/取消
  回归。静态分析与全量 1315 项测试通过。macOS 隔离正式根组件通过三尺寸明暗、
  卡片/列表、四类双向排序、实际事务故障和重试，新进程保留三本元数据与书单归属。
  原生驱动使用正式控件回调与受控帧调度；本项未新增移动原生专项或真机验收。

## 书籍评分与元数据所有权

- `Publication` 的标题、作者、简介、日期、标签与扩展字段对 UI 返回有效值；
  `withoutMetadataOverrides()` 返回原始来源快照。构造参数仍使用 `title`、
  `authors` 等公开名称，私有字段命名参数由项目要求的 Dart 3.13 SDK 支持。
- schema 13→14 显式新增 `stored_publications.metadata_json`（来源扩展字段）与
  `user_metadata_json`（用户覆盖和 1–5 星评分），默认 `{}`。原有来源字段仍保留。
  正常 `PublicationRepository.save` 更新来源和资产，但既有书籍的用户列保持不变；
  `PublicationMetadataRepository` 只更新用户列，避免旧详情快照覆盖刷新或修复结果。
- `PublicationMetadataOverrides` 缺少字段表示跟随来源；存在但值为空或空列表
  表示明确清除。标题禁止为空，作者/标签按行修剪去重；评分可清除。元数据日期
  使用完整年月日，编辑器校验真实日历日期。评分排序的未评分书在两个方向都排末。
- 编辑器比较打开时的用户快照，冲突时保留草稿并提示重新载入。来源刷新不构成
  用户编辑冲突。成功保存后重复提交同一结果可幂等返回，失败可重试；已删除书籍
  不会被编辑器重新创建。单字段恢复仅移除对应覆盖，保留其他字段和评分。
- 资产修复、嵌入元数据检查、封面替换、系统打开身份追加与下载来源追加复制来源
  原值并携带覆盖，避免将有效值写成来源值。OPDS 刷新写新来源后返回仓储有效值。
- ZIP 导出包含两列；schema 9–13 的旧备份补空对象后沿用既有合并与数据保护。
  新字段经过白名单、类型、日期和评分校验，畸形数据在恢复计划提交前拒绝。
- 2026-11-18 隔离 macOS 通过三尺寸及明暗主题、真实 SQLite 写入失败/重试、
  来源刷新与逐字段恢复、实际 ZIP 往返及新进程恢复。系统窗口复用正式无标题栏
  初始化，交互采用正式 UI 回调与受控帧调度。
- 2026-11-27 [两端隔离模拟器原生专项](validation/library-mobile-native-20261127.json)
  已补元数据取消、评分／名称保存、只读失败保留草稿、重试，及双书加入、删除确认／
  失败再次确认、新建书单与新 OS 进程恢复。实际系统触摸、ASCII 软键盘高度和
  SQLite 状态逐步记录；不代替真机中文输入法、完整导航或全部书单入口验收。

## 书籍文件分享、导出与定位

- `PublicationFileActions` 每次读取最新书籍与有声书音轨快照；可替换的
  `PublicationFileExporter` 与 `PublicationFilePlatform` 分别负责副本准备和平台交接，
  经 Provider 装配。详情页文件菜单显示原始本地/应用托管/本机暂无文件的归属。
- `LocalPublicationFileExporter` 仅使用阅读资产；有声书按仓储播放顺序使用全部
  音轨。缺失主文件或任一待分享音轨明确失败，不回退到 importedSource、封面、
  URL 或配对的附加音频。Finder 定位实际阅读资产，有声书选择首轨，不指向临时导出物。
- 普通文件使用有效书名与格式扩展名创建副本；多轨以 001、002 等顺序编号打 ZIP。
  Markdown/HTML 托管包复用 `decodeLocalDocumentBundle` 的版本、路径、链接和资源
  校验，将 content 下的引用资源按原相对路径导出为普通 ZIP，解压后可选择入口
  重新文件夹导入。普通 Markdown/HTML 保留原字节。原文件始终不改写或移动。
- 元数据 JSON v1 只包含有效标题、作者、简介、日期、标签、出版社、语言、标识符、
  丛书/序号、评分与格式；不包含来源记录、内部路径、凭据、阅读记录或原值覆盖模型。
  文件分享与书库备份用途不同，当前分享 JSON 和多轨 ZIP 不提供自动恢复书库入口。
- Android 书籍／元数据分享通过 `fbooks/file_actions` 原生桥，将只读 URI 直接绑定到
  独立导出请求的快照；受限 FileProvider 不暴露书库或其他缓存，后续分享不清理仍待
  接收的旧请求。iOS/macOS/Windows 使用 share_plus，并传入实际控件锚点供 iPad 使用。
  取消删除自有临时副本；
  选中目标、未知结果或通道异常可能仍有接收方读取，保留该次快照。后续导出仅清理
  自有缓存目录内带创建标记、超过七天且不在活动集合中的请求目录。释放幂等，准备
  失败和页面提前退出清理；不把未知结果显示成发送成功。
- Android 备份分享由 `PlatformBackupFileExchange` 复制独立的
  `fbooks-backup-share/request-*/backup.zip`，经同一只读桥交接；业务原 ZIP 仍按原流程
  释放。取消或调用异常只删除本请求，选中或未知结果保留；仅回收带创建标记、超过
  七天且非活动的旧请求，不影响其他待接收备份。非 Android 平台沿用原分享或目录导出。
- 桌面导出选择目标目录，流式写入唯一的 .part 文件并完成重命名；取消、失败及
  重试不覆盖旧文件。移动端通过系统分享选择保存目标，不将 Android SAF 树 URI
  当文件系统目录使用。Linux 不提供 share_plus 不支持的文件分享，保留导出。
- macOS `fbooks/file_actions.reveal` 仅接受存在的本地普通文件，通过
  `NSWorkspace.activateFileViewerSelecting` 选中实际资产。Windows 使用 Explorer
  参数数组，Linux 使用 FileManager1.ShowItems；无 shell 插值，URI 中逗号转义，
  避免 DBus 数组拆分。非零结果和缺失文件显示失败，保留书库状态。
- 2026-11-18 macOS 隔离正式根组件、原生无标题栏与三尺寸明暗检查通过。真实
  NSOpenPanel 取消、系统分享弹层取消和原生 Finder 请求调用通过；成功导出使用
  注入的专用目录，实际普通文件、有效 JSON 及含章节/图片/CSS/字体的 ZIP 核对通过。
  当时未验证目录确认和 Finder 最终选中。2026-11-27 [原生文件专项](validation/desktop-files-native-20261127.json)
  已补真实只读／可写目录确认、无残留／字节一致、Finder 同轮最终选中，以及字体
  系统选择拒绝／恢复和新 PID 可用。跨工具读取 Finder 旧选择的不一致保留，不
  泛化为所有窗口状态稳定；本轮字体字形未视觉检查。移动目标接收见下文，Windows/Linux
  原生运行待补。1276 项自动测试覆盖交接参数、失败清理、过期缓存、异步页面退出、
  原文件保护、音轨顺序和既有文档阅读，不涉及向外部分享目标发送内容。

- 2026-11-18 Android 专用模拟器使用正式文件菜单和真实系统分享面板，独立本地
  接收应用通过 ContentResolver 延迟读取：TXT 副本与托管原文 8529 字节完全一致，
  有效元数据 JSON 字段/MIME/名称正确，漫画 CBZ 三页相对路径保留。真实取消时
  本次请求目录清理（2→3→2），已交接副本保留。发送应用冷启动六本书均可读，
  漫画第 2 页进度保留；未向外部联系人或云盘发送。

- 2026-11-18 iOS 专用模拟器经正式详情文件菜单、原生分享及“存储到文件”面板
  保存 TXT 和元数据 JSON。读取本地 File Provider 的真实输出，TXT 与托管原文
  完全一致，JSON 有效书名及公开字段通过校验。仅使用隔离模拟器的本地目标，
  不代表第三方云盘提供方、真实外部接收应用或真机验收；这些范围继续按原优先级安排。

## 图片文件夹快照导入

- `LocalImageFolderPicker` 经 Provider 注入；书库先选择文档或图片文件夹，选择与导入
  共用互斥状态。桌面通过目录选择，Android 使用 SAF tree 的 list/read 授权通道，
  iOS 使用原位目录和 security-scoped 访问权；快照完成后释放，不持久依赖原目录。
- `ImageFolderPicker` 递归复制漫画已支持的图片，忽略隐藏项、`__MACOSX` 和符号链接，
  保留相对路径，复用 `ComicPageIndex` 自然页序。独立临时目录中的快照在 isolate
  打成 CBZ，沿用普通漫画导入、阅读与备份；原目录不改写，取消、失败及完成清理临时包。
- 文件相对名称、长度与 SHA-256 清单生成 `fbooks-image-folder://sha256/…` 身份，
  忽略目录枚举顺序与文件时间。普通 importer 保存额外 importedSource 身份资产；
  重复快照保留已有 ID 和进度，主文件修复移除旧快照身份。无需新表，schema 仍为 14。
- Android/iOS 隔离模拟器通过真实目录选择、触摸翻页、重复、取消及删除来源后的
  新进程阅读。macOS 三尺寸明暗、真实 ZIP 恢复及冷启动通过，成功目录由测试注入；
  真机、第三方目录提供方、Windows/Linux 原生运行待补。自动回归覆盖空目录、恶意
  路径、读取失败、数据库失败、授权释放、临时包清理、备份与修复身份替换。

## iOS 沙盒目录迁移

- iOS 更新安装可能改变 `Containers/Data/Application/<UUID>`。数据库保存的文件
  URI 在容器整体移动后需要重新绑定，否则文件仍在新沙盒中，阅读器却报告缺失。
- `LocalDatabase` 在 iOS 的 `beforeOpen` 中执行托管引用事务迁移，先于书库读取与
  备份恢复清理；目录重绑定本身不改表结构，当前 schema 为 14。测试与独立验收库通过
  `relocationRoot` 注入实际托管根目录，其他平台默认不运行此迁移。
- 仅匹配旧 iOS 沙盒 `Library/Application Support/fbooks/library` 与
  `backup-restores` 下的引用。旧位置已缺失、新位置存在普通文件且实际路径仍在
  当前托管根目录内时，迁移可读/托管资产、书籍封面和书单封面。符号链接、外部
  目录、远程 URI、缺失目标及仍存在的原文件均保持原记录，不复制或删除文件。
- 音轨通过原 `assetId` 读取新位置，轨道身份、修订、播放时钟与倍速不变；进度、
  书签、批注、元数据时间及导入来源提示不改写。事务失败整体回滚，下次打开可重试。
  备份恢复的自有 `localFile` 副本也在清理前更新引用，避免被误认为无人引用的文件。

## 阅读进度与漫画修订恢复

- 漫画、文字与 PDF 继续使用各自的 `ReadingLocator`。本地 CBZ 额外保存页面
  指纹与文档修订标识，新 `comic-fingerprint` 编码兼容原有页码和章节编码，
  沿用现有进度表，无 schema 变更。
- Flow 分页导航框显示 `FlowPageIndex` 投影的全书页码，含未实测章节的估计；
  章内 `FlowPagination.pageIndex` 另有坐标。滚动导航与书库续读提示显示章节号，
  来自 locator 的 `chapterIndex`。原生验收结合正文、页码和稳定范围，不把这些
  序号互换，也不把路由组件出现当作正文已完成布局。
- 页面指纹使用 ZIP 目录内的 CRC32 与未压缩字节长度，版本前缀为
  `zip-crc32-v1`。修订标识对实际阅读顺序中的图片路径与页面指纹序列计算
  SHA-256。该识别用于普通文件修订恢复，打开时只读取目录信息。
- 修订相同时同时核对原页位置与指纹。修订变化后在全部页面描述中查找唯一
  指纹匹配，支持插页、删页与改名。重复或缺失匹配时提示用户并展示开头，
  保留原持久化进度直到用户继续阅读。旧页码进度沿用已有恢复语义。
- Mansou 离线漫画在补充服务端章节身份时保留本地指纹和修订标识，在线漫画
  继续按服务端章节身份与页码恢复。
- 漫画恢复或切换纵向模式时保留目标页锚点；前序图片读取或首帧解码尚未完成时
  保留非零页高，图片就绪后重新对齐目标，避免晚到布局把进度覆盖为开头。
  实际用户滚动、主动导航或自动滚动释放恢复锚定；正常滚动优先以包含视口中心的
  图片判定当前页，再回退最近页顶。定位仍只保存页号，不保存页内滚动偏移。
  [macOS受控原生复验](validation/comic-layout-mode-recovery-macos-native-20261130.json)
  结合延迟读取Widget回归验证第4页切纵向保持及第5页冷恢复，未扩为物理设备验收。
- 翻页控制器的绑定归属当前 `PageCurlViewport`。紧凑/桌面舞台使用不同key，
  跨布局阈值可能先创建新组件再销毁旧组件；旧组件在卸载或更换控制器时，只有绑定
  仍指向自己才可解除，避免清空新组件已建立的绑定而使按钮导航静默失效。
  [控制器原生复验](validation/comic-controller-rebinding-macos-native-20261130.json)
  结合组件替换回归和窄宽窗实际按钮验证，不用图片布局通过代替导航行为通过。
- 漫画帧观察入口 `tool/probe_comic_reading_frames.dart` 仅在显式启用的Profile独立
  宿主提供只读VM扩展，调用正式main，不注入位置或翻页回调。每组新进程按引擎
  帧号/刷新率复用既有严格指标计算，核真实CurlPainter/CurlShaderPainter及逐步位置，
  缺失/重复帧拒收仍保留原数据。[iPhone12受控测量](validation/comic-frame-p95-ios-physical-20261201.json)
  两组P95通过；Shader31长帧保留，不扩为全部设备/无卡顿或Release等价性。
- iOS 可返回页面的起始侧热区独立于 `systemGestureInsets`；`PageCurlViewport`
  在指针开始时按 UI 方向及整视图安全区预留至少20逻辑像素，仅在路由允许手势返回
  时生效，避免原始指针卷页和Cupertino页面返回同时动画。书籍RTL方向不改变UI
  返回侧；首路由与正文内部仍可翻页。左右方向真实Navigator回归及
  [iPhone12同参数复验](validation/comic-ios-route-edge-shader-20261201.json)通过，
  不能只用最终页号保持证明手势互斥，帧性能与其他设备边缘继续独立验收。
- 各阅读器在 `hidden`、`paused` 与 `detached` 时刷新待写进度，漫画先提交
  尚待同步的可见滚动页。关闭时也刷新待写位置，成功恢复或实际阅读产生的位置
  才进入保存流程。
- 写入按阅读器串行执行。失败后保留最新请求供后续后台事件、翻页或关闭重试，
  旧请求不得清除较新的待写位置。漫画使用请求序号区分快速返回同一页的写入。

- 初次恢复等待本轮进度读取完成，刷新期间携带的旧缓存不得锁定恢复位置。
  文字分页锚点跳过上一段尾部空白，确保字符恢复仍落在当前页。PDF 导航完成
  后以最新请求目标页打破相同可见面积的平局，过期导航结果不提交位置。

## 后台朗读

- 文字阅读工具栏从当前位置建立朗读队列，共用 TXT、EPUB、MOBI、FB2、Markdown
  与受限 HTML 的 `FlowReadingSession`。漫画和 PDF 暂无该入口。系统、Edge、MiMo
  通过 `SpeechEngine` 提供朗读，持久化和媒体控制分别经 `SpeechPlaybackRepository` 和 `SpeechMedia` 装配。
- `speechPassages` 保留原文空白，在句末、换行和约 280 个 UTF-16 单元处分段，
  长度边界避开代理对。每段使用 `FlowTextIndex` 的章节身份、修订和规范范围。
  从光标所在段开始，暂停和进程恢复重播当前段，已完成段落保存结束光标。
- 队列、当前书、文字范围、离线语音身份和语速写入单个 `speech-playback.v1` JSON。
  写入串行执行，当前段保存成功后才朗读。重启恢复为暂停，书籍缺失、正文修订、
  离线语音消失和持久化失败均保留队列，用户可修复后重试或从阅读页重新开始。
  该键属于设备播放状态，当前 ZIP 备份范围沿用既有白名单。
- 默认使用系统离线朗读。每次切入 Edge 或 MiMo 都需确认，试听只发送固定示例，播放只提交当前段。
  [朗读控制器](../lib/application/speech/speech_controller.dart)仅在本次会话保留线上授权和选中的线上音色。
  切源会暂停并保留当前段，旧请求的音色列表和完成回执不能覆盖新状态。各来源最近使用的音色 ID
  分开写入 `speech-playback.v1`，旧记录缺少 `recentMimo` 时按空列表读取。
- [流式朗读引擎](../lib/data/speech/flow_speech_engine.dart)通过 `tts_flow_dart` 的 `TtsFlow`
  驱动合成，用 `tts_flow_flutter` 的 `StreamAudioOutput` 边接收边播放，音频无需写入临时文件。
  合成成功且收到设备播放完成回执后才推进原文位置。停止会取消合成与播放。网络或播放失败保留当前段，
  用户可重试或切回系统语音。线上错误提示不展示服务端异常原文。
- [Edge 适配器](../lib/data/speech/edge_speech_engine.dart)在授权后用 `dart_edge_tts` 查询语音列表，
  按完整 MP3 帧交付音频，保留最后一帧等待正常结束。请求编号不符、帧不完整、缺失结束事件
  或单段超过 4 MiB 均按失败处理。
- MiMo 使用 `tts_flow_mimo` 的 `MimoTtsEngine`，按 24 kHz 单声道 PCM16 播放。
  缺失 `[DONE]` 或没有音频时按失败处理。当前模型不支持调速，面板隐藏语速控件。
  [MiMo 密钥](../lib/data/speech/secure_mimo_api_key_store.dart)仅存本机安全存储，保存密钥不会授权朗读。
  停止时释放持有密钥的会话。更换或删除密钥前先退出当前 MiMo 会话，下次启用时重新读取。
- 播放会话独立于阅读页，按需加载搜索正文或当前章，结束后关闭会话。传输命令
  使用代次取消，迟到的章节和语音结果不推进新队列。系统停止等待原生取消信号，
  三秒内未确认时显示失败并保留当前段，避免旧回调接管下一次朗读。
- `flutter_tts` 使用已安装的系统语音，Android 排除声明需要网络的语音。Android、
  iOS、macOS 接入 `audio_service` 的播放、暂停、前后段与结束控制，Windows 提供
  应用内控制，Linux 显示系统朗读不可用。Android/iOS 使用语音音频焦点，来电、
  其他音频中断和耳机拔出后暂停，用户主动继续。Android 暂停期间保留前台服务，
  点击结束释放服务。iOS 开启后台音频模式，插件通过 CocoaPods 与既有 SPM 共存。
- 全局播放条支持离开阅读页后的续播和结束。正文复用范围投影绘制临时蓝色高亮，
  同一段复用批注列表以保留翻页快照。可关闭自动跟随，双书模式仅定位当前操作
  窗格。自动朗读和定位不注入用户活动，阅读统计沿用已确认的闲置规则。

- [iPhone12复杂PDF双页反向跨组](validation/pdf-complex-double-horizontal-reverse-ios-physical-20261202.json)固定第8页终点1121，
  一次左边缘停留存第3–8页23053 UTF-16精确引文，3022→3026批注/面积页4及4⁄9/
  8项偏好保持，横向偏移不恢复。图表空白处放大镜与最终文字端点分别判定，保存后
  按规范范围/revision/UTF-16切片独立核对；不冒称独立解析算法或性能结论。
- [iPhone12复杂PDF双页横向跨组](validation/pdf-complex-double-horizontal-ios-physical-20261202.json)固定起点169，
  一次右边缘停留存七页30906 UTF-16精确引文，2995→3010批注/面积页6及2⁄3/8项偏好
  保持；横向偏移不恢复。空白页脚422,360先核当前原生文字矩形，再显工具栏，不能
  把该守卫当原始命中轨迹；本轮仅PDF阅读，不扩大为性能/完整无障碍。
- [iPhone12 PDF双页横向反向跨组](validation/pdf-double-horizontal-reverse-ios-physical-20261202.json)固定第四页终点15，
  一次左边缘停留保存四页574字符精确引文；2978→2984批注/面积平局页3及75%/8项偏好
  保持，横向偏移不恢复。底部导航栏y298..370内的空白不是正文点击区，初次未导航
  保留，原生下一页按钮后仅接续未发送选区输入；不以活动起点1代替平局保留的页3。
- [iPhone12 PDF双页横向跨组手柄](validation/pdf-double-horizontal-ios-physical-20261202.json)固定起点9保存四页595字符精确引文，
  2950→2958批注/面积页2及50%/8项PDF偏好保持；仅页号持久化，横向偏移和RGB不保持。
  844×390适合页面初始多见第3页：实现和既有回归要求双页组仅隔普通间距连续排列，
  高度适配下可容纳三页；本轮不新增固定两页裁切，也不扩大为所有双页样本通过。
  单书PDF设置面板无独立开关时写全局键，本轮只改隔离包并经UI恢复默认有效值/原方向；
  不宣称全局键字节恢复或PDF RTL通过。
- [iPhone12复杂PDF反向起始手柄](validation/pdf-complex-reverse-ios-physical-20261202.json)固定第四页终点1821，
  一次顶部停留保存四页16787 UTF-16精确批注，2926→2932完整批注/页1及1⁄9保持。
  规范序列由宿主同版pdfrx独立进程核对，原始pdfplumber将ResidualNetwork.连为一词，
  不预设空格分词与规范范围相同；页内偏移未持久化，冷重开正文RGB不同保留。
- [iPhone12复杂双栏PDF手柄跨页](validation/pdf-complex-crosspage-ios-physical-20261202.json)用公开ResNet正式Release，
  固定起点169保存四页19460 UTF-16单条精确批注，菜单保持页4；规范源为宿主同版
  pdfrx独立进程，不冒称算法独立。收尾误选右侧翻页到5后，2913→2916完整批注/
  实际页5及正文RGB保持。ReaderTapRegion右侧空白仍属翻页区，显示工具栏用中间区；
  原5秒几何截止失败单列，后续同PID只读稳定不追认原截止通过。
- [iPhone12 PDF顶部反向边缘滚动](validation/pdf-reverse-edge-ios-physical-20261202.json)从第4页起始手柄一次顶边停留，
  两张请求中OS图由第3/4页移至第2/3页，保存第四页固定终点15的四页554字符精确引文。
  2884→2896冷库12表与重开批注/页1/25%保持，页内偏移y49→54及正文RGB不同保留。
  WDA duration导航误长按与相对命令清理守卫失败单列，不修改产品或重复输入转绿。
- [iPhone12 PDF底边停留自动滚动](validation/pdf-edge-scroll-ios-physical-20261202.json)以一次结束手柄底边请求，
  两张请求未返回时OS图确认正文位移，保存固定起点9的四页662字符精确引文。
  2867→2871冷库12表及重开批注/页3/75%保持；PDF只保存页号，页内偏移未恢复，
  冷重开正文RGB不相同。菜单未误翻页；不扩大为反向边缘/复杂PDF/RTL或性能通过。
- [iPhone12 PDF起始手柄反向跨页](validation/pdf-start-handle-crosspage-ios-physical-20261202.json)以一次原生反向拖动
  保存[9,187)/[0,14)单条跨页批注，第二页终点14保持，193字符引文/逐页revision经
  独立源核对；2841→2849完整恢复及正文RGB保持。Page2原生节点与文字可为兄弟，
  输入定位需核页面/文本几何，不能假定语义祖先等同渲染归属。不扩大为边缘停留/RTL。
- [iPhone12 PDF手柄跨页真机](validation/pdf-end-handle-crosspage-ios-physical-20261202.json)用正式Release实际长按与结束手柄
  保存两页[9,187)/[0,22)单条批注，页revision与201字符引文经独立源核对；新PID
  完整批注/位置及正文RGB保持。仅正向可见跨页，不替代反向/边缘停留/复杂PDF。

## 阅读书签

- 书签保存独立 ID、出版物、用户名称、格式专属 locator 与创建时间。文字范围、
  漫画内容指纹和 PDF 页码均复用进度编解码，重命名只更新名称。
- schema 8 显式新增 `stored_reading_bookmarks` 表，schema 1–7 沿原有迁移链升级，
  保留既有书库、资产、集合和阅读进度。删除出版物时在同一事务中清理其书签。
- 读写通过 `ReadingBookmarkRepository` 与可替换 Provider 装配。写入失败保留
  命名对话框和待保存位置，删除失败保留列表项；打开列表本身不改写阅读进度。
- 文字书签以当前成功报告的正文位置创建，并按章节身份恢复。显式跳转附带请求
  序号，保证同章内再次选择相同 locator 仍会执行定位。漫画复用内容匹配恢复，
  目标无法唯一找回时保留当前位置和书签；PDF 使用独立页码跳转。

## 文字高亮与笔记

- TXT/EPUB 批注保存非空版本化文本范围、原文引用、颜色、笔记与创建/更新时间。
  schema 9 通过显式迁移新增独立表，保留书库、进度和书签；删除书籍时事务内
  清理批注。重复保存同一 ID 可重试，更新不得改变出版物、引用或原始范围。
- 选文使用 Flutter 选择容器提供的 UTF-16 偏移，排除显示用章节标题。完整渲染
  正文必须对应规范正文，所选文本也需一致；反向选择会归一化，无法映射时提示
  并保留位置。重复文本按实际选择偏移定位。
- 高亮按稳定范围投影为当前段落的字符矩形，支持重排、字号变化、分页/滚动和
  纸张快照。内容修订失效后保留原文与笔记，跳过失效高亮绘制，列表仍可编辑和
  删除。正文跳转复用既有定位失效提示，继续阅读前保护旧进度。
- 直接高亮默认为黄色，可在批注面板改为黄、绿、蓝、粉四色并编辑多行笔记。
  写入失败保留草稿与颜色，直接高亮提供重试；删除失败保留列表记录。
- 阅读操作在窄于 600 的窗口收拢到带标签的菜单，保持单行工具栏、窗口操作和
  全幅正文视口。文字选择或链接消费指针时同时取消待处理单击，避免误翻页。
- PDF 批注使用 `PdfPageLocator.textRanges`，`pdf-text-range` 保存逐页 UTF-16 半开
  区间、文本层 SHA-256 修订与版本。跨页选择保存为同一条批注，各页范围按页码递增。
  `pdfrx.loadStructuredText` 同时用于选择、矩形投影和原文跳转，避免混用原始文本偏移。
  页内文本改变、页码或字符矩形失效时跳过高亮，跳转前校验全部选区并保留当前位置。
  原文、颜色与笔记仍可管理、导出和备份。旧 `pdf-page` 页码进度与书签继续兼容，
  复用既有 locator 字段，不为该范围扩展新增数据库 schema。
- PDF独立手柄靠近视口边缘时，通过pdfrx公开回调与控制器持续滚动；按抓取偏移
  投影移动端并保持固定端。异步取字后重新核对最新指针，松手、取消、第二指针、
  离开页面和后台生命周期均停止，迟到结果不得覆盖新会话。菜单点击在按下时读取
  真实选区并消费区域单击，避免保存清除选区后延迟触发上一页。
  [iPad原生对照与恢复](validation/pdf-edge-scroll-and-menu-ipad-native-20261128.json)
  已补垂直结束手柄停留及普通第二页高亮；
  [Android与两端菜单跟进](validation/pdf-edge-scroll-and-menu-android-native-20261128.json)
  再补Android实际4019ms边缘停留与离线恢复。跨视口菜单锚点越界时优先使用可见端
  字符矩形，两端都不可见则使用视口中部，正常锚点保持；复制权限与平台默认操作保留。
  菜单内部通过显式子节点语义边界保证跨栏手柄结束后平台仍能获得按钮；最外层Align
  保持不变，因为pdfrx按顶层控件判断是否执行额外定位。
  [Android复杂PDF双向跨栏对照](validation/pdf-column-drag-android-native-20261128.json)
  已核对独立起止手柄的[169,3651)／[176,3651)、固定端、规范引文、四个原生菜单节点
  和三条完整记录离线恢复；首次未保存组及外层边界失败候选保留。
  [iPad同修复双向跨栏](validation/pdf-column-drag-ipad-native-20261128.json)也通过两次
  独立[169,3651)、固定端、八个完整原生菜单节点和离线两条完整记录恢复；未运行旧
  iPad包，不追认其失败。复杂PDF跨页拖动和实际VoiceOver／TalkBack完整流程仍待验。
  [Android反向边缘](validation/pdf-reverse-edge-android-native-20261128.json)另补起始手柄
  固定终点与同指针停留期滚动、两条完整批注离线恢复；
  [Android横向边缘](validation/pdf-horizontal-edge-android-native-20261128.json)再补两侧
  独立手柄停留、固定端与离线偏好恢复。
  [短位移独立复现](validation/pdf-short-handle-system-cancel-android-native-20261128.json)
  已确认系统返回区抢占后通过平台PointerCancel结束拖动，边缘时钟正确停止并保留范围；
  避开本机78px系统区域且仍在手柄内的起点通过。历史原组缺事件路由，保留原失败，
  不追认其事件链。
  [iPad方向补验](validation/pdf-edge-directions-ipad-native-20261128.json)另补顶部反向与
  横向两侧停留、固定端、精确引文及三条完整记录／横向偏好离线恢复；六张停留画面
  联合证明活动指针期间正文移动。
  [Android双页横向跨组](validation/pdf-double-horizontal-android-native-20261128.json)再补
  四页独立身份样本的两侧停留、固定端和单条四页范围；页码2／双页横向偏好及两条
  完整记录离线恢复。PDF进度仍只保存页码，重开按该页适配双页组，本轮RGB水平对齐
  不相同，不算精确视口恢复。
  [iPad同样本双页横向](validation/pdf-double-horizontal-ipad-native-20261128.json)也通过
  两侧独立手柄、四页精确引文、八个原生菜单按钮及双批注／双页横向偏好／页码2离线
  恢复。请求中两次图证明同坐标move期间正文移动，不声明精确原生停留毫秒。
  本轮独立PNG/RGB相同，原生树水平边界仍有2pt偏差，原因未定位；两类证据分别保留，
  不将本轮结果覆盖Android差异。复杂PDF跨页、RTL、真机与完整无障碍流程仍待验。
- [Android公开复杂PDF跨页](validation/pdf-complex-crosspage-android-native-20261129.json)补齐
  结束手柄下缘同指针4009ms至四页，实际保存单条18501 UTF-16范围/引文及逐页revision；
  固定起点169保持。离线新进程完整行及页码3定位恢复；RGB视口不同单列，
  不以页码恢复证明精确视口。
  [Android独立反向起始手柄](validation/pdf-complex-reverse-android-native-20261129.json)补齐
  第4页Residual末端1821固定、上缘4009ms实际跨至第1页，单条四页13344 UTF-16
  引文/范围精确，离线完整记录及页码2恢复；RGB视口不同单列。iPad/RTL/真机及
  完整无障碍仍待补。
  [iPad复杂PDF双向跨页](validation/pdf-complex-crosspage-ipad-native-20261129.json)再补
  独立结束/起始手柄的两页8955/7293 UTF-16精确范围及固定起点169/终点3089；
  同坐标move期间四幅图显示正文移动。离线完整双批注/页码1/默认偏好及文件保持，
  本组独立正文RGB相同；不覆盖Android差异。RTL/复杂双页横向、真机及完整无障碍另验。
- PDF 复用批注列表、四色编辑、笔记、筛选及导出。仅在文本允许复制时提供创建入口，
  图像页沿用已有阅读能力。仿真翻页工具栏提供“选择文本/结束选文”，选文期间暂停
  卷曲拖动，保留 PDF 选区、缩放和滚动。批注存入书库数据库。
- PDF显式跳页按最新导航请求保留待完成目标。键盘收起触发视口变化时沿用该目标，
  不能用动画途中的可见页重新适配；旧请求完成或失败不得清理后发目标。
  [Android公开九页双栏PDF验收](validation/pdf-complex-android-native-20261128.json)
  已核对单词范围、九页全选规范引文及离线完整批注恢复，并通过实际IME跳9和冷恢复。
  文本层控制值／隐藏页码仍保留，规范引文匹配不等于阅读顺序与去连字符语义已完善；
  全选不代替复杂PDF手柄跨栏／跨页，其他平台该键盘路径继续补验。
  [iPad同公开样本](validation/pdf-complex-ipad-native-20261128.json)也通过相同单词和九页
  规范引文、原生输入9／newline提交与120pt视口恢复、离线完整批注和第9页恢复。
  本轮普通软键盘节点／按键画面缺失，该部分仍未验，不以原生输入成功替代视觉证据。

## 批注筛选与导出

- 单书批注列表按颜色和仅有笔记组合筛选，导出复用同一筛选值并重新加载持久化
  数据，避免把尚未保存的编辑草稿导出。空结果可导出有效的空列表。
- JSON 导出版本为 1，包含出版物 ID、书名、作者、格式，以及每条批注的 ID、
  原文、笔记、颜色、UTC 时间和 `ReadingLocatorCodec` 类型与值。Markdown 包含
  相同阅读内容及定位 JSON，原文和笔记转义并保护代码围栏。
- 导出经可替换 `AnnotationExportWriter` 使用系统保存入口写入 UTF-8 bytes。
  取消保持面板数据且不提示成功；失败与重试置于面板内，避免被模态遮罩阻挡。
- macOS Debug/Profile 与 Release 开启用户选中文件读写沙盒权限，以支持
  `file_picker` 系统保存面板。写入范围由用户选择目标文件确定。

## 阅读字体

- TXT/EPUB 全局阅读偏好保存正文及缺字后备字体 ID，默认继承可用的出版物字体，
  TXT 使用系统默认字体。平台衬线与等宽选项映射到常见系统字体，缺失字形
  继续使用 Flutter 系统后备机制。
- 本地 TTF/OTF 经系统文件选择后复制到应用支持目录，单文件上限 40 MiB。
  校验 sfnt 表目录、必要字形表与边界，由 `FontLoader` 注册；内容 SHA-256
  同时作为托管目录 ID 和运行时字体族名的一部分，原文件移动后仍可读取。
- 字体与名称先写临时目录再发布，重复内容去重。重新导入支持修复托管文件；
  加载时核对内容指纹，不可用记录保留身份，设置面板提示并使用系统后备。
  字体加载与文件访问通过可替换的 `ReaderFontRepository` 装配。
- 独立 CJK 设置当前采用缺字后备字体，正文已有字形优先显示。字体变化参与正文
  样式与分页缓存身份，沿用稳定范围保持位置，正文修订和批注坐标版本保持为 1。

- [iPhone12字体真机](validation/reader-font-ios-physical-20261202.json)通过坏TTF拒绝、Georgia本书选择、
  中文/三emoji缺字降级与新PID精确正文恢复；宿主CoreText同一CGFont查询缺字，
  不把字体自身glyph0与系统后备实际呈现混为一项。自有font.bin损坏后保留ID/偏好/
  定位并提示降级，同内容正式重导原子修复同一SHA目录，再次冷恢复通过；单文件覆盖
  先在自有canary验证，不用目录清空。即时磁盘旧值及量具前置失败保留，非完整字库/
  VoiceOver验收；最终UI清除本书覆盖，字体导入资产随独立包卸载清理。

## 排版与单书偏好

[iPhone真实VoiceOver首轮](validation/reader-voiceover-ios-physical-20261202.json)使用
iOS27+的XCUIVoiceOverService自动化接口，取得系统正文/焦点utterance，产品没有
新增该框架依赖。完整单页正文以合并节点可读，字号18pt/29%可调项能双向聚焦；
自动上扫却只观察到焦点变为行高/字号18，不能由可调提示推导实际增减已通过。
人工窗口没有观测值变化也不能推断用户未操作；当前VoiceOver已还原关闭，增减
及完整无障碍仍待验，旧原生空树失败不由这组新成功撤销。独立包保留供人工接续，
应用/驱动已停，新手势须重新准备实际焦点与操作窗口。

- 共用阅读设置容器保留显式子节点语义边界。完整 PDF 控件组合在 iOS 原生查询中
  曾只剩应用根节点，而 Flutter 语义树仍包含控件；普通容器边界不足以恢复，
  `container: true` 与 `explicitChildNodes: true` 共同保持原生可访问节点。
  边界不改变布局、偏好值与保存路径；实际 VoiceOver 与其他平台仍按各自范围验收。
- 共用阅读设置面板的内容横向留白取 24dp 与对应侧系统手势 inset 的较大值，
  避免零边距滑块的端点进入 Android 边缘返回区；手机、平板居中弹层与桌面侧栏
  沿用既有断点。[Android 原生复验](validation/reader-text-sliders-android-native-20261127.json)
  覆盖八项文字滑块、两端起拖与新进程恢复；三种受控窗口另有视觉证据。
- 文字滑块拖动时只维护本地预览，松手提交最终值；异步保存期间禁止重复提交，
  保存失败恢复原值及原作用域。业务规则由延迟仓储回归覆盖，系统返回抢占另以
  原生手势验证，不由 Widget 手势成功推断系统行为。
- iOS 的八项文字排版滑块使用 `Slider.adaptive` 的 Cupertino 分支，避开离散
  Material 值指示层的原生语义生命周期问题；其他平台继续使用 Material。
  Cupertino 的语义增减不会调用 `onChangeEnd`，父语义动作按离散步长直接提交一次；
  合并格式化数值标签保留 `pt/px`，禁用时不暴露增减动作。
  [iPhone12 Release验收](validation/reader-slider-native-semantics-fixed-ios-physical-20261201.json)
  覆盖滚动后8个Adjustable、重复关闭与双PID恢复；完整VoiceOver仍未验证。
  [iPad模拟器补验](validation/reader-slider-native-semantics-fixed-ipad-20261201.json)另覆盖横竖屏、
  八项连续触摸、单书覆盖清除和新PID完整偏好/位置恢复；不代替真实平板或读屏验收。
- [macOS原生补验](validation/reader-text-sliders-macos-native-20261130.json)补齐单TXT的
  八项OS鼠标拖动、单书作用域及新进程设置恢复；规范范围/其余位置字段与正文RGB
  保持。首行缩进WidgetSpan不进入规范文本，重建后character辅助提示0→1，完整JSON
  不算精确保持；这与规范范围相同分别记录。仅800×600窗口取样，非全尺寸/格式验收。
- TXT/EPUB 支持段距、0–4 字首行缩进、默认/起始/两端/居中对齐、字距和上下
  边距。默认对齐继承原呈现规则，零段距保留原段落呈现；字体、字号、行高与
  主题继续沿用共享阅读偏好。
- “仅为本书设置”保存当前完整偏好快照，后续全局修改继续作用于继承书籍。
  关闭该选项清除本书快照，并立即恢复最新全局默认值。保存与清除失败保留原
  面板值和作用域，在面板内显示错误以供重试。
- 全局偏好写入 `text-reading-preferences.v1`，本书快照写入
  `text-book-preferences.<publicationId>`，每次保存使用单个 JSON 值，避免多个
  偏好键的部分更新。首次保存前继续读取旧的全局独立键，既有书库无需 schema
  迁移。未知数据版本或损坏 JSON 显示加载错误，原始偏好保留。
- 首行缩进使用不可选的行内占位，宽度跟随字号与文本缩放，在两端对齐时仍有
  可见宽度。TXT 按原换行分段，EPUB 仅为正文 `p` 加入派生占位，原始正文与
  `TextRange` 版本、修订保持不变。排版与字体样式参与分页及纸张快照缓存身份。
- Flutter 选择片段以段落内偏移报告端点，前序片段长度只累计可选择文字。
  `FlowTextIndex` 按实际段落和占位边界转换两套坐标，再校验完整规范正文与
  所选原文，多个候选无法唯一确定时拒绝创建批注。真实鼠标选词回归覆盖带
  缩进的重复文字，升级 Flutter 时继续执行该用例。

## EPUB 样式与嵌入字体

- 包内 CSS 导入、相对资源、字体族映射和失败降级由 `EpubStyleResolver` 在
  EPUB 工作 isolate 处理，沿用规范包内路径查询。样式保持文档级联顺序，
  循环、缺失、损坏及远程资源按[呈现配置 v7](epub-rendering-profile.md)降级。
- `FlowChapter.embeddedFonts` 携带已校验的字体族和变体字节，主 isolate 在
  章节返回前注册。会话按内容族名共用字体对象和字节，避免章节缓存重复持有
  完整字体副本。用户导入字体和 EPUB 字体共用运行时加载及 sfnt 校验。
- 正文中的样式节点归入 head，搜索与链接解析使用同一规范正文，搜索流程
  不加载字体或图像。CSS 资源和字体改变布局，稳定范围继续通过正文修订验证。
- 当前字体引擎注册驻留至进程结束，CSS 背景/列表图像及高级字体选择语义的
  支持范围见呈现配置。实际原始 EPUB 与持久化书库数据保持独立生命周期。

## 选文查询接入边界

后续查词、百科与翻译复用 `FlowTextSelection` 的选文菜单、`FlowTextIndex` 的范围
解析和原文提取，以及版本化 `TextRange`。2026-11-13 用户确认实现方式另行讨论，
当前在路线图保留该项，继续推进备份与恢复。

## Local diagnostics

- The app records structured local diagnostics in the application-support
  `fbooks/logs` directory. Logs rotate at 10 MB and retain the active file plus
  three historical files.
- Debug builds also write colourized records to the development console. The
  user chooses the minimum level retained locally; the default is `INFO` and
  the available levels are `DEBUG`, `INFO`, `WARNING`, and `ERROR`.
- Diagnostics must never include book content or titles, local absolute paths,
  OPDS credentials, authorization headers, or complete remote URLs. Prefer
  format, operation outcome, counts, and HTTP status over user data.
- Logs are local support artifacts only. Sending them off-device needs an
  explicit product, privacy, and consent decision.

## Reflowable reading

2026-11-20 新增[离线转换与派生产物核心](flow-conversion-artifacts.md)：领域端口
定义转换键、语义／锚点／脚注快照和产物仓储；data 层负责有界 EPUB 解析、
内部树编码、来源摘要、版本隔离与原子发布，application 的缓存阅读会话只
消费领域数据。两个转换 Provider 可替换，正式 EPUB 会话已接入首次打开的
懒转换与兼容预检；导入继续以保存原件为成功边界。
缓存不是 primary asset，不改写出版物、进度或批注。[A5 兼容预检](flow-reading-compatibility.md)
通过显式旧章节前缀追溯、全文及锚点比较证明兼容后，生成内存旧身份视图；
持久化记录保持原样，无法证明的记录整批拒绝映射。[A6 正式接线](flow-conversion-reading.md)
在通过全文、锚点和存量记录预检后使用语义树；失败保留旧会话与兼容原因。
配音书保留旧音频委托，普通书释放预检 worker；搜索不注册字体，正文按需注册并回退。

TXT, EPUB and future reflowable formats should converge on the bounded
[flow reading core](flow-reading-core.md). Format adapters own parsing,
sanitization and format-specific locator mapping; the shared Flutter renderer
only consumes the controlled flow-document model. Page-based formats such as
comics and PDF remain outside this core.

`FlowChapter.blocks` 提供原生语义块入口，覆盖标题、段落、引用、预格式化文字、
列表、图片、文本表格与分隔线。适配器通过 `flowBlocksText` 保持规范正文与渲染
顺序一致，现有范围映射负责选择与重排。行内样式和章节/锚点链接使用领域字段，
字体、资源与输入清洗归属格式适配器。详细字段、图片尺寸与当前格式迁移范围见
[流式核心](flow-reading-core.md)。

MOBI/KF7/KF8 与 FB2 通过独立数据适配器进入同一语义块核心，支持本地导入、修复、
OPDS、搜索、书签、批注、统计与备份。格式分别存为 `mobi`、`fb2`，稳定章节键保留
包内路径或原始 section ID。MOBI 的 DRM 和声明固定版式内容在导入检查时拒绝。
FB2 通过严格 XML 编码和单书 ZIP 校验，共用后台会话与脚注解析。首次解析的整书内存边界、
固定解析器版本及依赖兼容措施见[流式核心](flow-reading-core.md)。

Markdown 与受限 HTML 使用文件夹加入口选择器，`LocalPublicationCandidate.resourceRoot`
由可替换的 `LocalDocumentFolderPicker` 提供。`LocalPublicationAssetWriter` 在 data 层
生成自包含文档包，复用托管文件和备份。application 只编排资产写入与持久化，
包内文档、CSS、字体和图片的解析归属独立适配器。格式契约见[流式核心](flow-reading-core.md)。

KF8 整书原版阅读复用标准会话固定的原件和后台 isolate，早期[单章真机记录](validation/kf8-original-preview-20261223.md)仅覆盖当时的预览入口。
按解析结果开放入口，校验原件 SHA-256 和章节键。[资源会话](../lib/data/reader/local_kf8_preview.dart)只向当前章提供清洗后的正文及获准的本地资源，关闭或取消后释放。URL 不直接映射磁盘路径。
[位置转换](../lib/application/reader/kf8_preview.dart)保留标准阅读的来源键和正文修订，整章比对时处理首标题、列表标记和空白。
定位须经宿主确认和回读，视口尺寸与首字须稳定。显式跳转或实际滚动后按可双向映射的首字接续。纯图章或校验失败保留原进度。本地 HTML 仍只用标准阅读。

iOS 目录与入口使用 `fbooks/document_folder` 的原位系统选择器，保留两次选择的原始
URL；不使用会将入口复制到临时目录的文件导入模式。原生持有 security-scoped
访问权，并以一次性 token 交给 `LocalPublicationCandidate.access`。导入、重复检测、
修复、共享内容校验失败和页面退出均释放访问权；取消或边界校验失败在选择端释放。
桌面平台继续使用原有文件夹选择器。托管包仍只复制实际引用的章节与资源。
2026-11-18 River 真机系统面板已验证 Markdown/HTML 与关联章节、图片、CSS，删除
来源目录后新进程七本书均可读。实际托管包排除无关文件，连续目录取消和重试通过。
2026-11-18 iPhone 17 模拟器另通过目录/入口两阶段取消、实际目录导入、缺失文档
修复和删除源目录后的冷启动。第三方文件提供方仍待专项。

Android 使用 `AndroidDocumentFolderPicker` 与原生 `DocumentFolderBridge`，通过
SAF 两阶段选择目录和入口。不能把插件复制的入口缓存与原目录拼接。原生验证
同一 authority、目录文档身份前缀、相对路径及扩展名；无法证明目录归属的提供方
明确拒绝。以进程内 token 持有临时授权，逐段查询子文档并按引用读取字节，复用
`createLocalDocumentBundle` 的章节、图片、CSS、字体解析；不复制整目录，也不请求
广泛存储权限或持久化目录授权。打包完成即释放 token，取消/失败清理临时文件，
托管导入/重复/修复结束后经 `LocalPublicationCandidate.access` 删除临时包。
2026-11-18 API 36 模拟器实际目录与入口选择通过；实际托管包包含 Markdown、链接
HTML、SVG 和 CSS，排除未引用文件。两阶段取消、错误格式拒绝、缺失资产修复及
源目录删除后的新进程阅读通过。第三方云盘/其他文档身份规则的提供方继续延期。



## 统一书源与搜索

- [远程漫画样本前置](validation/remote-comic-live-prerequisite-20261202.json)中，真实
  copy_manga搜索成功而两本准确作品详情均HTTP500/PLUGIN_SOURCE_ERROR；前置失败
  阻止后续章节/图片/双书输入，不从搜索结果推导在线阅读或跨章已验。错误确认到
  Mansou插件边界，具体上游根因未知；只读请求的健康观测可变化，源配置保持。

- `DriftLibrarySourceRepository.save` 在单条 SQLite upsert 中创建或更新书源，冲突更新
  只写配置字段，保留首次 `created_at`。书籍仓储在原保存事务中复用此入口，导入、
  重复保存和编辑书源均不刷新来源创建时间；不改 schema，也不推测修复历史时间。

- 主导航提供书库、书单、浏览、搜索与设置。书源按用户配置的实例组织，
  经设置统一管理，浏览页保留管理快捷入口。浏览页列出可浏览的书目和网络文件夹，
  Mansou通过全局搜索的范围选择既有内部源；内部源仍保留在服务器下。
- 搜索按来源独立维护结果、分页与失败状态。本地立即返回，OPDS 从目录发现
  搜索能力，Mansou 小说按 NDJSON 逐源返回；取消后忽略迟到结果。
  [真实Mansou平板在线验收](validation/mansou-online-ipad-native-20261203.json)验证实际
  单内部源勾选/中文软键盘、1654章目录与969/936字原生正文；新PID12表/偏好及第二章
  完整定位、固定正文区域sRGB保持。首屏目标不可见和即时旧进度观察均保留，未重发查询
  或补写数据；320小说源核心及既有任务保持。限免认证模拟器，非真实平板或离线验收。
- 搜索结果与书库出版物具有独立生命周期。只有加入书库或获取文件才持久化
  出版物，凭据仍存安全存储。作品身份包含服务器、内部源与远程作品标识。
- 远程章节通过阅读会话适配现有阅读器。阅读位置保存章节身份与章内锚点，
  保留旧本地 locator 的编解码。离线下载沿用受管文件与失败清理流程。
- OPDS 1 使用 OpenSearch 描述，OPDS 2 使用 `query` URI 模板发现搜索能力。
  缺少搜索能力的目录提供浏览入口。
  搜索命中也可以是导航目录：`CatalogSearchGroup.navigation` 经适配器和注册表保留，
  结果页按href去重、分页失败保留已有目录；点击以原来源ID和占位endpoint进入既有
  OPDS浏览页，不自动展开目录或创建书籍。目录不推断漫画/书籍格式，获取仍受支持格式
  限制。[真实iPad搜索与冷续读](validation/opds-navigation-search-ipad-native-20261203.json)
  确认Kavita返回subsection时不再误报空结果，受保护目录可继续打开；31直接/64模块、
  分析与全量5469项通过。修复前下载/冷正文与修复后搜索增量分别留证，非真机矩阵。
  [iPhone真机搜索补验](validation/opds-navigation-ios-physical-followup-20261203.json)另确认一次
  配置/目录型查询/导航目录与详情，冷进程无需重录凭据加载目录，12表计数保持；未重复
  下载。完整URL/密钥不落库，端点主机名按设计保存；原驱动初始化失败单独保留。
- OPDS 1 的分类可以位于 Atom `entry` 中：无获取链接时，将指向 Atom feed 的链接
  或显式 `subsection`／`navigation` 链接作为导航，使用条目标题。获取条目仍保留为
  书籍，`type=entry` 的完整元数据链接不当作目录；空目标不生成导航。
- 目录详情识别书库记录时，除稳定作品身份外，也按同一书源的获取 URL 匹配已有
  资产，兼容直接 OPDS 获取记录；下载完成后随书库流更新状态与入口，不修改历史身份。
- OPDS 下载取消通知随单次请求进入 HTTP abort，包括等待响应头和停滞正文；中止
  映射为领域取消，不关闭共用客户端。文件完成后、出版物提交前再次复核，取消清理
  本轮副本；进入仓储保存后沿用既有提交边界，已提交结果不因迟到取消回滚。
- Mansou 在线漫画按章节加载图片清单与图片，小说按章加载正文；会话缓存有界，
  关闭阅读器会释放会话并取消请求。服务器任务身份随作品保存，详情页可以恢复
  状态并执行暂停、继续与取消。小说默认获取 EPUB，原有 TXT 导入入口继续可用。
  已取消为服务端终态，不显示继续按钮；重新获取使用既有服务器下载入口创建新任务，
  保留同一书库作品身份。[真实小说契约](validation/mansou-server-task-cancellation-20261129.json)
  验证运行中取消/上游断开、取消后resume无效及不同新ID的两章成品，404与原任务保持
  另核；共享UI三尺寸红绿回归覆盖终态操作。
- [Android系统断网续读](validation/mansou-offline-android-system-network-20261203.json)
  以正式main/独立API36空库验证真实Mansou任务导入后本地阅读：Wi-Fi/数据关闭、飞行
  模式开启且无默认网络，新PID从73%书卡恢复完整text-range index1/start391/end391。
  12表冷启动保持，重开正文1988字语义/原分辨率裁剪/偏好和10251字节EPUB摘要精确；
  仅新增正常阅读会话。网络、自有包/AVD已还原清理，原服务器任务保持；此为手机尺寸
  模拟器原生契约，真机/平板和新任务取消不由此通过。无产品改动，不重复全量基线。
- Mansou漫画导出兼容同步200与异步202；202只表示已排队，客户端核对准确任务及
  唯一CBZ成品状态，pending/preparing每500ms只读轮询该任务，ready后才读取文件。
  准备POST只提交一次，整个准备保留五分钟上限；超时/取消中止本地等待和在途请求，
  不因此取消远端下载任务。准备失败/非法状态/异任务元数据或HTTP错误立即结束，
  不重试401或提前GET成品。[同镜像真实契约](validation/mansou-async-cbz-export-20261204.json)
  覆盖202→状态200→文件200和404，真实ZIP CRC/两页SHA一致，23直接及全量5475通过。
  老任务即便显示completed也可能缺少服务端章节计划；不扫描文件猜补、不擅自修改
  原任务，缺计划与客户端异步准备是独立边界。
- 下载任务记录目录身份快照。CBZ 章节文件夹与 EPUB 章节通过该快照映射到在线
  locator，格式变更不改变远程作品身份。无法唯一匹配的文件夹不推断章节 ID。

## 书源适配器注册与能力边界

- `SourceCatalogAdapter` 沿用现有 `SourceCatalog` 契约并声明搜索、内部源、详情、
  漫画页、文本与服务端下载能力。`SourceCatalogRegistry` 按 `LibrarySourceKind`
  分发；缺失注册或未声明操作在外部 I/O 前明确失败，不回退到 OPDS 或 Mansou。
- `sourceCatalogAdaptersProvider` 是可替换的注册入口，默认装配本地、OPDS、Mansou
  与 Audiobookshelf。OPDS 的模板发现及跨源凭据规则移入独立适配器；ABS 复用
  已有客户端；Mansou 保留现有内部源、流式搜索和任务接口。四类服务沿用各自配置
  与安全存储，不改数据库、来源身份或导入记录，当前 schema 仍为 14。
- `LocalLibraryCatalog` 只查询指定本地来源，按有效书名及作者检索，保留缺失文件的
  元数据；详情重新读取最新记录，删除后明确失败。全局搜索现有本地结果展示继续
  使用书库订阅，本地适配器供统一目录端口调用，不重复写入书籍。
- 注册表传递原取消对象，I/O 前及结果返回后检查取消，拒绝迟到的搜索和详情。
  搜索分组与书籍必须保持输入的来源 ID、类型与端点；没有阅读后端的旧目录漫画
  不重新进入目录结果或详情。错误和重试状态仍由现有调用页面处理。
- 2026-11-19 注册、未支持操作、失败重试、取消、来源边界及真实 Provider/SQLite
  验证通过；OPDS Basic、Mansou Token 和 ABS Token 分别保持原命名空间与请求
  客户端，未支持操作不发请求。静态分析与全量 1303 项测试通过。本项没有 UI、
  平台宿主或数据库结构改动；不扩大既有公开服务实例及真机验收范围。
- 当前是随应用编译的内置适配器注册。统一外部插件配置协议与运行时加载仍未实现；
  后续先定义配置、权限和版本兼容边界，再扩展，不将内部目录端口视为外部插件 ABI。

## SMB 与 WebDAV 只读文件来源

`LibrarySourceKind.smb` 和 `LibrarySourceKind.webdav` 按名称持久化，沿用现有 schema。文件目录通过
[RemoteFileSources](../lib/application/remote_files/remote_file_source.dart) 浏览，不注册搜索适配器。
SMB 地址只包含模式、主机和一个共享名。两种协议在安全存储中按协议及来源 ID 分开保存账号与密码，读取时核对
绑定的完整地址；恢复备份校验规范地址，不从备份导入凭据。原生连接池只在
[数据层](../lib/data/smb/native_smb_client.dart)创建，不暴露写入接口。SMB 浏览、阅读预检和
完整下载各自在请求结束后释放连接池。在线阅读会话首次需要分段读取时建池，同一会话的并发
读取共享建连结果。分段请求失败后释放连接池，后续重试重新连接。取消或关闭会话时取消在途
读取并释放连接池。
SMB3 加密和 SMB 2.1 签名显式区分，连接失败不降级。

[下载用例](../lib/application/remote_files/remote_file_importer.dart)在私有临时目录按受支持的后缀命名，
逐段检查路径，按块写入并复核实际长度及本地内容身份。SMB 还会比较读前读后的文件属性，路径身份为
`fbooks-smb://source/<来源ID>/<共享名>/<相对路径>`，同时保留单文件 SHA-256 身份。
本地托管书籍独立于连接配置，移除配置或本地书籍不会发出远端删除请求。
下载期间可取消，进入本地提交后撤销取消入口。文件缺失时只允许与当前版本或原有内容
摘要相符的修复。平台验证、限制与依赖许可见[SMB 评估](smb-client-evaluation.md)。

### 远程 CBZ 直接阅读

- 远程文件行仍执行下载。CBZ 旁的书本按钮单独发起在线阅读，成功解析目录后将在线记录
  加入书库。无法安全分段时由用户选择完整下载。首次打开及从书库重开都需要网络。
- [远程目录页](../lib/features/remote_files/presentation/remote_file_source_page.dart)独立显示
  下载提示。刷新会取消旧目录的在线打开请求，刷新、重试或开始下载时移除旧操作。
  迟到的请求不能清除同路径新请求的状态。漫画翻页预热只在页面有有效尺寸且绘制层
  已挂载时截图，避免图片解码早于首帧绘制时访问空图层。
- WebDAV 要求强 ETag，分段 GET 发送 Range 和 If-Match，只接受 ETag、Content-Range、
  实际长度都匹配的未转码 206 响应。SMB 要求非零文件 ID，逐段核对目录、文件类型、
  大小、修改和变更时间。服务器若不能提供可靠的版本属性，应使用完整下载。
- [远程 ZIP 读取器](../lib/data/remote_files/remote_cbz.dart)通过尾部和中央目录定位条目，
  支持普通单卷 ZIP 的存储和 Deflate 图片，中央目录最多 8 MiB，单页压缩前后各限 64 MiB。
  以物理顺序的下一条目或中央目录为界，非图片条目也参与划界。整段不超过 64 MiB 且压缩
  数据以外的字节不超过 4 KiB 时，一次读取本地文件头与图片，否则先读头再按需读取数据。
  页序、文件名解码、页指纹和文档版本沿用本地 CBZ 逻辑。读取时检查范围、实际输出长度和 CRC。
- [在线会话](../lib/data/remote_files/remote_comic_reader.dart)以本地出版物和 importedSource
  保存来源 ID、路径及绑定端点、文件属性和目录摘要的版本标识。匹配现有在线记录且没有
  既有本地路径或内容冲突时，完整下载保留原书 ID、漫画定位与书签。版本变化时停止混读，
  重新浏览后可打开新版本。删除来源不会自动删除阅读记录。
- 当前可见页解码后预取下一页。每个会话最多暂存一张已校验、大小不超过 1 MiB 的预取图片，
  命中时直接取用，仍检查会话是否已取消或发现版本变化。应用临时目录中的页面缓存按来源、路径和版本隔离，
  共用 512 MiB 预算，优先淘汰最近最少使用的页面。断网后当前会话可回看缓存页，
  未缓存页恢复连接后重试。缓存可由系统回收，离线重开需要先完整下载。
- [性能探针](../tool/probe_remote_cbz_test.dart)测量首页解码、顺序翻页、跳页和缓存命中。
  [同机性能对照](validation/remote-cbz-performance-20261215.json)记录样本、测量边界和脱敏数据。

### WebDAV

[WebDAV 客户端](../lib/data/webdav/webdav_client.dart)只向用户填写的 HTTPS 目录及其子项
发送请求。填写最终目录地址，账号和密码（或应用专用密码）单独输入。使用 Basic 认证，
要求系统信任证书，不跟随重定向，不接受带凭据、查询或片段的地址。连接失败时请检查
证书信任链、目录地址和读取权限。编辑时地址固定，修改目标需另建来源。

- 每次浏览发送一次 Depth 为 1 的 PROPFIND。解析 DAV 命名空间的 207 响应，
  需要目录自身和成功的资源类型属性。只接受同源直接子项，按段解码和重新编码，
  过滤路径穿越、分隔符及不兼容的文件名。目录响应上限为 8 MiB。
- 文件需有正数长度和受支持的扩展名。完整下载的 GET 只接受 200 响应。
  目录提供强 ETag 时发送 If-Match，版本冲突需刷新目录。缺少强 ETag 时，
  长度检查不能识别服务器在列出到下载之间发生的等长替换。已有本地原件仍优先保留。
- 来源身份为 `fbooks-webdav://source/<来源ID>/<目录及相对路径>`。与 SMB 共用取消、
  重试、摘要去重及缺失修复。删除本地书籍不修改共享文件。上传、远端删除、
  双向同步和跨进程续传不在本期范围。
- [分层验收记录](validation/webdav-20261214.json)区分本机 Apache HTTPS 契约与
  模拟网络条件下的平台交互。未对具体 NAS 品牌作兼容承诺。

## 独立 WebDAV 目录的阅读进度、书签与高亮同步

[同步页面](../lib/features/webdav/presentation/epub_sync_page.dart)只在本地 EPUB、TXT、PDF 和 CBZ
详情页提供入口。远程直读需先完整下载。关闭阅读器，填写独立 HTTPS 目录、账号和密码，
选择“比较进度”或“比较书签”。本地 EPUB 和 TXT 还可选择“比较高亮”。
禁止使用站点根目录或与同源 WebDAV 文件来源存在上下级关系的目录。
该检查基于 URL，无法识别服务端别名或符号链接。

- 比较成功后可主动保存或替换[一组连接](../lib/application/webdav/progress_profile.dart)。
  地址、账号、密码和逐书自动同步授权合并为独立的安全存储记录。再次打开配置页只回填，不自动联网。
  修改已回填的地址或账号会清空密码。忘记连接清除配置及自动同步授权，保留两端进度和
  本机比较记录。读写安全存储失败时仍可手动输入，不降级到明文存储。
- [同步流程](../lib/application/webdav/epub_progress_sync.dart)核对固定原件 SHA-256，
  有活动版本时还须与版本记录一致。进度文件名为 `fbooks-<格式>-v1-<SHA-256>.json`。
  原有 EPUB 文件名、协议和基线键保持兼容。文件名可关联相同原件，应使用私有目录。
  不上传书名、本地路径、摘录、原件或 PDF 选区。
- `epub` 和 `txt` 核对章节序号、规范正文修订与起始字符偏移。章内百分比只供显示。
  [分页格式](../lib/application/webdav/page_progress.dart)从同一份临时快照取得原件摘要和页数，
  使用从 1 开始的整页页码。`pdf` 本机位置包含文本选区时停止。
  `cbz` 还须核对自然排序后的页序摘要和页指纹，包含本机文件名编码选择对排序的影响。
  旧漫画位置缺少指纹或修订时需先在阅读器重新保存位置。
- [本地存储](../lib/data/persistence/epub_progress_store.dart)以书籍 ID、目录、账号及
  原件摘要的组合哈希区分 SharedPreferences 基线，新增格式还纳入格式名，基线不随书库备份导出。两端相同时
  确认基线。相对基线只有一端变化时提供相应操作。首次位置不同或两端分别变化时
  提供两种选择。每次应用都重新打开原件、读取两端并复核预览。下载在 Drift 事务
  内复核记录和版本，再用既有仓储保存定位，最后确认基线。进度与基线分开保存，
  中断后需重新比较。偏好存储写入失败时，内存可能已缓存新值。下次比较该记录前
  先从平台重新加载。存储不可用、记录版本不兼容或旧版进度无法安全映射时停止同步。
- 本机记录类型错误或内容损坏时，普通比较在访问远端前停止，显示“重新比较并恢复”。
  手动恢复会重新读取本机记录，确认仍损坏后再核对远端。远端缺失时不创建文件。
  两端位置一致时只重建本机记录，位置不同时由用户选择保留哪一端，仅远端有位置时
  需明确选择下载。执行前重新核对进度、远端 ETag 和本机记录状态。退出或改动输入
  不会清除损坏记录。恢复沿用原有的条件写入和下载事务。
- [专用客户端](../lib/data/webdav/webdav_progress.dart)使用系统信任的 HTTPS 和 Basic
  认证，禁止重定向。握手或证书校验失败时提示检查网址、证书和设备时间，401／403
  提示核对账号、密码和目录权限。连接中断或超时提示检查网络，页面不展示原始异常。
  无需读取响应正文时，收到状态码即取消响应流，清理延迟不影响结果判断。
  进度文件限 4 KiB，书签和高亮文件各限 256 KiB，已有文件必须提供强 ETag。Apache 在刚写入时
  可能短暂返回弱标签。首次 GET 返回合法弱标签时，等待 1.1 秒后只复读一次，
  以复读的正文及强标签为准。仍为弱标签、缺少标签或文件消失时停止。
  [标签测试](../test/data/webdav/webdav_progress_test.dart)覆盖内容变化和等待期间取消。
  用户选择上传后，首次创建使用 `If-None-Match: *`，更新使用 `If-Match`。412 后须重新比较。
  上传握手失败时直接停止。上传响应丢失时只读回确认，不自动重发。若读回结果与
  写入前完全一致，保留原基线并按网络或服务错误提示。已有基线但远端文件缺失时保留本机进度，
  不自动重建。没有后台任务、远端删除或来源写入。

### 按书自动同步进度

- 默认关闭。保存连接后可在书籍详情的 WebDAV 页面开启“自动同步本书进度”。
  旧连接未记录授权时保持关闭。替换或忘记连接会撤销所有书的授权。只处理本地 EPUB、TXT、
  PDF 和 CBZ，沿用原件和定位限制。书签和高亮仍须手动合并。
- [阅读窗格](../lib/features/reader/presentation/reader_progress_gate.dart)在创建阅读器前检查本书授权。
  无授权或安全存储不可用时直接本地阅读。已开启时先比较，只有远端有进度或仅远端变化时
  才自动下载。两端无记录时等本机保存。冲突时展示双方位置，可明确选择上传本机、采用远端
  或本次仅本机阅读。检查失败或跳过时，本次关闭也不上传。
- 关闭单书或伴读窗格时等待阅读器的本机写入完成，再复核授权、连接、原件和两端进度。
  仅本机需要上传时使用条件写入并读回。仅远端变化或发生冲突时提示手动比较，
  不在退出时下载。未成功保存、原件变动或已撤销授权时停止。已到达服务器的写入无法撤回。
- 上传异步完成，不阻塞返回书库。不在切后台时联网，不注册后台任务，强制退出应用可能中断上传。
  下次打开时重新比较。参见[同步规则测试](../test/data/webdav/epub_progress_sync_test.dart)
  和[阅读器退出测试](../test/features/reader/presentation/reader_workspace_page_test.dart)。

### 手动合并书签

- [书签同步](../lib/application/webdav/bookmark_sync.dart)在同一独立目录下使用
  `fbooks-bookmarks-<格式>-v1-<SHA-256>.json`。书签和进度分别比较、确认和保存。
  书签文件只含版本、格式、原件摘要及位置集合。不会上传名称、书签 ID、创建时间、摘录或批注。
- [定位校验](../lib/application/webdav/sync_document.dart)与进度一致。按正文起点或整页位置去重。
  本机已有书签的名称和重复项全部保留。仅在本机缺少该位置时创建新书签，名称在本机
  按章节和字符偏移或页码生成。不会同步删除。仅一端删除后，下一次确认合并会从另一端补回。
- 预览分别列出本机和远端将增加的位置数。确认时重新打开原件、复核本机书签和远端强 ETag。
  远端需要新增时，按条件写入并集并读回核对。响应丢失不自动重发。
  [本机事务](../lib/data/persistence/webdav_bookmark_store.dart)在追加之前复核版本和书签，
  失败时回滚全部本机新增项。若远端已成功写入，重新比较即可继续。未知字段、版本不兼容、
  无法验证的位置或文件超限时停止，避免部分导入或截断覆盖。

### 手动合并高亮

- [高亮同步](../lib/application/webdav/highlight_sync.dart)仅支持同一原件的本地 EPUB 和 TXT。
  每本书独立使用 `fbooks-highlights-<格式>-v1-<SHA-256>.json`。除版本、格式、原件摘要外，
  仅传颜色和有序范围列表。每段记录章节序号、正文修订、起止字符偏移，支持跨章。
  不上传摘录、笔记、章节路径、批注 ID、时间或原文证明。
- 上传前核验本机每条批注的原件、定位证明与摘录。下载时逐段从本机原文重建摘录和证明，
  生成新的本机 ID，笔记留空。新增范围的规范字符数合计最多 1,048,576。
  旧证明缺失、原文不符、定位越界、远端重复范围或本机同一范围颜色不唯一时停止整次合并。
- 同范围同色去重，保留本机重复记录和各自的笔记。两端同范围异色时显示冲突数，
  用户对全部冲突统一选择本机或远端颜色。不传播删除，确认后另一端仍有的高亮会恢复，
  已删除的私人笔记无法从同步目录恢复。
- 确认时复核预览和强 ETag。需要上传时条件写入并读回验证，响应丢失不自动重发。
  [本机事务](../lib/data/persistence/webdav_highlight_store.dart)复核版本与包含笔记的本机快照，
  再统一新增或改色。并发编辑会中止本机写入，重新比较可继续。

## 声明式外部书源插件

- `LibrarySourceKind.plugin` 的连接携带已安装定义；`SourcePlugin` 严格解析 v1 JSON，
  `HttpPluginCatalog` 将新接口映射到统一目录，未使用插件时不提前创建数据库。
  配置只描述 GET、query 模板和 JSON Pointer，不执行脚本。网络按精确 origin 校验，
  所有重定向拒绝，Bearer 仅发送至连接端点同 origin。协议与首期范围见[插件说明](source-plugins.md)。
- schema 17→18 显式新增来源可空 `plugin_manifest`，现有来源与阅读数据不改写。
  连接定义随备份保留，凭据仅进安全存储，按连接／端点／完整定义摘要隔离；更新失败补偿凭据。
  恢复遇到定义冲突时保留现有连接，恢复为独立身份，不能沿用原凭据。
- `PluginSourceManager` 串行安装、更新和移除，保留连接身份并拒绝更换端点或降版本。
  `LocalPluginImporter` 通过 `TrackedDownloads` 获取托管原件；取消、传输失败及配置变化
  不发布半成品。运行时下载 URL 不写入资产表，本地书籍保留稳定作品身份及格式专属 locator。
  普通书籍保存不能把旧插件定义覆盖回来源表。
- 静态分析与全量 5964 项测试通过，隔离真实 HTTP 和 SQLite／备份契约、三尺寸组件流程通过；
  [代表原生验收](validation/source-plugins-20261214.json)覆盖手机／平板模拟器和桌面；关闭服务后的手机新进程
  本地续读、原件摘要与规范范围精确恢复。已知限制与历史失败保留，不将内置适配器注册等同于外部插件安装。

## Kavita 原件与页流

内置 Kavita 来源沿用独立原件和系列聚合模型。只有经目录与 OPDS-PS 模板验证的单
CBZ 原件才开放页流；取图使用实测不改进度的 `Reader/image`，不调用目标版本有
隐式保存风险的 OPDS 图片入口。原始含密钥模板不进入模型或持久化；认证只在
I/O 前填入，取消中止请求，页图缓存以页码为键。本地原件和本地进度优先，下载
保留同书身份；PDF／EPUB 仍使用原格式阅读器。加入在线入口在事务内重读来源与
书籍，防止晚到结果复活已移除来源。实现、兼容边界与验收见[Kavita 来源](kavita-source.md)。

## macOS 凭据与网络访问

- macOS 的 Debug/Profile 与 Release 沙盒配置都需要出站网络权限，供 OPDS、
  Mansou 和远程封面访问使用。
- 当前 macOS 宿主使用 ad-hoc 签名，书源凭据通过 `fbooks/credentials` 通道访问
  系统本地登录钥匙串，使用非同步账户匹配。读写键名沿用既有书源命名空间。
  更新通过 `SecItemUpdate` 原子执行，删除不存在的条目视为成功。
- `SecureCredentialStorage` 集中装配凭据访问，Mansou 与 OPDS 共用。其他平台
  由 `flutter_secure_storage` 提供实现。诊断只记录操作与错误码。
- OPDS 识别 Kavita `/api/opds/{key}` 和常见密钥查询参数，Basic 与 URL 认证
  以单个安全存储记录保存；旧 Basic 记录仍可读取。新建密钥来源使用随机 ID，
  数据库、目录模型、封面和获取项仅保存不含密钥的占位 URL。传输前仅同源还原，
  返回链接、错误 URI 与下载流异常先脱敏，界面显示 `••••`。普通封面保留缓存路径。
  旧密钥来源在生产数据库查询门控中迁移：安全记录先保存恢复信息，SQL 事务替换
  来源引用、封面、获取项和音轨 URL，再替换搜索偏好并清理 SQLite freelist/WAL。
  安全历史身份用于重复恢复旧备份时复用来源，保留当前配置及既有资源别名；无来源
  归属的书单封面使用唯一 UUID 命名空间。恢复期间并发查询等待，失败可在同一
  数据库对象重试；正常已完成来源不因 Keychain 暂不可用阻断离线书库。
  入口为 `opds_credential_migration.dart` 与 `source_preparation_gate.dart`，经
  `localDatabaseProvider` 装配，正式备份恢复走 `restoreWithPreparedSources`。
  未知自定义密钥位置不能自动识别。
  [Android真实密钥与断网续读](validation/opds-secure-android-system-offline-20261203.json)另在
  专属API36模拟器验证原生掩码与安全存储跨进程认证、导航型搜索、单次EPUB获取。
  正常关闭后仅关闭本AVD系统网络，服务器不可达；新进程12表/偏好与完整定位保持，
  固定正文区域sRGB精确。最终97个沙盒文件含shared_prefs无原始URL/密钥，网络设置
  已恢复、应用/专属AVD清理；限模拟器功能，不推断硬件Keystore级别或真机验收。
  [实现与受控 iPhone 验收](validation/opds-url-credentials-security-20261203.json)
  包含真实 SQLite/元数据备份扫描、下载摘要和完整 locator 冷恢复；最终两个原始
  HTTP 入口的额外防护由单测、真实契约与全量验证，未再安装真机候选。
  [旧库迁移与恢复专项](validation/opds-legacy-credentials-migration-20261203.json)补齐
  真实 SQLite/WAL、旧 ZIP 重复恢复及 iOS 模拟器 Keychain 冷恢复，最终分析与全量
  5462 项通过；模拟器 12 表冷恢复精确、安装包 208 文件匹配，iPhone12 本轮不可用，
  不将模拟器原生契约视为真机验收。
  [iPhone12原生迁移与偏好补验](validation/opds-legacy-preferences-ios-physical-followup-20261203.json)
  后续覆盖正式main Release合成旧SQL、原生Basic/URL认证及搜索范围映射；原生
  UserDefaults/CFPreferences/Security与冷进程12表、偏好文件字节和TXT保持。此前
  偏好缺失已通过无产品启动的复制前后快照定位到清空目录的夹具步骤，原失败保留；
  不属于已确认的产品迁移丢失。该步骤之后必须重新核对全部持久化前置，不凭原生
  写入回执或更早快照证明夹具有效。仅受控迁移契约，不代替实际ZIP/UI/网络验收。
  [Android迁移原生契约](validation/opds-legacy-credentials-android-native-20261203.json)
  另在全新API36模拟器验证真实加密存储写入/跨进程读、重复旧源同ID复用、8业务文件
  无假密钥、12表/偏好精确冷恢复；音轨URL改写而时钟/速率/修订保持。此为合成旧SQL
  和手机尺寸模拟器，不等同原生ZIP恢复、真机或硬件Keystore安全级别。
  [macOS原生迁移与退出失败](validation/opds-legacy-credentials-macos-native-20261203.json)
  确认假旧Basic两键经实际登录钥匙串迁入新URL记录，真实读回用户名/密码及history；
  重复源同ID/第三进程12表和偏好冷恢复保持。该历史候选正常退出触发VM shutdown后的
  `sqlite3_close_v2` FFI错误；其SIGTERM冷恢复不能覆盖正常退出失败。
  后续[启动数据库生命周期修复](validation/macos-startup-database-lifetime-20261203.json)以首帧有效
  对照定位到关闭恢复库再打开主库的触发序列，未证明VM/Drift内部具体根因。
  `lib/main.dart` 在启动阶段创建生产容器，`lib/app/application_scope.dart` 负责恢复及
  容器生命周期；恢复与正式UI必须共用同一数据库，不在恢复后关闭并重建连接。
  恢复失败不销毁数据库，界面卸载才释放容器；恢复后读取设置并初始化日志。
  正式main独立macOS包三次正常退出均0，原生凭据迁移和12表/偏好冷恢复保持；
  分析与全量5464项通过。测试进程、业务数据和假账户已清理，前台按各段实际状态还原。
  仅此macOS专项通过，手机/平板及C整项仍待验。
  后续[iPad公共启动恢复契约](validation/startup-backup-recovery-ipad-native-20261203.json)补齐
  同一正式入口下缺失恢复文件时书库可用、待恢复journal保留，文件补回后下一进程恢复
  字体与设置并清理journal，初始日志读取恢复后的debug级别；12表/偏好/文件冷恢复保持。
  NSUserDefaults的即时plist快照可能早于完整落盘，须区分内存读回、停机文件与下一进程
  冷读，不能把单次即时文件缺键直接判为恢复失败。日志观察使用统一日志，VM PID与
  统一日志、结束后的启动控制器PID交叉核对。仅隔离iPad模拟器journal契约，非原生ZIP
  全流程或平板真机；失败量具记录与原30秒截止保留，未为转绿重放业务或增大超时。
- 凭据访问须在实际签名和沙盒构建中验证读、创建、替换、重复删除，以及留空
  Token 的配置保存。Dart 替身测试用于验证接口与界面错误恢复。


2026-12-03 [iPhone12自动滚动后台暂停与冷恢复](validation/reader-autoscroll-ios-physical-20261203.json)：独立Release/本地九页PDF、竖屏默认30px/s。原临时构建/签名/导入证据目录及驱动在工具接续时已缺失，先核实际进程/端口，再保留已安装包接续，不重装/重导入，不追认原manifest重验。真实正文约上移97逻辑像素，Home按键经稳定state3/SpringBoard37确认后台，返回同PID3944后原分辨率正文裁剪RGB精确；显式重启再上移97，正文普通触摸暂停后精确静止。3944→3948停止后12表/原件/托管SHA精确，正式书卡恢复完整PDF-page3/比例1⁄3，冷正文静止，辅助面板30px/s与开始按钮成立；plist拷贝失败不推定缺失/相等。Home即时过渡误判、绑定AppInfo、语义缺项及隔离签名share_queue提示分别保留，不算分享/完整无障碍通过。19相关回归、6份SQLite与证据摘要核验；包/会话/驱动清理，原5用户应用版本/URL保持、VoiceOver18pt包保留且关闭；USB0/主动XCTest75单列。无产品修改、不重复全量，无需新技能；仅本轮单PDF范围，C整项仍未完成。

2026-12-02 [macOS自动滚动暂停与冷恢复](validation/reader-autoscroll-macos-native-20261202.json)：505输入冻结正式main独立Debug，九页PDF默认30px/s，热800×700由第1页移动至第3页；Cmd+H隐藏后暂停，Raise返回仍暂停，两帧矩阵/渲染精确。显式重启位移49px，再暂停于第5页静止；97511→10408冷启动由正式书卡恢复第5页且暂停（冷窗口实际800×600）。11表/完整locator/偏好/PDF精确，会话仅时长/更新时间递增，初12表全等断言失败保留；单击未生效与后双击成功分别留证。最终工作区8文件同期变化，含面板/设置容器布局；自动滚动state相同，不称新版界面通过。相关19项复用；自有数据清理、原11文件SHA精确。仅Mac单PDF/默认速度，iPhone及C整项仍待验；无需新技能。

2026-12-02 [自动滚动真机前置未恢复](validation/reader-autoscroll-ios-physical-pending-20261202.json)：当前505个lib/vendor输入/160包文件
匹配新冻结Release，相关19项通过。仅新身份安装/复制603123字节九页PDF；XCTest
3491启用automation mode超时，终态65/64.018秒，WDA session未建，应用未启动，
导入/自动滚动/Home/冷恢复均未执行。当前设备passcodeRequired=false，不反推启动时
状态或产品根因；原30秒WDA观察失败保留，不扩时或重启转绿。提前启动依赖helper因
session文件不存在在模块加载即止，量具顺序错误保留。Mac备选只读前置实际锁屏/
loginwindow，未启动应用或发输入。失败包/自有USB已清，驱动实际65非主动75；原6条
Fbooks记录（5应用+1 UI测试Runner）元数据精确，旧VoiceOver包保留，私有库字节未比。
已请用户核手机自动化/信任提示，尚无答复；Android安装仍未重试/XR不使用。本轮无
产品修改、不重复全量或新增技能，真机及C整项保持未完成。

## 本地备份与恢复

2026-12-02 [iPhone12独立/配对音频备份恢复](validation/backup-audio-ios-physical-20261202.json)：当前正式main/新备份界面冻结依赖独立Release，
Files导入TXT及ALPHA，正式给TXT附加BETA，保存6570ms/1.5×与51863ms/1.25×。
系统分享/Files实际保存4184字节ZIP，三载荷SHA/CRC、10导出表及源12表精确；卸载重装
仅交接ZIP，新容器12表/Flutter偏好空且无源fixture/M4A，正式预览2书/3文件/0缺失后新增2。
11表/两完整音轨/两种locator精确，三托管资产ID保持并重定位，额外两行仅旧主路径提示；
3473→3477冷库12表精确。两轨正式实际续播6570→12642ms、51863→54336ms，速率保持，
TXT完整定位和另一轨有效时钟保持；正式结束清选择键，最终三文件SHA/无.part核实。
相关48项/当前分析/Release通过；505个lib/vendor输入、160包文件及六载荷在明确去签名/
__validation/backup-audio-ios-physical-20261202.jsonEDIT跨度规范后匹配，三生成文件仅格式等价。初次archive依赖漂移候选拒收，离线
锁定后重建；原生树角色/标签/几何及fat头假设失败保留，不重发成功输入。临时签名无
AppGroup的share_queue错误始终单列，未验分享扩展/发布签名；只给临时Info开放自有目录。
新包/会话/驱动清理，原5应用元数据保持/私有库字节未比，VoiceOver关闭且18pt包保留，
USB0/主动XCTest75单列。静音不计声音/耳机/锁屏，Android许可及其他C范围仍待验；
本轮无产品修改，不重复全量，文档同步，无需新技能，C整项不勾完。

[iPhone12字体与单书偏好真机恢复](validation/backup-font-ios-physical-20261202.json)通过
真实系统分享/Files保存ZIP，卸载独立包后新容器仅复制ZIP、正式空库合并恢复；
Georgia/完整本书偏好与源精确，新PID书卡续读的完整locator及正文sRGB裁剪精确，
旧阅读会话保持。资产可读ID保持，托管路径正式重定位并保留旧路径来源提示，不称
资产整表相同。空Preferences目录直接复制失败时，成功归档父Library后才确认其实际
存在且空；不以CoreDevice7000单独证明缺失。延迟系统提示在输入前阻断，未重复已
发送动作；独立包/驱动清理。冻结包不验收并行新备份UI，完整VoiceOver仍未覆盖。

[macOS真实字体备份导出](validation/backup-font-macos-native-20261202.json)补齐Georgia及
本书文字偏好在正式ZIP中的字节/设置/业务表核对。桌面导出使用系统目录选择Open，
产品在目标目录原子写入ZIP；不是saveFile文件面板。独立空库新进程的恢复入口本轮
未打开，未选择或执行恢复，不能据导出完整推导字体注册/冷恢复通过。原生输入与AX
外壳缺口原因未定，测试进程和数据已清理；并行新备份UI不由冻结旧包验收。

随后[独立新组正式恢复](validation/backup-font-restore-macos-native-20261202.json)经真实
系统Open与正式合并恢复同一ZIP到空库，Georgia/完整本书偏好精确；11表保持，
可读资产ID保持且托管路径重定位，旧路径另保留为来源提示。新PID冷库12表/偏好/
文件摘要保持，正式书卡续读的完整locator及稳定正文RGB精确。即时路由横移比较
失败保留，同PID只读稳定后通过；该成功不撤销旧入口失败或证明其根因。只读现成
Inspector布局接口可查约束/尺寸，无需表达式编译，不调用业务回调替代原生输入。

- 设置中的数据管理提供 ZIP v1 备份。`manifest.json` 记录应用、数据库版本、
  十张业务表、设置允许列表、字体清单及 URI 映射，文件存为 `files/<sha256>`。
  SHA-256 与长度同时校验，拒绝未知版本、重复条目、链接、越界路径、错误引用和
  不支持的设置。schema 10 的恢复待办表与 schema 11 的统计清除代次属于本机
  控制状态。备份包含阅读会话，恢复时重写为目标数据库当前代次。兼容 schema
  9/10 的 ZIP v1，并为旧备份补空统计列表。
- 本地书籍由用户选择是否打包，可用封面与导入字体始终打包。远程来源信息和
  文件线索随元数据保留；安全存储中的账号凭据需在恢复设备重新填写。设置采用
  明确允许列表，排除诊断日志及其他插件或账户数据。
- 文件散列、压缩与解压使用工作 isolate 和文件流。元数据清单有 64 MiB 上限。
  预览先解包到应用管理目录，验证全部文件并生成每本书独立的文件副本。确认恢复
  前再次校验准备文件，磁盘需同时容纳解包数据与独立副本。
- 合并以记录主键识别冲突并保留本机记录。本机已有设置按应用、文字、漫画、PDF、
  阅读器各组保留，已有书籍的单书继承选择保留。来源 ID 相同而类型或地址不同时，
  使用来源身份的稳定摘要重映射，重复恢复沿用同一来源。
- 文件 URI 重写为恢复设备的托管路径，各书籍拥有独立副本，删除一本书不影响
  内容相同的另一本。未打包的本地文件保持缺失状态并保留导入路径线索，通过
  书库已有修复入口重新关联。远程地址沿用原记录。
- schema 9→10 显式增加 `stored_backup_restores`。书库事务合并与设置/字体待办
  同时提交，失败时书库全回滚且预览可重试。数据库提交后的设置或字体失败保留
  待办，界面提供重试，新启动在读取应用设置前继续恢复。每个已恢复设置单独
  提交进度，重试幂等。清理仅删除恢复目录中的无引用文件，保留书库引用、当前
  预览和未完成恢复数据。
- 桌面选择目标文件夹后以临时文件流式写入，完成后重命名为唯一 ZIP 文件。
  Android/iOS 通过 `share_plus` 分享文件路径，界面报告已交给系统分享。
  原生目录选择、文件落盘与恢复须在对应平台验证，移动端系统分享仍待真机验收。


### WebDAV 手动加密备份

- 在设置的“备份与恢复”中打开 [WebDAV 加密备份](../lib/features/settings/presentation/remote_backup_dialog.dart)。
  此操作与自动进度同步相互独立。上传始终调用本地 ZIP v1 的 `create(includeBooks: false)`，
  不受本地导出复选框影响。备份可包含书目、进度、书签、私人笔记、摘录、阅读统计、搜索历史、
  来源和路径线索、允许的设置、封面及字体。不打包书籍原件、进度同步基线或安全存储的凭据。
  本地 ZIP 导出仍沿用原格式，没有随此功能自动加密。
- [目录与口令检查](../lib/application/backup/remote_backup.dart)要求单独的 HTTPS 子目录。
  同源文件来源和已保存的进度目录不能与它相同或互为上级。URL 检查无法识别服务端的目录别名。
  本入口不保存连接和口令。上传时两次输入独立口令，去除首尾空白后至少 12 个字符，
  不得与 WebDAV 密码相同。实际派生使用原始 UTF-8 字节，区分大小写及空白。
  **请另存编号和口令。丢失口令无法找回备份内容。** 服务器可见编号、大小和访问时间，
  编号中不要填写书名等私人信息。
- [密文格式](../lib/data/backup/backup_cipher.dart)为 8 字节 ASCII 标识 `FBKSDAV1`、
  16 字节随机盐、12 字节随机 nonce、密文和 16 字节认证标签。v1 固定采用 Argon2id v1.3
  （19,456 KiB、2 次迭代、1 条并行通道）派生 32 字节密钥，再用 ChaCha20-Poly1305 加密。
  附加认证数据为前 36 字节和完整 ASCII 文件名的拼接，重命名会导致校验失败。
  加密和解密在工作 isolate 中完成。密文上限 32 MiB，含 52 字节固定开销。
- [传输](../lib/data/webdav/webdav_backup.dart)只操作 `fbooks-backup-v1-<编号>.bin`。
  编号默认使用 UTC 时间，可改为 1 至 48 个英文字母、数字、短横线或下划线。
  服务端需支持 Basic 认证和 `If-None-Match: *` 条件创建，同名应返回 412。
  客户端不跟随重定向，不列目录、不删除、不发起覆盖更新。上传后读回逐字节比较，
  写入结果不明时只尝试读回，不重发。无法确认时先用同一编号下载预览。
  隔离验收目录限制文件名、方法、条件头和大小，密文真实性由客户端校验。
- 下载时输入原编号和口令，认证通过后才写出临时 ZIP。沿用本地预览、确认合并、
  保留本机冲突记录和缺失原件修复流程。上传结束释放导出包，预览完成或失败后清理解密临时目录。
  预览产生的待恢复副本保留到确认或取消。操作期间需为本地明文临时文件和恢复副本预留空间。


## 阅读辅助与按键

- 四格式通过共用 `ReaderAssistance` 接入阅读尺、焦点阅读带、按键与自动滚动。
  阅读尺可拖动并通过设置调整位置，焦点带遮暗带外正文，位置与高度均可调整。
  控制栏隐藏时遮罩覆盖全部正文；显示时保留控制区交互。
  阅读尺使用独立语义容器，使原生滑块范围限定在24逻辑像素高的交互带，而非合入
  全屏父范围；可见绘制线保持原样。
  [Android原生对照](validation/reader-key-repeat-ruler-android-native-20261128.json)已核对
  45%值保持、2400px全屏节点收敛为63px高及局部RGB不变；其他平台原生边界另验。
  [iPad正向验收](validation/reader-ruler-ipad-native-20261128.json)记录原生Other/Adjustable、
  25pt高、一次拖动45%→55%及离线偏好/定位恢复；纵向位置与局部RGB保持，
  冷恢复首份树横向边界有差异，稳定树已回原边界；首次短暂差异原因未定位。
  [macOS原生补验](validation/reader-ruler-macos-native-20261130.json)另验证OS R与鼠标
  45%→55%、AXSlider 800×24pt、新进程偏好/完整进度/绘制线RGB保持；后续可读节点
  几何相同。冷首轮树缺节点，辅助属性请求返回不支持后才可读，保留观察限制，不算
  首轮查询或VoiceOver通过；仅800×600单TXT取样，不推广为全格式/尺寸。
- 自动滚动仅用于连续模式，速度为每秒 5–200 逻辑像素，默认 30。TXT/EPUB 复用
  正文滚动控制器与稳定定位，并跨章继续；漫画在当前章末暂停；PDF 按当前缩放
  映射文档坐标。分页模式通过设置提示切换已有模式，辅助功能自身不改变模式。
- 手动触摸、滚轮、导航按键、编辑输入、弹出面板、后台事件、窗口重排及阅读
  模式变更会暂停滚动，继续时需用户主动启动。初次定位/章节加载期间等待准备，
  无法恢复的旧位置保留；自动滚动错误停机并提供可见提示。运行状态不持久化。
- 导航默认沿用左右方向键与 Page Up/Down，漫画左右键遵守原有 RTL 语义，
  PDF 保留原生未重绑按键和缩放/选文操作。A 切换自动滚动，R 切换阅读尺，
  F 切换焦点带。用户可捕获组合键、禁用动作或恢复默认，冲突绑定在保存前拒绝。
  Ctrl/Command+0 的既有缩放动作仍可用，其存在时拒绝将该组合分配给其他动作。
  普通导航键允许重复事件连续翻页，开关型动作消费重复事件而只执行首次按下。
  Android受控约400ms重复序列已补首末页边界、R只切换一次、搜索输入rrrr及返回
  阅读后的导航恢复；这不代替物理键自动连发节奏、更多速率或真机验收。
- 自定义绑定在当前阅读器拥有焦点时优先分发，避免正文选择控件吞掉组合键。
  文本编辑器与弹出面板保留自身输入，设备键按当前平台收到的事件分发。
- Android Activity 创建视图后请求 `FlutterView` 原生焦点，避免冷启动首个
  PageUp／PageDown 被系统用于恢复焦点而消费；不修改 Dart 编辑焦点或后续按键分发。
  系统选择器返回时，`onWindowFocusChanged` 在窗口获焦且 `currentFocus == null`
  时补回原生焦点，保留已有子视图焦点；避免首个导航键只用于恢复焦点而未到达 Dart。
  [平板模拟器首键对照](validation/tablet-comic-and-android-key-focus-20261208.json)保留修复前后事件和完整定位。
- Android 增加默认关闭的音量键翻页，上键上一页、下键下一页，每次按下翻一页。
  原生 `dispatchKeyEvent` 仅为已就绪的前台阅读器消费按下、重复和对应抬起，
  长按保持单页动作。面板、编辑输入、后台、窗口失焦与离开阅读页交给系统处理。
  仅活动窗格登记接收资格，通道按会话隔离过期事件并串行更新原生开关，失败可重试。
  原生 Activity 暂停、引擎重启与销毁时释放拦截状态。其他平台的音量控制由系统提供。
- `reader-assistance.v1` 以单个 SharedPreferences JSON 快照保存速度、阅读尺、
  焦点带、音量键开关及键位覆盖，写入串行化，失败保留已提交值并允许重试。
  v1 缺失音量键字段时按关闭读取。加载失败禁用
  设置修改并显示重试入口。该键属于备份允许列表，恢复后刷新相关 Provider。
- 自动测试覆盖真实正文滚动、章末请求、手动/后台/面板暂停、重排、键位捕获与
  冲突、编辑输入隔离、失败重试、串行保存及关闭后的完成。macOS 原生验收使用
  独立书库；组合键通过完整 Flutter 键盘分发链注入，单键另经 Cocoa 事件验证。
  三尺寸、四格式滚动、重启与持久化已验证，移动端触摸与硬件设备按键待真机补验。

- [Android原生自动滚动](validation/reader-autoscroll-android-native-20261129.json)补单一PDF
  默认速度的A启动/实际正文移动、Home后台及同进程返回静止、显式重启和新进程
  不自动运行。正文位移以字形掩码定位，返回与冷恢复静止图另核RGB；短窗/模拟器
  证据不替代触摸入口、物理设备及其他格式/速度/长期验收。

- [iPad触摸自动滚动](validation/reader-autoscroll-ipad-native-20261129.json)补同PDF默认速度的
  设置按钮启动/重启和实际原生暂停、Home后同进程返回及新进程保持停止；正文位移
  与静止RGB分别核对。量具身份/前台时序/本地化标签失败及接续边界单列，
  不称首次整组全绿，不扩为真机或所有格式组合。

## 阅读统计与计时

- CBZ、TXT、EPUB、PDF 共用计时状态机，单调时钟累计有效时长，日期使用墙上
  时钟。默认闲置超时为 5 分钟，设置提供 1、2、5、10、15、30、60 分钟选项，
  持久化兼容 1–60 的整数分钟。`reading-statistics.v1` 保存版本化偏好并纳入备份。
- 正文指针、滚轮、阅读按键、实际位置变化及真实自动滚动更新活动时间。超时
  停止计时，下一次有效操作自动恢复。后台、弹出面板与内容加载期间暂停；返回
  阅读界面等待有效操作。仅移动鼠标不会延长计时。
- 阅读界面底部独立状态栏显示累计时长与准备、计时、闲置暂停、手动暂停、等待
  操作状态，并提供暂停/继续。手动暂停持续到主动继续，关闭阅读器结算当前
  会话。正文视口为状态栏留出空间，末行与末页保持可见。
- 活动时间连续累计，每次页面访问累计满 3 秒才增加阅读页次。重读计新页次，
  双页按实际可见页数计，TXT/EPUB 使用当前排版页。窗口或字体重排会改变页次
  的参照范围，历史页次用于阅读量参考。至少 3 页次后，以本次时长/页次与当前
  最后可见页估算剩余时间，界面标为近似值。
- schema 10→11 显式新增会话表与统计清除代次表。累计快照按会话 ID 幂等保存，
  较短旧快照不能覆盖较长记录。每 5 秒检查点保存，后台、暂停和关闭时刷新。
  应用级写入队列保留失败快照，关闭阅读页后继续重试，界面提示待保存状态。
  进程意外终止可能丢失最后一次检查点后的时间和尚未落盘的失败快照。
- 设置提供全库历史与按书查看、总时长、页次和确认清除。清除在同一事务中递增
  代次并删除记录，活动阅读器使用新代次重建会话，保留手动暂停意图。延迟到达
  的旧代次写入被拒绝，删除出版物同时删除其统计。

## 双书阅读工作区

- 书库、作品详情、集合与在线作品阅读共用 `ReaderWorkspacePage` 入口。工具栏
  可搜索并选择另一本已入库、可阅读的出版物。一个工作区保留最多两本不同书籍，
  使用原有格式阅读器、会话、locator 与进度保存流程。
- 工作区宽度达到 900 时并排显示，窄窗口通过书名切换。各窗格按实际可用尺寸
  排版，隐藏侧保留实例并停用动画与焦点；窗口切换、加入和关闭另一侧保持存活
  阅读器身份。重新选择已关闭的书籍前刷新其进度缓存，续读最新持久化位置。
  关闭当前书籍后，剩余书籍回到单书布局。桌面窗口控件由工作区统一
  呈现，窗格工具栏关闭各自书籍。
- 用户确认仅当前操作窗格计时。正文指针、滚轮、书名选择及键盘焦点会激活对应
  窗格；切换暂停旧侧并恢复新侧，手动暂停意图继续保留。键盘与自动滚动受窗格
  激活状态约束，弹出面板期间暂停计时。选择第二本书时先等面板退场与焦点恢复
  完成，再激活新侧，避免系统恢复焦点将其切回旧书。
- 双书中修改正文设置保存为单书偏好，后续单书阅读继续沿用。TXT/EPUB 复用已有
  单书快照，双书期间固定使用本书作用域。漫画和 PDF 使用版本化单值 JSON，键为
  `comic-book-preferences.<publicationId>` 与 `pdf-book-preferences.<publicationId>`，
  没有快照时继承原全局偏好。保存失败保留原值并提示重试，损坏偏好显示加载重试。
  新偏好进入备份允许列表，恢复保留本机已有书籍的偏好与继承选择。
- 两侧默认独立导航，工具栏可开启全书相对位置联动。活动窗格驱动另一侧，切换
  焦点、关闭联动或关闭一本书会取消过期跟随请求。连续滚动合并请求并串行应用，
  加载失败保留原位置并提示重新开启重试。联动开关限当前工作区，默认关闭。
- 文本按章节字符权重映射到目标书章节，再生成目标章节的稳定规范范围。PDF
  按页数与页内视口顶部比例映射并保留目标缩放，漫画按章节/页数与可见图像位置
  映射。各自保存本书 locator，跟随侧保持非活动计时状态。相对比例提供近似对照，
  章节配对与语义段落对应仍需额外映射。
- 自动回归覆盖焦点计时与按键归属、手动暂停、窗口重排、关闭一侧、选择取消与
  失败重试、各自进度写入恢复、单书偏好新实例恢复及 ZIP 往返。macOS 独立实例
  验证 TXT/EPUB、漫画/PDF、双漫画和双 PDF 的三尺寸渲染、SQLite 写入失败重试
  与新进程数据恢复。原生驱动注入 UI 回调、生命周期、单调帧调度与时间偏移；
  移动真机触摸及生命周期验收继续保留。

- 2026-11-18 Android API 36 模拟器在 1280×800 逻辑平板尺寸验证仅活动窗格计时、
  焦点转移及手动暂停保留。右侧实际拖动发现仿真翻页将全局触摸坐标与局部窗格
  宽度比较；现改用 `View` 的逻辑宽度识别系统边缘，保留有声明的左右手势区。
  普通/原始拖动、零边缘和偏移窗格的回归通过。修复后实际拖动联动两书到位置
  646，切回窄屏保留两侧实例，关闭一侧和冷启动均保留各书进度。真实设备的边缘
  返回冲突与帧耗时仍单独验收。

- [iPad单书原生几何对照](validation/reader-toolbar-geometry-ipad-diagnostic-20261202.json)在两个新进程均未复现旧偏移，
  当前Flutter父32+子8与原生y40一致，元素均可打开实际伴读面板。负例不证明
  历史语义增量正确，旧几何缺口仍未定因，不增加重建或坐标补偿。
- [iPad模拟器双书横竖屏](validation/comic-pair-ipad-native-20261202.json)补齐标签/左右分栏旋转、独立前向、
  右侧联动反向及两书不同非零/零位置的新PID正式入口恢复；不称工作区自动恢复。
  首次/冷单书伴读按钮原生几何偏低32点，后续重显工具栏现态Flutter/原生一致且
  元素点击可用，旧失败未定因；不加坐标兜底，不扩大为真实平板/边缘/性能验收。

## 阅读器设备安全区

- 文字、PDF 与漫画阅读页使用共享 `ReaderSurface`。背景铺满窗口，正文、分页
  和控制层在 `SafeArea` 内布局；下层工具栏、页码与时钟读取已消费的安全区，
  避免嵌套重复留白。双书工作区的系统顶栏已消费的顶部边距不再重复加入。
- 安全区变化参与实际可用视口测量，重新排版继续使用格式专属 locator。连续
  滚动通过上下拖动阅读，横向分页与仿真翻页使用左右拖动，不改变默认模式。
- 2026-11-18 回归使用竖屏顶部 47/底部 34、横屏侧边 47/底部 21 的设备边距，
  验证正文边界和真实触摸拖动后的进度；另验证双书顶栏不重复消费顶部边距。
  River 的 iPhone 12 实际顶部 47 pt、底部 34 pt，正文视口位于安全区内，连续
  滚动、横滑和仿真翻页的 Flutter 触摸事件均推进实际位置。横屏边距由 Widget
  回归覆盖，本轮未旋转物理手机；PDF/漫画复用外框并通过现有回归，未补真机专项。

## 桌面窗口外观与验收入口

- 正式入口与独立原生验收入口共用 `initializeDesktopWindow`，隐藏系统标题栏及
  系统按钮，并注入 `DesktopWindowController`。
- 独立验收入口复用 `FbooksApp`，隔离存储通过 Provider overrides 注入，截图边界
  放在应用外层。主题、语言和设置刷新沿用正式应用装配。验收需覆盖跟随系统、
  手动明暗切换及重启后的偏好恢复，并记录实际生效的主题。
- macOS 使用左侧关闭、最小化、缩放按钮。书库有侧栏时由侧栏左上角承载，窄窗、
  独立页面与单书阅读器由各自顶栏承载。全屏及双书窗格沿用共享工作区窗口控制。
- Windows 与 Linux 沿用右侧窗口控件。回归检查同时覆盖按钮位置、顺序、实际操作、
  侧栏折叠及响应式尺寸切换。
- Linux 的 `window_manager` 会替换 Flutter 默认关窗处理。
  [窗口初始化](../lib/app/window/window_controller.dart)在显示窗口前拦截 GTK 关窗，
  将标题栏关闭和系统关窗统一交给 Flutter 的可取消退出流程，合并尚未完成的请求。
  正文、PDF 和漫画阅读器收到应用退出请求时等待现有进度写入队列，连续滚动漫画
  先同步当前可见页。卷页仍在动画完成时提交。强制结束进程无法保证触发退出回调。

## 桌面拖放导入

- macOS、Windows、Linux 使用 `desktop_drop 0.7.1`，通过 application 层的
  `LocalPublicationDropImporter` 契约交给 data 适配器读取文件，再复用现有导入器。
  移动端使用文件选择器和文档文件夹入口。
- 普通书籍文件直接托管复制。拖入文档文件夹后选择入口，拖入 Markdown/HTML
  文件后选择资源目录，两者复用同一入口/根目录校验及资源打包流程。
- macOS 拖放附带的 security-scoped bookmark 在选择和复制开始前获取访问权，
  复制成功、失败或取消后释放。释放失败单独记录错误类型，保留已经提交的书库结果。
- 拖放与手工导入共用单次在途操作。阅读器、详情或弹窗覆盖书库时停用拖放监听，
  路由变化及忙碌切换清理悬停提示，避免插件在构建期退出回调中触发状态更新。
- 回归覆盖权限拒绝、取消、失败释放、复制完成前的持有、无效文件、结果聚合、
  连续拖放、三平台布局与路由停用。macOS 独立宿主通过原生事件通道注入拖放，
  使用真实文件、导入器和 Drift 验证去重、取消、SQLite 失败重试、导入后打开及
  390/800/1280 尺寸反馈。2026-11-27 [Finder 实际鼠标专项](validation/finder-drop-native-20261127.json)
  补齐专用窗口下两 TXT 分别拖入、重复、拒绝及恢复，原件与托管副本一致。首轮被
  另一验收 Finder 窗口遮挡的错误已保留并恢复自有文件；后续在发送事件前校验两端
  顶层窗口 PID。普通文件在持有访问权后解析符号链接，以真实路径记录来源，同时
  保留所选文件名识别格式，避免 /tmp 与 /private/tmp 跨入口重复入库。四项先红后绿、
  21 项直接、全量 5331 项与别名系统冷启动同 ID／正文恢复通过，不合并历史重复项。
  此旧组未覆盖同时多文件／目录拖放。随后[批量与目录专项](validation/macos-batch-drop-open-native-20261127.json)
  以真实 Finder 多选补齐两新文件、重复和新旧混合批次；目录经真实入口面板确认，
  快照入口与链接章节逐字节一致。8本新PID身份恢复通过；首次目录取消后正常退出
  的触发者未定，独立新组取消后持续5秒存活、状态更新与10本保持，不覆盖旧退出。
  Linux x86_64 Release 已在虚拟桌面通过 PCManFM 验证单个 EPUB 拖入和重复导入去重。
  同一环境已验证 TXT 批量、重复及混合拖放。普通 TXT 按解析后的来源路径去重，
  内容相同的异路径副本各自入库。HTML 目录取消不入库，选定入口后快照保留链接章节。
  Windows 原生操作仍待验。

## 系统文件打开与导入交接

- `SystemFileOpenSource` 提供请求通知、待处理批次及 `finish`，由正式 `main`
  按平台注入。macOS 与 iOS 使用 `fbooks/system_file_open` 通道，Windows/Linux
  接收本地路径与 file URI 启动参数，支持 `--` 和路径点段规范化。
- Linux 桌面运行时须能通过 `xdg-user-dir DOCUMENTS` 解析用户文档目录。
  [书库数据库](../lib/data/persistence/local_database.dart)使用 Drift 默认位置，依赖
  `path_provider_linux` 获取该目录。Ubuntu 24.04 精简环境缺少 `xdg-user-dirs` 时，
  窗口可以打开，但书库报告 `MissingPlatformDirectoryException`。安装该包后以运行应用的
  普通用户执行 `xdg-user-dirs-update` 并核对目录，再启动应用。已有书库需保留原目录配置。
- Apple 宿主在系统回调时持有 security-scoped URL 访问权，原生进程内队列保留
  尚未完成的请求。Dart 连接时重放未完成批次，成功、取消与失败均通过 `finish`
  释放访问权并移除请求。畸形通道批次也清理已经取走的有效请求。
- macOS 在 `AppDelegate` 接收冷启动与运行中的文件 URL，在窗口创建时装配通道。
  2026-11-27 [双文件系统交接](validation/macos-batch-drop-open-native-20261127.json)通过指定
  应用的LaunchServices实收单请求双URL并finish成功，新增／重复均留在书库，10本
  新PID完整身份恢复；不把该命令视为Finder菜单或iOS多文件打开证据。
  文件类型声明兼容已安装阅读器注册的 MOBI/AZW3/FB2 类型标识。iOS 同时处理
  Scene 冷启动、运行中 URL 集合及 AppDelegate 回调，声明文档类型和原位打开。
- `OpenSystemPublications` 复用托管导入，已有记录直接恢复，避免重复选择资源
  目录。单文件进入阅读，多文件显示书库并清除搜索、来源、格式和选择状态。
  当前表单或笔记对话框等待用户完成，保留草稿。关闭旧路由并保存位置后再建立
  新会话，错误提示覆盖此前的导入提示。
- `PublicationImportCoordinator` 串行处理手工导入和外部请求，处理期间显示进度。
  逐批失败保留已经提交的书籍，再次打开通过原始位置查重。搜索框采用同步控制器，
  程序清空筛选后同步显示，文本输入期间保留光标和组合输入。
- 2026-11-13 已通过真实 macOS `open` 验证容器外 TXT 导入、单文件续读、多文件
  留库、SQLite 只读失败后重试、单文件冷启动、新进程书籍身份和文本锚点续读、
  多文件冷启动，以及设置页和旧搜索条件下回到书库。正式构建的 12 种已声明
  扩展名均出现在系统可打开应用列表。验收使用隔离宿主、真实文件和 Drift，
  读取状态、翻页与界面检查采用驱动回调及单调帧调度。
- 2026-11-18 River iPhone 12 / iOS 27.2 的 XCUITest 经系统“文件”App，在独立
  发送端的本地文档目录长按 TXT 并选择“打开方式 → Fbooks Share Acceptance”。
  冷启动直接进入阅读，真实横向拖动保存规范位置 354；结束主进程并再次从系统
  打开同一文件，新进程保留同一书籍 ID、第 2 页和位置 354，五本隔离书籍均可读。
  本项没有调用阅读/导入回调代替系统交接，也未操作默认应用设置。
- 2026-11-18 iPhone 17 / iOS 26.5 模拟器通过系统“文件 → 打开方式”分别冷启动
  打开 PDF、EPUB 与 CBZ，实际阅读窗格对应正确格式，未通过导入回调替代系统交接。
  系统“文件”菜单未及时报告动画结束，XCTest 每步等待约一分钟后仍完成交接；
  全部三项通过。其余文件类型、多文件直接打开及第三方资源目录提供方继续验收。
  [KF8中心指针诊断](validation/kf8-center-pointer-ios-physical-20261201.json)的两源快照
  4项80ms输入与同字节/同Files前置顺序真机只读观察均未复现：58.333ms完整Down/Up、
  无Cancel、派发后额外命中阅读区且控件可用。额外hitTest不代表原始派发路径，也没有
  旧现场私有手势状态；观察开销未作因果对照，旧原因仍未知，无产品重建/重试兜底。
  [KF8完整资源补验](validation/kf8-full-images-ios-physical-20261201.json)已核前轮破图来自
  目录回归样本清空28条资源，非产品解析丢图；完整原样本26图解码/两处真机插图/
  冷进程规范位置恢复通过，无产品改动。全书页码由实测/估算混合，暖冷3/198与2/197
  分列；旧初次中心短按失败仍未定因，完整样本同控制顺序成功不能作为因果修复。
  [iPhone12 MOBI/KF8/FB2](validation/system-open-formats-ios-physical-20261201.json)另补正式
  Files交接、三书重复去重、加密标记拒绝12表不变、KF8/FB2目录正文与脚注、两冷进程
  完整位置恢复，四源/三托管SHA精确。初次KF8标题页中心短按两次未显工具栏，后续
  新进程/正文重复交接可操作但未定因；KF8标题页/正文破图占位待定位，未计图片通过。
  仅独立本机目录；临时宿主FileSharingEnabled用于暴露样本，Dart/桥接不改，不推广外部提供方。
  2026-11-27 [Files 原生专项](validation/system-open-ios-native-20261127.json)已补八种
  单文件：MOBI6、KF8/AZW3、FB2、Markdown、HTML、MP3、M4A、M4B；五种文字
  再次打开时按真实书籍 ID 等待页码／正文，三种音频等待非零时长，八本未重复。
  Markdown/HTML 通过系统面板实际确认资源目录，加密 MOBI 拒绝并 defer、不入库。
  后续新进程保留原八本身份且可读有效 TXT。多选两 TXT 的直接打开实际只收到一个
  URL，新增一本并进入阅读，双 URL／留库预期未达，不计批次验收通过；失败与量具
  修复记录均保留。观察探针不调用会登记依赖的 ModalRoute.of，不注入打开请求。
  共用来源身份修复后，最新 iOS 构建另经真实 Files 菜单导入新 TXT，十本总量、
  原九本身份及正文通过；全仓分析与全量 5331 项通过，完整指纹与早期格式组分开。
- [iPhone12原生边界对照](validation/system-open-ios-multi-physical-boundary-20261201.json)
  在iOS27.2.1确认Files双选与菜单2标记后，纯UIKit冷进程仍仅收到Alpha一个URL，
  30秒只读无第二回调；单文件来件及摘要控制组通过。诊断宿主使用额外文件共享开关
  展示自建Samples，来件类型/UTI/原位打开声明相同，不称全部Info或所有提供方等价。
  此路径在Fbooks代码之前缺失完整集合。2026-12-07用户接受iPhone12/iOS27.2.1
  与iPad/iOS26.5 Files此具体限制，批量使用已验系统分享；保留直接多选失败，
  不根据单个URL扫描同目录补入其他文件，不将分享写为直接打开成功，也不泛化
  其他系统版本或提供方。[逐条审计与当前入口冒烟](validation/system-open-current-contract-and-C6-audit-20261207.json)
  补核其余格式及Finder实际拖放已有证据，并以正式main独立iPad模拟器验证有效
  MOBI正文和加密MOBI拒绝后12表/原位置/资产保持；原C6在已接受边界内完成，
  真机、听辨和完整无障碍等其他清单要求继续分别保留。
- 2026-11-27 [Android Files／SAF 专项](validation/system-open-android-native-20261127.json)
  补齐 MOBI、KF8、FB2、Markdown、HTML 与三种音频的受控交接。补充 HTML/Markdown
  精确 MIME 声明，三正一负系统匹配通过；共享文档的 SAF 快照校验包内入口字节，
  不把 ZIP 容器当作原文。导入身份按显式内容身份、原来源、当前位置依次选取，
  保持不同显式内容版本，避免每次生成的新快照造成重复书籍。原 HTML 失败批次、
  Markdown 取消／恢复与旧书重开通过；历史重复记录未合并。MP3 初轮驱动截止与
  后续实际一秒音频观察分开保留，M4A/M4B 新组十二秒且相同字节共享同一书籍。
  双 TXT 系统分享得到双 URL 批次并回库，十本新进程身份与 FB2 正文恢复通过。
  70 项相关、全量 5336 项及最终分析通过；真机与完整阅读交互仍独立待验。
  Windows/Linux 启动参数和批次规则有自动回归。Linux x86_64 已在虚拟显示下
  [验证单文件启动和续读](../tasks/reader-feature-backlog.md#历史记录)。
  Linux 测试账户临时注册默认应用后，GIO 可交接带中文和空格路径的 TXT。
  Windows 已在桌面会话验证启动参数、阅读位置和通过注册的打开命令交接 TXT。

### Windows 构建与文件交接

- Windows 11 x64 使用 Visual Studio 2022 的 C++ 桌面开发工具、Windows SDK、匹配工具集的
  ATL、NuGet、Git 和 Python 3。安全存储插件需要 ATL 的 `atlstr.h`。
  依次运行 `python tool/flutter_sdk.py --prepare --source <Flutter目录>`、
  `python tool/flutter_sdk.py pub get --enforce-lockfile` 和
  `python tool/flutter_sdk.py build windows --release --no-pub`。
  脚本仅在校验 Windows 原始源码时归一化 CRLF，补丁和补丁后文件按原始字节校验。
  独立副本仅对两个目标固定 LF，扩展路径只用于复制和清理文件树。
- 保留 `build/windows/x64/runner/Release` 整个目录，使用 `fbooks.exe -- "文件路径"`
  启动。SSH 服务会话可能无法创建图形表面，窗口检查需在用户桌面会话运行。
  [验收记录](../tasks/reader-feature-backlog.md#历史记录)区分程序启动、定位恢复和画面验证。
  独立验收入口可从 Flutter 层导出应用画面。已验证系统字体对话框选取、单书重开和
  WebDAV 漫画转下载后离线续读。在活动远程桌面上另用正式 Release 验证了原生窗口显示
  和从资源管理器拖入 TXT 导入书库。

- 使用 Inno Setup 7 编译[当前用户安装包](../packaging/windows/fbooks.iss)。
  在仓库根目录执行 `ISCC.exe /DRevision=1 packaging\windows\fbooks.iss`，输出目录为
  `build/windows/installer`。版本来自 Release 可执行文件的 ProductVersion，同版本重新打包
  时递增 Revision。安装前关闭应用。默认安装到当前用户的 Programs 目录，创建开始菜单快捷方式。
- 安装程序在 HKCU 下注册独立 ProgID 和 11 类文件的 `OpenWithProgids` 候选，命令以
  `--` 和带引号的单个路径传参。不写 UserChoice，不接管通用 ZIP、网页和目录。
  卸载保留书库、偏好和进度。当前验收包未签名，未捆绑 Visual C++ 运行库。

### Linux 本地安装包

- 先按 [README 的桌面构建说明](../README.md#desktop-builds)安装 WebKitGTK、PulseAudio、FFmpeg、
  Opus、Ogg 和 GStreamer 开发库。Flutter 构建会同时编译流式播放器和解码插件。
  直接复制 bundle 时需检查目标机的动态库，其中 `libstream_audio_linux.so` 依赖
  `libopusfile0` 提供的 `libopusfile.so.0`。线上朗读需要当前用户会话有 PulseAudio 或 `pipewire-pulse` 服务。
- 目标为 Ubuntu 24.04 amd64。在 Linux Release 构建环境另装 `dpkg-dev`、
  `desktop-file-utils` 和 Python 3，先执行 `tool/flutter build linux --release`，
  再执行 `python3 tool/build_linux_deb.py --revision 1`。脚本读取产物的
  `version.json`，生成 `build/linux/deb/fbooks_<版本>+<构建号>-<修订号>_amd64.deb`。
  同版本重新打包时递增修订号。在产物目录用 `sudo apt install ./文件名.deb` 安装。
- [打包脚本](../tool/build_linux_deb.py) 用 `dpkg-shlibdeps` 扫描可执行文件和私有库，
  显式补充运行时加载的 OpenGL ES、EGL、MPV、SQLite 及桌面组件。
  `/usr/bin/fbooks` 指向 `/usr/lib/fbooks/fbooks`。
  [桌面入口](../packaging/linux/com.github.vonhezhou.fbooks.desktop) 通过 `-- %F`
  传递本地文件，注册候选程序，保留用户已有默认设置。不注册通用 ZIP、二进制、网页或目录。
  卸载仅移除包文件，保留用户书库和进度。[验收记录](../tasks/reader-feature-backlog.md#历史记录)
  仅适用于本地测试包，尚未发布。

## 移动端分享与待导入队列

- iOS 的 `ShareExtension` 使用系统分享面板接收文件，主应用和扩展共同声明
  `group.com.github.vonhezhou.fbooks`。扩展流式复制文件后，原子发布整批清单，
  返回原应用；用户打开 fBooks 后继续导入。扩展激活声明支持最多 50 个文件，
  真机签名需为两个 target 启用相同 App Group。扩展版本号沿用 Flutter 构建变量。
- `ShareInbox` 的未提交复制与已提交请求分目录存放。iOS 通过文件锁区分仍在进行
  的复制和进程中断遗留，后续分享清理失去锁的临时批次，避免误删并发扩展的文件。
- Android 宿主接收 `ACTION_SEND`、`ACTION_SEND_MULTIPLE` 和文档 `ACTION_VIEW`，
  使用 `ContentResolver` 在后台串行复制授权 URI，保持原文件名，缺少扩展名时
  尝试 MIME 映射。接收 Activity 使用 `singleTask`，冷启动与运行中分享共用会话。
  仅流式复制完成后发布批次，新进程先清理中断的未提交复制。
- 两端复用 `fbooks/system_file_open` 和 `PublicationImportCoordinator`。持久化
  请求携带 `persistent`，导入成功后 `finish` 删除队列文件。失败或取消使用 `defer`
  保留请求，错误提示提供重试，返回前台或下次启动时重新处理。普通文件打开继续
  在完成时释放临时访问权。已完成导入的部分通过既有源位置查重保持可重试。
- 分享文件按格式和流式 SHA-256 生成 `fbooks-shared` 内容身份，以 `importedSource`
  资产保存。重复分享产生新的队列路径时仍能关联已有书籍和进度，原始文件资产及
  托管文件资产继续保留，复用既有数据库和备份契约。
- Markdown/HTML 沿用资源文件夹导入。分享副本的路径无法代表原资源目录，用户
  重新选择目录和入口后核对入口内容再导入。文件夹文档继续按用户选择的入口
  查重，单个入口的哈希不作为整份资源包的身份。
- 本阶段系统分享入口接收书籍文件，网页通过书库或书源的链接入口剪藏。分享队列只持有未完成
  导入的文件，书库备份承接已托管的出版物。
- iOS 模拟器验收需使用两个 target 声明的 App Group entitlements 签名。
  无签名安装包不能证明共享容器授权，系统分享 UI 的完成状态还需交叉核对清单、
  主应用数据库和托管文件。
- 2026-11-18 River 的 iPhone 12 / iOS 27.2 通过真实系统分享端到端验收。独立
  主应用与扩展使用同一 Team 和隔离 App Group，签名及配置文件包含正确授权，
  用户完成手机上的开发者信任后运行。主应用采用 Flutter Profile/AOT 构建，
  独立 UIKit 发送端与 XCUITest 操作系统面板，覆盖取消、TXT、改名重复 TXT、
  TXT＋EPUB 批次。发送端确认原文件删除并退出后，主应用仍能读取托管正文。
- 真机通过 `PRAGMA query_only` 制造写入失败，三本旧书保留、实际共享队列为 1；
  新进程恢复可写连接后自动导入，书库变为四本、共享队列清空，全部托管文件与
  正文有效。来源路径在成功清理后失效属于正常生命周期，不以此判定托管资源损坏。
  独立验收入口按 `lib/main.dart` 装配真实系统来源，不使用默认空来源。
- 2026-11-18 专用 Android 16 / API 36 ARM64 模拟器通过两个独立包的系统分享
  面板和临时 `content://` 授权，覆盖取消、TXT 冷启动直读、实际拖动翻页、改名
  同内容去重及 TXT＋EPUB 多文件留库。连续分享维持同一接收进程和原书籍 ID，
  规范位置 418 保留。发送端删除自造文件、撤销 URI 授权并退出后，新进程仍可读。
- 模拟器只读故障先核对 `ShareInbox` 已执行 `defer`，再删除来源并结束进程，
  避免将导入中的队列误认为失败结果。恢复可写连接后自动消费，最终五本书可读、
  队列为 0。更新安装后再次打开原书仍保留位置 418。状态采样与故障注入仅存在于
  临时独立宿主，产品继续使用正式装配、真实队列和 Drift。
- TXT 章节标题使用书库元数据，不从托管 UUID 文件名派生；规范正文和 `text:body`
  章节身份保持稳定。模拟器截图发现并修复该显示问题，文件改名后的范围回归通过。
- 2026-11-18 用户恢复 Android 真机验收后，Xiaomi 23117RK66C / Android 16 的
  真实系统分享面板通过取消、TXT 冷启动、改名去重及 TXT＋EPUB 多文件导入。
  实际滑动保存位置 451，连续分享沿用同一接收进程，原书籍 ID 与位置保留。
  发送端删除专用文件、撤销 URI 授权并退出后，新进程仍可读。SQLite 只读故障
  明确执行 `defer`，三本旧书和一条队列保留；恢复可写连接的新进程自动导入，
  最终四本书可读、队列 0，位置 451 保留。两个独立验收进程已退出。
- 上述 iOS 真机范围为标准文件 URL 分享，Android 使用独立受限 ContentProvider
  提供临时授权文件。第三方云盘/外部文档提供方、其他厂商与版本、长期省电策略
  仍待专项。iOS 文档文件夹已覆盖的范围见前文，其他资源目录提供方仍待验收。
  本轮没有更改系统安装安全设置、屏幕尺寸或正式书库。
- 2026-11-18 用户将第三方云盘提供方和长期省电策略验收降为低优先级，保留
  待验收状态，不作为当前交付前置条件。云盘专项包含临时文件授权、系统分享与
  资源目录交接；长期省电专项同时适用于系统朗读、本地音频与 EPUB 配音。

## 书籍直链导入

- `PublicationUrlImporter` 由 Provider 装配，书库与书源本机卡片提供 HTTP(S) 链接入口。
  手工导入完成后留在书库。HTML/XHTML 链接进入正文剪藏，Markdown 链接提示选择文档文件夹。
- `HttpPublicationUrlImporter` 流式下载到临时目录，按响应文件名、URL 和 MIME
  判定格式并规范化跨平台文件名，再复用托管导入。响应头等待及正文传输均可取消，
  进入提交阶段后禁用取消，结束后清理临时文件。失败保留表单供重试。
- 首次保存出版物时，同一事务保存持久化来源，避免临时路径删除后重试产生重复书籍。
  相同 URL 命中已有可读文件，书籍直链不同 URL 的相同内容通过 `fbooks-shared` 身份关联。
  托管文件缺失时复用修复流程并保留书籍 ID、进度与批注。
- URL 的 user-info 转为内存 Basic 认证头，保存前移除 user-info。有账号的来源以
  `fbooks-url-account` 摘要身份隔离缓存，摘要包含脱敏 URL 与用户名，密码不参与
  持久化。来源身份后续补齐失败时，重试先查已保存来源，避免再次复制。
- 修复正文时删除旧 `fbooks-shared` 身份并按实际托管内容重算，防止旧文件错误命中。
  替换本地文件来源时保留账号摘要等逻辑来源资产。
- macOS 原生验收使用真实 HTTP、界面回调与 Drift，覆盖 TXT 下载、去重、HTTP/SQLite
  失败重试、认证脱敏、取消、三尺寸、明暗主题，以及服务停止后的新进程离线续读。
  验收驱动注入路径、UI 与帧调度。其他格式由导入及 MIME 回归覆盖，移动设备待验收。

## 网页正文剪藏

- 用户确认采用正文与正文图片范围。`HttpWebArticleClipper` 下载静态 HTML/XHTML，
  `extractWebArticle` 在工作 isolate 中优先按文章/主内容语义及文本、链接密度选择正文，
  同时覆盖旧式表格和换行文章。移除导航、页脚、推荐、表单、隐藏内容、脚本和页面样式。
  保留标题、作者元数据、段落、列表、表格、代码、图片说明与可识别的正文脚注。
- 图片按响应最终地址和 HTML base 解析，识别常见延迟加载属性、srcset/picture 与
  内嵌 data URI，相同资源只下载一次。PNG、JPEG、GIF、WebP、BMP 验证解码后写入
  本地资源，正文图片引用改写为包内路径。沿正文链接下载其他网页的行为未纳入本阶段。
  后续 SVG 接入沿用同一图片入口，按 SVG 最终响应地址下载相对栅格资源并内嵌，
  内联 SVG 转为独立图片资源。资源缓存及 100 图边界同时覆盖嵌套图片。
- 正文与图片全部成功后，复用 `LocalDocumentAssetWriter` 生成 `.fbooksdoc`，沿用
  HTML 的目录、搜索、稳定范围、批注、计时与备份。首次事务保存源 URL/账号摘要，
  同 URL 重试复用既有文档，文件缺失时保留书籍身份修复。修复来源使用持久化来源，
  避免将本轮临时入口加入书库。不同网页 URL 分别保留各自快照。
- 共享下载器逐跳解析最多五次 HTTP(S) 重定向，正文图片相对路径以最终地址为准，
  Basic 凭据逐跳限定最初同源。跨域图片与跨域重定向不携带正文账号凭据。
- 资源阶段可取消，任何必需图片失败均保留输入并中止此次提交，临时文件会清理。
  正文提取和图片解码在工作 isolate 中执行。实现采用正文 8 MiB、单图 16 MiB、
  总下载 64 MiB、100 个独立图片、单图 4000 万像素及 DOM 深度/节点数边界。
- 动态加载、登录后页面和正文识别失败会显示错误。SVG 图片与内联 SVG 已按受控
  图形配置接入，校验失败中止剪藏并保留表单。未引入浏览器或脚本执行环境。
- 2026-11-16 静态分析、全量 957 项测试及 macOS Release 构建通过。macOS 原生
  图文剪藏、去重、图片/SQLite 失败重试、取消、真实指针选文批注、搜索、目录、
  三尺寸和明暗主题检查通过，停止本地 HTTP 服务后全新进程恢复锚点 524 与图片。
  隔离 ZIP 恢复后的图片和批注范围已验证。公开英文文章的真实下载与阅读已验证，
  另核对 MDN 和中文图文周刊的提取首尾及资源列表，当次 MDN 的 SVG 图示尚未接入。
  原生验收注入 UI 回调、生命周期及帧调度，Android/iOS 物理设备仍待验收。

## SVG 图形与定位

- SVG 的当前图形、资源与失败配置见[EPUB 呈现配置](epub-rendering-profile.md#svg-图形)。
  `LocalSvgImage` 在图片进入 Flutter 呈现前规范化与校验，包内章节在阅读工作 isolate
  中处理。文档包快照包含 SVG 引用的包内栅格图片，备份直接复用现有文件打包。
- `FlowBlock.image` 增加可选媒体类型和固有尺寸，保留既有栅格图片调用方式。
  `ReaderImage` 在 SVG 解码前提供固定比例尺寸，图形排版继续进入原有分页测量。
  [ReaderSvgLoader](../lib/features/reader/presentation/reader_svg_loader.dart) 在编译已清洗的
  SVG 时将受限的逐字横坐标列表展开为单坐标片段，不改动原始字节、转换缓存或正文索引。
  分页器以 `RenderSemanticsAnnotations.image` 容器记录完整图像区间并停止下探，
  将矢量画布、位图及失败占位统一视为非正文图形，避免切开图形及采集图内字形。
- EPUB 的 SVG 文字在阅读、搜索与链接坐标中统一排除，图片本身保留外部章节锚点。
  矢量文字由画布呈现，正文选文和批注继续使用实际可选择文字的规范坐标。
- EPUB 字节资源在进入类型化 SVG 适配器前转为 `Uint8List`，兼容解析器返回的
  普通 `List<int>`。损坏的 SVG data URI 只产生图片失败状态，周围章节保持可读。
- 2026-11-16 静态分析、全量 970 项测试与 macOS Release 构建通过。删除本轮 EPUB/
  HTML 源样本并停止 HTTP 服务后，全新进程分别恢复 EPUB、HTML、网页快照的锚点
  1159、1782、1781，规范文本、SVG 组件和批注均已核对。暗色书库与本地 SVG 封面
  已检查，既有书籍 ID 均保留。原生验收沿用 UI/生命周期/帧调度注入，移动真机待补。

## 本机传输任务

- 书库提供统一传输任务入口，任务页分为全部、下载和 Wi-Fi 传书，活动任务显示数量。
  每本书保留同一任务身份，连续显示传输、导入、已入库、重复、失败、取消或跳过。
  关闭任务页不取消处理；失败任务可重试，Wi-Fi 导入失败保留原文件并允许明确跳过。
- `TransferTasks` 和 `TrackedDownloads` 由 Provider 装配，接入 OPDS、Mansou 导出、
  Audiobookshelf 和链接导入。复用原下载器的凭据、取消、文件回滚和持久化提交边界；
  同一远程目标的活动本机请求合并，失败重试更新原任务。提交已成功时，以成功结果为准。
  书源内的 Mansou 服务器下载结果仍独立管理，不混作本机传输进度。
- 任务展示历史限本次 App 会话，不承诺下载跨进程断点恢复；Wi-Fi 已落盘的待导入
  文件仍按原收件日志跨进程恢复，恢复后重建任务。清除历史保留活动和失败任务；
  活跃接收会话内的已清除 Wi-Fi 结果仍可供浏览器确认，不因清除界面历史丢失入库回执。
- Wi-Fi 是免配置的临时批量导入入口；远程书源用于长期书库访问。不按书籍数量或固定
  队列容量限制批量传书，依据实际空间保护接收过程。

## Wi-Fi 传书

- 书库「添加书籍 → Wi-Fi 传书」先进入传输任务页，再点击「开启接收」打开地址选择窗口；
  接收运行时的工具栏按钮可直接打开窗口。用户选择本机 IPv4 地址并手动开启临时 HTTP 服务。
  端口由系统分配，每次开启生成八位连接口令，口令仅保存在内存。接收窗口明确
  提示传输未加密、仅在可信局域网使用；入站 HTTP 接收不需要关闭 iOS ATS。浏览器页面
  提供中英文提示、多选清单、逐本上传与入库确认、进度和结束批次。单文件上限 2 GiB，同时
  接收一份文件，正在接收时的其他上传返回忙碌，浏览器可稍后重试。
- [2GiB真实边界与提前拒绝](validation/wifi-maximum-early-rejection-20261129.json)已验证
  默认上限的chunked完整字节/独立SHA及仅超限请求头413。提前响应先订阅丢弃未用正文，
  响应关闭后取消，避免Dart HTTP自动排空未完成正文才返回；正常接收复用原订阅。
- [实际chunked超限契约](validation/wifi-chunked-overflow-contract-20261129.json)另验证无
  Content-Length实际接收2GiB+1字节后413、未提交目录清理及同服务下一上传202恢复。
  使用隔离临时目录和真实回环HTTP，无产品变更；不代替无线网络或首次授权验收。
- 当前接收 CBZ、EPUB、PDF、TXT、MOBI/AZW3、FB2/FBZ/FB2.ZIP。需要配套资源
  目录的 Markdown/HTML 继续通过已有文件夹入口导入。HTTP 入口提供静态上传
  页面和带口令上传，校验所选地址的 Host、同源 Origin、文件名及实际接收长度。
  每分钟最多允许十次错误口令尝试，已知长度和分块上传均执行大小限制。
- 数据经流式写入应用支持目录 wifi-inbox，文件刷盘后写版本 1 manifest.json，
  再把 .partial-* 原子重命名为 batch-*。202 响应表示批次已进入持久化队列。
  导入成功后先重命名为 .finished-* 再删除，启动时继续清理中间目录。导入
  失败写 deferred 标记并保留原文件，用户重试后重新消费。清理失败保留可重试
  状态，队列目录暂不可用时也允许修复后重新初始化。
- 系统分享由 CompositeSystemFileOpenSource 确认批次；Wi-Fi 独立消费并确认收件批次，
  分别处理成功、延期及重试。OpenSystemPublications 继续使用文件内容身份查重，
  PublicationImportCoordinator 串行处理托管导入。原系统请求沿用单文件直读，
  Wi-Fi 由独立 `WifiImportWorker` 消费，收到文件后自动导入，不等待接收窗口关闭，
  不操作导航、不弹出全局导入模态，也不打开阅读器。系统分享保留原有草稿和导航保护。
- 浏览器先通过带口令的 `/batch` 登记文件名、大小和客户端请求身份，登记请求限制
  256 KiB 元数据，不设置书籍数量配额。同一请求重发返回同一清单；变化的清单拒绝。
  `/upload` 绑定清单任务，校验名称／大小及顺序；202 只表示落盘，浏览器继续查询
  `/tasks`，确认入库或重复后才上传下一本。失败暂停，可重试原任务或明确跳过；
  导入失败重试复用原文件，上传失败重试需原浏览器重新发送。结束批次取消尚未上传
  的文件和当前接收，已落盘文件继续导入。重开接收会话后旧口令与未上传清单失效。
  兼容的无 `taskId` 单文件 `/upload` 不加入该批次的 `/tasks` 列表；它仍登记本机会话的
  全局传输任务，可在原生任务页查看入库结果，不能用批次列表为空判断该单文件上传丢失。
- 正式 Provider 通过 `disk_usage` 1.0.0 按收件目录查询实际可用字节数；该依赖声明
  支持 Android／iOS／macOS／Windows／Linux。Apple 宿主资源声明磁盘空间检查用途
  E174.1，不采集或上传容量数据。上传前预留剩余上传字节、最大待导入单文件副本和
  512 MiB 安全余量，每接收约 8 MiB 及落盘后复查。空间不足返回 507，容量查询失败
  返回 503，不将未知当作无限空间。拒绝时清理当前未提交文件，保留其他批次。
  这是接收空间保护，不保证所有格式解析或其他进程并发写入都不会失败；实际 I/O
  错误仍遵循原失败与清理路径。
- 接收状态由独立服务持有，关闭传书窗口后可继续接收。Android/iOS 进入 hidden、
  paused 或应用 detached 时停止接收并清理当前未提交上传，已提交批次保留。
  返回前台后由用户重新开启。各平台空闲 10 分钟自动停止并清除地址与口令；有效上传
  以及待导入／导入期间暂停空闲计时，处理成功或延期失败后重新计满 10 分钟。自动停止保留已提交批次，
  旧会话计时回调不能停止新会话。页面访问与无效上传不会延长空闲时间。
  桌面端也可由用户停止或在应用退出时结束服务。
  HTTP监听流因网络变化结束或报错时，同样终止会话、清除失效地址/口令并允许重新开启；
  收尾与start/stop串行，按服务器实例识别旧回调，避免旧会话结束事件停止新会话。
  macOS Release 声明入站网络沙盒权限，iOS/macOS 声明本地网络用途。
- 2026-11-17 macOS 原生窗口覆盖 390/800/1280 三尺寸，Edge 实际上传、口令拒绝、
  去重及 SQLite 只读失败后的新进程重试通过。验收书库为 43 本，既有 PDF 保留。
  Android 独立验收包经真实局域网接收电脑浏览器的 TXT/EPUB，四本有效正文和
  空 TXT 均已核对。浏览器收到 81,920 字节后取消并清理，系统桌面切换在接收
  512 KiB 后停止服务，返回前台保持停止。数据库失败批次冷启动后保留，主动
  重试恢复。验收结束时两端接收服务均已关闭。
- 2026-11-18 River 的 iPhone 12 独立 Debug 包通过真实局域网接收电脑 Edge 的
  两本 TXT 与一本 EPUB，错误口令、内容去重及手机端正文核对通过。接收 512 KiB
  后切到系统设置，在真实 paused 生命周期停止服务，回到前台保持停止。新进程
  保留三本正文，待导入队列为空且未启动接收。使用现有网络授权状态，未覆盖首次
  授权提示与拒绝。验收结束已停止接收，本地 ABS 测试服务也已关闭。
- [2026-11-29真实回环契约](validation/wifi-streaming-concurrency-contract-20261129.json)补64MiB
  流式接收、并发409及SHA精确、同进程服务重建队列恢复；TCP接收64KiB后主动断开
  会清理未提交目录，接收槽释放后下一本可直接上传。19项模块及分析通过，无产品修改；
  不替代2GiB上限、新OS进程、正式导入或真实无线性能验收。
- iOS Wi-Fi接收器目前只列接口并对手选IPv4做HttpServer.bind、接受电脑的传入TCP，
  没有Bonjour/主动连接。[Apple TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
  明确这类入站TCP不要求Local Network权限，因此不以首次授权/拒绝弹窗作为其门槛。
  这不适用于主动访问局域网OPDS/Mansou或未来Bonjour；usage description仍保留。
  [新身份真机前置](validation/wifi-ios-inbound-privacy-applicability-20261201.json)首次启停
  无系统许可操作、12表空库保持，但跨子网Mac直连5秒超时，未完成HTTP/收书，不称
  权限拒绝或AP隔离。Linux Release 已在隔离网络验证口令拒绝、上传断开后恢复、
  重复收书和停止监听。Windows 接收端已分别通过 SSH 隧道和局域网 NAT 映射验证上传。
  接收端要求 Host 与监听地址及端口一致，若请求带 Origin 也必须同源。直接访问映射地址
  会返回 403，映射测试由客户端保留原始 Host 和 Origin，浏览器直连需使用可路由的监听地址。
  流式上传中途发现空间不足或
  容量不可读时先清理临时文件并发送错误响应，最多再等一秒排空在途数据，降低 Windows
  连接重置导致错误响应丢失的风险。局域网直连、网络切换、AP 隔离及真实磁盘耗尽仍待验。旧“首次授权未测”是历史记录，以本适用性校正为准。
  HTTP 故障、超限、取消、初始化失败、导入失败恢复及清理日志有自动回归覆盖。


## MathML 公式与选文

- `mathml_formula.dart` 在 data 层将受控 Presentation MathML 转换为 `FlowFormula`。
  语义文档使用公式块、行内对象和表格单元格内容，EPUB 过渡 HTML 使用适配器生成的
  专用标签，两条路径共用 `ReaderFormula` 与离线字体。结构、预算与降级见
  [呈现配置 v7](epub-rendering-profile.md#mathml-公式)。
- 公式的图像语义容器同时承担分页整体测量和内部字形排除。未知结构显示公式失败
  提示，公式内部暂不进入普通正文选文、搜索与稳定范围，周围文字继续保持定位。
  EPUB 含公式的首标题保留正文，阅读、搜索与链接解析采用同一提取规则。
- Flutter 的 `Text.rich` 段落代理与直接 `RichText` 可能报告不同的行内对象偏移。
  `FlowTextIndex` 同时生成片段原始偏移和已去除占位符的段落偏移候选，继续要求
  完整规范正文一致、原文相符且候选范围唯一。重复文字无法唯一确认时拒绝写入。
- MathML 伸缩围栏、根式依赖布局阶段计算。公式表格提供有限列宽，避免固有宽度
  查询下探到 `LayoutBuilder`。源码与备份保留原文，公式字体随应用发布。


## 文字阅读方向

- `FlowDocument.pageDirection` 承载 EPUB 明确的页序声明，旧格式默认自动。
  `resolveFlowReadingDirection` 在 application 层执行单书、书内、全局的优先级，
  设置面板继续编辑原始偏好，阅读器消费解析后的方向。
- 原始 OPF 区分缺省与 `default`，避免解析器的布尔折叠将 default 当成 RTL。
  `TextReadingPreferences.direction` 作为版本 1 JSON 的可选字段保存，缺失或未知值
  采用自动，既有全局和单书设置及备份无需数据库迁移。
- 双页物理位置、静止合成与卷曲四面贴图采用同一方向，输入通过既有
  `ReaderAssistance` 和 `ReaderTapRegion` 解析。逻辑页码及规范正文保持源顺序。
  方向变更加入测量与页面缓存身份，原有文本范围负责重排与重开。
- 语义块方向允许继承或显式 LTR/RTL，EPUB `dir` 声明在呈现时映射为文字方向。
  真实拖动选文覆盖 EPUB、语义块和 TXT，macOS 系统字体的右键选词同时覆盖
  阿拉伯语与显式 LTR 段落。


## 语义列表的装饰坐标

- `FlowListMarkerMode.text` 默认保留既有语义格式的正文与标记，适配器可显式选择
  `decoration`，将编号排除于正文及锚点累计，同时保留显示。此参数是派生文档契约，
  不是阅读设置，不写入数据库；正式 EPUB 暂未切换，旧格式坐标保持原规则。
- 装饰使用禁用选文的 WidgetSpan 和 `FlowTextDecoration`。分页测量保留其边界，
  不收集装饰中的字形；原有正文占位符规范化、批注与重排逻辑继续复用。
- 2026-11-19 静态分析、1325 项测试及 macOS 三尺寸日夜配色、真实 SQLite 批注、
  字号重排、来源删除与新进程恢复通过。macOS 使用真实 EPUB 章节的 Provider
  投影、Flutter 指针注入和正式批注回调，验证旧偏移 9 及两条 resolved 范围。
  完整迁移条件与此阶段边界见[流式核心](flow-reading-core.md#已完成列表标记与正文边界)。

## 版式声明与降级提示

`FlowChapter.layoutFeatures` 保存当前章的固定版式和竖排声明。EPUB 从原始 OPF
取得全书与单项布局，`flowHtmlLayoutFeatures` 复用受控选择器和 CSS 级联，HTML
文档在同一语义解析结果中携带声明。包内样式先展开，缺失样式时保留可用正文和
已识别的包声明。字体装配在重建章节时继续传递声明集合。

[固定版式正文](epub-rendering-profile.md#固定版式正文)与预览共用 `FixedPageLayout.prepare`。
`TextReadingPreferences.epubPageLayout` 随全局及单书设置保存。旧设置、缺失值和未知值按可重排处理。
[固定页视口](../lib/features/reader/presentation/flow_fixed_reader.dart)只接收已核对的整章索引和可恢复位置，
点选范围经正文带映射回原章。异步校验期间不提前写入进度，邻页预读不参与定位。
双页只使用 `FlowFixedSpreadSource` 提供且经单页检查的相邻位图，配对失败保留当前页。
[固定页文字](../lib/features/reader/presentation/epub_fixed_page.dart)按转换后的段落字体列表测量和绘制，
只读已注册的字体，不从预览 CSS 再取字体文件。点击时按当前变换将屏幕误触距离换算到页面坐标。
相邻不同范围不能唯一判断时进入缩放预览，仍需通过原文范围校验才能定位。

[竖排正文](epub-rendering-profile.md#竖排正文)与手动预览共用分列和命中规则。
`TextReadingPreferences.epubWritingMode` 随全局或单书设置保存。仅当整章原文与当前索引一致且位置可恢复时，
[章节渲染器](../lib/features/reader/presentation/flow_reader_page.dart)才切换到竖排视口。
分列、分页与滚动偏移只用于显示。多章阅读通过 `FlowBookSelectionBand` 将临时范围还原为来源章节，
切换排版时重新投影最近的原文位置。批注沿用原有来源证明和引文校验。
竖排引号替换仅影响绘制。混排选区按规范索引定位，复制和批注从原文取回区间内的空格，见[实书节选验收](validation/epub-vertical-books-20261220.md)。

横排降级时，阅读器在声明版式的章节开头显示单个 `FlowLayoutNotice`。分页测量将显示标题和提示计为
两个非正文段落，提供“预览布局”或“预览竖排”时再计入按钮文字。提示与按钮均禁用选择，
搜索、批注和跳转继续使用规范正文。
标题与提示共享正文起点。滚动模式下，若当前锚点仍在非正文区域，
[阅读视口](../lib/features/reader/presentation/flow_content_viewport.dart)在同一窗口重测时保留滚动偏移，
避免图片解码或关闭预览后跳到第一段。显式定位、正文重排或窗口尺寸变化后按正文坐标恢复。

EPUB 语义转换产物不保存预览 XHTML。通过章节兼容性检查且原始会话的固定输入
SHA-256 与产物来源一致时，含单独声明固定版式或竖排的章节时保留原始会话，关书时一并释放。
加载这些章节时通过 `FlowFixedLayoutSource` 向原工作 isolate 请求该章原文，
单图、图文、分组正文及多栏页可将头部唯一的无条件包内样式表内联到预览副本，文件上限 16 KiB。
[原会话](../lib/data/reader/local_flow_reading_session.dart)不跟随 CSS 导入，也不忽略缺失的样式。
一般页面的原文和展开后的副本均不得超过 256 Ki 个 UTF-16 码元。
静态叠图单独限制包内共享样式。仅当非竖排原文不超过 16 Ki 个码元、2 至 16 张图片均为
`body > div > img` 时，允许内联一份最多 512 KiB 的样式表，展开后最多 528 Ki 个码元。
预览输入只放在内存字段 `FlowChapter.fixedLayoutHtml` 中。
[竖排正文和预览](../lib/features/reader/presentation/epub_vertical_preview.dart)复用该只读输入。
原会话可忽略授权链接及备用样式表，仅内联唯一的无条件包内样式表。
预览重新核对整章列序，按源码顺序匹配 `FlowTextIndex`，基字和注音分别保留原坐标。
纯英文行与混排段落中的英文单词用相同的字体样式测量、绘制和命中字形。
单词宽度仅在本次布局内复用。换列保留每个字符的原文位置，空格不生成定位。
纵中横数字按一格排版，命中范围覆盖组合前的全部数字，后文偏移按原字符数计算。
竖排预览每次打开默认连续滚动。可选分页复用同一套分列和命中规则，按可用宽度分组，
末页按列序靠右或靠左排列。切换模式或重排时用列首原文偏移恢复可见内容，另行保留章末状态。
预览模式和页码只在当前路由内有效，不写入正文偏好。
长按选取时在预览路由保存起点和选区，锁定滑动。分页模式按长按起点的原文偏移确定起始页，
底部按钮只允许从起始页到相邻页或返回，翻页清除终点。反向选取时仍以长按处为准。
连续滚动视图保留隐式滚动标记，
避免 iOS 在选取和取消之间替换无障碍容器。按原文偏移合并两个完整命中范围，
仅对当前可见文字绘制高亮。取消、重排或连续滚动模式下辅助功能移动视口时清除临时选区。
确认后沿用单击的 TextOffsetLocator，
复核会话、章节、定位请求和正文修订。列号、预览滚动位置与替代字形不写入阅读进度。
读取失败或无法完整映射时仍可阅读可重排正文。兼容路径可使用现有 `transitionalHtml`。
单图及图文预览只使用已核对原文的转换会话，复用当前章唯一的图片块，不按图片路径再次读取。
内联 SVG 可复用无背景分组内的单个已清洗图片块，原文只用于检查页面结构、尺寸和样式。
SVG 预览沿用 `ReaderImage`，不加载额外资源，图内文字不参与正文定位。
[静态叠图](../lib/features/reader/presentation/epub_fixed_layers.dart)在后台核对页面和样式，
按源码顺序关联转换后的图片块或无背景、无装饰的单图分组，再按层序稳定排序。打开后按图框尺寸串行解码，
每层完成或失败后显式释放编解码器、图像描述符和输入缓冲区。
预览路由通过 `RawImage` 绘制，不写入全局图片缓存。缩放容器因旋转、窗口变化或复位重建时，
通过同一画布的 `GlobalKey` 保留已解码的句柄。画布销毁时释放所有句柄，晚到的图像也立即释放。
整页位图上的普通段落与无图页面的分组正文按原文顺序校验语义块和 `FlowTextIndex`，
共享测量与绘制样式。分组段落的位置按实测高度及段后距累加，独立页码沿用自身坐标。
封面首个 `h1` 已由转换器提取为章节标题，仅在与原文一致时绘制，不参与正文命中或偏移计算。
[图文可见性检查](../lib/features/reader/presentation/epub_fixed_visibility.dart)由 `FixedPageLayout.prepare` 异步完成。
封面和普通图文页将同一底图按白底合成，比较有字和无字时各行命中框内的像素。
检查图长边最多 1536 像素，文字与命中框按实际解码尺寸缩放，不改变原图和原文位置。
纯位图不做此比较。无图分组若指定纯白文字，在同步解析时直接回退。
[多栏预览](../lib/features/reader/presentation/epub_fixed_columns.dart)复用正文已注册的字体，
按源码顺序测量悬挂首行和续行，保留整段范围。若有底图，先用相同字体绘制临时字形蒙版，
再由后台任务解码唯一的语义图片块并检查文字覆盖区域。预览不重新读取字体或图片。
检查失败时保持可重排正文。阅读器仅在组件仍挂载且检查请求仍为当前请求时显示入口。
预览仅保留本次布局的行范围和正文坐标，命中后沿用原有章节修订校验，不持久化画布坐标。
横向纯位图预览通过 `FlowFixedSpreadSource` 按需查询[相邻物理页](../lib/data/reader/epub_layout_features.dart)。
原工作 isolate 核对 OPF、显式方向和相邻项路径，转换会话读取相邻章并复用单页校验。
切换只影响本次预览，不修改正文单双页偏好或翻页方向。
预览关闭后，只有点选文字且会话、章节、定位请求和正文修订仍有效时才跳转。
[EPUB 呈现配置](epub-rendering-profile.md#固定版式与竖排评估)列出支持范围。

## EPUB 双引擎规划

EPUB 与可重排 KF8 共用 Flutter 标准阅读。格式适配器解析章节和书内资源，标准阅读负责
常用 CSS、正文分页和图文音视频混排。WebView 负责需要保留空间关系的复杂版式。
EPUB 和未加密可重排 KF8 均支持按章自动选择以及原版跨章翻页、目录和书内链接跳转。换章时重新核对来源并授权资源。
两种格式在标准阅读和原版中都不执行出版物 JavaScript。宿主调用的内置定位、分页和缩放脚本
由应用提供，书籍不能提供或替换这些脚本。

自动模式按[章节重排后的可读性](epub-rendering-profile.md#按章选择引擎的目标)判断。
例如，段内图标可随文字换行时应留在标准阅读，依赖底图坐标的文字标注应优先用原版。

EPUB 与可重排 KF8 默认使用 Flutter。iOS、macOS、Android、Windows 和 Linux 可从工具栏打开[原版阅读](../lib/features/reader/presentation/epub_original_page.dart)。
全局及单书偏好分别保存引擎、排版和翻页方向。自动模式优先用 Flutter 显示普通章节，
固定页、无法完整分列的竖排、依赖空间关系的标注与对照栏，以及缺图或丢失段内图位的混排可进入原版。
转换器在拆块前识别同一段内的图片和正文，独立图片与另起的图注不会合并判断。
关闭原版后，标准阅读停留在返回的目标章，即使在原版内换过章也不会立即重开。
原版返回有效原文位置或明确指定的章首时，标准阅读收起工具栏，避免遮住目标首行。取消或加载失败且没有返回位置时，保留原界面。
从标准阅读切到另一章时重新判断，回访同样适用。见[混合版式验收](validation/epub-mixed-layout-20261219.md)。

[原版视图](../lib/features/reader/presentation/epub_original_page.dart)通过 Flutter Platform Views 直接嵌入
[Apple WKWebView](../ios/Runner/EpubOriginalView.swift) 和 [Android WebView](../android/app/src/main/kotlin/com/github/vonhezhou/fbooks/EpubOriginalView.kt)，
经 MethodChannel 调用打包的定位脚本。未接入 epub.js 或第三方 Flutter WebView 插件。
[桌面视图](../lib/features/reader/presentation/desktop_original_view.dart)在正文区域嵌入原生子窗口，
弹窗和预览路由覆盖时隐藏。Windows 按设备像素比将正文框换算为物理像素。
Linux 在 GTK 的 `get-child-position` 回调中直接分配正文矩形，避免网页的首选高度在缩放后盖住底栏。
[Windows](../windows/runner/epub_view.cpp)用 WebView2 的 InPrivate 控制器拦截虚拟域请求，
[Linux](../linux/runner/epub_view.cc)用 WebKitGTK 临时上下文处理自定义协议。两端都按章开关通道，
只把本章清单允许的资源交给视图，限制导航，禁用作者脚本，并通过响应头设置内容安全策略。
WebView2 仅为可测量的可重排整章启用脚本引擎和网页消息，供宿主监听短按与窗口变化。
解析器清除书内脚本和事件属性，所有资源响应再通过 `script-src 'none'` 阻止执行。
宿主只接收当前章地址发来的视口坐标。固定页和分窗章关闭脚本引擎和网页消息。
定位脚本跨调用保留同一页的分页状态。验证范围见[桌面原版阅读记录](validation/desktop-original-20261224.md)。

原版默认连续滚动，完成整章映射的普通从左到右横排可在当前会话切换 CSS 多栏分页。
翻页使用当前栏宽，跨章仅接受明确的边界回执。加载失败后重试保留跳转目标，回翻时恢复上一章末页。旋转和缩放按原文偏移重新定位，栏号不写入进度。
固定页、竖排和无法核对的章节保留原显示方式。见[横排分页真机验收](validation/epub-original-pagination-20261222.md)。

[原版会话](../lib/data/reader/local_epub_original.dart)核对原件摘要，用章节来源键唯一匹配 OPF 和 spine，
在独立 isolate 按需读取本章 XHTML 及声明的样式、图片和字体。Apple 使用非持久 WKWebView 和自定义协议，
Android 拦截本章虚拟域请求。两端都禁用书籍脚本和外部网络访问。
[定位函数](../assets/reader/epub_position.js)由应用打包，定位与批注命令只接收有边界的数字偏移、颜色编号和视口比例坐标。
Apple 在隔离环境执行。Android 仅在可测量的可重排整章加载到定位函数时启用 WebView JavaScript，
所有书籍响应通过 CSP `script-src 'none'` 禁止页面脚本和内联事件，不向页面暴露原生接口。
固定页、窗口章节和定位资源缺失时 Android 继续关闭 JavaScript。
关闭后停止处理请求，等待读取 isolate 退出并释放快照。

在 iOS 和 macOS 上，可重排 EPUB 和 KF8 在全屏转场期间先准备章节，入场动画结束后再创建 WebView，
避免视口高度变化导致首次恢复位置时拿不到 WebKit 回执。固定页沿用原有创建时机。
AppKit 创建的 WebView 初始大小为零。macOS 宿主在隔离脚本中等待视口宽高均为正，
再测量文档并通知阅读页就绪。见 [iPhone 复核](validation/epub-cross-engine-position-20261220.md#iphone-epub-中段视口复核)
和 [macOS 切换复核](validation/epub-cross-engine-position-20261220.md#2026-12-30-macos-原版视口与连续朗读)。

原版完成视口映射时，屏幕可能仍未显示正文。对比双引擎首帧时，以截图确认目标引擎正文可读的时间为上界，
分别记录宿主和 WebKit 各进程的 RSS。采样口径和章节资源读取失败后的接续结果见[性能与恢复验收](validation/epub-original-performance-recovery-20261220.md)。

iOS、macOS 和 Android 的[原文接续](../lib/application/reader/epub_original_position.dart)复用 `FlowTextIndex` 和 `TextOffsetLocator`。
可重排整章的 DOM 和 Flutter 规范文本须完整相等，最多 262,144 个 UTF-16 码元和 4,096 个 DOM 文本节点。
定位计数沿用 EPUB 转换规则，首个 h1/h2/h3 不含 MathML 时作为独立章标题排除，仍在原版显示。
打开时按已校验的原文范围恢复。关闭时将首个可见字符映射回原文，滚动坐标只用于判断视口是否移动。
打开原版后没有跳转或滚动时保留原进度。通过目录、书内链接、翻页、书签或批注跨章跳回入口章时，新视口已在目标位置，
即使没有再滚动也按首个可见字符接续。章末受滚动范围限制，首个可见字符可能早于目标引文。
窗口尺寸变化、内容改变、固定页或无法核对时仍保留原进度。换章后可明确选择从章首进入标准阅读。
见[跨引擎定位验收](validation/epub-cross-engine-position-20261220.md)。

原版与标准阅读共用批注仓储、来源证明、迁移流程和[批注面板](../lib/features/reader/presentation/reader_annotations_panel.dart)。
可核对的整章支持选中文字后点高亮或添加笔记。选区必须落在本章已核对的文本节点，不能包含被移除的章标题、
截断代理对或只有空白。新建前再次核对原文引文和来源证明，失败时不落库。通过批注列表可改色、编辑、删除和跳转。
原版一次只能选本章，已有跨章批注按当前章投影。

两套引擎都订阅 `flowConfirmedHighlightsProvider`，只显示当前会话来源有效的持久批注。
原版通过 CSS Custom Highlight API 绘制，每章最多 4,096 段。宿主接收数字三元组，不接收笔记或引文。
缺少该 API 时保留批注列表和编辑入口。固定页、窗口章节及无法核对原文的章节不提供原版选文批注。

iOS 定位只滚动一次，等待 WebKit 合成后复核可见原文，避免把上一次滚动回执当作新位置。
单击已绘制高亮时，宿主按视口比例查询实际文字行框。批注列表未变化且只命中一条时打开原编辑器，
重叠时打开批注列表。触屏拖动、长按、链接和未取消的选区不触发编辑。

原版复用朗读和 EPUB 同步音频播放器。只有读到可验证的视口位置才提供从当前位置朗读。
播放器按已有跟随开关驱动当前阅读页，开启时按章节来源键切章，在可核对整章内按原文范围滚动。
播放时的临时高亮沿用批注的范围校验，暂停后移除，不写入批注库，也不作为编辑目标。
同步音频使用应用内的 SMIL 播放流程，WebView 仍不加载独立音视频资源。

EPUB 和未加密可重排 KF8 的标准阅读按正文顺序显示音频控件和视频预览。
[正文播放器](../lib/features/reader/presentation/epub_media_player.dart)进入视口后加载，默认暂停，
离屏释放。播放控件不计入正文定位，播放时间不写入阅读进度。
两种格式的原版播放链接只传回章内编号，由应用弹窗播放，WebView 禁用书籍脚本、外网和直接媒体加载。
生成编号前仅保留音视频的回退正文，排除样式和 SVG 内部文字。回退子树中的链接和图片不占用原版编号。

`LocalEpubOriginal` 核对原件与阅读快照，仅读取当前章引用且在 OPF 声明的包内资源。
KF8 通过 [MobiFlowBook](../lib/data/reader/mobi_flow_book.dart) 解析本章引用的 AUDI、VIDE 记录。
[媒体格式检查](../lib/data/reader/epub_media_format.dart)核对容器签名，实际编码支持取决于本机解码器。
资源缺失或解码失败时可尝试下一候选来源，所有来源失效仍可继续阅读。

[媒体控制器](../lib/data/reader/epub_media_controller.dart)在 Android、iOS 和 macOS 使用 `video_player`。
Windows 和 Linux 的音频沿用 `JustAudioEngine`，视频用 `media_kit` 软件解码并通过
`media_kit_video` 输出 Flutter 纹理。创建纹理时主动请求下一帧，避免静止页面一直等待。
每次播放独占临时目录，关闭时先释放控制器再删除目录。
见[桌面验收与未覆盖项](validation/flow-inline-media-20261224.md)。

原版按正文顺序给 `img` 和 SVG `image` 引用的本地图片编号，每章最多 4,096 项。
只接收 OPF 已声明且包内存在的受支持图片，清除原书伪造的编号。预览按编号向当前章请求，
独立 SVG 先经过 `LocalSvgImage` 清洗。[图片查看器](../lib/features/reader/presentation/epub_original_images.dart)
支持缩放、复位和前后切换。带链接的图片优先跳转，可从“本章图片”单独查看。

可测量的可重排整章支持点图和“阅读背景”。macOS 在 WebKit 隔离环境、Windows 在 WebView2 主文档监听可信短按，
仅向应用回传视口比例坐标。图片与高亮共用命中检查，链接、已有选区和拖动不打开预览。
固定页和窗口章节保留原书配色，仍可从菜单查看图片。

原版默认沿用原书配色。浅色、灰色、护眼棕和深色仅在本次原版阅读中跨章沿用，
不改写标准阅读偏好。切换时只在文档头更新颜色样式，保留正文节点、滚动位置和高亮范围。
详见[图片与主题验收记录](validation/epub-original-images-theme-20261219.md)。

原版工具菜单共用目录、书签和全文搜索。章内跳转须通过正文校验。添加书签显式读取当前视口首个可见字符，
不要求发生滚动，不可定位时不使用标准阅读的旧位置。iOS 与 macOS 可对已核对选区调用系统查词。
macOS 在应用内展示系统词典返回的释义。iOS 在系统确认有释义后打开词典面板，未命中时提示检查词典。
工具、选区、朗读和同步音频跟随的实测范围见[原版交互验收](validation/epub-original-interactions-20261220.md)。

[原版书内链接](../lib/data/reader/epub_web_chapter.dart)按当前会话来源键匹配目标，优先匹配完整路径和锚点，
再尝试唯一章节路径。外部链接、带查询参数的链接和有歧义的目标不启用。每章最多登记 4,096 个链接。
宿主拦截主文档点击并取消网页导航，仅回传本页编号。应用用当前会话的链接表查找目标，
与标准阅读共用锚点解析和脚注弹窗，支持跨章脚注、嵌套和回链。
CFI 仍由标准阅读处理。跨引擎验收见[跨引擎定位记录](validation/epub-cross-engine-position-20261220.md)。

## 本地配对音频

- 阅读器工具栏为现有书籍导入 MP3/M4A/M4B，多音轨按选择顺序排列。音轨独立于
  `ReadingLocator`，保存 SHA-256 修订、轨内毫秒位置、实际时长和速率。第一阶段
  以现有电子书配对为入口，独立音频书和 EPUB 包内 SMIL 配音共用媒体仲裁。
- `AudioController` 通过 `AudioEngine`、`AudioTrackRepository`、`AudioMedia`、
  `AudioFileInspector` 和 `AudioSelectionRepository` 编排。单一播放器串行执行命令，
  失效过期加载，每两秒和暂停/切换时保存，进程恢复为暂停。系统媒体仲裁通过独立
  中断失效另一引擎的命令，Provider 装配注册回调，避免反向读取控制器形成循环依赖。
- `SystemSpeechMedia` 统一持有 TTS 与音频的 `audio_service` handler、移动焦点与
  耳机中断订阅。Android/iOS/macOS 提供原生媒体控制，Windows/Linux 提供应用内
  控制。本地播放使用 `just_audio`，Windows/Linux 后端使用 `just_audio_media_kit`
  及平台解码库。初始化失败可重试并保留已创建的 handler。
  Windows 已通过虚拟音频设备验证 MP3 播放、暂停、定位和按保存位置重新加载，
  播放器组件已用实时时钟和正式引擎补验。远程桌面断开后，桌面会话可能没有音频输出，
  验收时需核实运行播放器的会话实际可用的设备。
  Linux Release 已通过 PulseAudio 虚拟输出验证 MP3 播放、暂停、定位和冷启动续播，
  M4A 和 M4B 已验证 AAC 音轨播放、暂停与位置保存。硬件出声和音质仍待实机确认。
  Android 发布版通过[资源保留规则](../android/app/src/main/res/raw/fbooks_media_keep.xml)保留按名称查找的
  通知与播放控制图标。变更控制项时同步核对 Release APK 的资源表和系统媒体会话，
  见[锁屏验收](validation/background-power-20261214.json)。
- iOS 连续播放切换引擎时，直接启动目标控制器，由共享媒体会话中断旧引擎并保存位置。
  先显式停止会释放音频会话，此时后台重新激活可能被系统拒绝（`CannotInterruptOthers`）。
  [真机对照](validation/ios-playback-handoff-20261215.json)分别验证这两条路径。
- 验收 EPUB 配音切换到系统朗读时，朗读入队后配音可能仍在播放。等配音进入 `paused`
  且朗读进入 `playing` 后，重新加载偏好，核对配音片段编号和资源内位置。朗读暂停后
  再次回读，确认位置未变。见[双端省电模式锁屏验收](validation/background-power-20261219.json)。
- `JustAudioFileInspector` 与 `JustAudioEngine` 共用 `loadAudioDuration`。后端 ready
  仍可返回未知时长；同一次加载返回 null 后，从重放当前值的 duration 流等待真实正时长，
  上限三秒，覆盖 Android 暂停态的一秒缓冲检查。订阅在加载完成后建立，避免复用播放器时
  误收前一文件时长；成功、截止、错误与销毁均释放订阅，已知零时长和后端错误保持失败。
  时长来自实际后端发现，章节标记仍仅用于导航。
- schema 11→12 显式创建 `StoredAudioTracks`，普通配对轨道与同 ID 的 `managedAudio`
  资产配对，正文解析入口仅选可阅读文件。导入先复制并实际解码整批音频，全部有效
  后事务提交，失败清理副本。内容去重，原文件重导入可修复丢失或被改写的资产，
  保留轨道身份与进度，修复事务比较旧 URI 以保护并发替换。
- 书籍编辑保存保留数据库当前音频资产，旧快照无法复活已删除音轨。删除书籍显式
  清理音轨记录。ZIP v1 加入音轨表及托管音频，schema 9–11 旧包补空轨道表，
  元数据备份保留音频修复提示，恢复既有书籍时保留本机配对和独立时钟。

## EPUB 书内配音

- `FlowMediaOverlayReadingSession` 暴露声明能力、时间轴、源修订检查与按需音频缓存。
  阅读器仅为具有 Media Overlays 声明的 EPUB 显示“书内配音”。既有 EPUB isolate
  按 spine 和 SMIL 顺序解析时间轴，单次遍历建立整章锚点范围，沿用 `FlowTextIndex`
  与章节身份。正文范围和同章跳转契约见[流式核心](flow-reading-core.md)。
- `MediaOverlayController` 使用独立 `AudioEngine`，通过共享媒体会话的配音通道
  与本地音轨、TTS 互斥。播放引擎按资源绝对时间裁剪片段，应用层时钟仍为资源内
  时间。系统媒体 seek 转换为当前片段内时间，完成后按出版物顺序继续下一片段。
- 进度使用 `media-overlay.playback.v1` 稳定键，JSON v2 按书保存包 SHA-256、片段
  身份、毫秒位置、速率与跟随偏好，兼容早期单书 v1。关闭播放器清除当前选择并保留
  各书历史。进程恢复为暂停，保存失败保留当前时钟供重试，备份验证并携带此记录。
- 显式续播核对当前资产和 EPUB 修订。来源变化保留旧进度并提示修复或从头播放，
  普通修复恢复相同包后可继续原时钟。音频资源从 EPUB 按需写入可丢弃缓存，路径
  包含包 SHA-256 与资源路径散列，校验缓存内容并使用独立临时目录原子替换。
  既有 EPUB 容器仍由 `epub_pro` 在 worker 中持有，未更换 ZIP 读取后端。

## 独立有声书

- Android 独立音轨通过 `AudioFileInspector.supportsSeeking` 读取标准ftyp MP4盒头：
  当前Media3遇moof且没有sidx时仅从头播放，mfra不作为有效索引；sidx可在片段后。
  共用现有MP4盒长度检查，跳过载荷、恒定内存，能力不落库、不改变其他平台默认。
- MP4的ftyp前允许填充或厂商盒，能力识别不能仅检查首盒。无索引碎片的标记需在
  顶层盒扫描后决定；未识别MP4时保留其他音频原能力，已识别MP4仍严格检查长度。
  [合法前置盒回归](validation/audio-padded-mp4-seekability-20261202.json)用等PCM真实变体
  证明旧true→新false；44相关/5414全量通过，不外推本轮Media3/真机播放。
- `AudioPlayback.canSeek` 同时约束触摸/语义进度条、章节和系统媒体seek；控制器也拒绝
  缓存的系统跳转命令。首次/新进程从零加载，同次暂停/变速复用加载，到末尾重播需
  重新加载；实时UI显示当前钟，同修订落库位置取旧值与实际值较大者。主轨同内容
  restart不清旧checkpoint，替换内容仍可显式建立新修订；无schema迁移。
- [不可定位音轨验收](validation/audio-start-only-android-20261202.json)以真实Media3和
  Drift核743→1119ms播放、原7秒保持、坏文件拒绝/恢复；正式main模拟器三尺寸提示、
  禁用输入、完成后重播及4605→6030完整恢复通过。系统媒体仅在标题/位置核实后取
  seek位；初始NONE及Pause前采树失败保留，不扩大为真机、声音或发布验收。

- [Android真机策略与章节补验](validation/audio-start-only-android-physical-20261204.json)
  在当前正式main独立Debug与原锁定依赖上，通过真实选择器导入无索引/复杂编辑两M4B。
  系统从头PLAYING1519ms而旧7秒两处落盘保持，禁用滑柄真实拖动不改变暂停钟；
  冷12表/7秒精确，截断失败12表/资产保持且有效文件恢复。4秒暂停跳章、9550ms冷
  恢复及独立反向PLAYING5280→2026ms成立。原前向尾声结果不能排除自然推进，保留
  观察缺口；后续恢复隔离归档后的反向场景不与前轮混称连续闭环。原419包名/UID
  保持，正式停止/卸载/夹具与驱动清理；不证明声音听辨、其他编码或性能。

- `AudioPublicationTracks.prepare` 在已有主轨时仍重新探测当前资产时长与修订，再附着
  主轨并保留独立时钟；实际进入播放时由控制器调用 `AudioEngine.load`。验收分别记录
  文件探测与播放引擎加载，不能由数据库已有音轨推断本进程跳过了探测。
- [桌面联动反向与统计](validation/comic-pair-linked-reverse-statistics-macos-native-20261202.json)
  以实际活动/可见窗格及5秒写回周期建立基线，左书反向驱动两书3→2页；被动右书
  仅更新位置，92847ms/1已计页次保持，活动左书正常增长。非零冷库12表精确，真实
  入口重建两第2页；不宣称工作区/联动开关自动恢复。无产品修改，旧失败范围保留。
- [桌面双书右窗格反向](validation/comic-pair-reverse-macos-native-20261202.json)在v8原生前台/
  未遮挡守卫下通过右窗格一次2→1页及另一书完整进度保持，冷库12表精确，经正式
  入口重建双窗格；旧失败未定因。渲染读取不是OS截图，派发前CG timestamp=0不是
  应用事件轨迹；即时会话计数与周期/退出落盘分别记录。无新产品修改，不外推更多布局。
- [音频进度条iPad补验](validation/audio-slider-adaptive-ipad-20261201.json)：正式main Debug
  在隔离iPad横竖屏与居中弹出面板布局完整，原生滑柄落库、关闭重开及新PID
  8595ms/完整locator/12表恢复通过。501产品输入与5400基线精确，无新增代码；
  保留普通导入留书库、方向即时旧子树的量具边界，不外推真实平板或VoiceOver。
- [iOS音频进度条语义兼容](validation/audio-mp3-adaptive-ios-physical-20261201.json)：正式流程
  捕获Material浮层空节点先单独发布、后引用却未重发；iOS桥接按根回收后存在缺引用
  默认节点风险，具体engine内部顺序未插桩。仅iOS进度条用adaptive，触摸预览与
  松手提交保持；Cupertino语义动作显式按10%提交位置，其他平台保留Material。
  同流程原生重开/关闭、真实拖动9441ms与冷恢复通过，warm209/cold29批无同类
  缺引用；4项定向、静态、全量5400通过。其他旧故障不据此一并定因或关闭。
- [正式MP3跨层观测](validation/audio-semantics-cross-layer-ios-physical-20261201.json)同进程
  重现失败：当前Flutter30节点/完整子引用和两个语义开关均保持，音频paused/3955ms/
  error=null；原生仅App根，公开UIKit容器仅3对象、末端零尺寸且无子。缺失在XCTest
  取树前已存在，收窄至Flutter图发布/engine/iOS暴露路径，具体故障未定；当前图完整
  不等于增量发布无误。只读观察/原生失败先存、UIKit读取后未恢复，产品未加重建兜底。
- [MP3语义最小对照](validation/audio-semantics-minimal-ios-physical-20261201.json)中，无Slider、
  连续Material、自适应三新PID均在相同合成busy错误/页面关闭重开下保留Flutter/原生
  语义。未接入真实音频/Files/Provider状态，不能解释或修复正式缺口；需联合观测正式
  流程，不直接将连续Material归为根因或照搬离散排版Slider修复。
- [iPhone12 MP3真实交接](validation/audio-mp3-ios-physical-20261201.json)补齐静音MP3实际
  play/pause3857ms、损坏文件拒绝12表不变、重复有效打开与冷进程完整AudioLocator保持。
  其原进程坏文件拒绝后重复打开存在OS画面正常而原生XML仅App根/accessibleSource空的
  语义失败；新PID恢复不撤销旧失败，根因待定位。FFprobe24秒与iOS24032ms分列；
  结束UI已清除、即时磁盘last-track仍旧未取得后续读回，不称持久选择已清空。
- `PublicationFormat.audio` 将 MP3/M4A/M4B 接入普通文件、URL、OPDS、分享、系统打开
  与 Wi-Fi 导入。`AudioPublicationInspector` 复用真实解码校验，沿用托管主文件生命周期。
  专用播放页复用阅读工具栏、桌面窗口初始化、主题和音轨面板。音频书从双书正文候选中排除。
- schema 12→13 为音轨显式增加独立 `assetId`，旧配对数据填充同 ID，早期版本沿迁移链
  直接建立最新表。`AudioPublicationTracks.prepare` 首次打开创建稳定主轨，直接引用
  `managedFile`，打开恢复为暂停。额外音轨继续使用 `managedAudio`，主轨通过删除书籍清理。
- 普通 Repair 在书籍保存事务内重绑主轨资产，保留轨道身份、修订和旧时钟。播放前核对
  文件 SHA-256，内容变化时保留进度并提示，显式从头播放才更新修订并归零。旧控制器
  快照写入前检查修订，避免覆盖新的时钟。相同书籍正在播放时重新打开保留播放状态。
- 音频书的 `AudioLocator` 使用 `audio-clock` 编码，包含轨道、修订和毫秒位置。
  音轨和书库进度同事务提交，全书比例按音轨时长累计，续播优先读取该定位以避免时间戳
  同秒时误选轨道。配对电子书的音轨继续保存独立时钟，正文进度沿用本书 locator。
- ZIP v1 支持主轨引用和 schema 12 旧音轨资产补齐，恢复时复用主文件副本，核对引用、
  修订与时钟。元数据备份沿用普通文件 Repair。Audiobookshelf 将接入此音频书入口。

### 有声书元数据与封面层级

- 组织层级为“系列 → 书籍 → 音轨 → 章节”。`AudioSeriesPage` 从书库入口进入，
  通过通用 `groupPublicationSeries` 按来源与明确系列名分组，普通电子书与有声书可在同一系列中独立列出；
  原有仅有声书视图继续使用筛选适配，卷序支持整数、小数，无序号排在有序号之后；没有系列的
  音频书进入“独立有声书”。系列信息沿用普通书籍 `series` / `seriesNumber` 与
  用户覆盖，编辑后动态更新分组，书库搜索同时匹配系列名。章节继续使用既有的
  M4A/M4B 内嵌目录，不凭文件名生成章节或自动跨书播放。
- `AudioMetadataReader` 是可替换的本地读取边界，生产实现位于
  `EmbeddedAudioMetadataReader`，通过 isolate 解析 ID3v2.2/2.3/2.4 文本、APIC/PIC，
  以及 MP4 的 `ilst` 文本、`covr`、轨号/盘号和 iTunes freeform 系列字段。
  MP4 标签复用章节解析器的盒边界检查，跳过音频载荷；ID3 上限 16 MiB、moov 上限
  32 MiB，封面限制为可解码的 JPEG/PNG、8 MiB / 1600 万像素。可选标签或图片损坏
  不拒绝可解码音频，音频有效性仍由 `AudioFileInspector` 独立校验。
- `AudioPublicationInspector` 向普通文件、URL、OPDS、系统打开等现有导入路径返回
  元数据与真实封面。书库的 `PublicationCover` 优先使用持久化真实封面、来源封面，
  失败时按用户设置使用彩色或水墨耳机图，叠加书名作者；默认封面是书卡素材，
  不是播放页背景。既有本地书在打开时补读标签与缺失封面，保留用户显式覆盖、资产
  身份与时钟；补读期间资产更换或书籍删除会拒绝旧结果并清理暂存封面。
- `AudioPublicationImporter` 仅在“专辑＋作者＋来源系列/卷序”一致时自动归书，
  使用 `fbooks-audiobook` 来源身份别名持久化关联；无专辑或作者时保持独立书籍，
  不按相似文件名猜测归并。旧的分立书籍不自动合并。书籍、主轨/附加轨及封面引用
  在同一数据库事务提交，失败清理本轮文件；同书按完整文件 SHA-256 去重并保留
  已有进度，未采用的暂存主文件和封面在成功后清理。
- 音轨按明确盘号/轨号写入既有 `sortIndex`，没有标签时沿用导入顺序，无 schema
  变更。主文件身份不随播放顺序变化；书名与音轨标题独立，保存书籍只重绑主资产，
  不再覆盖主音轨标题。`AudioLocator`、轨道 ID、修订与旧播放时钟继续沿用原契约。
- Audiobookshelf 映射 `metadata.series` 的首个有效系列及 `sequence`，兼容紧凑响应的
  `seriesName`；本地模型仍是单系列字段。下载时优先缓存服务器封面，失败再读取
  本地音轨内嵌图片，均不可用时使用默认封面。封面读取沿用凭据、同源和取消边界，
  失败不会撤销可读音频；成功缓存作为普通托管封面参与删除和备份。
- 单元测试覆盖真实标签字节、有界跳读、归书隔离、排序、重复导入、SQLite 失败回滚
  与恢复及用户覆盖；组件测试覆盖三尺寸的四级导航。真实 FFmpeg/FFprobe 样本
  验证 MP3/M4A/M4B 标签与 JPEG，现有 Audiobookshelf 仅作只读契约检查；不将这些
  结果外推为真机触控、声音听辨或所有第三方标签变体支持。
  [本轮验收记录](validation/audio-series-covers-20261209.json)保留已修复失败与最终结果。

## M4A/M4B 内嵌章节

- `AudioChapterReader` 是独立可替换端口，Provider 按本地 URI 与音轨修订加载；章节
  从原始托管音频派生，不新增表或覆盖进度，schema 仍为 14。MP3 和远程 URL
  返回空目录。`Mp4AudioChapterReader` 在 isolate 以随机读取跳过媒体数据，仅加载
  限额内的 moov 和章节样本，不读取整本音频或引入运行时 FFmpeg 依赖。
- 支持 Nero `chpl` v0/v1、音频 `tref/chap` 引用的 QuickTime text/tx3g 章节，
  解析 stts、stsc、stsz 和 stco/co64，支持扩展 box 长度及 UTF8/带 BOM 的 UTF16
  标题。完整 QuickTime 目录优先于最多 255 章的 Nero 目录。目录/样本数量、元数据
  总量、字节边界和时间单调性均校验。v0/v1 rate-1 编辑将电影／媒体时基显式换算，
  支持空前导、非零裁剪、重排和连续同章合并；单条零时长编辑覆盖后续媒体。非正常
  速度／驻留编辑继续降级，不猜测播放器行为。
- 碎片章节沿引用轨读取 `mvex/trex`、`moof/traf/tfhd/tfdt/trun`，支持显式基址、
  default-base-is-moof、默认时长／大小和可确定的 run 连续偏移；跨轨隐式基址尚不
  猜测。只扫描 box 头并读取限额内元数据／标题，不读取整本 mdat。章节标记采用
  与原 stts 路径一致的 DTS，CTO 不改写既有章节时钟；原生时长仍由音频引擎返回。
  [2026-11-27 证据](validation/audio-chapter-edit-fragment-20261127.json)保留 37 项直接、
  95 项音频模块、全量 5327 项与两端各三样本／9 次暂停 seek／失败恢复。11 个独立
  FFprobe 对照一致；隐式连续 run 的 FFmpeg 差异与 Bento4 源码依据单列，不计一致通过。
- 播放面板展示当前章节与按需列表；选择调用已有 seek，继续保留播放或暂停状态，
  同一毫秒时钟进入音轨、AudioLocator 和备份。面板打开后音轨身份或修订变化时
  拒绝旧选择。无章节隐藏入口，解析失败提供独立重试，不阻断音频控制与播放。
- `AudioController.stop` 结束播放时仍保存当前位置、刷新保存时间并清除当前选择，
  不清零音轨或 `AudioLocator`；显式结束后的核对需区分位置保持与正常更新时间变化。
  [iPhone12章节真机验收](validation/audio-chapter-ios-physical-20261201.json)补齐两份既有
  复杂/碎片样本的暂停与播放中跳章、10364/9142ms保存及两次12表精确冷恢复。
  该iOS范围不覆盖Android缺sidx定位失败、真实声音听辨或其他编码/编辑率。
- 自生成 AAC/M4B 夹具同时包含两类目录，测试运行不依赖 FFmpeg。回归覆盖损坏、
  截断、越界、64 位偏移、UTF16、目录优先、失败重试及三尺寸播放/暂停/切轨竞态。
  2026-11-18 macOS 隔离正式根组件通过三尺寸明暗、正式目录控件回调跳章、真实
  ZIP 恢复、删除来源后的新进程 7000 ms 暂停恢复和实际解码续播。Android/iOS
  专用模拟器真实触摸、来源删除、冷启动
  7000 ms 暂停恢复及实际续播至自然完成也已通过。非零起点/多段编辑、碎片化
  MP4 与其他章节编码保留后续样本验收，真机物理中断继续延期。

[iPhone12独立有声书锁屏按钮补验](validation/audio-lockscreen-ios-physical-20261203.json)确认
正式main独立Release的一书两静音轨，通过五次系统原生按钮click完成暂停、恢复、
下一轨、上一轨及最终暂停；每次验证锁定/全局SpringBoard/测试标题/唯一可见按钮。
暂停卡片位置保持、恢复时钟推进，最终两轨268421/203187ms，两次12表及源/托管SHA
精确。短电源HID仅唤醒；系统命令不经测试回调注入。驱动设置还原、自有包/进程清理。
本轮不新增冷启动或正式UI stop清键结论，不替代TTS锁屏UI、声音或物理中断。

## Audiobookshelf 来源

- `LibrarySourceKind.audiobookshelf` 沿用书源仓储和共享作品详情。书源身份与 library/item
  身份共同生成稳定作品 URI，保存入库、下载重试和重新打开详情共用此身份。内部书库
  使用 `GET /api/libraries`，仅展示 book 类型。浏览使用分页 expanded items，搜索
  使用各书库 search API，每库最多返回 100 条匹配；完整列表通过书库分页浏览。
- API Token 通过独立 `fbooks.audiobookshelf` 安全存储命名空间保存，复用已有 Token
  仓储端口与平台安全存储。源配置失败回滚原 Token，包含书籍的实例保留删除保护。
  连接测试访问认证业务接口。支持反向代理路径前缀，API 与封面通过 Authorization
  请求头认证，文件下载拒绝重定向。日常播放只保存本地进度，服务器位置仅按用户确认更新。
- `HttpAudiobookshelfClient` 将 expanded audioFiles 按 index 转为受控音轨目录，保留
  inode 与文件名。排除失效、缺失、播客和不可播放的音频格式，当前支持 MP3/M4A/M4B。
  搜索的紧凑文件记录由详情请求补齐。请求与数据流支持取消和超时。
- `LocalAudiobookshelfImporter` 先保存可恢复的作品元数据，再逐轨下载到独立托管文件，
  核对响应长度、真实解码和 SHA-256。全部成功后在同一 Drift 事务中保存主文件、
  稳定主轨及附加音轨。整本传输串行去重，取消、断流、解码与数据库失败清理本轮副本。
- 重下载保留每轨时钟与速率。远端内容或已下载轨道列表变化时保留现有文件并提示失败。
  提交前重新核对书籍、主资产与音轨修订，下载期间的删除、修复和轨道修改使旧请求
  失效。主文件与音轨沿用 schema 13 引入的资产契约；当前 schema 14 的 ZIP 仍复用既有来源与托管文件约定。
- 首版通过整本下载接入本地音频播放器。高级章节格式保留后续范围。
  2026-11-17 用户确认使用本地契约服务进行接入验收，
  真实 Audiobookshelf 实例和移动真机验证单独跟踪。
  [官方真实本机实例契约](validation/audiobookshelf-official-local-contract-20261203.json)以固定
  v2.38.0源码/Node24/真实SQLite及31本合成双轨媒体验证认证、30+1分页、搜索、详情、
  下载SHA和无效Token401；正式导入器落库后关闭HTTP，原库恢复轨道/2秒/1.25倍，
  FFmpeg离线seek解码通过。API源码实例未构建网页前端、未加载可选Unicode扩展，
  不替代特定部署、真实传输失败恢复或原生音频播放验收。
  [官方实例中途失效恢复](validation/audiobookshelf-official-recovery-20261203.json)随后以官方API在第一轨响应读完后
  撤销Key，第二轨真实401；正式导入器清理暂存资产、保留作品元数据与身份，换新Key
  重试仍一条作品且双轨真实解码/SHA通过。该组验证外部认证中断与恢复，不替代原生
  播放器离线续播或安全存储UI；macOS独立包已准备但桌面锁屏未启动。
  [Android官方实例原生补验](validation/audiobookshelf-official-android-native-20261203.json)随后通过正式main的Token一次
  配置/整本双轨下载，系统断网后3963→7798，12表/偏好精确，第二轨70830→73310ms、
  1.25倍与另一轨0保持。原生AudioTrack对应UID/PID记录started/paused，后续系统
  会话PAUSED时钟精确；正式结束播放清选择键，独立环境清理。认证、分页、搜索、多轨
  下载、失败恢复、离线续播原六项由三组证据共同满足，不再将本项整体列为缺真实实例。
  结果限官方本机API服务与Android模拟器，不替代Apple原生UI、真机或特定用户部署。

### Audiobookshelf 手动播放进度同步

- 在已下载的有声书详情打开[同步页](../lib/features/audiobookshelf/presentation/audiobookshelf_sync_page.dart)。
  当前播放器仍持有本书时先结束播放，避免旧播放位置覆盖新进度。预览读取作品与个人进度，
  两端位置不同由用户选择方向并再次确认。缺少记录与零秒分开处理，不以时间较新或较远自动覆盖。
- [同步用例](../lib/application/audiobookshelf/audiobookshelf_progress_sync.dart)按来源、
  书库、作品和有序音轨地址核对身份。服务端累计边界按毫秒取整，单轨时长差超过一秒时拒绝。
  容差内按轨内比例换算。分界点落入下一轨开头，已完成映射到最后一轨末尾。
- 确认时核验本地原件和远端全轨 SHA-256，远端校验会传输整本音频，不落第二份文件。
  重新预览后核对凭据摘要、轨道、版本和两端进度。采用服务端位置通过现有数据库事务写入
  音轨时钟和 AudioLocator，保留目标轨速率及其他轨的进度。
- [HTTP 适配器](../lib/data/audiobookshelf/http_audiobookshelf_client.dart)只对
  `/api/me/progress/{itemId}` 手动 PATCH，随后 GET 核对位置和完成状态。v2.38.0 对显式
  `isFinished=false` 有清零语义，中途位置省略该字段并关闭提前十秒完读。无服务端条件写入，
  最后一次读取和写入间仍存在其他客户端更新的窗口。结果未确认时重新预览，不自动重发。
- [验收记录](validation/audiobookshelf-progress-20261214.json)区分真实回环服务和界面测试。
  手动同步本身不创建播放会话，不上报收听历史，不写入 ebookFile 位置。

### Audiobookshelf 离线收听会话

- 在服务器编辑页单独开启「上报收听历史」，默认关闭。修改地址或 Token 后需重新选择。
  开关绑定来源、地址和凭据摘要，保存关闭或更换绑定时清除该来源未发送的记录。
  已经到达服务器的记录不会撤回。手动同步仍独立可用。
- [会话服务](../lib/application/audiobookshelf/audiobookshelf_sessions.dart)监听本地播放器，
  用单调时钟和倍速折算后的媒体增量计算收听时长。暂停、跳转、换轨、停止或播放完成时
  结束区间，按整秒记录，丢弃不足一秒的区间。每累计约 15 秒写入本地检查点，
  异常退出时最近一次检查点之后的部分可能丢失。播放期间不向服务器发送实时状态。
- [本地队列](../lib/data/audiobookshelf/shared_preferences_listening_store.dart)用独立的
  SharedPreferences 键保存绑定及每段会话，排除在书库备份之外。播放器初始化和区间结束时
  尝试发送，网络失败时应用运行期间约两分钟后重试。每段会话复用同一个 UUID，
  通过 `POST /api/session/local-all` 提交，逐条核对返回的 ID 和成功标志后出队。
- 发送前核对作品身份、凭据、音轨修订、顺序、来源地址和时长，并按服务器时间线换算位置。
  自动上报不重新下载整书核对 SHA-256。服务端可能更新播放位置或根据书库设置判定完读。
  如果远端位置领先且更新时间不晚于该段结束时间，保留记录，等之后重查，避免覆盖。
  更晚的远端进度依赖 ABS 的时间戳保护，设备时钟偏差仍可能影响结果。
- [2026-12-15 会话验收记录](validation/audiobookshelf-sessions-20261215.json)汇总自动化检查与真实接口结果。
  在独立验收实例用普通账号和三轨样本核实无效 Token 返回 401，
  同一 UUID 提交两次回读一条 1 秒记录，原先无进度的书目生成 1 秒进度。
  [本地契约回归](../test/data/audiobookshelf/audiobookshelf_test.dart)覆盖跨轨、503、重启、
  回执不匹配、撤销和进度冲突。[弹窗测试](../test/features/audiobookshelf/presentation/audiobookshelf_source_editor_test.dart)
  覆盖 360、800、1280 三种宽度。未做移动真机后台与系统强杀验收。

### Audiobookshelf 配套电子书

- 有声书详情提供按需下载入口。点击后才读取 expanded 条目的主 `media.ebookFile`，
  通过需要下载权限的 `items/{id}/file/{ino}/download` 取文件。无配套文件时给出提示。
  下载前后核对条目、主文件标识、名称、长度和时间字段，并在提交前复核凭据和本地来源。
  这些字段无法证明远端在保留全部元数据时没有替换文件。
- [配对用例](../lib/application/audiobookshelf/audiobookshelf_ebook.dart)将来源地址和含来源 ID、
  书库、条目 ID 的目录身份生成 UUID v5，作为电子书的 `fbooks-abs-ebook` 导入来源。
  [托管导入](../lib/application/remote_files/remote_file_importer.dart)与 SMB、WebDAV 共享暂存、
  空间检查、摘要去重和缺失修复。已有同内容本地书可保留多个来源标识，只存一份正文。
- [详情页入口](../lib/features/audiobookshelf/presentation/audiobookshelf_pair_button.dart)
  在本地解析双向关联。文件存在时直接打开，缺失时由用户再次点击下载，摘要不符拒绝修复。
  两本书分别持有阅读位置和音轨进度。删除一端不会级联删除另一端。
  [验收记录](validation/audiobookshelf-ebook-20261214.json)区分官方回环契约和组件预览。

## 导航与书源职责（2026-11-19）

- 一级导航按「书库／书单／浏览／搜索／设置」排列，手机底部、平板及桌面侧栏
  保持同一职责。书源管理属于「设置」，连接配置与内容浏览分别进入对应页面。
- 浏览承接 OPDS、Audiobookshelf、Kavita、插件目录以及 SMB 和 WebDAV 文件夹；Mansou 继续
  使用搜索。浏览提供管理书源快捷入口和空列表引导，复用同一来源与安全凭据。
- 书库的添加书籍操作汇总文件、文档／图片文件夹、链接与 Wi-Fi 传书；接收运行
  状态在面板关闭后仍可重新访问。来源修改／删除后，浏览上下文需重新核对。

- 浏览使用独立 Navigator，并由外层 IndexedStack 保留；目录路由和分页路由
  沿用 OPDS 页面，以来源 ID／端点保存滚动位置。远程详情进入根 Navigator，
  阅读仍占用完整窗口，返回后恢复浏览。来源列表刷新后若当前配置快照改变，
  退出旧目录并提示重新打开，避免继续使用旧凭据或已删除连接。
- 设置和浏览共用书源管理页面，卡片点击打开配置；本地导入不再属于连接管理。
  手机悬浮按钮与桌面按钮打开同一添加面板，继续共用导入协调器；Wi-Fi 运行
  按钮只在接收开启时显示，关闭面板后仍可查看地址、口令、进度和停止接收。
- 三尺寸明暗主题渲染与人工截图检查、目录／Tab 恢复、失败重试、来源删除、
  各类导入取消／失败恢复及接收状态入口通过 Widget 回归。未将这些测试计作
  真实来源或移动真机验收；对应专项仍保留于清单。

## Mansou 日常内部源管理

- 设置的书源配置卡片菜单进入独立管理页；保留服务器下载入口。管理列表通过
  `MansouSourceAdministrationClient` 独立读取漫画 `sources/metadata` 和小说
  `novels/sources`，不复用会过滤禁用源或能力受限源的搜索列表。收藏缺省为 false，
  小说订阅名称从返回的订阅清单补齐；健康与质量分别呈现，不将质量冷却推断为失效。
- 接口与批量协调器经 Provider 装配，复用 `HttpMansouCatalog` 的 HTTP、代理路径、
  Token、禁止重定向与取消边界。仅 Mansou 连接可请求管理操作，来源类型不符或
  已取消在外部 I/O 前失败。错误仅呈现安全提示及 HTTP 状态，不显示响应正文、凭据
  或原始异常。无数据库、备份、阅读资产或平台宿主变更。
- 漫画启停逐项发送 PUT，小说批量按服务端 2000 项上限分组 POST，同组由服务端
  事务提交；单项和收藏使用 PUT。返回状态必须包含请求身份和明确目标，不能将
  HTTP 200 或未知状态直接计作成功。相同远程键的漫画与小说保持独立身份。
- 页面保留失败身份与原启停／收藏目标，只重试失败项；成功项不重复提交。
  未处理的失败期间禁用其他写入，取消仅放弃本次重试目标。加载失败保留已有列表，
  禁止用旧快照编辑；刷新或重试后再开放操作。退出取消未发送工作，已提交远程状态
  不回滚，重开按服务器当前状态读取。
- `MansouSourceAccountClient` 与 `MansouSourceSettingsClient` 分别经 Provider 装配，
  复用既有 HTTP Token、代理路径、禁止重定向及取消边界。账号状态不携带保存的秘密；
  漫画按广告的密码／Cookie 方式及顺序提交，小说按动态字段提交，合法零字段登录仍可执行。
  源账号与服务器认证明确分开，页内标明目标服务器及共享影响。密码／Cookie 只经过当前
  控件和请求内存，不写 Drift、普通偏好、导出／备份或诊断；登录尝试完成及切换方式时清空输入，退出页面释放控件。客户端不落库不能证明服务端不保存；需使用已启用敏感存储加密的可信服务。
- Cookie 管理仅保留名称与域名模型，返回的 Cookie 值不进入页面状态；导入 URL 拒绝 user-info，
  共享 Cookie 清理及账号退出均须确认。账号操作失败重新读取状态，读取也失败时不显示
  旧“已登录”或开放提交，避免混淆通用小说失败清会话与漫画保留旧账号的不同语义。
- 动态设置保持数字、布尔及 JSON 选项类型，仅发送用户编辑字段；默认值由 schema 解释，
  重置返回空覆盖值不等于默认值丢失。输入默认遮蔽，可显式查看。回调按真实消息／弹窗
  顺序处理，取消传 `buttonIndex:null`，已消费或过期确认不自动重放。回调更新合并服务端
  结果并保留未保存草稿；错误只映射安全提示，不传播正文或原始异常。
- [2026-12-13 账号与设置验收](validation/mansou-source-accounts-20261213.json)记录完整
  5941 项测试、隔离真实契约、iPhone／iPad 模拟器关键交互及历史失败；
  [2026-12-14 桌面补证](validation/mansou-source-accounts-desktop-20261214.json)完成宽窄窗口代表交互及视觉验收，
  SRC-02 收尾。系统截图失败及额外小说标签原生采样受前台守卫中断的限制保留；新阶段未运行 Android 原生专项。
- [独立required服务与Android原生契约](validation/mansou-required-auth-local-android-native-20261203.json)
  另以本机真实构建/新数据目录/回环监听验证Bearer认证下的小说和漫画夹具管理，
  无凭据/无效/撤销Token401及拒绝写入状态保护。专属Android模拟器正式main验证
  加密凭据冷认证；失效时保留源和已有列表，经正式编辑替换Token后再次冷恢复，
  来源创建时间与12表保持。原生阶段只读远程状态，写入契约由真实生产适配器验证；
  本地源移除后空库，临时数据/凭据/进程/AVD均清理。此为本地构建与合成源契约，
  不证明NUC同一镜像、社区上游可用、硬件Keystore等级或真机UI。
- 管理刷新和成功写入使搜索可用源失效。失效的单源选择明确提示并停止提交，
  不静默扩大为全部来源；全局本机搜索范围提示失效项，仅在用户确认保存范围时移除。
  名称／类型／启用／收藏筛选和可见项全选不写服务器；页面始终说明共享修改的作用域。
- [iPhone12唯一小说源写入](validation/mansou-owned-write-ios-physical-20261201.json)使用正式main
  最小保护副本与真实UI/客户端，网络前限定服务器与本轮两个小说ID；批量启停、收藏/
  取消和冷进程读回通过。4次状态调用均属本轮，按rule核身份后清理；原323源核心/
  订阅配置保持，local计数仅随临时源增加2，结束含count完整恢复。本机移除回空库。
  该范围不替代真实故障恢复、认证部署或漫画写入；保护/审计不属于产品入口。
- [iPhone12只读管理验收](validation/mansou-management-ios-physical-20261201.json)补齐正式
  设置配置、直接NUC连接、拼音逐键/中文候选、类型/状态/收藏筛选及双向长列表滚动。
  冷启动与移除取消12表精确、确认后回空库；原3漫画/320小说核心配置与订阅保持。
  该范围没有服务器写操作，不替代真机写入失败恢复、需认证部署或漫画测试源验收。
- 统一 CustomScrollView 与 SliverList 懒加载承接长列表、长错误和软键盘占用。
  三尺寸明暗、320 项实际滚动、筛选、部分选择、认证／加载失败、原目标重试、
  Provider 凭据隔离和退出取消有回归；隔离 HTTP 服务验证实际写入及多个客户端刷新。
  NUC 已通过正式 Provider 只读解析 323 个源（3 个漫画／320 个小说）。
  [2026-11-27 真实小说契约](validation/mansou-live-administration-20261127.json)另外确认
  当前不可变镜像身份及 `none` 认证模式；仅对两个唯一测试源验证启停／收藏成功、404、
  无效身份批量失败，之后按原始规则身份清理。原有源的名称／启停／收藏保持；不访问
  既有源账号或改变部署。漫画写入、需认证真实部署与移动原生仍待验。
  随后[两端模拟器原生专项](validation/mansou-mobile-native-20261127.json)各 11 次操作
  补齐直接管理页的长列表、ASCII 软键盘、共享提示、启停／收藏与桩 503 原目标重试。
  探针在网络前拒绝非本轮小说身份（包括同 ID 漫画），每组串行创建／清理测试源并核对
  既有 323 源状态。更多筛选、完整设置导航、漫画写入与需认证部署继续待验。

## M4B 章节边界样本

- `tool/generate_audio_chapter_boundary_fixtures.py` 从现有自生成 AAC 生成两份
  小型样本，运行时和测试均不依赖 FFmpeg。碎片文件保留 Nero 独立目录，验证
  普通样本表为空时仍能正确读取该目录；隐藏 Nero 后安全返回空目录。
- 复杂样本只扩展章节轨的 `elst`，包含一秒空编辑和原媒体段，同时延长 movie
  与章节轨的展示时长；空编辑单位从实际 `mvhd` 时基读取，不假设为毫秒。
  `moov` 位于 `mdat` 后方，扩大元数据不移动媒体样本偏移；脚本拒绝不同布局。
- 上述为 2026-11-19 边界阶段的样本准备；2026-11-27 已接入受控 rate-1 编辑和
  碎片映射，范围与证据见上一节。非正常速度、依赖其他轨媒体布局的隐式基址、
  其他章节编码和更广真机播放仍保留边界，不扩大为完整 MP4 呈现支持。


## 章节资源的快照内缓存

- 独立章节正文仍逐份验证文件摘要、身份、完整规范文本与存量记录，不用缓存或资源摘要
  替代全文兼容证明。整书编码与数据库schema均不变；派生章节的紧凑封装见下文。
- `FlowChapterResourceCache` 只归属于一个已打开的章节快照句柄；按资源摘要复用已经
  完整校验的私有不可变字节，默认8 MiB的LRU载荷预算。跨章共享字体不再每章重复读盘
  和计算摘要，超出预算的单资源仍验证但不常驻。
- 缓存命中仍计入本章的资源总预算。句柄关闭等待全部在途读取排空后清空资源引用；
  新句柄重新验证未缓存资源，磁盘损坏仍拒绝并沿用原有派生产物修复路径。

- 一般同章预检并行读取旧正文、派生产物和锚点，全部完成才比较正文。整书仅有一个超过32K规范单位
  的章节时，派生产物等待旧正文到位后再读取，启动前复核取消；锚点请求不延后。
  小章预检最多四章在途、批次合计不超过32K规范单位；超过该限额的单章独占批次。
  失败等待全部已启动读取排空，已接受取消优先于并发I/O错误，存量记录仍在完整正文／锚点证明之后读取。
  完整窗口章的revision和正文摘要共用一次规范索引，不跨开书缓存证明。快照打开时由一次短命静态worker
  探测章节／窗口叶文件类型及字节上限、资源叶文件类型及精确长度；只传路径、窗口数量和资源尺寸，
  不捕获仓储、租约或在途Future，不读取正文。实际读取的目录、句柄、摘要与编码验证仍逐次执行。
  每章完整原文先作值比较；原文不同时继续原规范化全文比较。原文相同不会省去身份、锚点或最新记录校验。
- vendored epub_pro的普通异步条目读取用带类型索引生成独立、可修改、可增长的整数列表，避免通用addAll复制路径；
  LazyArchiveFile分支、UTF8解码、空条目／缺失错误和虚方法分派保持原行为，不增加跨开书解压或正文证明缓存。

- 读取不可变派生文件时，在同一新句柄上检查长度并读取至EOF；缓冲上限为初始长度加1，
  额外字节用于拒绝增长。部分读取继续排空，调用方始终finally关闭句柄，返回的完整内容
  仍经过原摘要、编码白名单及正文验证；不以路径stat结果替代实际读取预算。


## HTML 解析内 CSS 复用

- `parseFlowHtml` 在DOM完成构建后，以 `withFlowCssMatchCache` 包住一次同步语义解析。
  Zone只传递此作用域的私有缓存，不跨章节或阅读会话复用；嵌套解析和外部DOM隔离。
  解析成功或抛错均清空并停用，逃逸的Zone后续调用重新计算，不使用旧DOM结果。
- 多个属性适配器只读复用已展开的屏幕规则与选择器匹配；声明展开和元素相关的逻辑边
  映射仍由各适配器执行。无可用声明的规则在匹配DOM前跳过；不跳过完整正文校验。
- 匹配引用／键／条数和规则源码／份数均有界，超限继续原计算，不拒绝合法正文。
  缓存不承诺整个章节的总内存上限，仍需真机RSS验收。


## EPUB 转换与持久化的一章重叠

- `HtmlFlowBook.snapshotTo` 仍等待其消费者；正式文件worker的消息适配层收到章后允许
  worker生成下一章，同时等待当前章编码与持久化。每章发送后仍须等待放行，消息队列
  最多一章；仓储回调保持串行，不累计整书正文，也不改变轻量索引或快照编码协议。
- 最终索引只在全部章写入完成后交给发布方。取消／写入错误仍先终止并确认worker退出，
  再释放源文件快照、删除暂存；保留原件、旧head、全部资源和落盘flush约束。
- 新增真实worker写入失败门控回归覆盖输入租约、失败清理及后续重建；已有取消、
  源码变动与原子发布契约继续运行。峰值是否变化以独立真机采样为准。


## 派生章节的紧凑字段封装

- `FlowDocumentCodec.encodeChapterParts(compact: true)` 写外置封装v2，资源／样式仍按原规则
  校验；重复对象的字段名放入本章形状表，节点只存形状索引及按序值。默认调用仍写外置v1，
  读端兼容v1～v4，整书与自包含章节的编码v2不变。
- 形状字段与容器计入原有逻辑值预算；重复字段、无效索引、值数量不符均拒绝。
  重建后的对象继续经过原类型／字段白名单、必需字段、取值及全文一致性验证。
- 正式分章转换键现为parts-4（先前parts-3），旧键从原件重建；用户定位、进度和批注不改写。
  这不引入数据库迁移或放宽文件／资源／复杂度预算。

## 派生章节的逐字块文本复用

- 正式分章仓储显式启用外置v4并保留v3逐字文本复用；公共编码默认值及compact-only的v1／v2输出不变，
  读取端兼容v1～v4，整书和自包含章节编码仍为v2。
- 只有原chapter.text与完整flowBlocksText逐字相同且有块时，写端才省去重复文本；
  不同空白或无块正文仍原样保存。v3专用类型读取时从已完整解码和验证的块构造正文，
  派生文本仍计入原逻辑值及深度预算，不重复拼一份相同文本作内部一致性比较。
- 每次开书仍将还原的完整规范正文与旧正文逐章比较，并验证所有锚点和最新记录；
  无持久化证明或摘要替代全文。manifest的chapterStorageVersion=2表示分章／窗口布局，
  各章节文件另带独立外置编码版本，布局和用户数据库schema不变。


## 旧 EPUB 相邻正文／锚点请求复用

- 旧阅读worker在完整原始DOM不存在非空id或旧式a[name]时，完整证明唯一锚点集合为空；
  仅为紧接着的同章锚点请求保留布尔结论，不额外保留DOM。任何候选仍执行原清洗与偏移校验。
- 有候选时，仅为紧接着的同章锚点请求保留一份未清洗DOM，源码超过32768 UTF-16
  单位不缓存；任何其他命令都清空该副本和空结论。正文与锚点仍独立执行标题、SVG和MathML处理，
  不用清洗后的正文树生成锚点；正文的标题去留先按原树决定，再清除纯文本副本中的SVG。
- 对已经清除SVG的纯文本树直接读取文本，不重复克隆；完整呈现路径继续保留原克隆处理。
  缓存不跨章／worker／会话共享，不额外打开文件，不改变原输入快照和关闭／取消顺序。
- 紧凑章节解码按形状复用字段名位置和白名单验证，避免每节点重建完整默认Map；每个节点
  仍独立检查值类型、取值及全文，测试覆盖后续同形状节点的非法布尔和越界字重。

## 派生章节的形状样式共享

- 外置v4通过`shareShapeStyles`将白名单中的重复样式值放在章节形状表中；正文、子节点、
  导航目标和资源内容仍逐节点保存。不同常量产生不同形状，显式null和空列表保留。
- 常量仅允许有限标量、已声明样式引用或一层标量列表；不接受任意对象／嵌套列表。
  字段重叠、未知样式字段、错误类型及前向引用均拒绝，每个重建对象继续逐值验证。
- 常量声明和每次使用均计入原节点预算，展开深度仍检查；共享值不可变。
  形状默认字段按形状缓存索引，动态正文值仍从当前节点独立读取。
- 正式缓存键parts-4仅重建派生产物，manifest布局、用户数据库及旧locator不变。
  每次开书继续完整正文、唯一锚点与最新记录证明，没有接入持久化证明复用。
- [中文隔离样本主机证据](validation/epub-parts-v4-shape-styles-host-20261125.json)：
  189章转换回读通过，v3的11,787,692字节降至6,311,773字节；手机耗时与RSS另行采样。

## 滚动视口的进度锚点

- 选择段落时不能仅凭RenderParagraph盒仍与视口相交：正文可能已离屏，只剩尾部行距。
  滚动和分页均排除锚点中心在当前视口上方的段落，选择后续可见正文的规范字符。
- 此规则只影响新阅读位置的采集，不改变旧locator结构／revision或批注范围；
  不改写既有记录，原恢复和兼容预检继续执行。

2026-12-03 [音频保存后书库进度刷新修复](validation/audio-library-progress-refresh-macos-native-20261203.json)：定位昨日浮层保存50%而卡片仍20%为FutureProvider缓存未失效；控制器成功写入后通知app刷新对应书籍，失败不通知并保留恢复。新增真实内存SQLite/Provider缓存20→50→10%与失败恢复回归，定向15项/分析通过；首全量因排队文件运行中消失加载失败、快照漏图标两次环境/量具失败保留，最终当前工作区全量5424通过，1333相关输入SHA未漂移。原界面仅叠加两实现修复的独立Mac包，实际同路径20→50%，关闭面板后截图卡片50%，正式stop后AX仍50%，239975ms完整AudioLocator落盘且选择键清空；候选进程/数据清理，原11文件SHA精确。无平台/schema/依赖改动；仅Mac受控复验，不外推真实声音或完整无障碍。原冻结失败记录保持，文档已补，无需新技能。

2026-12-03 [真实来源与设备前置复核](validation/live-source-device-prerequisites-20261203.json)：copy_manga同jiqimao单次详情仍500/PLUGIN_SOURCE_ERROR（req-cqz）；非凡看书仍启用，但准确首章只读预览20秒超时，均未继续原生阅读。漫画3源核心配置、小说320源除quality外全部字段保持；不称动态健康统计或服务状态字节不变，未改源/插件/认证或新建下载。iPhone12有线连接但passcodeRequired=true，已异步请求重新解锁/处理可能提示；Android连接且未锁，但USB安装重试许可未确认，不重试；XR排除。无新包/驱动或产品修改，不重复5424基线；真实来源/真机仍未完成，既有延期不提前，无需新技能。

2026-12-02 [macOS音频进度条与冷恢复](validation/audio-slider-macos-native-20261202.json)：冻结正式main独立Debug，800×600逻辑窗口，音频19输入与当前一致；系统面板导入单M4A，主进度条实际正反拖动206271→约95秒，原生43%→20%与完整AudioLocator/落盘一致。12272→13149停止后冷启动12表/偏好/音频SHA精确，正式书卡恢复1:35；浮层控制面板再拖至239975ms/50%，关闭重开3:59保持，正式stop清选择键。冷AX树陈旧按截图/数据库留证，不算完整无障碍；面板保存50%后书库卡片仍20%，实时显示未解决，不推断数据丢失。自有进程/数据清理、原11文件SHA精确；无产品修改、不重复全量，无需新技能。仅桌面单文件暂停seek，真实声音/更多尺寸与C仍待验。

2026-12-03 [iPhone12人工VoiceOver字号增减](validation/reader-voiceover-manual-ios-physical-20261203.json)：保留18pt冻结包不重装，用户确认单指上扫后18→19落盘，系统读回36%；原180秒窗口等待下扫时到期并关闭，用户指出节奏不合理，已改为明确“现在开始”后单阶段就绪通知，不沿用倒计时，教训已写入。普通tap/拖动恢复仍19，后续准备读到20守卫失败，变化原因未定；重新确认20pt/43%焦点后，用户两次真实下扫到18/29%，完整本书偏好回基线、VoiceOver关闭。分段证据不算连续18→19→18闭环，19pt冷恢复及完整无障碍仍待验。最终11表精确，仅进度updated_at变化，完整locator/比例与源TXT SHA保持；包保留、会话/驱动清理，USB0/主动XCTest75单列，原6条Fbooks元数据保持/私有库字节未比。无产品修改，不重复全量，无需新技能。

### 默认封面样式设置

- 设置的“默认封面”区分别提供普通书籍与有声书的水墨、彩色预览和选择。
  普通书籍默认水墨，有声书默认彩色；已有真实内嵌、来源和托管封面保持优先。
- `AppSettings` 的 `bookCoverStyle` / `audiobookCoverStyle` 使用独立偏好键
  `app.book-cover-style` / `app.audiobook-cover-style` 持久化，旧安装缺失或未知值采用上述默认。
  偏好纳入既有备份白名单、值校验和本地设置优先的恢复规则。
- 根导航树通过 `DefaultCoverScope` 向 `PublicationCover` 传递选择，保存后即时刷新，
  不改写出版物元数据或封面文件。保存失败保留弹窗并提示重试。
- 素材均位于 `assets/images/`：`default_book_cover.png`（水墨山水）、
  `default_book_cover_color.jpg`（彩色山水）、`default_audiobook_cover.jpg`（彩色耳机）、
  `default_audiobook_cover_ink.jpg`（水墨耳机）。

静态分析、5590 项全量测试及 Android 切换/冷启动验证通过，三尺寸预览范围见
[默认封面设置验收](validation/default-cover-settings-20261209.json)。

### 多文件有声书的明确归书与整理

- 本地文件多选入口遇到音频时显示 `AudioImportDialog`，确认“作为一本有声书”、
  “加入已有有声书”或“每个文件分别导入”。展示文件数量、自然数字顺序并允许调整；
  新书名称由用户确认。明确选择分别导入时绕过标签自动归书，书名使用音轨标题或文件名。
  混合选择中的非音频文件沿用既有独立导入流程。
- `AudioBookBatchImporter` 复用 `LocalAudioImporter.stage`，以流方式复制、校验全部选中音轨，
  文件暂存完成后才开启数据库事务，提交一份书籍与完整音轨关系。元数据与真实封面继续读取；
  用户确认的新书名写入覆盖字段，不被首音轨的专辑标签反向重命名。追加文件按所选顺序排在现有音轨之后，
  同书按内容去重并保留音轨身份、位置和倍速，重新计算整书进度比例。
  暂存失败或提交失败清理本批新文件，不回滚或清除已有书库。音频批次是原子单位，混合格式整批仍沿用既有逐项语义。
- 书内“整理音轨”使用可滚动列表提供上下移与选轨迁移，支持选中全部音轨归并到已有有声书。
  `AudioOrganizationRepository` 的 Drift 实现校验完整排序快照、来源和目标身份及内容冲突，
  在同一事务内调整归属与顺序。重复内容冲突拒绝操作，不选择性丢弃进度。
- 移动主音轨时，将源书的剩余音轨提升为主文件；音轨 ID、资源 ID、文件位置、修订和时钟不变。
  `AudioPublicationTracks.prepare` 优先复用实际主音轨 ID，支持提升后的重开、修复和续播。
  源书变空时，将资产、书签、批注、阅读历史及书单关系移入目标，再删除空条目；目标原有续播位置优先。
  目标已有托管封面保持优先，源封面资产继续保留。整理会停止相关播放并保存当前位置，不自动开始播放。
- 本轮不引入文件夹选取协议、NAS 连接或远程按轨缓存；系统打开、Wi-Fi 等后台导入仍采用既有标签归书策略，
  导入后可在书内整理。系列只管理作品与卷序，不将多个格式版本自动合为一份书籍；
  也不根据文件名猜测系列、上中下卷或演播版本。无数据库 schema 或新增依赖。

静态分析与 5611 项全量测试通过，三尺寸真实数据库组件与 Android 安装范围见
[多文件有声书整理验收](validation/audio-multifile-organization-20261209.json)。

### 书库的固定有声书聚合与普通书籍视图

- `libraryDisplayEntries` 只处理当前筛选与排序后的展示范围，不创建、合并或改写出版物。
  有声书始终按明确系列和来源聚合；普通书籍由 `AppSettings.groupBooksBySeries` 决定是否聚合。
  音频和非音频入口分别生成，即使同源同系列也不把不同媒介混进同一个入口。
  无系列和单成员系列直接显示书籍，不额外生成“未分系列”层级。
- 聚合入口显示系列名、类型、实际书籍数量和首卷封面；组内卷序沿用数值排序，
  入口位置沿用当前排序中首个成员的位置。打开后只展示本次入口内实际可见成员，
  保留各书籍、版本、音轨和阅读位置的独立身份。默认封面继续消费真实代表书籍，不构造假出版物。
- 卡片和列表视图均使用 `PublicationSliver` 的同一聚合规则。长按或菜单选择聚合入口时，
  选择其实际成员；部分选择使用三态标记，批量移书单、删除等操作仍走实际书籍 ID，
  聚合菜单不将操作误指向代表封面的单本书。书单沿用同一普通书籍视图偏好。
- 主书库工具栏提供普通书籍“按系列／按单本”切换，在纯有声书筛选时隐藏此切换；
  最窄手机将此操作放入筛选菜单，避免挤压分类标签。原有封面／列表切换独立保留。普通书籍默认单本，偏好保存到 `app.group-books-by-series`，
  纳入备份布尔值校验与本地选择优先的恢复策略，切换失败提示重试。
- 书籍打开行为统一放在既有 `library_navigation.dart`，保留导航控制器和远程未下载书籍的详情入口。
  本轮无 SMB、数据库 schema、新增依赖、书籍归属或默认播放行为变更。

静态分析与 5626 项全量测试通过，聚合边界、320px 保护和三尺寸组件范围见
[书库系列聚合验收](validation/library-series-grouping-20261209.json)。

Kavita 手动同步采用独立的本地基线和未确认上传意图，schema 17 以新增表显式迁移；
位置与基线在同一事务内复核来源、资产、版本代次及旧进度。认证身份以摘要绑定，
原密钥仍只进入安全存储与请求内存；失败上传不会自动重放。具体范围与并发限制见
[KAV-04](kavita-source.md#kav-04-手动双向进度同步)。
