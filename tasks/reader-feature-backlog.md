# 阅读器剩余任务

更新于 2026-12-19。按[路线图](../docs/roadmap.md)排序。继续核对跨引擎原文位置与资源开销。
环境验收可单独恢复，已完成项见[历史记录](#历史记录)。

## P1 阅读排版与双引擎

### 普通竖排与 EPUB 原版阅读

- [ ] **LATER-04J：普通竖排实书补验**。用繁体中文小说、日文轻小说和中英混排书核对换字号与横竖排切换后的
  复制、查词、批注和进度。分别记录设备默认字体和指定后备字体的生僻字覆盖情况。
- [ ] **LATER-04G：应用内原版阅读验证**。三端已完成[离线样章冒烟](#历史记录)。
  用同一原件测量打开到可读首帧的耗时与内存峰值，分列 WebContent 和 GPU 进程开销，补验真机旋转和资源失败。
- [ ] **LATER-04H：手动切换**。已支持工具栏按章打开及全局和单书引擎偏好。
  按[双引擎规划](../docs/architecture.md#epub-双引擎规划)继续补验跨章书签和多段批注。
  三端已接入规范文本一致时的原文接续。无法核对时保留旧进度，换章后可明确选择从该章开头进入标准阅读。
- [ ] **LATER-04M：原版阅读功能对等**。补验 Apple 系统实际手势与查词、跨章多段批注和真机菜单。
  按章节能力接入朗读跟随、图片与媒体及主题，复用标准阅读数据和交互。
  无可定位正文的固定页不强行生成文本选区。保持书籍脚本禁用。
- [ ] **LATER-04I：自动选择**。默认标准阅读，手动开启自动模式后按固定版式、复杂竖排和段内图文混排选择。
  《草枕》首章及 Haruko 第 2 页已核对选择结果，继续验证跨章混合版式。Windows 和 Linux 保持 Flutter。

### 跨格式扩展

[LATER-04K 已接入普通章节竖排](#历史记录)。长章、窗口片段和图文交互章节仍沿用横排。

- [ ] **LATER-04L：评估 KF8／AZW3 与本地 HTML 原版阅读**。EPUB 验收后再对照原书样本，
  分别验证样式还原收益、资源隔离和定位往返。保持现有导入限制，暂不为传统 MOBI、FB2 或 TXT 接入 WebView。

### 固定版式补验

- [ ] **LATER-04：完整固定版式**。遇到预览无法呈现的新静态样本时，按[版式评估](../docs/epub-rendering-profile.md#固定版式与竖排评估)
  核对字体替换后的重叠、越界与点选定位。逐词定位的多图页暂不接入，排除交互内容和脚本。
  默认继续使用可重排正文，保留原文坐标。

## P2 线上朗读

- [ ] **LATER-06：线上朗读**。通过同级项目 `../tts_flow` 接入线上 TTS，优先支持
  Edge TTS（`edge_tts`）。目前仅示例应用通过 `dart_edge_tts` 实验性接入，先验证能否
  在 Fbooks 中独立使用。沿用系统离线朗读的分段和定位，验证从当前位置起读、暂停续播、
  断网后保留当前段，以及切回系统离线朗读。

## P3 当前书籍问答

- [ ] **LATER-05：当前书籍问答**。从当前书籍检索相关段落，通过可配置的 LLM API
  回答用户问题。切书后隔离上下文，原文依据不足时明确提示。
  引用通过章节、正文修订和格式专属 locator 返回原文，版本不符时停止跳转。
  同时评估平台自带的 AI API，优先验证 iOS 的 [Foundation Models](https://developer.apple.com/documentation/foundationmodels/)
  端侧模型。模型不可用时给出提示，不自动将问题和正文转发到云端。

## 等待环境

按以下顺序补验，缺少条件时可先处理其他项。

- [ ] **ENV-02：物理耳机与真实来电**。覆盖 TTS、本地有声书及 EPUB 配音的真实
  中断和恢复。沿用 2026-11-18 的暂缓决定，待耳机与真实来电条件具备后补验。

- **ENV-04：桌面收书与出声**。2026-12-18 因环境不足暂缓。每个平台、每项能力分别验收。
  从另一台设备的浏览器直接访问应用显示的地址，上传样本并确认入库。出声测试需在有扬声器或耳机的会话中试听。
  - [ ] Windows 浏览器直连收书
  - [ ] Windows 硬件出声
  - [ ] Linux 浏览器直连收书
  - [ ] Linux 硬件出声
- [ ] **ENV-01：第三方云盘／文档提供方**。环境可用后验证临时文件授权、分享和资源
  目录交接。沿用 2026-11-18 的后移决定。

## 执行与验收约束

- 每次只选择有明确交付结果和结束条件的任务；新增规划不等同于已授权自动实施。
- 沿用现有格式专属 locator，保护原件、阅读记录及凭据，不以清库完成迁移或恢复。
- 线上朗读和云端问答须经用户明确启用，仅发送必要的正文片段，API 密钥使用安全存储。
- 外部服务写入限于隔离环境和自有样本；实现决策不改变当前默认阅读行为。
- 先做规则及失败恢复的最小充分验证；真实接口做契约冒烟，原生能力按实际平台补验。
- 完成后的简短结论进入验收记录，待办只保留剩余项；历史快照不用于判断当前状态。

## 历史记录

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
- [截至 2026-12-18 的验收记录及早期归档](reader-feature-backlog-archive-20261218.md)
- 已交付能力的范围见[WebDAV 同步](../docs/architecture.md#独立-webdav-目录的阅读进度书签与高亮同步)和 [EPUB 呈现配置](../docs/epub-rendering-profile.md)。
