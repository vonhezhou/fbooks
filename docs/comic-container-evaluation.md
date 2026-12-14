# CBR／CBT／CB7 本机解码评估

2026-12-14，FMT-03。已完成库选型、CBT 基础探针与 CBR 三端独立验证。
CBR 完整性检查未通过，用户已确认三种格式均暂缓。产品未增加依赖或开放导入／下载入口。
本方案在 App 本机处理漫画，不依赖 calibre、远程服务或用户另外安装解压软件。

## 结果与建议

| 容器 | 可复用的本机路线 | 已确认的边界 | 建议 |
| --- | --- | --- | --- |
| CBT（TAR） | 现有 MIT 许可 `archive 4.6.0` 的 `TarDecoder` | 自建中文路径、自然页序、原始像素、严格错误、逐条扫描探针通过；不等于产品入口或跨端交互已完成 | 若开展漫画容器扩展，可复用现有依赖接入，无需单独原生库 |
| CBR（RAR／RAR5） | 固定版本 `libarchive` 的 C API＋Dart FFI | 3.8.11 不支持旧 RAR solid、不支持解密；RAR5 字典不能超过 64 MiB；不能直接随机 seek 压缩内容 | 三端均漏检旧 RAR 存储成员损坏，暂缓 |
| CB7（7z） | `libarchive`＋所需压缩库，或独立 LZMA SDK | 常见 LZMA／LZMA2 需要对应解码器；solid 分组、字典内存、跳页缓存与取消需额外控制 | 继续延期，不随 CBR 一并开放 |

CBT 可独立评估接入，
不因为它实现简单而自动增加低频格式。CB7 暂缓。
若目标是广泛覆盖旧 solid RAR，当前 `libarchive` 路线不满足，须另评 UnRAR；
不能悄悄退回远程服务，也不能将上述限制藏在泛称“支持 CBR”之下。

这里的“App 内置”是随 App 分发原生解码库，由后台任务调用；移动端不要求启动
外部可执行程序。桌面子进程与移动端 FFI 分开评估，不能将原生库方式等同于三套自研解析器。

## 固定版本与许可

- 项目实际锁定 `archive 4.6.0`，MIT。源内包含 ZIP／TAR 解码器，未见 RAR／7z
  容器解码器；已有 LZMA／XZ codec 不等于可以读取 7z 容器。
- [libarchive 官网](https://www.libarchive.org/)列出稳定版 3.8.11（2026-10-30）。
  本轮按 tag `v3.8.11` 核对源码，不用系统旧库代替该版本验收。
- [COPYING](https://github.com/libarchive/libarchive/blob/v3.8.11/COPYING)中主体为
  BSD 2-clause，少数文件另有 BSD 3-clause、public domain 或可选择的许可证；
  构建文件及链接的 zlib、liblzma、BZip2 等须逐项保留对应许可。不是“全部文件只有一种 BSD 许可”。
  不因默认选项存在就启用全部压缩、加密、XML、网络或外部命令能力。
- 不选择直接捆绑完整 7-Zip：其[分发许可](https://www.7-zip.org/license.txt)
  包含 LGPL、BSD 与 unRAR 限制。独立 [LZMA SDK](https://www.7-zip.org/sdk.html)
  的 C／C++ 子集为 public domain，包含 7z 解码示例，但覆盖范围需另验。
- [RARLAB 第三方下载页](https://www.rarlab.com/rar_add.htm)明确提示旧移植可能缺少
  安全修复；不能因为有 iOS wrapper 就将其列为已验证、可直接引入的依赖。

本机 `bsdtar --version` 为 bsdtar 3.5.3／libarchive 3.7.4，仅作为环境观察；
本轮没有用它验证外来 RAR 文件，没有将其作为产品运行时。

## 上游源码确认的限制

固定 tag 对应的 Git blob SHA 与核对结果在[机器可读记录](validation/comic-container-evaluation-20261214.json)。

- [RAR 源码](https://github.com/libarchive/libarchive/blob/v3.8.11/libarchive/archive_read_support_format_rar.c#L1435)
  对旧 RAR solid 返回 `RAR solid archive support unavailable`；另有加密拒绝与压缩内容 seek 不支持的路径。
- [RAR5 源码](https://github.com/libarchive/libarchive/blob/v3.8.11/libarchive/archive_read_support_format_rar5.c#L1977)
  在分配窗口前检查 64 MiB 字典上限；源码含 solid 处理，但不提供任意压缩位置 seek。
  这既是资源限制，也是兼容边界，不能宣称所有现代 RAR5 都能打开。
- [7z 源码](https://github.com/libarchive/libarchive/blob/v3.8.11/libarchive/archive_read_support_format_7zip.c#L1558)
  根据属性初始化原生 LZMA decoder；未编入 liblzma 时直接返回不支持。
  对文件大小的上限不能替代对字典分配、CPU 或中途取消的控制。
- libarchive 的[格式列表](https://github.com/libarchive/libarchive/wiki/LibarchiveFormats)
  是库能力描述，不是 Fbooks 的可用格式承诺。部分过滤器可退回命令行工具，
  正式内置路线必须显式限制格式、过滤器与外部程序回退。

## 与现有实现的差异

[漫画会话](../lib/data/reader/archive_comic_reader_session.dart)当前仅接受 `.cbz`，
直接调用 `ZipDecoder`，并用 `zip-crc32-v1` 生成页面指纹；
[导入检查](../lib/data/reader/archive_comic_publication_inspector.dart)也直接读 ZIP。
因此不能只在文件选择器里加后缀，或把新格式改名为 CBZ。

TAR 没有内容 CRC。探针验证：两份漫画的成员名称相同、均无内容 CRC，但原件 SHA-256
不同。新格式必须按真实原件与页面内容生成身份，保持现有 CBZ 的 revision／locator
规则不变；继续复用 `ComicDocument`、自然页序和漫画页定位，无需变为文字流模型。

RAR／7z 的顺序解压和 solid 分组可能使后退跳页重复解压大量数据。
PoC 必须比较按需读取与受预算保护的私有缓存，不能把全部解压内容常驻 Dart 内存，
也不对系统目录解压文件。具体缓存方案由读序与实测结果决定。

## 预算与安全验收候选

以下只作为后续 PoC 的首轮上限，尚非已实现功能或已批准的产品限制：

- 原件 1 GiB、成员 10000 个、单张图像文件 32 MiB、累计展开内容／缓存 512 MiB，
  元数据 XML 1 MiB；在分配和写入前检查声明，读取时再按实际字节计数。
- 本机只读源文件，所有缓存由 App 私有管理；拒绝越界／绝对路径、重复规范路径、
  符号／硬链接、设备文件、分卷、加密和不支持子类型，失败不发布半成品。
- 图像文件字节上限不是解码内存上限。需要核像素尺寸、按视口解码与图片缓存，
  以代表手机实测确定像素与原生内存上限；模拟器不能替代真机测量。
- UI 可取消后台任务；C 解码调用须有真正可达的退出／资源释放边界。
  杀 Dart isolate 不等于已中断当前 C 调用。移动端不能直接套用服务端 cgroup 限额。
- 声明大小、真实输出、校验失败、解码内存和临时空间分别验证，不以扩大预算或超时转绿。

## 第一阶段 CBT 验证

[显式探针](../tool/probe_comic_containers_test.dart)复用项目固定依赖，仅使用自建样本：

1. 真实 TAR 文件读取，中文成员名、三页自然排序、红色源像素和 ComicInfo 文本保留，原件摘要不变。
2. 损坏头、截断内容、非 TAR 输入均被严格解码拒绝。
3. 100 成员扫描不保留成员集合；第三个成员回调抛出停止后不继续扫描。
   这证明可接入检查点，不是正式异步取消实现的验收。
4. 相同成员名且无 CRC 的不同原件具有不同 SHA-256，记录现有 ZIP 身份不能直接复用的缺口。

4 项探针通过，静态检查通过。没有修改产品代码、依赖、持久化或平台配置，
故第一阶段未重跑产品全量测试和手机／平板／桌面交互；没有原生解码产物，
不宣称 Android／iOS／macOS／Windows／Linux 的 CBR／CB7 已验证。

```sh
FBOOKS_COMIC_CONTAINER_REPORT=/path/to/report.json tool/flutter test --no-pub tool/probe_comic_containers_test.dart
tool/flutter analyze
```

## 第二阶段 CBR 本机验证

**暂缓接入。** 三端能在本机读取样本，但都把损坏的旧 RAR 存储成员当作成功。
[验收记录](validation/comic-container-evaluation-20261214.json)保留自建原件、变异方式、
摘要、构建版本和逐端数据。源码包 SHA-256 是下载后实测值，未作独立签名验证。

独立临时包使用 [Dart Native Assets](https://dart.dev/interop/c-interop) 和
`CBuilder.library` 编译官方 3.8.11 源码，仅注册 RAR／RAR5，按只读回调读取文件。
初次链接缺少时间转换函数，补入 `archive_time.c`。Android 加入上游
`contrib/android/include` 解决缺少 `android_lf.h`，并切换 Flutter 产物镜像解决
Gradle 找不到固定引擎的问题。iOS 直接启动未收集到结果，改用 Flutter 调试日志确认。

| 实际运行环境 | 原生库文件字节 | 单次取消至任务返回 |
| --- | ---: | ---: |
| macOS arm64 Dart VM | 241504 | 894 µs |
| Android API 36 arm64 模拟器，debug APK | 230704 | 704 µs |
| iPhone 17 arm64 模拟器，debug App | 520016 | 314 µs |

文件大小未折算为发布包增量。三端实际调用返回版本号 3008011。旧 RAR 普通压缩样本
核对首成员长度与 HTML 结尾，RAR5 单成员及四成员 solid 样本按上游生成公式逐字节核对。
混合加密样本的首成员为 18 字节明文，第二个成员才触发拒绝，仅读封面不足以判定整书可读。
自建三页 PNG 全部与源文件字节一致。CBR 未验证自然排序或图片渲染。

### 完整性失败复现

对验收记录中 `cbrProbe.storedRar.cleanBase64` 解码，将三处 PNG 签名中的 G 改为 A，
保持头部不变。首成员数据位于从零开始的 [57, 126) 字节区间，CRC32 从
`02da0f51` 变为 `6ddee752`。调用 `archive_read_data` 直到返回 0，三端均交付
69 字节损坏内容，未报告校验错误。首次严格断言失败，后续记录该失败并继续其他验证。
[读取入口](https://github.com/libarchive/libarchive/blob/v3.8.11/libarchive/archive_read_support_format_rar.c#L1116)
在 `offset_seek` 达到声明长度时提前返回 EOF。存储分支交付数据后递增该值，
下一次调用无法进入[剩余长度为零时的 CRC 比较](https://github.com/libarchive/libarchive/blob/v3.8.11/libarchive/archive_read_support_format_rar.c#L2019)。
此结论限于复现的存储分支。若重启接入，需验证上游修复或可信的独立校验，再发布缓存。

### 资源和退出边界

- 三端对 24 MiB 存储成员施加 1 MiB 输出限制时均拒绝，按声明长度给足预算后以
  16 KiB 分块读完。读前、读后进程历史峰值相同，包含样本准备和运行时开销，
  不能推导原生分配为零。取消实验每块额外暂停 500 µs 以确保能在读取期间发信号。
  工作 isolate 进入原生读取后，主 isolate 设置原子标记，C 在检查点停止并释放
  archive、关闭文件，等待任务返回后可重开。未证明单次压缩调用内部可抢占或有最坏时限。
- macOS 单独对 RAR5 的 calloc／free 记账。以 1200 字节压缩样本为基准，将偏移 45
  的字节由 5 分别改为 77 和 85，重新计算 [28, 67) 的 CRC32 并按小端写回偏移 24。
  64 MiB 字典触发[两次等大申请](https://github.com/libarchive/libarchive/blob/v3.8.11/libarchive/archive_read_support_format_rar5.c#L2736)，
  合计 128 MiB，两块均释放。128 MiB 字典在申请前被拒绝。申请量与常驻内存须分别计量。
- macOS 对四成员 solid 档案按 4、1、3、2 顺序访问。每次重开从头读到目标共输出
  40960 字节，一次展开至私有临时缓存写入 16384 字节，四次读取字节均一致，随后清理。
  该小样本只比较展开量，未证明大书延迟或缓存淘汰策略。
- 未验证移动真机、桌面 Flutter 分发包、Windows／Linux、正式图片解码、完整路径检查、
  像素与原生分配硬上限。产品代码和平台工程未变，未重跑产品全量测试或 UI。
