# 阅读器剩余任务

更新于 2026-12-23。优先级见[路线图](../docs/roadmap.md)。Mac 已完成双引擎性能采样，跨引擎定位、原版交互与失败恢复已在 Mac 和模拟器分项验收。移动真机已完成普通横排分页和普通竖排补验。

## 换机真机验收

在新机器按 [README 的开发环境说明](../README.md#development)准备 SDK 并按锁文件获取依赖。
用 `tool/flutter devices` 核对目标型号与设备 ID，再用 `tool/flutter run -d <设备ID>` 启动。验收记录注明提交号、设备、系统版本、样本和实际结果。

1. 先测[双引擎共用播放器](#双引擎共用播放器)和[朗读](#p2-线上朗读)。准备带声音的 EPUB、耳机和自有短测试文本，检查切换、断网、来电及后台播放恢复。Edge 须手动启用，避免发送私人正文。
2. 再测[跨章定位、竖排及原版恢复](#普通竖排与-epub-原版阅读)和[固定页](#固定版式补验)。iOS 提前安装对应词典，Android 留意播放断续。
3. [KF8 与 HTML](#跨格式扩展)仍用标准阅读，原版定位实验需要隔离工程。临时验收包、原书和本机环境配置未入库。

## P1 阅读排版与双引擎

### 双引擎共用播放器

- [x] **LATER-04M：正文音视频接入与双引擎点按**。Flutter 和原版共用应用内播放器，WebView 保持资源隔离。
  macOS 实机窗口及 Android、iOS 模拟器均通过播放、暂停、拖动、继续播放、关闭清理、缺失资源恢复和跨章阅读。
  详见[双引擎点按记录](../docs/validation/epub-chapter-media-20261219.md)。
- [x] **LATER-04M：正文音视频真机播放与恢复**。双端已复核[播放和损坏资源恢复](../docs/validation/epub-chapter-media-20261219.md#移动真机补验)、[暂停时连续跳转](../docs/validation/epub-chapter-media-20261219.md#暂停时连续跳转)及[不支持的编码与加载恢复](../docs/validation/epub-chapter-media-20261219.md#不支持的编码与加载恢复)。
  [iPhone 原生网页点按](../docs/validation/epub-chapter-media-20261219.md#iphone-原生网页点按)已核对动态画面和异常恢复。Mac、iPhone 和 Redmi 均已核对[暂停跳转与续播画面](../docs/validation/epub-chapter-media-20261219.md#暂停跳转画面与-apple-本地补丁)。
- [ ] **LATER-04M：正文音视频人工听测**。在 Mac、iPhone 和 Redmi 检查实际出声和音画同步。

### 原版图片与主题

- [x] **LATER-04M：图片与主题**。原版支持点图和“本章图片”预览。可重排整章支持切换阅读背景并恢复原书配色。
  macOS 实机与 Android、iOS 模拟器已核对图片查看、原文位置和批注命中。见[验收记录](../docs/validation/epub-original-images-theme-20261219.md)。

### 普通竖排与 EPUB 原版阅读

- [x] **原版横排分页**。iPhone 12 mini 和 Redmi K70 Pro 已核对按钮、滑动、跨章往返、书签、字号、旋转及返回标准阅读。见[真机记录](../docs/validation/epub-original-pagination-20261222.md)。
- [x] **原版分页补验**。iPhone 和 Redmi 均已核对[长表分页与图片预览](../docs/validation/epub-original-pagination-20261222.md#图文分页真机补验)、切入分窗章降级及回访普通章恢复分页。
- [x] **LATER-04I：混合版式自动选择**。macOS 实机与 iPhone 模拟器已在同一本书中连续核对普通正文、复杂竖排、段内图文混排和固定页的引擎选择与返回位置。
  macOS 另核对跨章回访。见[混合版式验收](../docs/validation/epub-mixed-layout-20261219.md)。
- [x] **LATER-04H：跨引擎定位**。macOS 实机、iPhone 和 Android 模拟器核对跨章书签、多段批注的可见文字与关闭原版后的标准阅读位置。
  见[跨引擎定位验收](../docs/validation/epub-cross-engine-position-20261220.md)。
- [x] **LATER-04H：移动真机补验**。iPhone 与 Redmi 已用[无目录样书](../docs/validation/epub-cross-engine-position-20261220.md#无目录样书双端真机补验)核对书签、跨章批注及返回入口章后直接关闭的进度。
- [x] **LATER-04M：原版工具与播放跟随**。macOS 实机、iPhone 和 Android 模拟器已核对工具菜单、朗读和 EPUB 同步音频出声及逐段跟随。
  Mac 拖选查词命中，iPhone 模拟器长按选词、添加笔记入口和查词未命中提示通过。见[交互验收](../docs/validation/epub-original-interactions-20261220.md)。
- [ ] **LATER-04M：移动真机交互与播放连续性**。iPhone 与 Redmi 已完成[工具栏、配音换段和离线朗读跟随复验](../docs/validation/epub-original-interactions-20261220.md#移动端播放跟随复验)。iPhone 原版长按选中 `river` 后已核对系统词典的中英文释义。
  双端补听实际输出，Android 用同一文件独立播放作对照，核对模拟器录音中的短暂断续。
- [x] **LATER-04G：原版性能与恢复**。Mac 同一原件对照采集双引擎可读首帧时间上界和分进程 RSS 峰值，分列 WebContent 与 GPU。
  Mac 已验证资源失败后重试和直接回退，iPhone 模拟器已验证重试、左右横屏、转回竖屏及切章返回。见[性能与恢复验收](../docs/validation/epub-original-performance-recovery-20261220.md)。
- [x] **LATER-04G：移动真机恢复补验**。两台真机核对横排分页旋转、原版资源读取失败后直接返回与重试位置。接续后收起工具栏，目标首行完整可见。见[补验记录](../docs/validation/epub-original-pagination-20261222.md#工具栏竖排与失败恢复)。
- [x] **LATER-04J：普通竖排实书节选**。Mac 和 iPhone 17 模拟器已用繁体中文小说、日文轻小说和中英混排书核对换字号及横竖排切换后的复制内容、查词、高亮和进度。
  默认字体链和指定后备字体均显示全部 13 个对照字。见[实书节选验收](../docs/validation/epub-vertical-books-20261220.md)。
- [x] **LATER-04J：竖排样章真机补验**。双端已用[编号竖排样章](../docs/validation/epub-original-pagination-20261222.md#工具栏竖排与失败恢复)核对滚动、切章回访、选区和高亮。[iPhone 竖排选词复验](../docs/validation/epub-original-pagination-20261222.md#iphone-竖排选词复验)另核对了“春”的系统词典中英文释义。
- [x] **LATER-04J：原书进度与样本字形**。iPhone 和 Redmi 已用[《紅樓夢》完整 EPUB](../docs/validation/epub-vertical-books-20261220.md#原书真机补验)核对第一回换字号与横竖排切换后的进度，独立样章的 13 个对照字均可见。
- [x] **LATER-04J：跨应用粘贴**。iPhone 和 Redmi 从竖排选区复制到独立应用，12 个字符、标点和字序均与原文一致。见[双端粘贴验收](../docs/validation/epub-vertical-books-20261220.md#竖排跨应用粘贴)。

### 跨格式扩展

- [x] **LATER-04L：KF8／AZW3 与本地 HTML 原版阅读评估**。Mac 与 iPhone 17 模拟器完成[原书对照](../docs/validation/kf8-html-original-evaluation-20261220.md)，核对样式、资源隔离与原文往返。建议优先评估 KF8 手动单章预览，两类格式仍用标准阅读，保留导入限制。
- [x] **LATER-04L：首标题与列表定位补验**。Mac 与 iPhone 17 模拟器各通过 46 个采样点，重开原件后 92 条记录均有效。见[列表定位补验](../docs/validation/kf8-html-original-evaluation-20261220.md#列表定位补验)。
- [x] **LATER-04L：图文章节补验**。两种 iPhone 模拟器分别检查 23 张插图前后位置及第二章偏移 2191，重开后 94 条记录均有效。见[插图两侧定位补验](../docs/validation/kf8-html-original-evaluation-20261220.md#插图两侧定位补验)。
- [x] **LATER-04L：Android 模拟器补验**。KF8 与 HTML 共 92 个采样点定位和重开校验通过，已核对首标题偏移、插图两侧及未授权资源拒绝。见[Android 模拟器定位与隔离](../docs/validation/kf8-html-original-evaluation-20261220.md#android-模拟器定位与隔离)。
- [x] **LATER-04L：真机补验**。Redmi 与 iPhone 各通过 92 个定位请求和重开校验，已核对资源隔离、章末插图及返回位置。见[双端真机定位与隔离](../docs/validation/kf8-html-original-evaluation-20261220.md#双端真机定位与隔离)。第二章偏移 2191 首次失败未复现，原因仍未确定。整章未对齐时禁止写回。

### 固定版式补验

- [x] **LATER-04E：相邻小词自动点选与缩放**。Mac 横竖窗口和 iPhone 17 模拟器横竖屏已核对歧义提示、空白点按、放大平移、复位与关闭。放大后 12 次中心点按均返回目标原文范围。见[固定页点选验收](../docs/validation/epub-fixed-word-selection-20261220.md)。
- [x] **LATER-04E：双端固定页自动补验**。Redmi 与 iPhone 横竖屏均已核对字体替换、相邻小词、词间空白、歧义提示、[偏心缩放与复位](../docs/validation/epub-fixed-word-selection-20261220.md#双端偏心缩放与复位)及点选后的原文范围。
- [ ] **LATER-04E：双端人工点选**。参照[移动真机分项记录](../docs/validation/epub-fixed-word-selection-20261220.md#移动真机分项记录)，按[固定页样本矩阵](../docs/epub-rendering-profile.md#固定页样本矩阵)在两端核对原书字体、人工误选率及偏心缩放体验。

## P2 线上朗读

- [x] **LATER-06：离线可行性验证**。隔离工程中复用 Fbooks 分段与控制器，验证示例引擎取消、断流和第二句恢复。见[依赖与模拟流记录](../docs/validation/tts-flow-offline-20261220.md)。
- [x] **LATER-06：Edge 线上朗读（实验性）**。Mac 与 iPhone 17 模拟器已验证确认启用、从当前位置起读、真实合成、暂停续播、播放完成、模拟断流保留当前段及切回系统朗读。见[面板与原生播放验收](../docs/validation/tts-flow-offline-20261220.md#edge-面板与原生播放验收)。
- [x] **LATER-06：Android 模拟器补验**。已核对真实合成、暂停续播、切回系统语音、[断网保留当前句及重新联网后续播](../docs/validation/tts-flow-offline-20261220.md#android-模拟器断网与恢复)。
- [ ] **LATER-06：真机与发布前复核**。移动真机补验网络切换、音频中断及后台连续播放。上游标注仅限非商业使用，分发前核实服务条款和许可要求。

## P3 当前书籍问答

- [x] **LATER-05：端侧可用性与引用预验**。iPhone 17 模拟器已验证 44 条检索命中的回读与修订拒绝。两种模拟器均报告模型未就绪，见[本地预验记录](../docs/validation/book-qa-local-20261221.md)。
- [ ] **LATER-05：当前书籍问答**。从当前书籍检索相关段落，通过可配置的 LLM API
  回答用户问题。切书后隔离上下文，原文依据不足时明确提示。
  引用先核对书籍 ID，再通过章节、正文修订和格式专属 locator 返回原文。切书后拒绝旧请求结果，即使两本书的正文完全一致。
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

- [2026-12-19 双引擎、竖排、固定版式及省电模式验收](reader-feature-backlog-archive-20261219.md)
- [截至 2026-12-18 的验收记录及早期归档](reader-feature-backlog-archive-20261218.md)
