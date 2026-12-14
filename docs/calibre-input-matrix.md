# calibre 输入格式矩阵与首批样本

2026-11-20：A7 已建立运行时能力矩阵，并完成 RTF、DOCX、ODT 的离线契约样本。
这些是开发探针结果，未增加应用格式枚举、文件选择器、OPDS 或导入入口。
平台与分发研究见 [A2 评估](calibre-conversion-evaluation.md)。
2026-11-21 用户确认新格式支持后移；先完成 EPUB 收尾，本矩阵及探针保留，
2026-12-14 用户最终决定不加入这三种低频格式：不为其部署转换服务，也不另建
跨端本机解析。新增服务原型与客户端接入已撤销；本文及此前离线探针仅保留历史研究，
不代表当前支持范围或仍待自动推进的任务。

## 当前产品与候选范围

| 输入组 | 当前产品路径 | A7 状态／限制 |
| --- | --- | --- |
| EPUB | Dart 离线转换、缓存与兼容预检；通过时使用内部树 | A6 已受控接线，未证明兼容的书保留旧会话；不解除 DRM |
| TXT、未加密 MOBI/KF7/KF8、FB2/FBZ | 已有格式适配器与稳定范围 | 不因为 calibre 也支持就替换旧身份；持久化派生产物目前只接 EPUB |
| Markdown、受限 HTML 文档文件夹 | 已有托管资源与语义树路径 | 不将任意 ZIP、网页抓取或网络资源作为同等入口 |
| CBZ、PDF | 漫画／PDF 专用模型与 locator | 不转成文字流；CBR／CBT／CB7 延期不变 |
| RTF | 尚无产品入口 | 首批基础段落、ANSI／Unicode 转义与粗体样本通过；嵌入对象、复杂字段等未验 |
| DOCX | 尚无产品入口 | 首批 Transitional OOXML 段落、粗体、表格样本通过；Strict、修订、复杂页眉／脚注、嵌入对象未验；不包含二进制 `.doc` |
| ODT | 尚无产品入口 | 首批含元数据／样式成员的 ODF 1.2 段落、粗体、表格样本通过；复杂字段、修订、脚注未验 |
| CHM、LIT、LRF、RB、SNB、TCR 等 | 尚无产品入口 | 仅在运行时列表中发现；没有样本验收，不承诺支持 |
| PDB／PRC／UPDB、AZW／AZW3／AZW4 等 | 仅既有未加密 MOBI 子类型已支持 | 容器名不等于所有编码／子类型可读，其他子类型需独立样本；DRM 不进入范围 |
| HTMLZ／TXTz／PMLz、通用 ZIP／RAR、别名扩展 | 按当前实际支持的入口 | 上游插件可识别不等于 Fbooks 可安全导入；先明确包结构与资源预算 |
| DOCM、recipe／downloaded_recipe 等 | 尚无产品入口 | 宏文档与抓取配方不属于本批普通离线文档，不自动接入或执行 |

calibre 9.18.0 的实际 `available_input_formats()` 返回 49 个扩展名／内部入口，
不是 49 个已验收的 Fbooks 格式，也不是 49 种互不重叠的解析器：

```text
azw azw3 azw4 cb7 cbc cbr cbz chm djv djvu docm docx downloaded_recipe
epub fb2 fbz htm html htmlz kepub lit lrf markdown md mobi odt opf
pdb pdf pml pmlz pobi prc rar rb recipe rtf shtm shtml snb tcr text
textile txt txtz updb xhtm xhtml zip
```

## 实际首批契约

仅使用本次自建样本、独立 calibre 配置／缓存／临时目录，不读取用户 calibre
插件或正式书库。外部输入接口验证三类成功输入和一个损坏 DOCX 错误；正文
清洗、资源预算、取消与定位的业务分支继续由既有轻依赖测试覆盖。

管线为：

```text
自建原始 RTF／DOCX／ODT
  → calibre 9.18.0 ebook-convert（临时 EPUB）
  → EpubFlowConverter（重新校验、清洗、有限归约）
  → FlowDocumentCodec v1 编码／解码
  → ConvertedFlowReadingSession 阅读与搜索契约
```

| 样本 | CLI 退出 | 内部章数 | 规范字符数 | 编码字节 | 语义表格 |
| --- | --- | --- | --- | --- | --- |
| RTF 基础段落与 Unicode | 0 | 2 | 25 | 4916 | 0 |
| DOCX 段落与表格 | 0 | 2 | 49 | 9877 | 1 |
| ODT 段落与表格 | 0 | 2 | 45 | 13787 | 1 |
| 损坏 DOCX（非 ZIP） | 1 | 不发布 | — | — | — |

三类样本所有正文标记及中文只出现一次、顺序不变；粗体和两种文档的表格
保留为内部语义。编码往返字节稳定，阅读／搜索修订一致，范围仍可验证，
原始输入 SHA-256 在两阶段前后保持不变。每本得到的两个 spine 项包括 calibre
生成的封面页；不将上游章节名直接当作原始文档已有位置的替代身份。

ODT 首个最小包缺少 `meta.xml` 时，calibre 的 `get_metadata` 抛出 KeyError；
补齐元数据与样式成员后通过。这是已观察到的插件输入限制，不将所有 ODT
都写成通过，也不靠捕获异常生成空的成功书籍。
三类输出均继续记录 `authorStylesReduced`，不能跳过 Fbooks 清洗直接展示。

## 复现

```bash
python3 tool/probe_calibre_inputs.py \
  --executable /path/to/ebook-convert \
  --debug-executable /path/to/calibre-debug

FBOOKS_CALIBRE_INPUT_REPORT=/path/from/output/report.json \
  flutter test --no-pub tool/probe_calibre_inputs_test.dart
```

第一步每次创建独立临时目录，输出接口报告、源文件和 CLI 日志；第二步只读取
该报告中的自建样本，并写出 `semantic-report.json`。没有报告参数会明确失败，
不会通过 skip 伪装完成，也不进入默认单测集合。
这不是未知来源文件的执行沙箱，不能直接复用为正式导入服务。

本阶段三项语义契约测试、静态分析和全量 4175 项回归通过。没有新增依赖、
产品入口或平台工程变更；现有探针公共的进程调用与原件摘要能力已复用，无需新增技能。

## 若未来重新立项需评估的事项（当前不执行）

- 确定桌面本机 calibre、移动端独立离线实现或用户主动选择的自托管服务路线；
  不因样本通过而新增后台上传或捆绑桌面运行时。
- 落实进程沙箱、输入与输出预算、超时／取消、错误映射和独立发布生命周期；
  macOS 沙箱应用启动外部可执行文件的能力仍未验证。
- 每个格式按明确子类型扩大样本，验证资源、链接、目录、失败和重开，再开放
  与实际平台能力相符的入口。复杂版式继续归约，阅读器不新增任意 HTML／CSS 模型。
- 现有格式若改走外部引擎，必须另做旧规范正文与 locator 兼容验证；本批新格式
  样本不代表旧 MOBI／FB2／EPUB 可以直接改用 calibre 输出身份。
