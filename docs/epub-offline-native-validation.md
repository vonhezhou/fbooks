# EPUB 无需真机的原生验收

2026-11-22，按用户优先推进无需真机项目的要求，继续 EPUB 正式转换路径；没有
扩展新格式、修改产品平台工程或调整默认阅读行为。原始数据摘要及结果见
[结构化证据](validation/epub-native-20261122.json)。

## macOS 系统朗读与配音

在既有独立 bundle `com.github.vonhezhou.fbooks.flowConversionAcceptance` 中运行
[播放探针](../tool/probe_epub_native_playback.dart)，使用隔离 SQLite、原件、转换和
音频目录；语音与配音进度使用真实 SharedPreferences。探针在创建仓储之前核对
应用支持目录所属 bundle，拒绝在正式应用中运行；此边界另有三项直接回归。

输入为两个稳定段落、两个 SMIL cue 及程序生成的 8 秒、16 kHz、单声道非静音
PCM WAV；坏音频另用四字节无效文件。没有下载音频、语音或添加依赖。
正式会话预检通过且正文无 transitionalHtml；两个配音 locator 均通过新语义树
范围校验。观察包装只转发并记录真实引擎调用，不伪造结果或替换领域规则。

两次独立进程及最后带 bundle 保护的复验通过：

- 系统离线语音为 Albert（`com.apple.speech.synthesis.voice.Albert`）。TTS 暂停
  收到原生取消结果 false，恢复后两段均收到完成结果 true；段落推进和落盘位置有效。
- 选择不存在的语音时失败，未静默换声；恢复有效语音后可继续播放并再次暂停。
- 配音播放器实际打开 WAV，时钟从 0 推进至约 447 ms；暂停、1.25 倍速、第二
  cue、跳转和片段完成通过。新进程从保存的第二 cue、约 4.3 秒位置恢复，随后
  时钟继续推进至约 4.57 秒；保存的 cue、毫秒位置与倍速逐项一致。
- 损坏音频被真实播放器以 PlayerException 拒绝，随后重新打开正常书可播放。
- 新进程 TTS 以 paused 恢复，队列、voice、rate 和完整 locator 编码与保存值一致。
  原件 SHA-256 不变，未记录 Flutter 框架错误。

以上证明系统 TTS／原生音频后端的完成、取消、时钟及持久化契约，不代替人耳听感、
扬声器／耳机、真实来电、系统媒体按钮或移动设备上的实际播放验收。此轮 TTS 为
英语，音频为 WAV；不据此宣称所有语种与编码均通过。

## Android 模拟器单书与文件锁

专用 AVD `Codex_Font_Visual_API_36`，Android 16／API 36 arm64，独立应用 ID
`com.github.vonhezhou.fbooks.flow_conversion_acceptance`。运行
[单书探针](../tool/probe_epub_native_corpus.dart)，样本为固定 IDPF 20230704 发布的
Moby-Dick；来源和 SHA-256 见[公开样本记录](epub-corpus-validation.md)。

每轮仅一个大书、一个原生应用进程；首次没有已发布缓存，重开先 force-stop 再启动，
保留 SQLite、原件与转换缓存。重开及正式会话使用禁止改写产物的写入回调，验证
缓存命中；锁文件和短期租约仍正常使用。两轮均为 144 章、998537 个规范字符，
最长章索引 59，36915 字符，正式预检无兼容回退。

| 指标 | 首次转换 | 新进程缓存重开 |
| --- | ---: | ---: |
| 准备产物／读取缓存 | 8913 ms | 844 ms |
| 缓存上的正式全文预检与打开 | 1117 ms | 1094 ms |
| 阅读器最长章准备与布局 | 1827 ms | 1677 ms |
| 20 次跳转的帧等待中位数 | 16796 µs | 16297 µs |
| 上述单轮最大等待 | 39297 µs | 47033 µs |
| 探针入口 RSS | 497573888 B | 500457472 B |
| 该书独立进程峰值 RSS | 784797696 B | 729706496 B |

这不是从系统启动到可见书页的计时；阅读器准备指标包含再次走缓存与正式预检。
帧等待包含调度时间，不等同于 GPU 光栅耗时，也不是实际触摸手感。内存包含 Flutter
Debug 运行时、引擎、资产、Dart 堆及解析 worker；首次峰值约 748 MiB，重开约
696 MiB，不能把入口至峰值差额直接视为书籍净内存。没有设定或宣称满足 Release
阈值，单轮观测不代表稳定基准；真机／Release 性能仍未验收。

最长章在正式 FlowReaderPage 布局，沿滚动范围做 20 次程序位置跳转；正文为语义
树，旧书签在新进程有效，原件摘要不变，无 Flutter 框架错误。这是实际布局与滚动
接线验证，不是截图审美或系统触摸验收；本轮没有产品 UI 改动，因此未重复三尺寸截图。

同一装配 isolate 的活动租约、宽限期后的孤立 stage 清理与有效 head 保留通过。
另将 [Java 辅助程序](../tool/epub_cache_lease/CacheLease.java) 编译为 DEX，以测试
应用 UID 在**另一个 ART 进程**持有真实 FileChannel 文件锁：持锁时 Dart 维护
返回跳过，读取有效产物仍成功；释放后维护恢复。首次、新进程及最终防误用探针
复验均通过。它不承诺 POSIX 锁可协调同一进程内多个 Dart isolate 的仓储 I/O。

## 复现与失败记录

只使用独立宿主，lib 为当前仓库的完整独立副本。探针引用仓库内的 fixture 和工具；
不要仅同步几个修改文件而漏掉新模块。宿主的临时 pubspec 为 Android 添加
`fixtures/moby-dick.epub` 资产，路径对应上述固定样本；不改仓库 pubspec 或平台工程。

macOS 在独立宿主目录构建播放入口，连续运行应用二进制两次；第二次会校验上一轮
精确保存的暂停状态。报告写入测试应用支持目录的 `epub-offline-playback-20261122`：

```bash
flutter build macos --debug --no-pub -t /absolute/path/to/fbooks/tool/probe_epub_native_playback.dart
build/macos/Build/Products/Debug/fbooks.app/Contents/MacOS/fbooks
```

Android 在独立宿主目录构建，指定入口及外部锁契约，再安装该测试包：

```bash
flutter build apk --debug --no-pub --target-platform android-arm64 \
  --dart-define=FBOOKS_EXTERNAL_LEASE=true \
  -t /absolute/path/to/fbooks/tool/probe_epub_native_corpus.dart
```

在仓库目录用 JDK 8 兼容目标编译 CacheLease.java，再用 Android build-tools d8
生成 classes.dex。将 DEX push 到测试专属 `/data/local/tmp` 文件，用 `run-as` 在测试
包内创建 files 目录、复制为 `files/cache-lease.dex` 并 chmod 444。Android 16 的 ART
位于 `/apex/com.android.art/bin/dalvikvm64`，不是 `/system/bin/dalvikvm`。
[主机脚本](../tool/probe_epub_android.py)会解析真实 Activity 和 ART 位置，限定测试包，
启动／握手／取回 JSON，不安装应用、不下载文件：

```bash
python3 tool/probe_epub_android.py --adb /absolute/path/to/adb \
  --serial emulator-5556 --reset --output /tmp/epub-first.json
python3 tool/probe_epub_android.py --adb /absolute/path/to/adb \
  --serial emulator-5556 --output /tmp/epub-reopen.json
```

`--reset` 仅删除该测试包的 `files/epub-moby-native-20261122`，不读取正式书库。
脚本在不能确认先前辅助进程已释放时停止，保留探针目录；不会无锁删掉活跃输出。
报告和日志保存后移除本轮测试包及专属 DEX，关闭本轮启动的专用模拟器。

本轮失败均为验收宿主／脚本问题，未发现产品回归：

- Android 副本漏同步字体模块导致编译失败；完整同步 lib 后通过。
- 全新测试包 files 目录尚未创建、applicationId 与实际 MainActivity namespace 不同，
  分别先创建目录、通过系统解析实际 Activity 后启动。
- ART 路径错误导致外部租约握手超时。保存失败报告，发现 APEX 中的可执行文件后
  修正脚本，显式重置隔离夹具重测首次转换；未增大 native 握手超时或 skip。
- Python 字节码缓存指向沙盒外，编译缓存写入被拒；改为内存 compile 检查，实际
  脚本运行与两轮握手均通过，不修改主机权限。

最终静态分析无问题，全量 4214 项 Flutter 测试通过；其中三项新增回归覆盖正式应用
目录拒绝、两类独立 bundle 接受和探针目录越界拒绝。
此处保留 2026-11-22 的历史结果；2026-11-23 后续通过
[Android 真机缓存锁](flow-conversion-artifacts.md#2026-11-23-门锁争用专项)和
[iPhone 12 Profile 单书转换／缓存恢复](epub-ios-native-validation.md)。更多真机来源、
真实触摸／播放、系统操作、稳定 Release 性能及 iOS 真机跨进程锁仍待验。新格式继续后移。
