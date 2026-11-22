# EPUB 标准字体混淆

2026-11-21：正式转换入口已区分 IDPF 字体混淆与正文加密，不再仅因存在
`META-INF/encryption.xml` 就拒绝整本 EPUB。新格式扩展继续后移。

## 支持边界

[EpubFontObfuscation](../lib/data/reader/epub_font_obfuscation.dart) 实现
[EPUB 3.3 §4.4](https://www.w3.org/TR/epub-33/#sec-font-obfuscation) 的
`http://www.idpf.org/2008/embedding` 算法：

- 从 OPF 的 `unique-identifier` 引用选取唯一的 `dc:identifier`，不随意选第一个。
- 只移除 U+0020、U+0009、U+000D、U+000A，再对 UTF-8 字节计算 SHA-1；NBSP 等
  其他 Unicode 字符必须保留。
- 对 ZIP 解压后的字体前 1040 字节循环 XOR 20 字节密钥，短文件只处理已有字节；
  尾部原样保留。操作使用内存副本，不改原始 EPUB、ZIP 成员或已有阅读记录。
- 只接受 manifest 明确声明的受支持 TrueType／OpenType 字体及对应 MIME 别名，
  不以 `.ttf` 扩展名认定字体。还原后继续执行既有字体容器校验。

`CipherReference` 按 OCF 包根解析，拒绝外部地址、根目录越界、绝对路径、查询、
片段、重复声明和与非字体声明冲突的目标。控制文件路径别名、错误 XML 命名空间、
额外变换、缺少或歧义标识符均拒绝。原有 ZIP 加密位、体积和 XML 预算检查保留。

正文加密、AES、旧 Adobe 算法和其他未知算法仍拒绝转换并保留既有兼容路径；
本阶段不实现正文 DRM，也不扩大到 WOFF／WOFF2 等既有字体容器支持之外的格式。
缺失或还原后无效的可选字体记录为不可用资源，正文仍可读并使用字体回退。

## 接线与版本

校验完整包预算后解析混淆声明，资源读取时还原，随后沿用 CSS 字体归约、语义树、
内部编码与按需注册流程。补充 epub_pro 尚未归类的 `font/ttf`、`font/otf`、
`application/font-sfnt` 等别名；带空格的编码字体路径按实际成员名称读取。

本阶段转换器版本升级为 `fbooks-epub-3/epub_pro-5.6.0`，旧转换版本缓存从原件重建；
文档编码 v1、封装 v2 和数据库 schema 均不变。章节身份、规范正文和兼容预检
规则不变，不通过重置进度或丢弃批注来启用字体。

当前转换器已随[公开样本修复](epub-corpus-validation.md)提升至 v4，字体算法与标识符规则不变。

## 已验证与待验

- 18 项定向用例覆盖 SHA-1 已知向量、XML 空白与 NBSP、短／长字体和 1040 边界、
  原始字节不变、真实 ZIP、MIME 别名、空格路径、编码往返和可选字体失败。
  正文伪装、类型冲突、越界／外部引用、重复／变换声明及未知算法均拒绝。
- 正式会话测试经过真实 isolate、磁盘缓存与第二个转换服务实例，检查字体字节
  到达注册回调、搜索不注册字体、旧范围有效、缓存命中不写入，以及原件不变。
- 静态分析和全量 4194 项测试通过。首轮定向测试曾因引用依赖未公开类型而编译
  失败，已改用公开资源接口；没有跳过失败或增加超时。
- macOS 独立应用沙盒使用本地真实 Arial TTF 制作混淆样本，经正式导入和 Provider
  进入语义树，恢复字节与原字体摘要一致；实际注册未出现失败，三尺寸明暗、
  字号 18→24 与旧书签／批注范围、新进程从同一缓存恢复均通过。
- 官方 [IDPF 20230704 样本发布](https://github.com/IDPF/epub3-samples/releases/tag/20230704)
  的 `wasteland-otf.epub` 与 `wasteland-otf-obf.epub` 实际转换通过；混淆版本还原的
  三张 Old Standard OTF 字体摘要和规范全文摘要与未混淆版本一致，资源无缺失，
  编码往返通过，两个原始文件均保持不变。公开样本未写入版本库。
  输入 SHA-256 分别为 `d99ea3b847d713a84cfd9cba9cccafb550fcd6af1ca6767b2dade182457deebc`
  和 `f941572da9c8c816549f68163fbcb632d6f9857af42aa0a618b86e8c9c3895be`。
- 本阶段尚未进行 Android／iOS 原生字体混淆专项，也不将最小字体容器单测替身
  当作可渲染字体的证明。更多真实书籍与 Release／真机大书性能仍待收尾；[原生专项](epub-offline-native-validation.md)
  已补 macOS 播放与 Android 模拟器单书，移动真实播放仍待验。旧缓存已接入
  [自动回收](flow-conversion-artifacts.md#自动回收与并发保护)。

测试：[字体混淆规则](../test/data/reader/epub_font_obfuscation_test.dart)、
[正式会话与缓存](../test/data/reader/converting_flow_reading_session_test.dart)。
