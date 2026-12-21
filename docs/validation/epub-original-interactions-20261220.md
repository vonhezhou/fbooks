# LATER-04M 原版交互验收

2026-12-20，macOS 实机、iPhone 17 模拟器和 Android 模拟器均确认系统朗读及 EPUB 同步音频有声，正文逐段跟随。
Apple 选词和查词结果分平台记录。移动真机、iOS 系统释义命中和 Android 播放连续性仍见[阅读清单](../../tasks/reader-feature-backlog.md#普通竖排与-epub-原版阅读)。

## 样本与方法

在隔离验收包中用内存书库打开[同步音频夹具](../../test/support/media_overlay_fixture.dart)生成的可重排 EPUB。
使用正式阅读页、原版偏好、系统离线朗读引擎和应用内 SMIL 播放器。验收副本记录选区、视口、高亮与播放回执。
正文三个段落的标识为 `one`、`two`、`three`，每段下方留 850 CSS 像素，确保换段必须滚动。
书内 M4A 由本机离线语音合成，每段四秒，SMIL 依次引用同一文件的 0–4、4–8、8–12 秒。

| 正文 | DOM 文本范围（左闭右开） |
| --- | --- |
| River water flows gently to the sea. | 0–36 |
| The morning sun appears above the hills. | 36–76 |
| A robin sings from a green branch. | 76–110 |

Apple 使用 XCTest，Android 使用 UI Automator 和模拟器点按。试听依据为 Mac 系统输出回录，未改变系统音量。
录音能确认播放内容与顺序，未测量物理扬声器、蓝牙路由或毫秒级同步误差。

## 工具、选区与系统查词

- 三端原版菜单均显示阅读背景、目录、书签、朗读、EPUB 同步音频和书内搜索。
  iPhone 搜索 `robin` 并点选结果，目标偏移 78，实际首个可见字偏移 76，画面显示第三句。随后目录显示当前章。
  跨章目录与书签分别见[混合版式](epub-mixed-layout-20261219.md)和[跨引擎定位](epub-cross-engine-position-20261220.md)。
- macOS 在首句拖选 `River` 后使用阅读器的查词按钮，系统词典返回释义，应用内弹窗展示。
- iPhone 17 模拟器长按 `River`，出现选区手柄。点添加笔记后编辑器引文为同一词，取消后能继续使用工具。
  查词时系统未返回该词释义，应用提示检查已安装的词典。只验证了未命中路径，未确认系统词典面板成功展示。
- Android 本轮核对工具与播放，不提供阅读器内的 Apple 查词入口。

## 播放与滚动

从原版首句选择“从当前位置朗读”，播放结束后打开 EPUB 同步音频并从头播放。
两次均核对实际可见文字、播放状态、DOM 首字和临时高亮。下表是各次回执的纵向滚动位置，按 CSS 像素取整。

| 环境 | 朗读三段 | 同步音频三段 |
| --- | --- | --- |
| macOS，800 × 600 逻辑像素 | 8、876、1744 | 8、876、1744 |
| iPhone 17 模拟器，iOS 27.2 | 9、878、1749 | 8、879、1748 |
| Android 模拟器，1080 × 2400 像素 | 8、877、1746 | 8、877、1746 |

六次播放都依次收到首字偏移 0、36、76，绘制对应段落的临时高亮，完成后清除。
Mac 和 iPhone 关闭播放器面板后仍能跟随。Mac 另核对暂停、继续和跟随开关。
暂停时清除高亮，关掉跟随后切入第二段，音频继续但正文没有立即滚动。重新开启后滚到第二段，随后跟随第三段。

Android 系统输出回录有短暂断续。去掉播放期间的截图和控件查询后仍能听到个别断续，
两种播放均可辨识三句，书内音频进度达到 12000 毫秒。独立 Android MediaPlayer 对照包播放同一文件也到达
12000 毫秒，听感更连贯。当前证据不足以区分应用、模拟器音频链路与回录影响，未判定连续性通过。
移动真机补验时使用相同文件，分别试听朗读、同步音频及独立播放，记录断续时间和对应段落。

## 回归测试

以下 194 项测试通过，覆盖选区与定位校验、查词降级、播放失败恢复、跟随开关及暂停清理等。
本轮仓库只更新文档，验收入口和日志未并入生产代码。

```sh
tool/flutter test --no-pub \
  test/{application/{speech/speech_controller,audio/media_overlay_controller,reader/epub_original_position},features/{reader/presentation/{flow_dictionary,epub_original_viewport,flow_reader_page},audio/presentation/media_overlay_player,speech/presentation/speech_player},data/audio/{media_overlay_parser,epub_media_overlay_session}}_test.dart
```
