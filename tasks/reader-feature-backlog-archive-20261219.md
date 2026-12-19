# 阅读器验收记录（2026-12-19）

归档自 `79ad11b9`。各项记录反映当次验证的范围，当前进度见[阅读器剩余任务](reader-feature-backlog.md)。

## 固定版式

- **LATER-04A 至 04D**。[固定版式正文](../docs/epub-rendering-profile.md#固定版式正文)覆盖静态叠图、可选正文、相邻页滚动、横屏双页和进度恢复。
- **LATER-04E**。已接入段落字体、重叠检测、放大与相邻范围误触保护。
  原书单页原型在 iPhone 上通过合成手势验证，另一套样书的两页已核对[字体引用、正文回退与模拟点按](../docs/epub-rendering-profile.md#固定版式与竖排评估)。
  两页均发现同色不可见句点，已为分组正文和普通图文页增加可见性检查。

## 历史记录

- **LATER-04M（2026-12-19，原版播放跟随）**。接入朗读与 EPUB 同步音频。Widget 用测试引擎核对跟随
  开关、换章和暂停，朗读临时高亮不可编辑，定位不可用时播放器不提供从当前位置朗读。
  Android API 36 模拟器用合成原文验证 WebView 滚到偏移 290，命中含扩展汉字的范围 `[290, 296)`，
  清除临时高亮后不再命中。该探针只验证定位和高亮，未播放真实音频。
- **LATER-04H／04M（2026-12-19，跨章批注）**。Widget 回归通过书签进入第二章，按该章范围命中跨章批注，
  改色和编辑笔记后从列表回到第一章。两章分别投影新颜色，原始多段范围与来源证明不变。未覆盖原生滚动。
- **LATER-04M（2026-12-19，原版书内链接）**。支持书内跳转、跨章脚注、嵌套和回链。
  Android API 36 模拟器实际点击核对跨章与嵌套弹窗。macOS WebKit 合成页验证收到链接点击后原页面只加载一次。
  资源与会话测试覆盖歧义目标、伪造编号、外链、非法编码和关闭后失效。Apple 端应用内手势待验。
- **LATER-04M（2026-12-19，原版工具）**。接入目录、书签、全文搜索及 Apple 系统查词。可直接点击单条
  高亮编辑；重叠时回到列表。Widget 验证目录与搜索跨章、正文无法核对时不创建书签、旧高亮不会覆盖编辑结果。
  Android API 36 模拟器按实际着色区域核对直接点击，拖动与长按未触发编辑。macOS WebKit 竖排注音
  单条、重叠与空白命中通过。iPhone 17 Pro 模拟器复现合成后位置回退，增加帧同步与位置复核后，
  [宿主探针](../tool/probe_epub_original.dart)和连续 10 次前后交替跳转均命中预期原文。
- **LATER-04M（2026-12-19，原版批注）**。可核对整章支持选文高亮与笔记，批注列表可改色、编辑、
  删除与跳转。三端[宿主探针](../tool/probe_epub_original.dart)验证高亮注册、替换、清除和定位不漂移。
  macOS WebKit 可见窗口按渲染帧同步，竖排注音跨节点选区 0–6（含扩展汉字）绘制后检测到 2,292 个黄色采样点，清除后归零，正文未改写。
  传入 `--dart-define=VERIFY_SELECTION=true` 后在最后一次定位时长按可见文字，额外验证非空选区。
  Android API 36 模拟器已验证实际页面长按后点击高亮仍能读取选区。Widget 测试覆盖错误引文拒写、
  创建、编辑与删除后的两端共享数据投影。尚未覆盖真机和旧版 WebView。
- **LATER-04H（2026-12-19，实书接续）**。macOS《草枕》首章排除独立标题“一”后，两端 8,108 个规范
  UTF-16 码元完全一致。滚动后首个可见 DOM 偏移 3,999，关闭返回原文偏移 3,802。Android API 36 和
  iPhone 17 Pro 模拟器通过含同名小节的[定位探针](../tool/probe_epub_original.dart)。
  实书临时 SQLite 库与阅读会话重开后，书签和批注起点均映射回 DOM 偏移 3,999，批注来源校验通过。
  Widget 回归覆盖原版返回、重开后取消接续、标准阅读批注高亮与书签候选位置。
- **LATER-04G／04I（2026-12-19，macOS Debug 单次采样）**。临时入口在同一进程打开原件并保留
  Flutter 布局后切换原版。《草枕》首章自动选择标准阅读，Haruko 第 2 页选择原版。分别从打开原件到
  Flutter 布局帧结束用时 796／436 ms，从手动切换到原版就绪用时 289／239 ms。两者起点不同，
  未测实际可读首帧。宿主 RSS 在切换前、累计峰值、关闭 3 秒后分别为 428／464／453 MiB 和
  399／426／419 MiB。同期新增 WebContent 采样峰值约 45／42 MiB，GPU 约 28／20 MiB，
  Networking 各约 8 MiB。按新增进程估计，未核实独占归属，峰值不可直接相加。关闭后仍观察到
  WebContent 进程，单次运行无法判断长期回收情况。

- **LATER-04H（2026-12-19，Android 正式接入）**。API 36（WebView 133）和 API 37（WebView 145）
  模拟器使用正式宿主和 200 段合成 EPUB。在清理后加入内联脚本及 `onload`，两版 Chromium 均报告 CSP 拦截，
  正文保持不变，打开恢复偏移 290，关闭返回 730。iPhone 模拟器横排和 macOS 竖排复核同一定位函数。
  在独立模拟器运行 `tool/flutter run -t tool/probe_epub_original.dart`，可用[离线探针](../tool/probe_epub_original.dart)
  单独核对脚本拦截与两次定位。未覆盖真机和其他 WebView 版本。
- **LATER-04H（2026-12-19，Android 独立试验，未接入）**。API 36 模拟器使用合成 EPUB，独立副本开启
  WebView JavaScript 并设置响应头 `script-src 'none'`。在清理后的样章加入仅设置标记的内联脚本和
  `onload`，页面加载完成后两者仍在，标记均未设置。宿主恢复偏移 290，移动后返回 730。
  两种定位提示的换行差异曾改变视口高度，统一预留高度后复验通过。只验证了该模拟器上的两个样例。
  本次试验未改正式设置，后续接入见上方记录。
- **LATER-04H（2026-12-19，原文接续）**。macOS 竖排及 iPhone 模拟器横排使用 200 段含扩展汉字的 EPUB 2 样本，
  打开时恢复到 UTF-16 偏移 290，移动后关闭返回 730。Flutter 测试核对保存和重开。Android API 36
  模拟器关闭页面脚本后，宿主求值也返回空，继续按章打开并保留旧位置。
- **LATER-04G 至 04I（2026-12-19，应用内）**。macOS、iPhone 17 Pro 模拟器和 Android API 36 模拟器
  使用同一 EPUB 2 样本，经过[原件快照](../lib/data/reader/local_epub_original.dart)和[阅读视图](../lib/features/reader/presentation/epub_original_page.dart)
  连续打开两章，关闭后未残留 EPUB 快照。资源测试覆盖来源变化、并发关闭和跨域拒绝。Widget 测试覆盖失败、重试、切章和返回。
  仅验证加载信号与清理，未据此推断视觉一致性、真机性能或整本 EPUB 3 兼容性。
- [x] **LATER-04K（2026-12-19）**。阅读设置新增「TXT、MOBI、FB2 纯文字章节竖排」，默认关闭，
  支持全局或单书设置。已有 EPUB 偏好不影响这些格式。沿用 [Flutter 竖排](../docs/epub-rendering-profile.md#竖排正文)
  的字形、32,768 个 UTF-16 码元和 4,096 个元素上限。TXT 按整本单章判断。三种格式验证重开定位和切回横排，
  FB2 脚注和 MOBI 图片验证横排回退。窗口截图检查覆盖 390×844、800×1000、1280×800，未做真机触控验收。
- **LATER-04G（2026-12-19，整包输入）**。macOS 在项目根目录运行
  `dart tool/probe_epub_webkit.dart book.epub 0`，末项为从零开始的 spine 序号。
  [Dart 探针](../tool/probe_epub_webkit.dart)持有只读快照，按 [OPF 清单](../lib/data/reader/epub_web_chapter.dart)
  提供本章、CSS、图片和字体。WebKit 不接触原件路径。固定页缩小后复核完整视口，可重排覆盖优先。
  测试《草枕》、Haruko、Cole、Sous le vent、La Page Blanche 和 Hefty Water 各一章。修复 Haruko 右侧裁切后，
  与 La Page Blanche 一同复核整页。缺图副本触发失败，Flutter 转换路径重新读到原章，未验证应用内切换。
  《草枕》与 Haruko 的 390×844 首屏均已对照。WebKit 保留原版注音、着重号和作者背景。
  `loadToSnapshotMs` 从创建 WebKit 配置计时，`hostPeakRssBytes` 包含 Swift 解释器，不含 Dart 和 WebContent。
  Flutter 测试进程包含转换和测试框架。两者不可直接比较，不能据此设定引擎选择阈值。

- **LATER-04J（2026-12-19）**。[Flutter 竖排](../docs/epub-rendering-profile.md#竖排正文)补齐字素定位和书名号禁则。
  [bambook](https://pub.dev/packages/bambook) 和 [tategaki](https://pub.dev/packages/tategaki) 仅作能力参考。
  三种窗口尺寸的组件测试验证生僻字注音、选区高亮及翻页定位。合成截图中 Hiragino Sans GB 缺少「𠮷」，
  增加 Hiragino Sans W3 后备字体后显示正常。
- **LATER-04G（2026-12-19）**。[macOS 离线探针](../tool/probe_epub_vertical_webkit.swift)可用
  `swift -swift-version 6 tool/probe_epub_vertical_webkit.swift` 运行。合成 XHTML 的 11 项检查通过，
  覆盖列序、单组与逐字注音、显式两行割注、纵中横、横排嵌套、同书图片、脚本禁用、
  外链策略拦截及跨书拒绝。另用《草枕》日文竖排样章，在命令末尾追加包含 `one.xhtml`、
  `vertical.css`、`horizontal.css` 的目录。macOS WebKit 识别原样式中的 `-epub-writing-mode`，
  横向分列且 394 个注音元素均有非零高度。Flutter 通过中英文界面、四种窗口尺寸的 8 项样章预览跨页选取和跳转检查。
  该对照未测字形一致性、首屏或内存，应用仍使用 Flutter。

- [x] **ENV-03：电池供电与省电模式**。2026-12-19，Redmi K70 Pro 和 iPhone 12 mini
  在省电模式下锁屏播放本地有声书、EPUB 配音和系统朗读，每项均超过 31 分钟。
  [长测与暂停回读补测](../docs/validation/background-power-20261219.json)通过。
  接电对照见[双端预检与长测](../docs/validation/background-power-20261214.json)
  和 [iOS 锁屏交接与长测](../docs/validation/ios-playback-handoff-20261215.json)。
- **LATER-04F：扩充真实样本**。已核对混合版式、空白页、SVG 和复杂图文页，
  关键边界已纳入[固定页样本矩阵](../docs/epub-rendering-profile.md#固定页样本矩阵)。不含脚本和交互支持。
- [截至 2026-12-18 的验收记录及早期归档](reader-feature-backlog-archive-20261218.md)
- 已交付能力的范围见[WebDAV 同步](../docs/architecture.md#独立-webdav-目录的阅读进度书签与高亮同步)和 [EPUB 呈现配置](../docs/epub-rendering-profile.md)。
