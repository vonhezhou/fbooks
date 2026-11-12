# 流式阅读核心

Fbooks 将为可重排格式建立一个格式无关的流式阅读核心。它的目标是让
TXT、EPUB 以及未来能够可靠提取为流式内容的格式共享同一套阅读 UI、
懒加载、缓存、选择和样式逻辑；它不是浏览器，也不试图成为完整的
HTML5、EPUB3 或 Kindle 渲染系统。

漫画和 PDF 是页面式内容，继续使用各自的阅读器，不纳入此核心。

## 架构边界

```text
格式适配器（TXT / EPUB / future MOBI）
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

## 受控中间表示

核心应以如下概念建模，具体 Dart 类型在实施时确定：

```text
FlowDocument
  - publicationId
  - chapters: FlowChapterManifest[]

FlowChapter
  - id, title
  - blocks: FlowBlock[]

FlowBlock
  - heading(level), paragraph, quote, code, list, image, table, divider

FlowInline
  - text, emphasis, strong, strike, code, subscript, superscript, link

FlowResourceRef
  - stable packaged-resource id, mime type, alternative text
```

样式只能使用核心明确支持的语义化属性，例如强调、对齐、前景色、有限
间距和表格单元格跨度。原始 CSS、脚本、DOM 事件、任意 URL 和任意 Widget
都不能穿过适配器边界。

## 格式适配

| 格式 | 适配策略 | 进入核心的条件 |
| --- | --- | --- |
| TXT | 直接按段落和换行生成 `FlowChapter`。 | 始终可转换。 |
| EPUB reflowable | 解析 spine XHTML、包内资源和受支持 CSS，再按 [EPUB 阅读呈现配置](epub-rendering-profile.md) 转为流式节点。 | 不包含需要固定版式、脚本或未支持媒体才能表达的内容。 |
| MOBI / KF7 / KF8 | 使用维护良好的、跨平台的解析器读取未加密内容，再转换为流式节点。 | 解析器可稳定提供文本、目录、图片和内部链接；DRM、固定版式和格式专属交互不进入核心。 |
| HTML 导入（若未来支持） | 先清洗为同一中间表示。 | 只接受本地、受限的可重排内容；不作为网页浏览功能。 |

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
