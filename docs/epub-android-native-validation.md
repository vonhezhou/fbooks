# EPUB Android 真机转换与播放验收

2026-11-23，Android 16 / API 36 真机（型号 23117RK66C），独立应用
`com.github.vonhezhou.fbooks.flow_conversion_acceptance`，Profile 构建。
复用正式 Provider、转换器、阅读器与播放控制器；未修改正式平台工程、书库或默认阅读行为。

## 单书转换、布局与新进程恢复

使用[原生单书探针](../tool/probe_epub_native_corpus.dart)与固定 IDPF 20230704
[《白鲸》样本](epub-corpus-validation.md)。进程 15531 首次无 head，转换并发布；
正常结束后强制停止测试包，再由新进程 15528 读取已有缓存。重开写入回调拒绝
改写产物，证明缓存命中；旧 SQLite 书签范围仍可解析。两轮均为 144 章、998537
规范字符，最长章索引 59、36915 字符，正式预检无回退且实际布局为语义树。
[指标与源码摘要](validation/epub-android-device-20261123.json)单独保存。

| 指标 | 首次转换 | 新进程缓存重开 |
| --- | ---: | ---: |
| 准备产物／读取缓存 | 15120 ms | 1074 ms |
| 缓存上的正式全文预检与打开 | 1490 ms | 1480 ms |
| 最长章准备与布局 | 1695 ms | 1593 ms |
| 20 次程序位置跳转的帧等待中位数 | 16798 µs | 16827 µs |
| 上述单轮最大等待 | 34747 µs | 27718 µs |
| 进程峰值 RSS | 503922688 B | 505081856 B |

原件 SHA-256 不变，无 Flutter 框架错误。本 isolate 活跃租约使回收跳过，释放后
回收过期 stage 并保留有效 head。另有[真机独立 ART／Dart 缓存锁专项](flow-conversion-artifacts.md#2026-11-23-门锁争用专项)。
这些是单轮 Profile 观测，不是稳定 Release 基准、冷启动总耗时或 GPU 光栅时间；
程序位置跳转不等于真实触摸，进程 RSS 也不等于书籍净内存。

## 真机朗读／配音与精确暂停恢复

[播放探针](../tool/probe_epub_native_playback.dart)使用两个中文段落、两个 SMIL cue、
8 秒 16 kHz 单声道非静音 PCM WAV，另有四字节无效音频。正式语义会话与 cue
范围通过，无 transitionalHtml。系统默认语音引擎为 `com.xiaomi.mibrain.speech`；
它报告的离线语种是 `en`、`zh`、`zh-Hans`、`zh-Hant`，本轮显式以
`FBOOKS_SPEECH_LOCALE=zh-Hans` 选择已有语音 `zh-Hans/zh`，不下载语音或改系统引擎。
[状态事件与源码摘要](validation/epub-android-playback-20261123.json)保留实际测试版本。

进程 22089 与 23135 均通过：TTS 暂停收到原生取消结果 false，恢复后两段收到
完成结果 true；配音时钟从 0 推进至 511 ms、暂停、第二 cue、1.25 倍速、seek
及片段完成有效。新进程从第二 cue、4300 ms、1.25 倍速暂停恢复，显式续播后
推进到 4549 ms；TTS 队列、voice、rate 及完整 locator 编码与保存值完全一致。
坏音频被 PlayerException 拒绝，正常书随后仍可播放；不存在的语音未静默换声，
恢复有效语音后继续朗读并暂停。原件不变，测试包在两轮间及结束后均停止。

本段只验收转换后真实后端契约、错误恢复与持久化，不包含听感、物理耳机、真实
来电、长时间省电、系统媒体按钮或锁屏。这些需单独记录，不能由声明音频服务推断通过。

## 宿主与失败记录

使用仓库外独立宿主和锁定依赖，MainActivity 继承 AudioServiceActivity。
除了正式音频服务、MediaButtonReceiver、WAKE_LOCK／前台媒体服务权限和
TTS_SERVICE 查询声明，还必须复制正式已有的 `drawable/ic_speech_notification.xml`。
仅在宿主 pubspec 注册白鲸样本，正式工程与依赖不变。

```bash
flutter build apk --profile --no-pub --target-platform android-arm64 \
  -t tool/probe_epub_native_corpus.dart
flutter build apk --profile --no-pub --target-platform android-arm64 \
  --dart-define=FBOOKS_SPEECH_LOCALE=zh-Hans -t tool/probe_epub_native_playback.dart
```

测试包的专用 `files/epub-moby-native-20261122` 和
`files/epub-offline-playback-20261122` 各首次重置一次，两轮之间保留文件、SQLite、
缓存及 SharedPreferences。使用系统解析实际 Activity，再启动／读取报告；检查
passed、Profile 模式、不同 PID 以及 first/reopen 或 warm/cold 状态。

初轮默认英语标签 en-US 引发 No element，显式 zh-CN 也未找到语音。这是探针的
地区标签假设，不是设备完全没有英语／中文离线语音；补充真实语种记录与可配置
标签后，按设备实际报告的 zh-Hans 验证。随后一次没有最终报告，原生日志确认
AudioService 因宿主缺少通知图标而以 Invalid notification (no valid small icon)
崩溃；复制正式已有资源后通过。失败日志已保留，没有加大超时、使用在线语音、
跳过断言或修改产品逻辑来转绿。29 项播放定向测试已通过。

后续[移动系统媒体专项](epub-mobile-media-validation.md)通过两引擎后台系统
媒体键、配音锁屏时钟与媒体键，以及 TTS 锁屏真实完成推进和媒体键。
[公开样本补验](epub-mobile-corpus-validation.md)另完成其余四本首转／新进程
缓存重开及原始／混淆 OTF 原生字体量度对照。
