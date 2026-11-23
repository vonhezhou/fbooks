# EPUB iOS 真机单书验收

2026-11-23，iPhone 12 / iOS 27.2.1，独立包
`com.github.vonhezhou.fbooks.flowConversionAcceptance`，Profile 构建。
使用[既有原生单书探针](../tool/probe_epub_native_corpus.dart)，输入为
[固定 IDPF 20230704《白鲸》样本](epub-corpus-validation.md)，SHA-256 为
`81bc079841a38e91a02a7776d04786a2fc311cfd300064e9fc533ce7c54cf7b4`。
[原始指标及源码摘要](validation/epub-ios-device-20261123.json)不包含设备序列号或正文。

## 通过范围

首次进程 1936 无已有产物，完成真实转换与发布；正常退出后进程 1944 读取同一
缓存，写入回调拒绝改写产物，以此证明命中。两轮均为 144 章、998537 个规范字符，
最长章索引 59、36915 字符。正式工厂全文／锚点预检无兼容回退，实际最长章为
语义树，首次保存的 SQLite 书签范围在新进程仍可解析，原件摘要不变。

两轮都在正式 FlowReaderPage 布局最长章，沿可滚动范围做 20 次程序位置跳转，
未记录 Flutter 框架错误。并验证同一装配 isolate 的活动租约使回收跳过，释放后
回收过宽限期的孤立 stage 且有效 head 仍可读取。这补齐 iOS 真机上的转换缓存
读写与本地租约接线，不能等同于多个 iOS 进程同时争用锁的验证。

| 指标 | 首次转换 | 新进程缓存重开 |
| --- | ---: | ---: |
| 准备产物／读取缓存 | 12794 ms | 755 ms |
| 缓存上的正式全文预检与打开 | 1306 ms | 1260 ms |
| 最长章阅读器准备与布局 | 1447 ms | 1413 ms |
| 20 次位置跳转的帧等待中位数 | 16802 µs | 16719 µs |
| 上述单轮最大等待 | 20493 µs | 20395 µs |
| 探针入口 RSS | 122732544 B | 120700928 B |
| 进程峰值 RSS | 310116352 B | 338214912 B |

这些是单书、单轮 Profile 观测，不是冷启动总耗时、稳定性能基准或 Release 验收。
帧等待含调度，不是 GPU 光栅时间或真实触摸手感；RSS 包含引擎、解析 worker 和
缓存等整个进程，不能当作书籍净内存。未重复截图审美、手机／平板多尺寸、真实
触摸、播放、系统媒体按钮、来电、锁屏数据保护或发布中强制退出验证。
更多来源与这些边界仍保留在 EPUB 清单，不因本轮单书通过而整体验收。

## 复现与签名边界

仓库外建立独立 iOS 宿主，复制当前完整 lib、工具、test/support、资产及锁定依赖。
仅在宿主 pubspec 中注册 `fixtures/moby-dick.epub`，原文件摘要必须与上述一致。
按[iOS 缓存锁记录](flow-conversion-artifacts.md#ios-模拟器缓存锁补验)注册原生身份
MethodChannel，返回真实 `Bundle.main.bundleIdentifier`；共享
[身份入口](../tool/epub_native_probe_paths.dart)在仓储操作前拒绝非验收包。
不修改正式平台工程、产品配置或产品书库。

```bash
flutter build ios --profile --no-pub -t tool/probe_epub_native_corpus.dart
xcrun devicectl device install app --device <device> <host>/build/ios/iphoneos/Runner.app
xcrun devicectl device process launch --device <device> --console --terminate-existing \
  com.github.vonhezhou.fbooks.flowConversionAcceptance
```

同一次安装连续启动两次，不在两轮间重装或清理容器。正常退出后以
`devicectl device copy from --domain-type appDataContainer` 读取测试包中的
`Library/Application Support/epub-moby-native-20261122/report-first.json` 和
`report-reopen.json`，确认 passed、构建模式、不同 PID、首次无 head／重开有 head。
不设置 Android 外部 ART 锁开关，iOS 真机没有运行该跨进程辅助程序。

本机首次自动签名因 Xcode 无账号、没有专用包名描述文件失败；随后 Xcode 又拒绝
将自动管理的缓存描述文件设为手动签名。最终使用已有通配开发描述文件，先核对
当前设备和可用开发证书都包含其中，以 `--no-codesign` 构建，再嵌入原描述文件，
用匹配的 application-identifier／team／keychain entitlements 本地签名所有嵌套
framework 和应用，通过 `codesign --verify --deep --strict` 后安装。未新增或修改
开发者账号资源，没有忽略签名验证。证书、描述文件和签名脚本保留在仓库外。

本轮 21 项定向测试、静态分析及全量 **4219 项 Flutter 测试通过**；探针改为记录
实际 Debug/Profile/Release 模式与 PID，避免硬编码 Debug 标记污染真机结果。
原生两轮已正常退出，没有调整系统锁屏、声音或后台设置。本轮未新增产品功能或技能。

## 真机 TTS／配音后端与暂停恢复

随后以同一独立宿主的 Profile 构建运行
[播放探针](../tool/probe_epub_native_playback.dart)，宿主声明与正式工程相同的
UIBackgroundModes audio。输入为两个稳定段落、两个 SMIL cue、8 秒 16 kHz
单声道非静音 PCM WAV；坏音频另用四字节无效文件。音频由探针生成，不下载
书籍或语音。正式 EPUB 预检与转换后的 cue 范围校验通过，无 transitionalHtml。
[完整状态事件及源码摘要](validation/epub-ios-playback-20261123.json)单独保存。

进程 1951 与 1957 的结果：

- 系统已安装的英语语音为 `com.apple.ttsbundle.siri_Aaron_en-US_compact`。
  暂停收到原生取消结果 false，恢复后两段均收到完成结果 true。
- 原生配音时钟从 0 推进到 446 ms 后暂停；切第二 cue、1.25 倍速、4400 ms
  跳转和片段结束通过。最终保存第二 cue、4300 ms、1.25 倍速；新进程先以相同
  值暂停恢复，再继续推进到 4586 ms，未自动播放或丢失保存时钟。
- 新进程的 TTS 队列、voice、rate、完整 locator 编码与前轮保存值完全一致，
  初始状态为 paused。随后真实原生播放与暂停、完成再次通过。
- 无效 WAV 被 PlayerException 拒绝，之后正常书仍可播放。不存在的语音在
  启动原生朗读之前被拒绝，没有静默换声；恢复有效语音后继续朗读并暂停。
- 原件摘要保持不变，两轮均无 Flutter 框架错误，测试进程正常退出。

这些结果验证真实 TTS／音频后端、转换后的定位接线、失败恢复与持久化，未检验
扬声器听感、耳机、锁屏／来电、真实系统媒体按钮或 UI 触摸。英语 compact
voice 与 PCM WAV 的结果不推广为所有语种、语音或编码验收；后台声明存在也不
等同于后台／锁屏专项已经通过。

复现时将构建入口换为 `tool/probe_epub_native_playback.dart`，仍使用共享原生身份
桥与本地有效签名。同一次安装连续启动两次，读取独立目录
`Library/Application Support/epub-offline-playback-20261122` 中的
`report-warm.json`、`report-cold.json`；COMPLETE／passed=true、构建模式、不同
PID 和 cold-state-restored 均需通过。不要清除两轮之间的 SharedPreferences。
29 项语音／配音定向测试和静态分析通过；新增构建模式导入曾触发一条
unnecessary_import 提示，限制导入范围后解决。未修改产品播放规则。

后续[移动系统媒体专项](epub-mobile-media-validation.md)通过两引擎控制中心可见
按钮操作、配音锁屏时钟及 HID，以及 TTS 锁屏真实完成推进和 HID。锁屏卡片
UI 仍未通过，不能由 HID 成功替代。[公开样本补验](epub-mobile-corpus-validation.md)
另完成其余四本首转／新进程缓存重开及原始／混淆 OTF 原生字体量度对照。
