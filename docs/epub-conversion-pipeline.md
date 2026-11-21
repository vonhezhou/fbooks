# EPUB 转换最小闭环

2026-11-20：A3 已建立独立、离线的原型路径；随后 [A6 正式接线](flow-conversion-reading.md)
已对通过兼容预检的 EPUB 启用受控语义树，其余保持兼容排版。
目标契约见[内部文档 v1](internal-document-profile.md)，引擎选择依据见
[calibre 复用评估](calibre-conversion-evaluation.md)。

## 已实现路径

```text
原始 EPUB 字节（保持不变）
  → ZIP 清单／路径／体积与关键 XML 预算检查
  → epub_pro 包解析，按 spine 建立阅读顺序
  → 移除脚本、嵌入上下文和事件，保存降级记录
  → HtmlFlowBook：包内 CSS／字体／图片清理与有限语义归约
  → FlowChapter.blocks + 规范正文 + 锚点
  → 现有 FlowChapterRenderer
```

[EpubFlowConverter](../lib/data/reader/epub_flow_converter.dart) 返回数据层的
`EpubFlowConversion`，其中 `book` 按章节产生语义树；没有新建渲染器，也不把
原始 HTML 交给展示层。`notices` 记录作者样式被归约和活动内容移除；
`unavailableResources` 记录包内可选资源读取失败。A4 随后新增了
[独立编码与发布核心](flow-conversion-artifacts.md)，A6 再接入首次打开的懒转换。

现有 `HtmlFlowBook` 新增块样式保留、列表装饰模式、页序和章节键回调，缺省值
保持原有 MOBI／FB2／Markdown／HTML 行为。EPUB 入口显式启用受控样式和装饰
编号；图片、字体、公式、盒样式等沿已有归约器处理，不新增长期 HTML／CSS 模型。

## 首期输入和失败边界

- 原型接受未加密 EPUB 的可读 spine 文档。ZIP 压缩字节不超过 64 MiB，清单
  声明的解压总量不超过 128 MiB，单项不超过 16 MiB，最多 4096 项。
- 单章 HTML 最多 100000 个节点、深度 128；XML 在第三方解析前执行事件预算
  检查，最多 100000 个事件、深度 128。HTML 清理之后才递归归约。
- 拒绝包根越界、绝对路径、驱动器路径、重复归一化名字、ZIP 加密和符号链接。
  这是原型的有限预算，不声称已覆盖所有格式攻击或可支持无限大书籍。
- 2026-11-21 已支持[标准 IDPF 字体混淆](epub-font-obfuscation.md)，仅对 manifest
  明确声明的受支持字体还原并继续校验；可选字体失效保留正文。正文加密、旧 Adobe
  和未知算法仍拒绝转换，保留旧会话与兼容原因，不声称支持正文 DRM。
- 关键 spine 缺失／重复或 XML／HTML 超预算使本次转换失败。缺失可选 CSS、
  图片和字体保留正文并返回不可用资源集合；网络或越界引用不能变成资源字节。
  缺图可以保留失败占位，不把占位当成加载成功。
- 已保留固定版式包声明与竖排的横排降级提示，尚未实现完整固定版式或竖排。
  首个显示标题按旧入口规则提取，标题锚点保留为章首元数据；含公式标题保留正文。
  A6 已对位置契约通过的书保留旧配音委托；多对一旧分段仍沿用兼容排版。

## 顺序、目录和规范身份

阅读顺序直接取 spine；目录独立从原始 NCX 或 EPUB3 nav 提取，按目录文件本身
解析相对路径，不能使用第三方 `getChapters()` 的 spine 调整结果冒充原始目录。
一个 spine 文档对应一个原型章节，章节键保留 `epub:包内路径#`。

这仍不等于旧数据已兼容：旧会话可能按导航锚点拆章、移除显示标题，表格等
规范正文提取也可能不同。新路径的阅读、搜索和链接共享同一规范
正文；不能复用同名章节键就自动认可旧修订。[A5 兼容预检](flow-reading-compatibility.md)
现已验证全章一对一、完整规范正文、锚点与记录范围，无法证明时保留旧路径。

## 验证入口

- [真实 ZIP／规则测试](../test/data/reader/epub_flow_converter_test.dart)：
  spine 与目录顺序分离、嵌套 NCX 相对路径、中文和样式、列表装饰、图片、
  链接、阅读／搜索修订一致，缺失／重复锚点，可选资源失败，以及非法包、
  关键内容失败后的重试、预算和深层 XML／HTML 拒绝。
- [转换到阅读器的 Widget 测试](../test/features/reader/presentation/epub_conversion_reader_test.dart)：
  真实 ZIP 经过转换后进入现有阅读器，390／800／1280 宽度与明暗主题，
  点击实际链接字形、字号重排和规范范围保留。六张 STHeiti 字体截图已逐张复核。
  截图原图 13～17 KiB，局部检查保留完整正文后裁为顶端 300 px，约 10～13 KiB；
  原图保留在临时目录。
- `html_flow_book_test.dart` 验证新增选项不改变其他格式缺省行为。
- 本阶段 `flutter analyze --no-pub` 无问题，`flutter test --no-pub` 全量
  4107 项通过；锁文件保持原版本，工具重新生成的无关本地化格式变化已还原。
- 这些是内存／真实 ZIP／Widget 验证，不代表原生窗口、手机真机、正式导入或
  既有书籍迁移通过；本轮不以截图替代 A4～A6。

## 下一阶段

A4 已具备内部树编码、完整字段往返、原件指纹、版本和资源追溯、原子发布
及失败／取消清理。A5 旧定位映射与内存旧身份视图、A6 用户可见兼容状态和
正式加载已接入；旧快照自动回收及移动设备专项继续待补。
