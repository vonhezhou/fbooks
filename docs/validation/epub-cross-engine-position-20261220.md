# LATER-04H 跨引擎定位验收

2026-12-20，macOS 实机、iPhone 17 模拟器和 Android 模拟器通过。
2026-12-23 完成[无目录样书双端真机补验](#无目录样书双端真机补验)。

## 2026-12-29 EPUB 与 KF8 真机重开

以 `a7f1832b` 为基线，在独立应用中注入原版偏好，使用正式导入、`openReaderWorkspace`、
阅读会话及进度仓储。EPUB《河岸》含三章，每章 60 个编号段落。KF8 使用
[十四章 Alice 夹具](../../test/fixtures/mobi/kf8-navigation.azw3)，只验证文字定位。
iPhone 12 mini 使用 iOS 27.3.1 Profile 和 XCUITest，Redmi K70 Pro 使用 Android 16 Debug 和 ADB。

从第二章回第一章，再前进到第二章，滚动后关闭原版。检查标准阅读当前页含目标段落，
退出到样书列表读取持久化位置，重新启动进程并打开同一本书。比较同一设备重开前后的原文，
允许部分可见行恢复成完整行。各设备滚动距离和断行不同。

| 设备 | 格式 | 第二章原文偏移 | 冷启动后可见内容 |
| --- | --- | ---: | --- |
| iPhone 12 mini | EPUB | 395 | 石桥第 11 段 |
| iPhone 12 mini | KF8 | 1845 | 放下果酱罐一段 |
| Redmi K70 Pro | EPUB | 540 | 石桥第 14 段末及第 15 段 |
| Redmi K70 Pro | KF8 | 1344 | 落入深井一段 |

两端均通过。iPhone 还在同一进程退出并重开，随后冷启动，两次列表偏移和重开首屏正文一致。
首版验收包直接推入阅读页，列表读到第二章，重开却回第一章。切回正式入口后，
由工作区在打开前刷新缓存。未改动产品进度逻辑。

### iPhone 原版高亮回归

Profile 下 EPUB 打开时两次闪退。构建符号与测试记录匹配，调用栈经过
`_paintHighlights`、`_segments` 和 `_domStart`。改写生成器仍闪退，跳过空列表只能打开无批注章，
长按选词后点高亮仍会闪退。两项试改均已撤回。
保留 [FlowOriginalOffsets.toDom](../../lib/application/reader/flow_original_offsets.dart) 的调用边界后，
同一 EPUB 恢复已保存的「晨光」高亮，再长按「水面」添加高亮，冷启动后两处都可见。
同时验证无高亮章、跨章回访及 KF8。未定位到具体的编译器优化阶段。

后续升级 Flutter 时，在 iOS arm64 Profile 重跑上述无批注、已有批注和新建高亮场景。
本轮 37 项专项测试、6352 项 Flutter 全量测试和静态分析均通过。单元测试无法替代真机编译产物复验。

### Android 原版高亮补验

Redmi K70 Pro 使用同一修复版 Debug 验收包，重新安装独立样书库，通过 ADB 长按正文、
点击「高亮」，分别核对标准阅读、冷启动后的原版正文和批注面板。

- EPUB《河岸》第二章「石桥」第 2 段选中「晨光」，切回标准阅读后该词仍有底色。
  冷启动后在同段再选「水面上」，再次冷启动后两处高亮均在原位，批注面板两条均为「有效」。
  第 1、3 段中的同名文字均未着色。Android 在此处长按选中「水面上」，iPhone 选中「水面」。
- KF8《Alice》第二章长按正文「beginning」并高亮，批注面板显示「有效」。
  强制停止验收进程并重开后，原版正文与标准阅读均在该词着色，列表仍有一条有效批注。
  首次选择的「Rabbit」来自缺图的 `alt="The White Rabbit"`，不属于规范正文，未产生批注。
  重开后正文上移，沿用旧坐标未选中文字，按新位置核对系统选区后再保存。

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
本次原生点按未覆盖移动真机、重启后的持久化或书签与批注的新建流程。移动设备补验见[双引擎验收记录](../../tasks/reader-feature-backlog-archive-20261223.md#普通竖排与-epub-原版阅读)。

## 无目录样书双端真机补验

2026-12-23，从上述双章样书移除导航文件和目录声明，保留正文和 spine。
样书 SHA-256 为 `e069c17aff1fbca394f3664fcefab9edfea548ce6d2b7797a495c17b55460cd5`。
两端均生成 Alpha、Bravo 两项。临时书库通过 Flutter 指针事件点按正式阅读页，
从第一章打开第二章 Bravo 34 书签，再点跨章批注（Alpha 69–71 至 Bravo 0–2），
回到第一章后不再滚动，直接关闭原版。两章均读到一处高亮。

| 设备 | 书签首字 DOM／规范偏移 | 批注返回首行 | 返回首字 DOM／规范偏移 | 关闭后读回第一章规范偏移 |
| --- | --- | --- | --- | --- |
| iPhone 12 mini，Profile | 568／500 | Alpha 54 | 908／800 | 800 |
| Redmi K70 Pro，Debug | 568／500 | Alpha 52 | 874／770 | 770 |

章末滚动受剩余高度限制，批注起点可位于视口中下部。验收比较同一设备关闭前的
可见首字与关闭后进度仓储中的位置。两端均已恢复正常书库入口。本轮未测冷启动重开。

iOS 26.5 模拟器最初在有目录和无目录样书上都丢失章末进度。WebKit 同步回报
滚动到 2492 px，下一帧限制到 1942 px，首字不一致导致定位回执无效。
[定位脚本](../../assets/reader/epub_position.js)提前限制横排滚动距离后，两份样书
均保留偏移 800，仍需核对目标可见和后续帧首字一致。Android 模拟器初次用中文
按钮匹配系统默认语言时未命中；临时入口指定中文后，回读和保存均为 740。

## 自动化回归

```sh
tool/flutter test --no-pub test/application/reader/epub_original_position_test.dart \
  test/features/reader/presentation/{epub_original_viewport,reader_bookmarks_panel,reader_annotations_panel,flow_reader_page}_test.dart
```

相关测试 159 项通过，`tool/flutter analyze --no-pub` 无问题。
首轮全量测试与原生验收并行时，批注迁移恢复的独立进程用例超过 30 秒。结束验收环境后，
该文件 3 项及独立进程复核均通过。未改动超时或断言，独立运行 `tool/flutter test --no-pub` 全部 6254 项通过。
