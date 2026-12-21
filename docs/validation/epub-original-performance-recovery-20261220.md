# LATER-04G 原版可读首帧与失败恢复

2026-12-20，macOS Debug 同一 EPUB 交替打开六次。标准阅读首次确认正文可读的时间上界中位数为 **1218 ms**，原版为 **1809 ms**。这是带截图观测开销的样本结果，不能作为发布性能上限或自动切换阈值。

## 同一原件与起点

隔离应用使用内存书库，走 [EPUB 转换会话](../../lib/data/reader/converting_flow_reading_session.dart)、
[正式阅读页](../../lib/features/reader/presentation/flow_reader_page.dart)和[原版视图](../../lib/features/reader/presentation/epub_original_page.dart)。
两种模式使用同一份 3197 字节的合成 EPUB 2，SHA-256 为
`dae7a236136ed7275f290f85de2ddc5c6ccbabc8a1df2d6959e46a6c4a8e7c2d`。
两个横排 XHTML 各 160 段，编号从 001 到 160。第一章以 `River 001. The morning sun shines on the river bank.` 开头，
第二章把 River 换为 Forest。无图片或嵌入字体，不代表复杂竖排、大图固定页或超长分窗章节。

- macOS 窗口 800 × 600 逻辑像素。每次启动新进程，原件预置完成后从空转换缓存打开第一章，先标准后原版，交替三组。
  起点均在调用会话工厂打开原件前。排除应用启动和写入夹具的时间，包含转换、预检、Flutter 阅读页和按偏好进入原版的过程。
  原版保留底层 Flutter 阅读页。没有清理操作系统文件缓存。
- XCTest 连续采集窗口。对 1600 × 1200 截图的正文区域（横向 10 至 1590、纵向 130 至 310 像素）逐像素比较，
  以同轮稳定画面为参照，灰度差达到 20 的像素数须为零，且下一张仍满足条件。另看首段文字确认对应引擎和内容。
  计时终点为首张符合条件的截图返回时刻。窗口忙时截图会阻塞，尤其是 Flutter 首次布局，不能由此推断精确显示时刻。
- 按同一主机时钟对齐打开、回执、截图和 RSS。每轮在进程启动前记下已有进程，只观察新宿主 PID 与同期新增的 WebKit 进程。
  每次读取进程表后间隔 60 ms，打开后 3 秒内采到 24 至 26 个宿主读数。下表取这 3 秒各进程各自的最大 RSS，单位 MiB。
  这是采样峰值，可能漏掉短时尖峰。WebKit 归属按新增 PID 估计，未证明独占。GPU 列为进程 RSS，不能当作显存。各列峰值不可相加。

## Mac 观测值

| 轮次 | 引擎 | 视口就绪 ms | 确认可读 ms | 宿主 | WebContent | GPU | Networking |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 标准 | — | 1218 | 577.9 | — | — | — |
| 1 | 原版 | 1634 | 1809 | 588.3 | 30.3 | 21.2 | 8.5 |
| 2 | 标准 | — | 1216 | 572.5 | — | — | — |
| 2 | 原版 | 1743 | 1925 | 580.5 | 30.3 | 21.3 | 8.4 |
| 3 | 标准 | — | 1242 | 570.5 | — | — | — |
| 3 | 原版 | 1668 | 1794 | 586.9 | 30.4 | 21.6 | 8.5 |

标准阅读没有观察到新增 WebKit 进程。若把采样截止点收紧到各轮首次确认可读，标准宿主峰值依次为 577.9、551.1、570.5 MiB，
原版宿主峰值与表中相同。原版 WebContent 分别为 28.1、30.2、30.2 MiB，GPU 为 9.9、20.9、21.1 MiB。
此时WebContent 和 GPU 各只有两三个读数，故同时列出固定 3 秒窗口。

“就绪”记录在原版完成视口映射并通知阅读页时。第一轮原版在 1634 ms 时已就绪，随后 1662 至 1752 ms 的截图仍未显示正文。
三轮均以原版正文实际出现为准，排除切换时短暂显示的标准阅读。旧记录的手动切换耗时见[历史验收](../../tasks/reader-feature-backlog-archive-20261219.md#历史记录)。

## 资源故障与恢复

仅在临时验收副本中让 [LocalEpubOriginal.read](../../lib/data/reader/local_epub_original.dart) 的首次章节资源请求返回空，
下一次恢复正常。原件不变，由平台 WebView 报告加载失败。故障轮次不计入性能采样。

- macOS 显示加载失败及位置不变提示。点击重试后第一章正文可读，下一章显示 Forest 001，
  两章均完成原文映射。关闭原版后 Flutter 显示第二章章首。另一次直接从失败页返回标准阅读，仍显示 River 001。
- iPhone 17 模拟器点重试后显示 River 001。上滑后第一个完整段落为 River 020，左右横屏及转回竖屏均保留该段，工具栏可见。
  横屏应用尺寸为 874 × 402，WebView 为 750 × 262。XCTest 按应用窗口截图出现裁切和黑边，按屏幕方向查看系统全屏截图确认两个方向均完整。
  转回竖屏后点下一章，再关闭原版，标准阅读显示 Forest 001。

## 范围与复核

首次 iOS 试跑未收到故障参数，日志显示直接加载成功，不计入故障验收。改在隔离包固定首次失败后，核对失败、重新打开、两章映射成功和返回第二章偏移 0 的事件顺序。

同模块 147 项测试通过，可在仓库根目录复核规则与页面行为。下列测试不包含平台截图和进程采样。

```bash
tool/flutter test --no-pub -r expanded \
  test/data/reader/local_epub_original_test.dart \
  test/features/reader/presentation/epub_original_viewport_test.dart \
  test/features/reader/presentation/flow_reader_page_test.dart \
  test/application/reader/epub_original_position_test.dart
```

iOS、Android 移动真机待验。滚到段落中部，旋转并转回，核对正文、工具和关闭后接续位置。另在首次章节读取失败后分别重试和直接返回，检查重试能继续切章，直接返回保留入口进度。
