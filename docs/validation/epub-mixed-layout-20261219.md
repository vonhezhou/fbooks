# LATER-04I 混合版式自动选择验收

2026-12-19，macOS 实机窗口（800 × 600 逻辑像素）和 iPhone 17 模拟器均通过。
在独立验收应用中用[同一份四章 EPUB](../../test/support/epub_conversion_fixture.dart)、
空阅读记录和自动模式启动正式阅读页。保留本地转换、原件读取和 WKWebView，
用 XCTest 点按并核对章节、原版就绪状态、返回值和标准阅读稳定后的规范文字位置。

| 操作 | 引擎与位置 |
| --- | --- |
| 打开 Plain | 普通横排留在 Flutter，没有打开原版 |
| 下一页到 Vertical | 竖排中有独立图片，无法完整分列，自动进入原版。未滚动关闭，仍在第二章起点 |
| 下一页到 Inline | 同段文字中嵌图，自动进入原版。滚动后关闭，macOS 返回偏移 239，iPhone 模拟器返回偏移 91，两端 Flutter 均恢复各自返回的偏移 |
| 目录选择 Fixed | 固定页进入原版，没有可用文字映射。关闭时不写入推算位置，Flutter 保留第四章起点 |
| macOS 再从目录回访 Inline | 原版从偏移 239 打开，未滚动关闭后仍为 239 |

偏移按规范文字计数。两端滚动手势不同，同一位置在两种排版下的首个完整可见行也可能不同。
本次未做 Android 原生、平板或移动真机点按。跨章书签和多段批注的真机补验见
[双引擎验收记录](../../tasks/reader-feature-backlog-archive-20261223.md#普通竖排与-epub-原版阅读)。

## 问题与回归

最初关闭竖排后，下一章没有打开原版。修复关闭状态跨章沿用后，真实转换仍将同一段拆成
文字、图片、文字三个块。现按目标章管理关闭状态，在拆块前识别混排并通过
[文档 v3](../flow-conversion-artifacts.md)保存。独立图片和另起图注不触发混排。

以下命令复现同书选择和原件不可用时的返回路径。Android 平台 Widget 测试还模拟了
从原版返回另一目标章、离开后再访固定页。原生滚动由上表单独验收。

```sh
tool/flutter test --no-pub test/features/reader/presentation/flow_reader_page_test.dart --plain-name '混合版式自动选择'
tool/flutter test --no-pub test/data/reader/local_epub_flow_conversion_test.dart test/data/reader/flow_document_codec_scale_test.dart
```

长章分窗、缓存重开、来源键映射、旧文档解码及新字段缺失拒绝均通过。
`tool/flutter analyze --no-pub` 无问题，`tool/flutter test --no-pub` 全部 6253 项通过。
