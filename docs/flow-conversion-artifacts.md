# 内部转换产物与生命周期

2026-11-20：A4 的编码、离线转换服务、磁盘发布和缓存阅读核心已实现。
随后 [A6 正式阅读接线](flow-conversion-reading.md) 在首次打开时转换并预检，
失败保留兼容排版及原阅读记录，重开重新检查。导入仍以保存原件为成功边界。

## 两层协议

`document.json` 由[FlowDocumentCodec](../lib/data/reader/flow_document_codec.dart)
编码，版本为 1。固定类型及字段白名单涵盖当前受控文字树、表格、公式、盒样式、
背景、方向、列表装饰、字体和链接；不按运行时类名推测构造器，也不接收任意 HTML。
`transitionalHtml` 非空、规范正文与块不一致或字段未知时拒绝编码／解码。

图片、字体、背景和标记图像提取到内容摘要资源表，相同字节只编码一次。
资源以 SHA-256 命名并校验，正文只携带摘要引用；null 与显式空字体／装饰线
集合分别保留。文件不超过 256 MiB，唯一资源总字节不超过 128 MiB，资源最多
4096 项，JSON 深度最多 512、对象遍历最多 1000000 项。该预算是原型硬边界，
不是已经完成移动端峰值内存验收的承诺。

`manifest.json` 为产物封装版本 2，最多 16 MiB，包含：

- 书籍 ID、原始资产 ID 和原件 SHA-256；不使用原始绝对文件路径作为缓存键。
- 转换器版本、内部支持规范版本和文档编码版本。
- 文档摘要、按章节保存的全部锚点候选，以及实际引用的脚注正文和内部链接。
- 归约原因代码和不可用包内资源记录。
- 旧 OPF 相对章节前缀到新包根章节键的显式追溯，供兼容预检使用。

目录／书籍身份来自完整内部文档。封装校验章数、锚点偏移、脚注唯一性和链接
章节范围；重复锚点保留全部候选，加载时拒绝模糊跳转，不以同名引文猜测位置。

## 原件和派生结果

[LocalEpubFlowConversion](../lib/data/reader/local_epub_flow_conversion.dart) 每次
从当前阅读资产读取有界快照，计算摘要后查缓存；未命中时在真实 isolate 中
解析、清洗并生成完整语义／锚点／脚注快照。闭包只携带字节和版本键，不带
仓储、平台 messenger 或界面取消回调。发布前重新检查原件摘要，转换期间
来源变更则保留新原件并拒绝发布旧结果。

当前转换器版本为 `fbooks-epub-4/epub_pro-5.6.0`，内部支持规范版本为 1；
它不同于历史 EPUB 呈现配置的版本号。后续改变文本提取、CSS 归约、资源规则、
锚点含义或依赖行为时必须提升对应转换／规范版本；改变磁盘字段则提升文档
或封装版本并提供明确兼容策略，不能给旧产物默默补缺省值。

封装 v1 缓存按未命中处理，从原件重建；不为缺失追溯字段补默认值。文档编码仍为 v1。
转换器 v3 增加[标准字体混淆](epub-font-obfuscation.md)与字体 MIME 别名处理；
封装仍为 v2，旧转换版本从原件重建，不改写用户定位记录。
转换器 v4 修复分隔线编码及合法目录属性列表；[五本公开样本](epub-corpus-validation.md)
经过真实转换、缓存与正式预检，无兼容回退。
[A5 兼容预检](flow-reading-compatibility.md) 和 A6 受控正式接线已实现。

原始文件、出版物元数据、阅读进度、书签和批注均不由转换服务改写。派生目录
不成为新的 primary asset，不改变现有原件／元数据独立生命周期；数据库 schema
和备份资产清单不变。原件缺失时不以缓存掩盖修复需求，正式导入仍沿现有路径。

## 发布与恢复

[LocalFlowConversionArtifacts](../lib/data/reader/local_flow_conversion_artifacts.dart)
使用应用支持目录下独立的 `fbooks/flow-conversions`，其结构为：

```text
flow-conversions/
  <来源、书籍、资产及版本键的 SHA-256>/
    head
    <文档和封装摘要>-<唯一后缀>/
      document.json
      manifest.json
```

每次在自己的 `.stage-*` 中写入并 flush 两份文件，再重命名为不可变的唯一
快照目录，最后原子替换 `head`。旧快照不改写，读者只访问完整快照；多个发布
者可以同时完成，最后完成指针替换的一方成为当前结果。

失败／取消清理本次暂存、待发布指针及未提交快照，不删除其他请求和旧有效
结果。提交点前的取消抛出 `FlowConversionCancelled`；已经提交后不回滚有效
产物。取消不能中断已经开始的单次 isolate 解析，但完成后会丢弃结果并阻止发布。
异常进程退出留下的暂存不被 `head` 引用，读者忽略；自动回收旧快照和崩溃
暂存尚未实现，不能无锁删除可能属于其他活动进程的目录。

缓存读取检查普通文件和目录、指针名字、封装／文档摘要、版本与内容。缺失、
损坏或不兼容缓存返回未命中并可重建；真实权限等 I/O 错误保留错误语义。
符号链接缓存根不能把写入重定向到其他目录，指针不能携带任意路径。

## 缓存阅读与装配

[ConvertedFlowReadingSession](../lib/application/reader/converted_flow_reading_session.dart)
只消费领域快照，提供阅读、无渲染资源的搜索正文、锚点和脚注接口；关闭后
拒绝新请求。它不解析原始 CSS／HTML，不持有打开的 EPUB 或文件句柄。
A6 已按需注册内嵌字体、保持失败回退，并通过旧身份视图和旧音频委托保护
存量记录与配音位置；详见正式接线路径及其验证边界。

`flowConversionArtifactsProvider` 和 `flowPublicationConverterProvider` 分别提供
可替换的仓储与转换端口。正式 `flowReadingSessionFactoryProvider` 已接入预检
工厂，通过时使用新语义会话；缓存身份不写入用户已有书籍。

## 实际验证

- 编码：真实复杂 EPUB 归约树往返后稳定引文、盒样式、合并格、公式、链接和
  资源保留；字体去重，显式空集合保留；未知版本／字段、坏资源和过深 JSON 拒绝。
- 磁盘：新仓储实例恢复正文、锚点、脚注和诊断；清单写入失败、提交前取消、
  并发发布期间读取、损坏后重建、规范版本隔离、指针越界和符号链接根保护。
- 服务：真实 isolate 的原件→派生缓存；原件与 metadata／资产 URI 不变；
  缓存命中无需写入，坏文件重试，后台取消、来源编辑及原件缺失保护。
- 快照：嵌套盒和表格中的脚注链接、传统 name 别名，以及重复／缺失锚点拒绝。
- 这些是纯规则、实际临时文件和真实 isolate 验证；不代表正式导入界面、原生
  文件授权、手机真机、全书大样本性能或旧定位迁移已验收。

A4 阶段静态分析无问题，全量 4128 项测试通过。最终审阅另覆盖空成功产物和
负内边距等损坏尺寸输入，避免无效产物进入阅读布局。

代码与测试入口：
[领域产物端口](../lib/domain/reading/flow_conversion_artifact.dart)、
[编码测试](../test/data/reader/flow_document_codec_test.dart)、
[存储测试](../test/data/reader/local_flow_conversion_artifacts_test.dart)、
[服务测试](../test/data/reader/local_epub_flow_conversion_test.dart)、
[缓存会话测试](../test/application/reader/converted_flow_reading_session_test.dart)。
