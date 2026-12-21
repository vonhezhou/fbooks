# LATER-04H 跨引擎定位验收

2026-12-20，macOS 实机、iPhone 17 模拟器和 Android 模拟器通过。iOS 与 Android 移动真机仍待补验。

## 样本与步骤

在隔离应用中使用[双章 EPUB 夹具](../../test/support/epub_conversion_fixture.dart)的
`epubConversionFixture`，将两章正文分别替换为 72 个段落，编号从 0 到 71，
文字依次为 `Alpha passage 0.`、`Bravo passage 0.` 等。使用原版偏好和默认 Flutter 分页。
书签、批注列表由验收入口提供，批注来源证明通过本次阅读会话生成。实际转换、本地原件、平台 WebView、
定位脚本和阅读页均走应用实现。用 XCTest 或 Android UI Automator 点按，核对视口回执、画面和 Flutter 最终位置。

1. 从第一章原版打开书签，选择第二章的 Bravo 34。四种尺寸首行均为 `Bravo passage 34.`，
   DOM 偏移 568，规范文字偏移 500。Mac 单独在此关闭，Flutter 同样显示第 34 段。
2. 在第二章打开批注列表，选择从 Alpha 69 至 71 延续到 Bravo 0 至 2 的同一条批注。
   目标为第一段 Alpha 69，DOM 偏移 1163，规范文字偏移 1025。核对滚动到第一章末尾及高亮。
3. 不再滚动，关闭原版。核对首个可见字符转换到 Flutter 后仍在当前页。

| 环境 | 原版首个可见段 | DOM 偏移 | Flutter 接续的规范偏移 |
| --- | ---: | ---: | ---: |
| macOS 窗口 800 × 600 逻辑像素 | Alpha 58 | 976 | 860 |
| iPhone 17 模拟器，iOS 27.2 | Alpha 54 | 908 | 800 |
| Android 模拟器，1080 × 2400 像素 | Alpha 51 | 857 | 755 |
| 同一 Android 模拟器，1536 × 2048 像素、320 dpi | Alpha 48 | 806 | 710 |

章末滚动受剩余高度限制，目标高亮位于原版视口下方区域。Flutter 显示包含接续字符的整页，
不要求目标引文和原版首行同时出现在该页。Mac 和 iPhone 返回后仍可看到 Alpha 69，
Android 手机和大屏的接续页分别包含 Alpha 51 和 Alpha 48。Android 手机向后翻一页即看到 Alpha 69 至 71 的连续高亮。
在 Mac 和 Android 手机上单击原版 Alpha 69 均打开同一条笔记，Android 编辑器列出了两章共六段引文。

## 修复与边界

修复前，Mac 和 iPhone 模拟器均能看到目标高亮，但直接关闭返回空定位，Flutter 留在 Alpha 0。
原因是跳回入口章后，阅读器将已滚动到批注的视口作为初始视口，误判为原位置未移动。
现在[原版阅读页](../../lib/features/reader/presentation/epub_original_page.dart)在关闭时传递跳转状态，
[原文接续逻辑](../../lib/application/reader/epub_original_position.dart)按已核对的首个可见字返回。
正常打开未移动、窗口变化和正文不一致仍保留旧进度。

iPhone 复测时，脚本在第二章就绪前结束等待。核实同一会话的文字和定位日志后，从书签页继续完成批注和关闭操作。
本次原生点按未覆盖移动真机、重启后的持久化或书签与批注的新建流程。移动设备补验见[阅读清单](../../tasks/reader-feature-backlog.md#普通竖排与-epub-原版阅读)。

## 自动化回归

```sh
tool/flutter test --no-pub test/application/reader/epub_original_position_test.dart \
  test/features/reader/presentation/{epub_original_viewport,reader_bookmarks_panel,reader_annotations_panel,flow_reader_page}_test.dart
```

相关测试 159 项通过，`tool/flutter analyze --no-pub` 无问题。
首轮全量测试与原生验收并行时，批注迁移恢复的独立进程用例超过 30 秒。结束验收环境后，
该文件 3 项及独立进程复核均通过。未改动超时或断言，独立运行 `tool/flutter test --no-pub` 全部 6254 项通过。
