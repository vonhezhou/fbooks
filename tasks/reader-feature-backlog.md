# 阅读器剩余任务

更新于 2026-12-30。按[路线图](../docs/roadmap.md)排序，已验收内容见[历史记录](#历史记录)。

## P1 阅读排版与双引擎

EPUB 与 KF8 已接入[按章选择引擎与整书原版阅读](../docs/architecture.md#epub-双引擎规划)。
自动化覆盖[跨章回翻重试](../test/features/reader/presentation/epub_original_pagination_test.dart)、
[EPUB 媒体回退](../test/data/reader/epub_web_chapter_test.dart)和 [KF8 原文接续](../test/data/reader/kf8_preview_test.dart)。

移动端[固定页选词与平移](../docs/validation/epub-fixed-word-selection-20261220.md#双引擎选词与平移真机补验)已通过双端复验。
已完成[样书兼容性、移动端连续朗读、书架冷启动和 WebKit 进程内存检查](../docs/validation/epub-cross-engine-position-20261220.md#2026-12-30-双引擎收尾验收)。
桌面硬件补验见[等待环境](#等待环境)。

- **观察项**：[Linux KF8 首次高亮未写入](../docs/validation/desktop-original-20261224.md#linux-首次高亮未写入)。
  首轮缺少映射状态，原因未定。复核 X11 拖选记录，首次点击保存一条带原文证明的批注，重启后引文一致。
  若按钮可用后仍未写入，保留原始选区、映射结果和保存回执，按中断步骤排查。
- **观察项**：[macOS 首次 KF8 采样等待](../docs/validation/epub-cross-engine-position-20261220.md#macos-书架冷启动)。
  隐藏窗口后恢复可读回原位置。若前台可见时仍长时间无回执，记录窗口可见状态、章节就绪和定位回调时间。

## P2 线上朗读

- [ ] **LATER-06：移动真机补验**。在 iPhone 和 Android 上用自有短文本验证 Edge 朗读的网络切换、音频中断和后台连续播放。核对断网保留当前句、恢复网络后续播及切回系统语音，参照[模拟器断网记录](../docs/validation/tts-flow-offline-20261220.md#android-模拟器断网与恢复)。
- [ ] **LATER-06：分发前许可复核**。上游标注仅限非商业使用，发布前核实服务条款与许可要求。

## P3 当前书籍问答

- [ ] **LATER-05：当前书籍问答**。从当前书籍检索相关段落，通过可配置的 LLM API
  回答用户问题。切书后隔离上下文，原文依据不足时明确提示。
  引用先核对书籍 ID，再通过章节、正文修订和格式专属 locator 返回原文。切书后拒绝旧请求结果，即使两本书的正文完全一致。
  同时评估平台自带的 AI API，优先验证 iOS 的 [Foundation Models](https://developer.apple.com/documentation/foundationmodels/)
  端侧模型。模型不可用时给出提示，不自动将问题和正文转发到云端。

## 等待环境

按以下顺序补验，缺少条件时可先处理其他项。

- [ ] **ENV-02：物理耳机与真实来电**。覆盖 TTS、本地有声书及 EPUB 配音的真实
  中断和恢复。沿用 2026-11-18 的暂缓决定，待耳机与真实来电条件具备后补验。

- [ ] **桌面原版阅读交互**。已完成[桌面自动输入](../docs/validation/desktop-original-20261224.md#2026-12-30-桌面输入与缩放复验)
  和 [Linux 远程桌面复验](../docs/validation/desktop-original-20261224.md#2026-12-30-linux-远程桌面复验)。
  仍需用实体鼠标检查 Windows 和 Linux 的 EPUB、KF8 点图、拖选、菜单遮挡、滚轮与接续落点。
  两端均检查跨显示器 DPI 变化，尤其是缩放后跳章、切回连续滚动时的首次滚轮方向。

- **ENV-04：桌面收书与出声**。2026-12-18 因环境不足暂缓。每个平台、每项能力分别验收。
  直连收书需从另一台设备的浏览器直接访问应用显示的地址，上传样本并确认入库。
  当前测试主机没有物理声卡，两端硬件出声与实际听感均暂缓，待有可用音频输出设备后补验。
  - [x] Linux [经代理传书](../docs/validation/desktop-original-20261224.md#浏览器传书)的错误口令、入库、去重和停止接收。
  - [x] Linux [远程播控与数字音轨](../docs/validation/flow-inline-media-20261224.md#2026-12-30-linux-远程音频复验)，含 KF8 断线重连。
  - [ ] Windows 浏览器直连收书
  - [ ] Windows 硬件出声
  - [ ] Linux 浏览器直连收书
  - [ ] Linux 硬件出声
  - [x] Windows、Linux 标准阅读页的 EPUB 和 KF8 段内图片、音视频播控、互斥、
    翻页离屏停止和[数字音频回环](../docs/validation/flow-inline-media-20261224.md#2026-12-30-标准阅读页与数字音频回环)。
  - [ ] 两端用实体鼠标操作播放器并核对暂停跳转前后的音画同步。Windows 需在同一会话测量
    输出声音与最终画面。Linux 需在支持 EGL 的图形会话核对渲染路径，再复测虚拟桌面观察到的画面滞后。
- [ ] **ENV-01：第三方云盘／文档提供方**。环境可用后验证临时文件授权、分享和资源
  目录交接。沿用 2026-11-18 的后移决定。

## 换机真机验收

在新机器按 [README 的开发环境说明](../README.md#development)准备 SDK 并按锁文件获取依赖。
用 `tool/flutter devices` 核对目标型号与设备 ID，再用 `tool/flutter run -d <设备ID>` 启动。验收记录注明提交号、设备、系统版本、样本和实际结果。

临时验收包、原书和本机环境配置不入库。KF8 与 HTML 的原版定位实验使用隔离工程。

## 执行与验收约束

- 每次只选择有明确交付结果和结束条件的任务；新增规划不等同于已授权自动实施。
- 沿用现有格式专属 locator，保护原件、阅读记录及凭据，不以清库完成迁移或恢复。
- 线上朗读和云端问答须经用户明确启用，仅发送必要的正文片段，API 密钥使用安全存储。
- 外部服务写入限于隔离环境和自有样本；实现决策不改变当前默认阅读行为。
- 先做规则及失败恢复的最小充分验证；真实接口做契约冒烟，原生能力按实际平台补验。
- 完成后的简短结论进入验收记录，待办只保留剩余项；历史快照不用于判断当前状态。

## 历史记录

- [2026-12-30 Windows 与 Linux 的 KF8 整书跳转、EPUB 与 KF8 高亮重开、双引擎接续和异常恢复](../docs/validation/desktop-original-20261224.md#2026-12-30-双引擎工作区验收)
- [2026-12-30 macOS 原版视口、双引擎切换与连续朗读复核](../docs/validation/epub-cross-engine-position-20261220.md#2026-12-30-macos-原版视口与连续朗读)
- [2026-12-29 iPhone EPUB 原版视口空采样修复与 12 轮真机复核](../docs/validation/epub-cross-engine-position-20261220.md#iphone-epub-中段视口复核)
- 2026-12-29 双端真机[自动选引擎、整书跳转与异常恢复](../docs/validation/epub-cross-engine-position-20261220.md#android-自动选引擎整书跳转与异常恢复)和[浮动图长章跨窗跟随与高亮](../docs/validation/flow-inline-media-20261224.md#2026-12-29-浮动图长章真机补验)
- [2026-12-29 EPUB 与 KF8 双端真机跨章、冷启动及高亮补验](../docs/validation/epub-cross-engine-position-20261220.md#2026-12-29-epub-与-kf8-真机重开)
- [2026-12-28 LATER-04E 固定页双引擎跨行拖选、放大镜、触感与返回复验](../docs/validation/epub-fixed-word-selection-20261220.md#放大镜跨行与触感补验)
- [2026-12-25 Windows 与 Linux 原版阅读页交互补验及 Linux 底栏遮挡修复](../docs/validation/desktop-original-20261224.md#2026-12-25-正式阅读页交互补验)
- 2026-12-24 [三端音画同步](../docs/validation/epub-chapter-media-20261219.md#三端人工听测)、[配音与离线朗读](../docs/validation/epub-original-interactions-20261220.md#双端人工试听)、[固定页手势、字体与点选](../docs/validation/epub-fixed-word-selection-20261220.md#双端人工点选与字体对照)
- [2026-12-24 KF8 单章预览双端真机验收](../docs/validation/kf8-original-preview-20261223.md#双端真机验收)
- [2026-12-23 双引擎、播放、跨格式定位、线上朗读与问答预验](reader-feature-backlog-archive-20261223.md)
- [2026-12-19 双引擎、竖排、固定版式及省电模式验收](reader-feature-backlog-archive-20261219.md)
- [截至 2026-12-18 的验收记录及早期归档](reader-feature-backlog-archive-20261218.md)
