# EPUB 移动真机公开样本补验

2026-11-23，独立验收包、Profile 模式。iPhone 12 / iOS 27.2.1 与 Android 16
分别运行四本公开 EPUB，每本先转换，再终止并启动新进程读取缓存。加上此前
两端《白鲸》专项，固定发布的五本来源均已覆盖。
[完整证据](validation/epub-mobile-corpus-20261123.json)保留每轮数据与源码摘要；
来源、字节数与固定 SHA-256 见[样本表](epub-corpus-validation.md#可复现输入与入口)。

## 实际结果

| 平台 | 样本 | 章节／规范字符 | 首转／缓存 ms | 最长章就绪 ms | 首转峰值 MiB |
| --- | --- | ---: | ---: | ---: | ---: |
| iOS | Accessible | 22／158176 | 11135／538 | 772 | 282.4 |
| iOS | Children | 3／238430 | 470／126 | 659 | 279.3 |
| iOS | Wasteland | 1／21165 | 482／129 | 273 | 208.3 |
| iOS | Wasteland 混淆 | 1／21165 | 487／127 | 259 | 207.3 |
| Android | Accessible | 22／158176 | 19898／780 | 1240 | 434.6 |
| Android | Children | 3／238430 | 642／146 | 881 | 440.5 |
| Android | Wasteland | 1／21165 | 670／见完整证据 | 311 | 374.5 |
| Android | Wasteland 混淆 | 1／21165 | 627／254 | 328 | 373.5 |

16 份报告均 passed：首轮无已发布 head，重开存在 head，且 PID 不同；缓存重开
禁止写入、旧书签有效、最长章使用正式语义树、原件摘要不变，同 isolate 租约与
孤立暂存恢复通过，无转换警告或 Flutter 框架错误。Children 最长章 237517 字。

Wasteland 原始／IDPF 混淆 OTF 的三份 face SHA-256、注册族名与原生 TextPainter
量度完全一致：字宽 241.119140625；iOS 默认字体为 250.62890625，Android 为
244.2108154296875。Accessible 的六个字体族也完成原生装载与量度，无装载失败警告。
这些证明字体字节与原生注册有效，不等同每页字形、字重或像素视觉一致。

## 复现与边界

[探针](../tool/probe_epub_native_corpus.dart)使用固定 allowlist：
`FBOOKS_EPUB_SAMPLE=accessible|children|wasteland|wasteland-obfuscated`，默认 moby。
各样本使用独立目录与出版物身份；Android 宿主注册对应 EPUB 资产，输入摘要不符
立即拒绝。原生宿主、签名与隔离规则见 [iOS](epub-ios-native-validation.md) 和
[Android](epub-android-native-validation.md)专项，不在正式应用中添加验收入口。

Android 原始 OTF 初次脚本在 am start 返回后立即读取 PID，应用进程尚未出现，
未进入字体测试。保留失败日志，改用 am start -W 等系统确认启动后，仅补跑这一项
并通过；未增加探针超时、跳过失败或重跑已通过样本。

性能是每书单轮 Profile 观测，峰值包括引擎、资产、解析与运行时，不宣称稳定
Release 阈值达标。滚动沿用 20 次程序跳转，实际原生触摸、进度／批注交互恢复及
每页视觉仍待验。后续[触摸专项](epub-mobile-touch-validation.md)补齐《白鲸》最长章
两端三次原生滑动与新进程精确进度恢复，未覆盖批注 UI。原始／混淆字体对照分别
在每端的首转与重开核对，未混用平台数据。
