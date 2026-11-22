# EPUB 公开样本回归

2026-11-21，转换器 `fbooks-epub-4/epub_pro-5.6.0`，文档编码 v1、产物封装 v2。
本轮用于核实真实输入的清洗、编码、磁盘缓存与正式兼容预检，不代表任意 EPUB
或真机发布验收。新格式入口继续后移。

## 可复现输入与入口

五本均来自 [IDPF epub3-samples 固定发布 20230704](https://github.com/IDPF/epub3-samples/releases/tag/20230704)，
核对发布文件大小及 ZIP CRC。探针不下载文件，不读默认书库，不输出正文；输入文件
放入独立目录，显式执行：

```bash
FBOOKS_EPUB_CORPUS=/absolute/path/to/samples \
  flutter test --no-pub tool/probe_epub_corpus_test.dart
```

输出目录中的 `corpus-report.json` 记录摘要、阶段、兼容原因、规范字符数与时间。
每书使用独立临时缓存，结束后删除；重建服务实例的缓存命中设为禁止写入，以证明
读取已发布产物。正式工厂实际打开旧 worker 并运行全文与锚点预检，然后加载首章、
关闭、重开。存量记录为显式空集合、字体注册回调为空操作；旧记录和真实字体另由
[正式路径](flow-conversion-reading.md)与[字体专项](epub-font-obfuscation.md)覆盖。

| 文件 | 字节 | SHA-256 |
| --- | ---: | --- |
| accessible_epub_3.epub | 4051892 | `67f75b8e3cd1abe4bb143d91d5424191d5af3115c9d26ff029a38e19f8d16feb` |
| childrens-literature.epub | 161291 | `191d14d07bcaefde647e494256f73d789f265c8edc46c404320641b23c86b76a` |
| moby-dick.epub | 1628868 | `81bc079841a38e91a02a7776d04786a2fc311cfd300064e9fc533ce7c54cf7b4` |
| wasteland-otf-obf.epub | 745225 | `f941572da9c8c816549f68163fbcb632d6f9857af42aa0a618b86e8c9c3895be` |
| wasteland-otf.epub | 743824 | `d99ea3b847d713a84cfd9cba9cccafb550fcd6af1ca6767b2dade182457deebc` |

## 暴露的问题与修复

初轮 3 本通过、2 本失败，均属已有实现缺口：

- Accessible EPUB 3 在产物编码阶段失败：分隔线的空字段表被 Dart 推断为
  `Map<dynamic, dynamic>`，严格编码器不接收。显式指定 `Map<String, Object?>`，
  保留协议与类型白名单；真实 ZIP 的分隔线往返回归覆盖此问题。
- Children’s Literature 在上游解析阶段失败：epub_pro 5.6.0 只识别恰好等于
  `nav` 的属性，拒绝合法 `nav scripted`。共享输入适配器只捕获这个精确错误，
  按 XML 空白查找唯一 nav token，为依赖提供临时等价视图；解析后恢复原 OPF
  字节和公开属性。导入检查、旧 worker 和转换器共用此入口。普通书不重打包，
  未知／歧义目录不猜测，不改依赖缓存或原文件。混淆字体的主标识符仍读原 OPF。

转换器版本提升到 v4，使旧版本派生产物重建；编码 v1 和封装 v2 不变。
未扩大渲染能力、解析预算或加密算法范围。定向测试覆盖属性顺序／空白、原字节、
正式会话、字体标识符及未知／歧义失败；修复后五本复测全部通过。

## 结果与限制

五本均无缺失资源、无兼容回退，首章使用语义树；重新打开结果一致，原件 SHA-256
全部不变。转换器输出的全书章节均无 transitionalHtml；正式预检仍保守比较全文和锚点。

| 样本 | 章数 | 规范字符 | 首次准备 ms | 缓存读取 ms | 正式打开 ms | 重开 ms | document.json 字节 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Accessible EPUB 3 | 22 | 158176 | 7094 | 410 | 470 | 461 | 11140085 |
| Children’s Literature | 3 | 238430 | 322 | 105 | 197 | 189 | 2034349 |
| Moby-Dick | 144 | 998537 | 7676 | 546 | 849 | 850 | 13355428 |
| Wasteland 混淆 OTF | 1 | 21165 | 285 | 84 | 108 | 100 | 2806006 |
| Wasteland 原 OTF | 1 | 21165 | 288 | 83 | 105 | 105 | 2806002 |

另用独立 macOS bundle、SQLite 和托管资产导入联合样本：合法 `nav scripted`、
分隔线、IDPF 混淆的真实 Arial TTF。390／800／1280 三宽明暗、实际字体注册、
分隔线显示、字号 18→24 和旧批注范围通过；新进程从同一书库／缓存恢复通过，
两轮均无 Flutter 框架错误或字体回退。原始资产摘要与批注元数据保持不变。
这是正式 Provider／阅读器的原生接线验收，不替代系统触摸或移动真机。
六张暖启动 PNG 原图 390／800／1280 × 844，约 21～30 KB；检查副本从原图
裁剪顶部 300 px，约 16～27 KB，已核对三宽明暗的字形和分隔线。原图保留。

样本修复阶段静态分析无问题，全量 4201 项测试通过。随后加入缓存租约／回收后，
全量 4211 项测试与五本样本复验全部通过，无兼容回退，原件摘要不变。
此处时间表保留样本修复阶段的单轮观测，不将不同轮次混算。没有新增外部服务调用或新格式入口。

以上是 macOS Flutter 测试单轮观测，首次准备包含转换和发布，正式打开复用缓存。
进程累计峰值 RSS 约 456～500 MB，包含 Flutter 测试运行时和之前样本，不能归因于
单书，也不能作为移动端独立峰值、稳定性能基准或发布阈值。本轮未验证每页绘制、
实际音频播放、真机内存及冷启动；随后[原生专项](epub-offline-native-validation.md)
补齐 macOS 播放与 Android 模拟器单书、最长章布局及缓存重开，真机仍待验。正文加密、Adobe／
未知算法的兼容边界保持不变，旧缓存／崩溃暂存随后已接入[自动回收](flow-conversion-artifacts.md#自动回收与并发保护)。
