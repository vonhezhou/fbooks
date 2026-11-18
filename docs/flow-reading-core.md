# 流式阅读核心

Fbooks 将为可重排格式建立一个格式无关的流式阅读核心。它的目标是让
TXT、EPUB 以及未来能够可靠提取为流式内容的格式共享同一套阅读 UI、
懒加载、缓存、选择和样式逻辑；它不是浏览器，也不试图成为完整的
HTML5、EPUB3 或 Kindle 渲染系统。

漫画和 PDF 是页面式内容，继续使用各自的阅读器，不纳入此核心。

## 架构边界

```text
格式适配器（TXT / EPUB / MOBI-KF8 / FB2）
              ↓
      FlowReadingSession（应用层）
              ↓
FlowDocument / FlowChapter / FlowBlock（领域模型）
              ↓
       FlowDocumentRenderer（Flutter 展示层）
```

- **格式适配器** 只在 data 层：读取容器、解码资源、清洗不可信标记，按需
  生成流式章节。它不返回 Widget。
- **流式阅读会话** 暴露章节清单与 `loadChapter`，协调按需加载、会话缓存和
  可丢弃派生缓存。它不解析原始 HTML，也不依赖 Flutter。
- **流式文档模型** 是受控的语义树，不是原始 XHTML/HTML 字符串。
- **渲染器** 位于 `features/reader/presentation`，只消费流式模型；它集中
  实现排版、主题、选择、图片、表格和链接交互。

当前实现已将 TXT 与 EPUB 的会话、章节目录和 Flutter 入口迁至
`FlowReadingSession`、`FlowDocument`、`FlowChapter` 与
`FlowChapterRenderer`。TXT 直接使用 `FlowInline` 渲染；EPUB 仍通过
`FlowChapter.transitionalHtml` 交给 `flutter_html`。该字段是明确的过渡
适配器，不属于长期领域模型：下一轮把 EPUB 清洗为语义块后必须移除，其他
格式不得以它作为共享输出。

## 当前排版与分页

`FlowChapterRenderer` 使用窗口内实际可用宽度（扣除用户页边距）排版，
不再将桌面正文固定限制在 720 像素。`FlowContentViewport` 在同一渲染树上
提供默认左右分页和可选连续滚动；设置保存在 `TextReadingPreferences`。
分页读取布局后的文字行边界和图片区域，避免在普通文字行中间切页。
超过单页高度的不可分割内容仍可分段访问；这不是完整的 EPUB 印刷分页引擎。

翻页支持按钮、左右滑动、方向键和 Page Up / Page Down。章节末页继续
前进会进入下一章，章节首页后退会进入上一章末页；目录仍按章节跳转。

`TextOffsetLocator` 保留章节、旧像素偏移和渲染段落锚点，新增可选的
`TextRange`，供阅读进度、后续搜索、书签与批注共用。`FlowTextIndex` 提供
范围创建、校验与原文提取。范围限定在同一章节，使用半开区间，起止相等时
表示阅读光标。

版本 1 的坐标规则如下。

- 坐标来自适配器提供的 `FlowChapter.text`，以 UTF-16 单元计数，忽略空白、
  NBSP 和对象占位符。引文提取保留范围内部的原始空格与换行。界面额外显示的
  章节标题不参与正文坐标及内容修订识别。
- TXT 章节键为 `text:body`。EPUB 使用规范化包内路径与导航锚点，在线章节继续
  使用服务端章节身份。局部文本修订标识由规范文本长度与两个确定性 32 位散列
  组成，仅用于检测变化。章节顺序改变后按键恢复，正文改变则报告定位失效。
- 当前布局的正文段落拼接后必须与适配器规范文本完整一致才能映射。渲染段落
  合并、拆分和空白变化可以保留文本坐标。包含无法对应的隐藏内容或渲染生成
  文本时保留旧段落/像素定位，避免猜测重复文本的位置。
- 渲染器替换后须继续消费相同规范文本。适配器改变文本提取语义时需保留版本 1
  映射或提供显式迁移，新坐标版本未经支持时报告失效。当前不做模糊重定位。
- 新范围优先于旧段落与像素定位。版本不支持、章节缺失、正文修订或范围无法
  映射时，界面给出明确提示并展示该章开头，继续阅读前保留原持久化进度。
  旧进度仍沿用段落锚点优先、像素偏移回退的顺序，成功映射后写入新范围。

持久化新增 `text-range` JSON 编码，保留旧的 `text-offset` 两段/四段格式和
`text-chapter` JSON 解码，无数据库 schema 变更。当前已有回归覆盖范围编解码、
原文提取、章节重排、重开、字号与窗口变化、分页/滚动切换及失效后的继续阅读。

当前仍对已加载章节整体排版，分页结果按当前布局派生；大型 TXT 的分块
加载和超长章节的增量排版尚未实现。

## 书内全文搜索

阅读工具栏的搜索入口覆盖 TXT/EPUB 全书正文，并共用 PDF 文本层的结果面板。
`BookTextSearch` 消费可替换的 `BookSearchSource`，逐章/页加载文本，工作 isolate
负责字面匹配、稳定范围与摘要，结果逐章回传。查询去除两端空白并忽略大小写，
最多返回 1000 个命中，达到上限时界面提示缩小查询范围。

TXT/EPUB 搜索结果由同一 `FlowTextIndex` 创建版本 1 `TextRange`，点击后通过
正文现有范围恢复路径跳转，同章与跨章使用同一入口。EPUB 额外实现
`FlowSearchReadingSession`，后台逐章提取与阅读器相同的正文，跳过图片、样式资源
内联并且不填充章节渲染缓存。搜索本身不写入阅读进度，用户选择结果后的正常
正文报告继续沿用既有保存流程。

PDF 适配器逐页读取原生文本层，结果保留字符起止位置。跳转时重新读取目标页的
字符矩形并转换为文档坐标，持久化仍使用 `PdfPageLocator`。无文本层的页面返回
空结果，漫画和扫描图像的 OCR 搜索继续保留在后续评估范围。

关闭面板、停止或重新搜索使旧请求失效。正在进行的单次章节解析或匹配允许完成，
其结果被丢弃且不继续请求下一章。读取失败保留已返回的命中，提供从头重试；
面板关闭后在当前阅读会话中保留查询、结果及所选序号，卸载阅读页时释放。

## EPUB 精确链接

`FlowLinkReadingSession` 提供按需解析的 `FlowLinkContent`，包含稳定范围及可选
脚注文字与内部链接。该边界由 EPUB 工作 isolate 实现，展示层通过
`resolveFlowLink` 处理同章、跨章和脚注入口，定位继续复用既有范围恢复流程。
缺失或重复目标返回空值，界面保留当前位置与进度；异步旧请求不覆盖新的显式跳转。
脚注弹窗关闭不写进度，实际导航才进入正常的正文位置报告与保存流程。

## 文字选择与批注

`FlowTextSelection` 为当前正文提供复制、高亮和笔记菜单。选择监听器返回的原始
UTF-16 位置通过 `FlowTextIndex.selectionRange` 映射，完整正文及所选文字均需
与规范文本一致。章节显示标题不参与选择；空范围、纯空白或无法对应的布局不会
创建批注，也不通过查找相同引文猜测位置。

`ReadingAnnotation` 使用原有版本 1 `TextRange`，引用保留范围内部的原始空白和
换行。范围与原文在创建后保持一致，颜色和笔记可独立修改。当前布局按段落字符
矩形绘制有效范围，字号、宽度和阅读模式变化重新投影；文档修订变化时保留记录，
跳过失效范围的绘制。高亮变化同时使待用的纸张快照失效，章节预览沿用批注内容。

## 受控中间表示

`FlowChapter.blocks` 已接入原生渲染，供新格式适配器输出受控语义内容。
当前类型如下。

```text
FlowDocument
  - publicationId
  - chapters: FlowChapter[]

FlowChapter
  - index, sourceKey, title, text
  - blocks: FlowBlock[]

FlowBlock
  - paragraph, heading(level), quote, preformatted, listItem(marker, depth)
  - image(bytes, alternativeText), table(FlowTable), divider

FlowInline
  - text, emphasized, strong, underlined, struckThrough, monospace
  - script, fontFamily, linkTarget
```

适配器通过 `flowBlocksText` 生成与渲染顺序一致的规范正文，段间以换行分隔，
列表标记属于正文，表格按行与单元格顺序拼接。图片替代说明用于无障碍，正文
坐标沿用原来的 UTF-16 规范化规则。原生块共用分页、选择、批注与稳定范围；
图片保留自然尺寸并按视口缩小，预格式化内容与宽表格可横向滚动。表格当前
使用二维纯文本单元格，复杂合并与单元格内行内结构属于后续扩展。

样式字段限定为上述语义、块对齐与文字方向。字体、字号、行高、字距、段距和
主题继续使用阅读偏好，显式用户字体优先于适配器字体族。链接保存章节与锚点
目标。跨层数据由这些受控类型构成，CSS、脚本、事件和资源路径在适配器内完成
清洗与解析。字体注册和资源读取继续由格式适配器负责，资源引用去重模型
留待后续缓存工作。EPUB 的过渡 HTML 迁移继续按其兼容性验收条件推进。

2026-11-13 已覆盖三尺寸完整正文对应、选文引文、字体/窗口重排、链接锚点与
用户字体优先级。macOS 独立实例检查标题、行内样式、列表、代码、图片、表格、
分页和滚动，并验证正文修订与位置。原生驱动使用受控单调帧调度。
链接点击通过 Flutter 指针事件分发验证。静态分析、全量 829 项测试和 macOS
Release 构建通过。

## MOBI 解析候选评估

- `unseal 1.3.0` 提供 MIT 许可的独立 MOBI API 与渐进会话。隔离实验使用
  旧 MOBI、独立 KF8、双格式混合容器及两种简单压缩样本，共 7 份，独立 API
  返回正文、目录、图片和字体清单。其渐进会话的 EPUB/XML 代码使用 XML 7 API，
  与当前项目的 XML 6 冲突，候选的 HTML 依赖同时要求 0.15.7。正式接入采用下方
  固定版本 MOBI 模块边界。样本实验保存在仓库外。
  [包说明](https://pub.dev/packages/unseal)
- `kindle_unpack 0.2.0` 的公开接口提供 MOBI/KF8 内容提取和 EPUB 打包，许可为
  GPL-3.0。当前已检查接口与依赖说明，应用接入验证待后续取舍。
  [包说明](https://pub.dev/packages/kindle_unpack)
- `dart_mobi 1.0.2` 是 LGPL-3.0 的 libmobi Dart 移植，作者说明测试覆盖有限。
  当前已检查说明与依赖契约。
  [包说明](https://pub.dev/packages/dart_mobi)

## MOBI/KF7/KF8 接入

本地导入、修复和 OPDS 下载支持 `.mobi` 与 `.azw3`，持久化格式为 `mobi`。
独立 KF8 与 MOBI6/KF8 混合容器优先读取 KF8，原始托管文件保持可备份。
导入检查执行完整容器解析，DRM、截断正文记录和声明固定版式的文件拒绝导入，
失败沿用托管副本清理与旧书库状态保护。

`PackagedFlowReadingSession` 在独立 isolate 中保存解析容器，按需生成章节和链接目标。
当前解析器首次打开会解压整书正文并提取资源，内存开销随书籍大小增长，
章节语义转换与字体注册按需执行。MOBI6 通常只有一个 HTML 流，因此其长章
仍受整章排版边界约束。七份公开样本的完整适配、搜索正文及目录校验约耗时
0.003–1.2 秒，此数据来自本机诊断脚本，包含重复读取各章与目录检查。

受控 HTML 转换器输出标题、段落、引用、列表、代码、图片、纯文本表格与
分隔线，保留基础行内样式和有限 CSS 级联。CSS 和嵌入字体沿用
`EpubStyleResolver`，支持受控 SVG 图形与包内栅格引用，详见呈现配置 v9。脚本、事件、网络、绝对文件
引用与未支持媒体无法触发资源访问。复杂 SVG、固定版式、浮动和高级 CSS
继续按受控语义降级。

稳定章节键为 `mobi:<规范包内 HTML 路径>`，规范正文由 `flowBlocksText` 生成，
沿用版本 1 `TextRange`。搜索与正文使用同一转换过程。目录可指向同章锚点，
重复和缺失锚点返回不可定位状态，导航保持原位置。搜索、书签、批注、字体、
单书偏好、双书工作区、计时和备份复用现有流程，无数据库 schema 变更。

包内链接的 URL fragment 解码一次后再匹配原始 ID，保留 ID 中的字面百分号。
无效 UTF-8 编码的路径和锚点禁用对应链接，正文仍可读取。FB2 的 xlink 引用
同时将此规则用于 section、脚注和 binary 图片，避免中文 ID 与 URL 编码混用
导致目录、封面或正文图片无法定位。定位坐标遵循版本 1 `TextRange` 契约。

依赖精确固定为 MIT 许可的 `unseal 1.3.0`，仅引用 MOBI 模块。为兼容现有
EPUB 栈，项目保留 `html 0.15.6`、`xml 6.6.1` overrides，根入口的 XML 7
模块未接入。该版本公开整书接口在建立 KF8 目录前删除 aid，导致部分目录失效。
`mobi_parser.dart` 集中装配固定版本的内部组件，在生成标记前先收集目录和跨章
链接目标。升级依赖时须同时运行 KF8 锚点、旧 EPUB 样式和全量回归。
[上游 MOBI 装配器](https://github.com/KaiqueFarias09/unseal/blob/4cdca298b44ed20b08985497cdd7d64f2a707e47/lib/src/features/mobi/reader/mobi8_markup.dart)

回归文件 `test/fixtures/mobi/kf8-navigation.azw3` 来源于上游公开的 Alice 样本，
保留公版文字与 KF8 索引，将 28 条图片和字体资源记录替换为空内容并重建 PDB
偏移表，保留可复现的目录锚点问题。原样本 SHA-256 为
`7a97102cea9f1dab5f8372857a4e699f455725cddea5e66d23bfcee2ce64f2fc`。
其他测试使用自生成 MOBI6 容器，完整字体样本仅在仓库外用于本机验收。
[上游样本](https://github.com/KaiqueFarias09/unseal/blob/4cdca298b44ed20b08985497cdd7d64f2a707e47/test/resources/mobi/alice-kf8.azw3)

## FB2 接入

FB2 使用现有 XML 6 与 ZIP 依赖解析，支持 `.fb2`、`.fbz` 和 `.fb2.zip`。
压缩包须包含唯一的 FB2 文件，读取在内存中完成。XML 声明的编码通过严格往返
转换校验，Unicode BOM 优先；无声明时默认 UTF-8。已覆盖 Windows-1251 与
UTF-16。损坏 XML、无正文或压缩包内多本书拒绝导入，损坏的可选图片使用占位。

顶层 section 与正文前言分别成为章节，嵌套 section 保留同章锚点，命名 notes
正文进入独立章节。唯一原始 section ID 派生为稳定章节文件名，缺少或重复 ID
时使用结构序号，章节键为 `fb2:<派生路径>`。目录来自 section 标题，未声明标题
的书籍沿用阅读器的章节清单。引用存在多个目标时保留原文并禁用歧义链接。

转换保留标题、段落、引用、诗节、基本强调、上下标、表格与内嵌图片，根级
stylesheet 进入受控 CSS 处理。脚注支持弹窗、内部回链、查看原文与返回阅读位置。
远程引用无法读取资源；binary 中的受支持栅格图片可用于正文和封面。FB2 XML
及图片随原始托管文件备份，首次打开仍为整书 XML 解析。

MOBI 与 FB2 共用 `HtmlFlowBook` 和后台会话，复用语义块、链接、字体、搜索与
稳定范围。关闭会话时先快照待响应端口，再终止工作 isolate，避免同步清理回调
修改正在遍历的集合。回归覆盖正在搜索时关闭、章节重排、导入失败清理和备份。

公开样本包括带图 Alice 与 Wolne Lektury 的 Dziwna historia，分别解析为 13 个
章节，正文/搜索一致，Alice 提取 24 个正文图像。样本未显式声明 section 标题，
沿用章节清单。带标题与跨章脚注的目录另以自生成样本回归。
[Alice 样本](https://github.com/KaiqueFarias09/unseal/blob/4cdca298b44ed20b08985497cdd7d64f2a707e47/test/resources/fb2/alice.fb2)
[Wolne Lektury 样本](https://github.com/KaiqueFarias09/unseal/blob/4cdca298b44ed20b08985497cdd7d64f2a707e47/test/resources/books/fb2/dziwna-historia-wolnelektury.fb2)

## Markdown 与受限 HTML 文件夹

本地入口先选文件夹，再选该目录内的 `.md`、`.markdown`、`.html` 或 `.htm`。
Markdown 使用 `markdown 7.3.0` 的 GFM 转换，支持任务状态、标题目录和脚注引用。
HTML 元数据使用 title 与 author，缺少标题 ID 时生成可持久化的 Unicode 锚点。
两种格式均经 `MarkupDocument`、`HtmlFlowBook` 和后台会话进入同一语义块阅读器。

`LocalDocumentAssetWriter` 将入口、沿本地链接可达的文档、图片、CSS 导入与 URL
资源复制为单一 `.fbooksdoc` ZIP。每个文件先快照，再从快照发现引用和打包，
使内容与配套资源保持一致。包保留原文件字节，`fbooks-document.json` v1 记录
入口、格式、文档顺序和样式表清单。扩展名缺失的样式表也通过该清单恢复。
未引用文件留在原目录。包直接复用托管资源删除、修复和书籍文件备份流程。

路径以选定目录为根，`/images/a.png` 也从该根解析。URI 解码和 realpath 校验
阻止目录外路径与符号链接外读。ZIP 加载校验重复条目、路径、符号链接和 manifest。
HTML/CSS 声明编码参与严格解码，Markdown 按正文编码解码。脚本与 template 被
清除，呈现能力遵守既有受控 CSS/语义块配置，网络引用使用缺失资源后备。
OPDS 单文件 Markdown/HTML 复用该阅读器，内嵌 data URI 支持常用栅格图像。

网页链接剪藏将提取后的正文与下载的图片写入临时 HTML 文件夹，随后复用同一
`.fbooksdoc` writer、阅读会话与备份格式。正文中的图片改写为包内路径，保留标题
和作者，清除网页布局与脚本；原网页 URL 作为来源资产原子保存。重复来源直接
复用已有可读文档，正文文件缺失时复用修复流程。SVG 已接入受控图形与嵌套栅格
资源，图像媒体类型和固有尺寸随 `FlowBlock.image` 进入共用呈现层。资源边界见
[网页剪藏架构](architecture.md#网页正文剪藏)。

章节键分别为 `markdown:<包内路径>` 和 `html:<包内路径>`，继续使用规范正文
`TextRange`。缺图占位图标保留图片语义，其绘制字形从正文坐标中排除。各个阅读
入口共用 `openReaderWorkspace`，在建立路由前刷新持久化进度，在退出动画完成后
刷新书库，避免窗口尺寸变化卸载原书库组件后访问旧 WidgetRef。

2026-11-13 macOS 隔离实例已验证真实 UI 导入回调、取消、失败、去重、两种入口、
目录/跨文档中文锚点、脚注原文与返回、搜索、字体重排、分页与滚动切换、三尺寸、
原目录删除后的阅读、SQLite 只读失败重试、修复和三本书 ZIP 恢复。新进程恢复
已核对真实持久化文本锚点与包内字体。验收注入文件选择结果、UI 回调、生命周期
及单调帧调度。系统双面板操作与 Android/iOS 真机仍待验证。首次打开在工作 isolate
中整包读取，超大资源包的内存与首开性能仍需进一步采样。

## 格式适配

| 格式 | 适配策略 | 进入核心的条件 |
| --- | --- | --- |
| TXT | 直接按段落和换行生成 `FlowChapter`。 | 始终可转换。 |
| EPUB reflowable | 解析 spine XHTML、包内资源和受支持 CSS，再按 [EPUB 阅读呈现配置](epub-rendering-profile.md) 转为流式节点。 | 不包含需要固定版式、脚本或未支持媒体才能表达的内容。 |
| MOBI / KF7 / KF8 | 使用维护良好的、跨平台的解析器读取未加密内容，再转换为流式节点。 | 解析器可稳定提供文本、目录、图片和内部链接；DRM、固定版式和格式专属交互不进入核心。 |
| FB2 | 解析 XML、section、binary 图片及本地锚点，再生成受控语义块。 | 正文有效，压缩包内 FB2 唯一，使用受支持编码。 |
| Markdown / 受限 HTML | 文件夹入口及可达文档转换为受控语义块，引用资源随包托管。 | 入口位于选定目录内，支持本地可重排内容和包内资源。 |

MOBI 不是 EPUB 的别名。Kindle 的 MOBI 与 KF8 有不同的格式和 CSS 行为；
KF8 虽然 HTML/CSS 导向，仍必须经独立解析和受控转换后才能进入核心。
[Amazon 的 KF8 文档](https://kdp.amazon.com/en_US/help/topic/GR4KL488MXKPZ5BK)
也明确区分了 `amzn-mobi` 与 `amzn-kf8` 样式分支。

## 定位与进度

渲染核心可以报告视觉锚点，例如章节 ID、块 ID 和块内字符偏移；但它不得
直接把该锚点当作所有格式通用的持久化 `ReadingLocator`。

每个格式适配器负责将视觉锚点映射到其格式专属的位置：EPUB 未来可使用
CFI，TXT 使用文本位置，PDF 使用页码，漫画使用页码。这样可共享阅读 UI，
同时保持现有的格式专属进度约束。

## 清洗与缓存策略

1. 原始文件永远保留，不在导入时整体重写。
2. 章节首次被阅读时，适配器在后台转换为 `FlowChapter`。
3. 内存缓存覆盖当前阅读会话；可选磁盘缓存只存派生结果，键至少包含原始
   资产指纹、格式适配器版本、呈现配置版本和章节 ID。
4. 修改受支持节点、CSS 映射或资源处理规则时，递增相应版本并使派生缓存
   失效。
5. 适配器必须在转换时移除脚本、网络资源、事件处理器和不支持的内容；
   以可读文本或明确占位状态降级，不能让原始内容直接决定 Flutter 组件树。

## 实施顺序

1. [已完成] 在 domain/application 中定义第一版 `FlowDocument`、
   `FlowChapter`、`FlowInline` 与 `FlowReadingSession`，并迁移 TXT、EPUB
   的共享 Flutter 入口；不改动漫画与 PDF。
2. 用 TXT 适配器和 `FlowChapterRenderer` 验证基础排版、选择与进度映射。
3. 将 EPUB 从 `flutter_html` 过渡到同一节点模型，并以现有 EPUB 配置作为
   回归样本。
4. 增加可丢弃磁盘缓存和严格的清洗版本。
5. 评估 MOBI/KF7/KF8 的跨平台解析器；只有通过兼容性、授权和维护性评估
   后才在导入入口开放该格式。

## 横向分页的纸张卷曲

正式入口为 `FlowReaderPage` → `FlowChapterRenderer` → `FlowContentViewport`。
`lib/features/reader/presentation/page_curl/` 持有共享曲面、二维拖动、释放动力学、
精确深度排序与不透明单页材质；实验工具改为导出同一实现，避免正式与实验分叉。

静止时保留原有 Flutter 文本、链接及选择；拖动时仅绘制当前页和目标页的快照。
按分页区间截取内容合成层，不滚动正文准备纹理，也不生成整章图像。纹理按真实
DPR 生成，但每边不超过 4096 像素、每页不超过约 4M 像素；两张最终 RGBA 纹理
约不超过 32 MiB，准备时另有有界临时截图。完成、取消、排版变化和卸载均释放纹理。

跨章节只在需要时加载相邻章，用同一排版器在隔离指针、焦点和语义的预览中准备
首／末页；预览不报告阅读进度。目标准备失败或准备期间松手保留源页，后续手势
可以重试。预览加载期间不持有页面图像。只有有效手势完成才调用既有分页导航，
继续保存 `TextOffsetLocator`，不以动画进度替换文本锚点。

释放时沿用已验证的阻尼动力学，允许再次抓取；底层 `PointerCancel` 明确回弹，
停驻松手不注入陈旧甩动速度。窗口、排版、外部跳页、阅读模式和应用生命周期变化
使旧操作失效。页码输入、按钮与键盘仍直接导航；减少动态效果设置关闭释放动画。
连续滚动不经过卷曲层。

Android 保留系统声明的返回手势区域：在实际屏幕边缘的保留区起手交给系统，
页内拖动翻页，不修改全局导航配置或平台宿主。该仲裁尚需物理真机验证。

## 用户排版与选择片段

TXT/EPUB 单书偏好使用完整快照，关闭覆盖后恢复当前全局值。段距、缩进、
对齐、字距与上下边距仅改变派生布局，规范正文及定位版本仍为 1。
首行缩进通过不可选的行内占位保留可见宽度；TXT 按换行分段，EPUB 在 `p`
内加入派生占位，不修改出版物原文。实际范围映射还原 Flutter 选择片段的
段内端点偏移与累计可选长度，校验完整正文和引用；歧义范围拒绝创建批注。
正文样式与所有排版参数同时参与分页和纸张快照缓存身份。


## MathML 公式对象

`FlowFormula` 保存受控生成的 TeX、替代文字与显示样式。`FlowInline.formula` 和
`FlowBlock.formula` 将公式接入行内及独立排版，`FlowTable.cellInlines` 保留表格
单元格中的公式与格式。既有 `rows` 及纯文字表格调用继续有效。
公式不增加 `plainText` 和规范正文偏移，分页按图形整体测量。公式内部选文、搜索、
批注与锚点暂未接入，周围文字仍用版本 1 范围。详细边界见
[呈现配置](epub-rendering-profile.md#mathml-公式)。


## 逻辑页序与文字方向

`FlowDocument.pageDirection` 保存书内页序声明，`FlowReadingDirection.automatic`
保留回退语义。单书显式选择优先于书内声明，其次采用全局方向，最终回退到 LTR。
规范正文、章节索引和逻辑页码继续按源顺序保存，RTL 只改变物理页位及相关输入。
`FlowBlock.rightToLeft` 的空值表示继承，明确 false/true 分别保留局部 LTR/RTL。
方向参与布局及纸张快照身份，稳定 locator 的版本和内容修订规则继续沿用。


## 版式声明

`FlowLayoutFeature` 当前覆盖 fixedLayout 与 verticalWriting。`FlowChapter.layoutFeatures`
跨工作 isolate 和字体装配保留，展示层据此说明当前的可重排/横排降级。
章节提示与显示标题共用明确的非正文计数，普通章为 1，带提示章为 2。
该计数参与正文映射，提示本身排除于选文、搜索和内容修订标识。声明识别与预算
见[呈现配置](epub-rendering-profile.md#固定版式与竖排评估)。

## EPUB Media Overlays 正文映射

2026-11-17 正式书内配音复用 EPUB worker 与共享原生正文。

- 支持本地 SMIL `body/seq/par` 结构，每个 `par` 对应一个 `text` 与一个 `audio`。
  按 spine 与文档顺序播放，支持带命名空间的结构、包内相对路径及百分号编码路径。
  时钟支持完整/部分时分秒、秒数、h/min/s/ms 单位及 `npt=`，省略 `clipBegin`
  从资源开头开始，省略 `clipEnd` 使用实际资源末尾。原生播放器执行片段裁剪。
- 配音首次加载时，为引用章节一次性建立锚点索引，移除脚本、正文外样式、SVG
  内部文字和转换公式的处理与正文保持一致。重复或缺失锚点、无音频资源、错误
  区间及不支持的 SMIL 结构给出失败状态，普通阅读继续可用。
- 文本映射保存整个目标元素的规范范围。范围继承正文修订与章节身份，标题位于
  正文规范坐标之外时映射章节起点，保留配音并显示标题文本。自动导航仅作用于
  活动窗格，跟随可关闭，临时蓝色高亮在暂停与结束后撤去。
- 同章跳转递增位置请求号，位置和分页回调同时校验所属请求。旧帧的测量回调
  无法覆盖较新的目标锚点。回归覆盖同章远段、跨章、跟随关闭及暂停撤去高亮。
- 首次呈现仅识别 manifest 声明，用户播放时才解析 SMIL 和提取所需音频。
  固定版式与竖排继续使用当前原生阅读边界，完整呈现按用户决定后移。


## iOS 媒体恢复验收边界

2026-11-18 River 的 iPhone 12 / iOS 27.2 独立 Debug 宿主验证三引擎真实后台
推进与单一播放者交接。新进程将朗读恢复为范围 [121, 181) 暂停，将 EPUB
配音恢复为第 2 片段 27729 ms、1.25×、跟随关闭；显式续播后重新加载映射，
确认配音规范范围 [4790, 4870)。暂停时打开跟随不触发跳转，播放后才跟随。

后台判定同时采集 UIKit 实际 applicationState 与 Flutter 生命周期，未注入
生命周期。媒体操作经 UI/控制器回调与 audio_service 方法通道，原生媒体信息
通过 MPNowPlayingInfoCenter/AVAudioSession 读取；实际控制中心与锁屏按钮、
长期省电、耳机和来电不在本项覆盖范围内。

## iOS 格式与触摸定位验收

2026-11-18 River 的 iPhone 12 / iOS 27.2 独立 Debug 宿主验证自生成 MOBI6、
普通 FB2、Markdown/HTML 图片文档包、现有 SVG/MathML 与链接 EPUB。七组
Flutter 触摸长按批注、规范正文与搜索提取一致、字号 20→22pt 的数据库锚点
不变、关闭重开和更新安装后新进程恢复通过。恢复锚点依次为
829/669/796/792/769/860/850，FB2 位于第 2 章，七条批注范围均 resolved。

链接样本来自 `test/support/epub_link_fixture.dart`。实际触摸打开脚注与嵌套
脚注，同章目标规范偏移 7780、跨章及返回引用位置通过；缺失或重复锚点和
缺失章节不改变当前位置。规范范围按 `FlowTextIndex.normalize` 去除空白和
对象占位符，不能用原始章节字符串下标替代。

本项注入导入候选路径与分页/设置 UI 回调，未操作系统文件夹与入口选择面板；
SVG/MathML 只验证既有 EPUB 子集，其他格式样本与平台专项继续单独跟踪。
