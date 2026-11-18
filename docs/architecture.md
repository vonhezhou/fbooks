# Fbooks architecture

Fbooks is a local-first reader for comics and ebooks. A local library and an
OPDS catalog are both library sources; neither is treated as a special case by
the reader.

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

## iOS 沙盒目录迁移

- iOS 更新安装可能改变 `Containers/Data/Application/<UUID>`。数据库保存的文件
  URI 在容器整体移动后需要重新绑定，否则文件仍在新沙盒中，阅读器却报告缺失。
- `LocalDatabase` 在 iOS 的 `beforeOpen` 中执行托管引用事务迁移，先于书库读取与
  备份恢复清理；schema 保持 13，不改表结构。测试与独立验收库通过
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
- 页面指纹使用 ZIP 目录内的 CRC32 与未压缩字节长度，版本前缀为
  `zip-crc32-v1`。修订标识对实际阅读顺序中的图片路径与页面指纹序列计算
  SHA-256。该识别用于普通文件修订恢复，打开时只读取目录信息。
- 修订相同时同时核对原页位置与指纹。修订变化后在全部页面描述中查找唯一
  指纹匹配，支持插页、删页与改名。重复或缺失匹配时提示用户并展示开头，
  保留原持久化进度直到用户继续阅读。旧页码进度沿用已有恢复语义。
- Mansou 离线漫画在补充服务端章节身份时保留本地指纹和修订标识，在线漫画
  继续按服务端章节身份与页码恢复。
- 各阅读器在 `hidden`、`paused` 与 `detached` 时刷新待写进度，漫画先提交
  尚待同步的可见滚动页。关闭时也刷新待写位置，成功恢复或实际阅读产生的位置
  才进入保存流程。
- 写入按阅读器串行执行。失败后保留最新请求供后续后台事件、翻页或关闭重试，
  旧请求不得清除较新的待写位置。漫画使用请求序号区分快速返回同一页的写入。

- 初次恢复等待本轮进度读取完成，刷新期间携带的旧缓存不得锁定恢复位置。
  文字分页锚点跳过上一段尾部空白，确保字符恢复仍落在当前页。PDF 导航完成
  后以最新请求目标页打破相同可见面积的平局，过期导航结果不提交位置。

## 后台系统朗读

- 文字阅读工具栏从当前位置建立朗读队列，共用 TXT、EPUB、MOBI、FB2、Markdown
  与受限 HTML 的 `FlowReadingSession`。漫画和 PDF 暂无该入口。系统语音和持久化
  经 `SpeechEngine`、`SpeechPlaybackRepository` 装配，媒体控制经 `SpeechMedia` 装配。
- `speechPassages` 保留原文空白，在句末、换行和约 280 个 UTF-16 单元处分段，
  长度边界避开代理对。每段使用 `FlowTextIndex` 的章节身份、修订和规范范围。
  从光标所在段开始，暂停和进程恢复重播当前段，已完成段落保存结束光标。
- 队列、当前书、文字范围、离线语音身份和语速写入单个 `speech-playback.v1` JSON。
  写入串行执行，当前段保存成功后才朗读。重启恢复为暂停，书籍缺失、正文修订、
  离线语音消失和持久化失败均保留队列，用户可修复后重试或从阅读页重新开始。
  该键属于设备播放状态，当前 ZIP 备份范围沿用既有白名单。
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
  复用 schema 9 的 locator 字段，数据库 schema 保持 11。
- PDF 复用批注列表、四色编辑、笔记、筛选及导出。仅在文本允许复制时提供创建入口，
  图像页沿用已有阅读能力。仿真翻页工具栏提供“选择文本/结束选文”，选文期间暂停
  卷曲拖动，保留 PDF 选区、缩放和滚动。批注存入书库数据库。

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

## 排版与单书偏好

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

iOS 目录与入口使用 `fbooks/document_folder` 的原位系统选择器，保留两次选择的原始
URL；不使用会将入口复制到临时目录的文件导入模式。原生持有 security-scoped
访问权，并以一次性 token 交给 `LocalPublicationCandidate.access`。导入、重复检测、
修复、共享内容校验失败和页面退出均释放访问权；取消或边界校验失败在选择端释放。
其他平台继续使用原有文件夹选择器。托管包仍只复制实际引用的章节与资源。
2026-11-18 River 真机系统面板已验证 Markdown/HTML 与关联章节、图片、CSS，删除
来源目录后新进程七本书均可读。实际托管包排除无关文件，连续目录取消和重试通过。
第三方文件提供方、入口面板取消与移动端修复面板仍待专项。



## 统一书源与搜索

- 主导航提供书库、搜索、收藏、书源与设置。书源按用户配置的实例组织，
  本地文件、OPDS 和 Mansou 共享入口；Mansou 的内部源保留在服务器下。
- 搜索按来源独立维护结果、分页与失败状态。本地立即返回，OPDS 从目录发现
  搜索能力，Mansou 小说按 NDJSON 逐源返回；取消后忽略迟到结果。
- 搜索结果与书库出版物具有独立生命周期。只有加入书库或获取文件才持久化
  出版物，凭据仍存安全存储。作品身份包含服务器、内部源与远程作品标识。
- 远程章节通过阅读会话适配现有阅读器。阅读位置保存章节身份与章内锚点，
  保留旧本地 locator 的编解码。离线下载沿用受管文件与失败清理流程。
- OPDS 1 使用 OpenSearch 描述，OPDS 2 使用 `query` URI 模板发现搜索能力。
  缺少搜索能力的目录提供浏览入口。
- Mansou 在线漫画按章节加载图片清单与图片，小说按章加载正文；会话缓存有界，
  关闭阅读器会释放会话并取消请求。服务器任务身份随作品保存，详情页可以恢复
  状态并执行暂停、继续与取消。小说默认获取 EPUB，原有 TXT 导入入口继续可用。
- 下载任务记录目录身份快照。CBZ 章节文件夹与 EPUB 章节通过该快照映射到在线
  locator，格式变更不改变远程作品身份。无法唯一匹配的文件夹不推断章节 ID。

## macOS 凭据与网络访问

- macOS 的 Debug/Profile 与 Release 沙盒配置都需要出站网络权限，供 OPDS、
  Mansou 和远程封面访问使用。
- 当前 macOS 宿主使用 ad-hoc 签名，书源凭据通过 `fbooks/credentials` 通道访问
  系统本地登录钥匙串，使用非同步账户匹配。读写键名沿用既有书源命名空间。
  更新通过 `SecItemUpdate` 原子执行，删除不存在的条目视为成功。
- `SecureCredentialStorage` 集中装配凭据访问，Mansou 与 OPDS 共用。其他平台
  由 `flutter_secure_storage` 提供实现。诊断只记录操作与错误码。
- 凭据访问须在实际签名和沙盒构建中验证读、创建、替换、重复删除，以及留空
  Token 的配置保存。Dart 替身测试用于验证接口与界面错误恢复。


## 本地备份与恢复

- 设置中的数据管理提供 ZIP v1 备份。`manifest.json` 记录应用、数据库版本、
  九张业务表、设置允许列表、字体清单及 URI 映射，文件存为 `files/<sha256>`。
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


## 阅读辅助与按键

- 四格式通过共用 `ReaderAssistance` 接入阅读尺、焦点阅读带、按键与自动滚动。
  阅读尺可拖动并通过设置调整位置，焦点带遮暗带外正文，位置与高度均可调整。
  控制栏隐藏时遮罩覆盖全部正文；显示时保留控制区交互。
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
- 自定义绑定在当前阅读器拥有焦点时优先分发，避免正文选择控件吞掉组合键。
  文本编辑器与弹出面板保留自身输入，设备键按当前平台收到的事件分发。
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
  390/800/1280 尺寸反馈。Finder 实际拖拽与系统授权、Windows/Linux 原生操作待验收。

## 系统文件打开与导入交接

- `SystemFileOpenSource` 提供请求通知、待处理批次及 `finish`，由正式 `main`
  按平台注入。macOS 与 iOS 使用 `fbooks/system_file_open` 通道，Windows/Linux
  接收本地路径与 file URI 启动参数，支持 `--` 和路径点段规范化。
- Apple 宿主在系统回调时持有 security-scoped URL 访问权，原生进程内队列保留
  尚未完成的请求。Dart 连接时重放未完成批次，成功、取消与失败均通过 `finish`
  释放访问权并移除请求。畸形通道批次也清理已经取走的有效请求。
- macOS 在 `AppDelegate` 接收冷启动与运行中的文件 URL，在窗口创建时装配通道。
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
- iOS 其他文件类型、多文件直接打开及第三方资源目录提供方继续验收。Windows/Linux
  启动参数和批次规则有自动回归，原生运行与分发文件关联仍待环境。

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
- 上述真机范围为标准文件 URL 分享；第三方云盘/临时文件提供方、Android 真机
  系统分享及移动端文档资源目录选择继续单独验收。原工程签名及正式书库未改动。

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

- SVG 的当前图形、资源与失败配置见[EPUB 呈现配置 v7](epub-rendering-profile.md#svg-图形)。
  `LocalSvgImage` 在图片进入 Flutter 呈现前规范化与校验，包内章节在阅读工作 isolate
  中处理。文档包快照包含 SVG 引用的包内栅格图片，备份直接复用现有文件打包。
- `FlowBlock.image` 增加可选媒体类型和固有尺寸，保留既有栅格图片调用方式。
  `ReaderImage` 在 SVG 解码前提供固定比例尺寸，图形排版继续进入原有分页测量。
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

## Wi-Fi 传书

- 书库工具栏打开传书窗口，由用户选择本机 IPv4 地址并手动开启临时 HTTP 服务。
  端口由系统分配，每次开启生成八位连接口令，口令仅保存在内存。浏览器页面
  提供中英文提示、逐个上传、多选文件、进度和取消。单文件上限 2 GiB，同时
  接收一份文件，正在接收时的其他上传返回忙碌，浏览器可稍后重试。
- 当前接收 CBZ、EPUB、PDF、TXT、MOBI/AZW3、FB2/FBZ/FB2.ZIP。需要配套资源
  目录的 Markdown/HTML 继续通过已有文件夹入口导入。HTTP 入口提供静态上传
  页面和带口令上传，校验所选地址的 Host、同源 Origin、文件名及实际接收长度。
  每分钟最多允许十次错误口令尝试，已知长度和分块上传均执行大小限制。
- 数据经流式写入应用支持目录 wifi-inbox，文件刷盘后写版本 1 manifest.json，
  再把 .partial-* 原子重命名为 batch-*。202 响应表示批次已进入持久化队列。
  导入成功后先重命名为 .finished-* 再删除，启动时继续清理中间目录。导入
  失败写 deferred 标记并保留原文件，用户重试后重新消费。清理失败保留可重试
  状态，队列目录暂不可用时也允许修复后重新初始化。
- CompositeSystemFileOpenSource 为系统来源和 Wi-Fi 来源附加独立批次前缀，
  分别确认成功、延期及重试。OpenSystemPublications 继续使用文件内容身份查重，
  PublicationImportCoordinator 串行处理托管导入。原系统请求沿用单文件直读，
  Wi-Fi 批次通过 openAfterImport=false 在导入后显示书库。当前弹窗和草稿完成后
  再处理队列，传书窗口显示待导入数量和关闭后继续导入的提示。
- 接收状态由独立服务持有，关闭传书窗口后可继续接收。Android/iOS 进入 hidden、
  paused 或应用 detached 时停止接收并清理当前未提交上传，已提交批次保留。
  返回前台后由用户重新开启。桌面端保留服务直到用户停止或应用退出。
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
- iOS 首次本地网络授权/拒绝、Windows/Linux 运行、AP 隔离及存储空间耗尽仍待对应环境验收。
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


## 版式声明与降级提示

`FlowChapter.layoutFeatures` 保存当前章的固定版式和竖排声明。EPUB 从原始 OPF
取得全书与单项布局，`flowHtmlLayoutFeatures` 复用受控选择器和 CSS 级联，HTML
文档在同一语义解析结果中携带声明。包内样式先展开，缺失样式时保留可用正文和
已识别的包声明。字体装配在重建章节时继续传递声明集合。

阅读器在章节开头显示单个 `FlowLayoutNotice`。其文字通过 disabled selection
排除于选择容器，分页测量把显示标题和提示作为两个非正文段落，文字范围映射
继续消费规范正文。版式声明由托管原文派生，原始文件和备份负责恢复该信息。
本轮按既有原生可重排方案完成兼容性评估及提示，完整固定版式/竖排后端进入
扩展讨论，后续清单按已授权范围继续推进。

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

## Audiobookshelf 来源

- `LibrarySourceKind.audiobookshelf` 沿用书源仓储和共享作品详情。书源身份与 library/item
  身份共同生成稳定作品 URI，保存入库、下载重试和重新打开详情共用此身份。内部书库
  使用 `GET /api/libraries`，仅展示 book 类型。浏览使用分页 expanded items，搜索
  使用各书库 search API，每库最多返回 100 条匹配；完整列表通过书库分页浏览。
- API Token 通过独立 `fbooks.audiobookshelf` 安全存储命名空间保存，复用已有 Token
  仓储端口与平台安全存储。源配置失败回滚原 Token，包含书籍的实例保留删除保护。
  连接测试访问认证业务接口。支持反向代理路径前缀，API 与封面通过 Authorization
  请求头认证，文件下载拒绝重定向。凭据与播放服务进度均保持当前既有本地边界。
- `HttpAudiobookshelfClient` 将 expanded audioFiles 按 index 转为受控音轨目录，保留
  inode 与文件名。排除失效、缺失、播客和不可播放的音频格式，当前支持 MP3/M4A/M4B。
  搜索的紧凑文件记录由详情请求补齐。请求与数据流支持取消和超时。
- `LocalAudiobookshelfImporter` 先保存可恢复的作品元数据，再逐轨下载到独立托管文件，
  核对响应长度、真实解码和 SHA-256。全部成功后在同一 Drift 事务中保存主文件、
  稳定主轨及附加音轨。整本传输串行去重，取消、断流、解码与数据库失败清理本轮副本。
- 重下载保留每轨时钟与速率。远端内容或已下载轨道列表变化时保留现有文件并提示失败。
  提交前重新核对书籍、主资产与音轨修订，下载期间的删除、修复和轨道修改使旧请求
  失效。主文件与音轨继续使用 schema 13，ZIP 复用既有来源与托管文件契约。
- 首版通过整本下载接入本地音频播放器。服务端播放会话、进度同步、ebookFile 配对与
  M4B 内嵌章节分别保留后续范围。2026-11-17 用户确认使用本地契约服务进行接入验收，
  真实 Audiobookshelf 实例和移动真机验证单独跟踪。
