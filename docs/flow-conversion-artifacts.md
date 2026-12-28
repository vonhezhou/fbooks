# 内部转换产物与生命周期

2026-11-20：A4 的编码、离线转换服务、磁盘发布和缓存阅读核心已实现。
随后 [A6 正式阅读接线](flow-conversion-reading.md) 在首次打开时转换并预检，
失败保留兼容排版及原阅读记录，重开重新检查。导入仍以保存原件为成功边界。

2026-11-23：[正式分章仓储与读取](epub-chapter-storage.md)已接入新转换命名空间，
使用轻量 index.json、封装 v3、独立章节与共享资源；短门锁／进程租约及原子
发布保护复用。下文 document.json／封装 v2 保留为旧整书接口协议与历史说明。

## 两层协议

`document.json` 由[FlowDocumentCodec](../lib/data/reader/flow_document_codec.dart)
编码，当前版本为 3，仍可直接解码自包含的版本 1 和 2。固定类型及字段白名单涵盖当前受控文字树、表格、公式、盒样式、
背景、方向、列表装饰、字体和链接；不按运行时类名推测构造器，也不接收任意 HTML。
`transitionalHtml` 非空、规范正文与块不一致或字段未知时拒绝编码／解码。

图片、字体、背景和标记图像提取到内容摘要资源表，相同字节只编码一次。
资源以 SHA-256 命名并校验，正文只携带摘要引用；null 与显式空字体／装饰线
集合分别保留。文件不超过 256 MiB，唯一资源总字节不超过 128 MiB，资源最多
4096 项，JSON 深度最多 512、实际逻辑值最多 1000000 项。v2 写读计数对称，
共享样式只构造一次、每个引用计一次，固定默认字段不存储，类型标签包装不重复计数。该预算是硬边界，
不是已经完成移动端峰值内存验收的承诺。

`manifest.json` 为产物封装版本 2，最多 16 MiB，包含：

- 书籍 ID、原始资产 ID 和原件 SHA-256；不使用原始绝对文件路径作为缓存键。
- 转换器版本、内部支持规范版本和文档编码版本。
- 文档摘要、按章节保存的全部锚点候选，以及实际引用的脚注正文和内部链接。
- 归约原因代码和不可用包内资源记录。
- 旧 OPF 相对章节前缀到新包根章节键的显式追溯，供兼容预检使用。

目录／书籍身份来自完整内部文档。封装校验章数、锚点偏移、脚注唯一性和链接
章节范围；重复锚点保留全部候选，加载时拒绝模糊跳转，不以同名引文猜测位置。

## 文档 v4 的空间布局标志

[编码器](../lib/data/reader/flow_document_codec.dart)要求章节提供布尔字段 `requiresSpatialLayout`。
章头、分窗、重组和来源键映射均保留该字段，自动模式可在不加载长章全文时判断布局。
自包含 v1 至 v3 解码时默认该标志为假。旧分章缓存从原件重建，书库 schema 与阅读位置不变。

## 文档 v3：段内图文混排

转换器 v5 在拆分图文块之前记录 EPUB 章节是否包含段内图文混排。v3 的章节必须显式提供
布尔字段 `hasMixedImages`。章头、正文及各窗口保留同一章级判断，重组和来源键映射也保留它。
自包含 v1、v2 没有此字段，直接解码时按未标记处理。旧分章缓存按新键从原件重建。
见[混合版式验收](validation/epub-mixed-layout-20261219.md)。

转换器 v7 在文档 v3 中新增 `FlowInline.image` 节点，保存图片资源引用、类型、替代说明、
链接、作者宽高、垂直对齐及 SVG 固有尺寸。图片不向规范正文插入字符，缺图时保留行内位置。
章级 `hasMixedImages` 继续用于自动选引擎，不能单凭此字段判断某张图片的显示方式。
`FlowInline.media` 只保存章节、媒体索引、音视频类别与标签，媒体字节由阅读会话按需读取。
[转换器版本](../lib/data/reader/local_epub_flow_conversion.dart)进入缓存键，旧书从原件重建派生缓存。
[冷重开回归](../test/data/reader/local_epub_flow_conversion_test.dart)检查窗口重组后的段内图片及跳转目标。

转换器 v8 增加 `FlowInline.float` 与 `FlowInline.clear`。前者在段内图片字段之外保存浮动方向、
外边距与单图图注标记，图注保留在同块后续文字中。清除节点只记录方向。两个节点自身都不增加文字偏移。
旧图片节点仍按原字段读取，转换器版本变化使旧分章缓存失效。

## 文档 v2：长篇规模与固定默认值

2026-11-23，普通中文长篇暴露了 v1 的重复样式与包装开销。同一文档的诊断计数
为写入 5137926、读取 2280921，产物 75476918 字节；不是正文达到 100 万字就
不可转换。v2 对不可变长度、内外边距、边框、颜色和单元格样式按值共享，样式
子项先于父项入表；仅允许引用已验证的样式，禁止前向、自引用及正文节点入表。
没有共享可变列表、正文块或原始资源，不允许用引用递归扩张内容树。

FlowInline、FlowBlock.text／group 只省略协议明确列出的 null、false 和默认枚举
等值，读取时从该版本固定表恢复。显式空字体／装饰集合、正常字重／字形、RTL
的 false、空标记分隔符仍完整保留。未知字段、缺失必要文本、错误引用、非法
几何继续拒绝；编码时也校验实际 JSON 深度，不能输出自身无法读取的嵌套文件。

[规模验证](epub-codec-v2-scale-validation.md)包含 12000 段、原始 UTF-8 正文
12264889 字节的合成样本，以及用户实际中文书。后者最终写读均 696182 个值，
共享样式 8 项，产物 32529511 字节（诊断使用同一出版物 ID 比较），在原有
100 万预算内完成。文件／资源／输入大小和深度上限均未提高；压缩 EPUB 大小
与字数／节点数不直接对应，不承诺任意 10 MB 文件或无限复杂度均可转换。

## 分章转换推进状态

[增量转换 S1](epub-incremental-conversion.md)已新增 `snapshotTo` 和独立章节编码。
当时单章使用编码 v2 的相同白名单与预算，保留原章节索引；整书字节协议、缓存键、
正式发布路径与会话行为未变。自包含章节的资源表仍独立；S2b 已另提供
外置资源封装 v1，通过摘要引用及独立字节映射支持同一快照跨章去重，
原自包含协议不变。S2c 已将其接入正式分章仓储，详见正式分章文档。

章节写出后仍可能因跨章脚注校验失败而终止；只有收到完整索引才能发布暂存区。
S2a 已提供显式 `acquire`／`run`／`close` 会话租约：空闲时继续保护，关闭时先
拒绝新请求，再等待所有在途操作（包括失败）结束，最后释放；重复关闭共享结果。
现有短操作 `use` 复用同一实现。下一阶段分章仓储仍须复用原子 head 保护，
在读取索引之前取得租约，直至会话关闭并排空读取后才释放，避免误删未读章节。
主机真实目录／独立进程回归通过；S2c 已完成正式分章会话接线，原生补验另行记录。

## 原件和派生结果

[LocalEpubFlowConversion](../lib/data/reader/local_epub_flow_conversion.dart) 每次
从当前阅读资产读取有界快照，计算摘要后查缓存；未命中时在真实 isolate 中
解析、清洗并生成完整语义／锚点／脚注快照。闭包只携带字节和版本键，不带
仓储、平台 messenger 或界面取消回调。发布前重新检查原件摘要，转换期间
来源变更则保留新原件并拒绝发布旧结果。

当前转换器版本为 `fbooks-epub-8/epub_pro-5.6.0`，内部支持规范版本为 1；
它不同于历史 EPUB 呈现配置的版本号。后续改变文本提取、CSS 归约、资源规则、
锚点含义或依赖行为时必须提升对应转换／规范版本；改变磁盘字段则提升文档
或封装版本并提供明确兼容策略，不能给旧产物默默补缺省值。

封装 v1 缓存按未命中处理，从原件重建；不为缺失追溯字段补默认值。当前文档编码为 v4。
文档版本参与缓存键，因此旧 v1、v2 文档缓存从原件重建，旧目录仍按宽限期／租约回收；
读取器直接解码旧 v1、v2 文档仍要求其完整字段集合，用户进度、书签与批注不改写。
转换器 v3 增加[标准字体混淆](epub-font-obfuscation.md)与字体 MIME 别名处理；
封装仍为 v2，旧转换版本从原件重建，不改写用户定位记录。
转换器 v4 修复分隔线编码及合法目录属性列表；[五本公开样本](epub-corpus-validation.md)
经过真实转换、缓存与正式预检，无兼容回退。
[A5 兼容预检](flow-reading-compatibility.md) 和 A6 受控正式接线已实现。

原始文件、出版物元数据、阅读进度、书签和批注均不由转换服务改写。派生目录
不成为新的 primary asset，不改变现有原件／元数据独立生命周期；数据库 schema
和备份资产清单不变。原件缺失时不以缓存掩盖修复需求，正式导入仍沿现有路径。

## 发布与恢复

[LocalFlowConversionArtifacts](../lib/data/reader/local_flow_conversion_artifacts.dart)
使用应用支持目录下独立的 `fbooks/flow-conversions`，其结构为：

```text
flow-conversions/
  <来源、书籍、资产及版本键的 SHA-256>/
    head
    <文档和封装摘要>-<唯一后缀>/
      document.json
      manifest.json
```

每次在自己的 `.stage-*` 中写入并 flush 两份文件，再重命名为不可变的唯一
快照目录，最后原子替换 `head`。旧快照不改写，读者只访问完整快照；多个发布
者可以同时完成，最后完成指针替换的一方成为当前结果。

失败／取消清理本次暂存、待发布指针及未提交快照，不删除其他请求和旧有效
结果。提交点前的取消抛出 `FlowConversionCancelled`；已经提交后不回滚有效
产物。取消不能中断已经开始的单次 isolate 解析，但完成后会丢弃结果并阻止发布。
异常进程退出留下的暂存不被 `head` 引用，读者忽略；随后已接入下节的宽限期
与租约维护，持锁操作存在时跳过，不无锁删除可能属于其他活动进程的目录。

缓存读取检查普通文件和目录、指针名字、封装／文档摘要、版本与内容。缺失、
损坏或不兼容缓存返回未命中并可重建；真实权限等 I/O 错误保留错误语义。
符号链接缓存根不能把写入重定向到其他目录，指针不能携带任意路径。

## 自动回收与并发保护

2026-11-21，正式 `flowConversionArtifactsProvider` 首次初始化时按当前书库、资产
和转换／规范版本执行一次维护；非 EPUB 的普通打开仍不初始化转换仓储。
默认宽限期 7 天，维护失败只记录安全错误分类，保留后续读取／重建机会。

- 保留每个现存书籍／资产在当前版本下最后发布的 head 及其完整快照；原件出现
  多个摘要时，以 head 修改时间识别最后发布者。较旧摘要、被删除书籍／资产、
  旧转换／规范／文档版本在整个键目录均过宽限期后回收。恢复旧原件可能需要重建
  已回收的派生产物，不影响原始文件和用户阅读数据。
- 未被 head 引用的旧快照、`.stage-*` 和 `.head-*` 过宽限期后回收；损坏指针
  只清理受控名字，身份无法确认的有效名字 head 保守保留，读取仍可未命中重建。
  不跟随符号链接，不删除未知名字，不使用 manifest 字段拼接删除路径；键摘要
  须与所属目录相符，才允许按书籍／版本身份回收整份键目录。
- `.maintenance-lock` 的 OS 门锁保护租约登记和维护；每次读取／发布持有独立
  `.lease-*` 文件锁，登记后即可释放门锁，读者仍能读取发布中的旧快照。发现
  任何活跃租约时本轮维护跳过；同一装配 isolate 使用规范路径协调实例，进程间由真实文件锁
  协调。仓储 I/O 集中在装配 isolate，后台 isolate 仅转换输入快照，不共享仓储；
  Dart 的 POSIX 文件锁是进程级，不能据此承诺同进程多 isolate 的仓储互斥。进程退出释放 OS 锁，下次维护才清理无持有者的租约。
- 2026-11-23 加固：回收不排队等待本 isolate 的门锁，也不阻塞等待其他进程的
  门锁；无法取得锁则返回跳过，绝不在未持锁时扫描或删除。读取／发布的租约
  登记和释放仍等待门锁，不能绕过登记继续操作。任何 `.lease-*` 标记若不是
  受控名字的普通目录（包括普通文件、符号链接及未知命名），整轮回收跳过且不
  删除标记；这类标记未排除前会延后回收，读取／发布仍可继续。
- 缓存命中不改写 document／manifest／head；会短暂创建租约并使用锁文件，因此
  仓储目录需要可写。只读或不支持锁的文件系统保持 I/O 错误语义，正式工厂按已有
  兼容路径恢复，不以忽略锁继续发布。没有后台定时器，也不扫描或清理原始资产目录。

回归包括实际临时文件、写入失败、发布中读取、宽限期、旧版本／源摘要／资产、
损坏身份与重建、链接边界、真实 SQLite Provider 接线，以及独立 Dart 进程持锁／
强制退出后的清理。Provider 首轮夹具试图用 File API 修改目录时间而失败，已改为
崩溃租约接线验证；宽限期在仓储边界通过显式时钟验证，无 skip 或增大 timeout。另一次全量执行期间修改接口，导致缓存维护测试
编译读取新旧快照而加载失败；已冻结源码后重新验证，前轮失败不计入通过基线。
最终静态分析无问题，全量 4211 项测试通过；五本公开 EPUB 在租约机制下复验
转换、产物缓存命中、正式打开与重开均通过，均无兼容回退且原件摘要不变。
本项无 UI 改动，不重复三尺寸截图。2026-11-22 另通过 Android 16 模拟器
[独立 Java／Dart 进程文件锁契约](epub-offline-native-validation.md)；Android 真机后续专项见下节。

## 2026-11-23 门锁争用专项

本轮静态分析与全量 **4218 项 Flutter 测试通过**；其中缓存／转换／Provider
定向 27 项通过。新增四项覆盖：本 isolate 门锁排队时跳过及维护失败后释放、
独立进程持门锁时保留 head／stage 并在释放后恢复、一个暂存发布者退出而另一
进程仍持租约、未知名字／文件／链接租约标记的保留与恢复。跨进程暂存测试
通过正式 guard 登记租约后创建 stage，覆盖发布暂停／终止边界，不声称执行了
子进程内完整 EPUB 解析。时间使用显式未来时钟覆盖过宽限期删除，避免等待。

Android 16 / API 36 ARM64 模拟器另通过[独立原生探针](../tool/probe_flow_cache_guard.dart)：
另一个 ART 进程分别持门锁和租约，Dart 回收均跳过，head 和过期 stage 均保留；
租约期间读取成功，释放后清理 stage 且 head 仍可读取；异常租约文件移除后回收
恢复。结果及源码摘要见[专项记录](validation/epub-cache-lock-20261123.json)。
随后在 Android 16 / API 36 真机（型号 23117RK66C）以同一 APK、源码和锁定依赖
通过相同全部断言，结果保存在专项记录的 physicalDevice 字段。初次锁屏安装被
系统以 `INSTALL_FAILED_USER_RESTRICTED` 拒绝；按用户要求提示解锁后，安装与
专项均通过。验证结束停止独立测试应用并恢复锁屏。
这只验收缓存文件系统契约；iOS 后续模拟器结果见下节，同进程多 isolate 仓储互斥仍未验证，
不代表 EPUB 真机阅读、播放、进程强制退出或 Release 性能已整体验收。

复现使用仓库外独立 Android 宿主，包名为
`com.github.vonhezhou.fbooks.flow_conversion_acceptance`，复制当前 lib、test/support、
工具、资产及锁定依赖；**MainActivity 必须与正式工程一样继承 AudioServiceActivity**。
默认 FlutterActivity 会使 audio_service 额外启动第二引擎，两个 isolate 重复执行
探针；初轮 `gate-skips` 与删除 stage 的 PathNotFoundException 已由同 PID 双入口
日志定位为验收宿主接线错误。仅检查 implicitView 不能区分这两个引擎；改用正式
Activity 后通过，无 skip、增大超时或忽略删除错误。没有修改正式平台宿主工程。

宿主先以 `PUB_HOSTED_URL=https://pub.flutter-io.cn flutter pub get --offline --enforce-lockfile`
复用仓库依赖，再构建：

```bash
FLUTTER_STORAGE_BASE_URL=https://storage.googleapis.com flutter build apk --debug --no-pub \
  --target-platform android-arm64 -t tool/probe_flow_cache_guard.dart
```

本机默认 Flutter 镜像缺少引擎 Maven 产物，改官方源后构建通过；不改产品依赖。
按[原有 DEX 流程](epub-offline-native-validation.md)编译 CacheLease.java，复制到测试包
`files/cache-lease.dex` 并 chmod 444（全新安装先 mkdir files）。启动前仅重置本探针的
`files/epub-cache-lock-20261123`。探针依次写入 `gate-request`、`external-request`，
内容是缓存绝对路径；收到请求后以测试 UID 运行：

```text
dalvikvm64 -cp files/cache-lease.dex CacheLease <cache-path> gate
dalvikvm64 -cp files/cache-lease.dex CacheLease <cache-path>
```

两次命令按请求顺序串行执行，沿用 ready／release／done 文件握手；最终读取同目录
`report.json` 并确认 passed=true。不要将探针放进产品 bundle，也不要同时启动多个
探针操作同一目录。验证结束已停止独立测试应用；无 UI 改动，不重复截图或播放验证。

## 2026-11-23 租约删除失败后的恢复

后续复查发现一个已有缺口：句柄已经关闭，但删除租约目录失败时，进程内活跃
计数没有减少；即使权限恢复，维护仍永久跳过。真实 POSIX 临时目录中以 chmod
禁止父目录删除可复现 PathAccessException，恢复权限后 maintain=false，新增回归
先失败，预期 true、实际 false。不是本轮引入的问题，也没有用无锁删除掩盖错误。

现只在 handle.close 成功之后，以 finally 释放该租约的计数，删除异常照常上抛，
残留标记留给下一轮门锁内维护安全识别。如果 close 本身失败，不提前释放活跃
计数。另一个租约仍活跃时继续保留产物；最后租约结束后，维护恢复并清理残留。
新增回归验证这些对外行为，不读取私有计数。真实临时目录故障前后结果及源码
摘要追加在[缓存锁证据](validation/epub-cache-lock-20261123.json)的
leaseReleaseFailureRecovery 中，不覆盖此前移动系统验证的历史摘要。

本次 43 项缓存／探针／播放定向、静态分析及全量 4220 项测试通过。权限夹具
使用 macOS／Linux 的 POSIX chmod，仅在 macOS 实际运行；Windows 不使用这份
权限夹具。不是每个平台重新跑全量原生流程，也不将桌面权限故障冒称移动端注入。

## iOS 模拟器缓存锁补验

2026-11-23，iOS 26.5 ARM64 模拟器中的 Dart 探针通过上述全部缓存锁断言。
持锁方是 **Mac 主机上的独立 Python fcntl 进程**，操作同一模拟器应用容器中的
文件；这验证 iOS 模拟器 Dart 运行时与实际文件锁、回收流程的契约，不能等同于
两个 iOS 真机进程或真机数据保护／挂起恢复。随后
[iPhone 12 Profile 单书专项](epub-ios-native-validation.md)通过缓存读写、本 isolate
活动租约保护、暂存回收与新进程恢复；iOS 真机并发跨进程争用仍待验。
当前 iOS 转换目录来自 `getApplicationSupportDirectory()/fbooks/flow-conversions`，
属于主 App 私有容器（见[Provider](../lib/app/providers.dart)）；分享扩展只访问
App Group 的 ShareInbox（见[共享收件箱](../ios/Shared/ShareInbox.swift)），并不共享
转换目录。不能将收件箱的锁测试当作转换锁测试，也不为验证并发而把产品缓存
搬入 App Group。未来若由独立进程或扩展访问同一转换目录，需补该实际部署下的
iOS 真机并发锁与进程退出契约；当前模拟器证据不替代它。
结果和本轮源码摘要见[独立记录](validation/epub-cache-lock-ios-20261123.json)，
不覆盖此前 Android 记录中的原始源码摘要。

本轮只改验收工具：iOS 的 Application Support 路径含 UUID，无法用路径包名
确认隔离身份。独立宿主通过 `fbooks.acceptance/identity` MethodChannel 返回
`Bundle.main.bundleIdentifier`；探针拒绝缺失、正式或未知身份后才创建缓存目录，
不接受编译参数自报身份。宿主在 `didInitializeImplicitFlutterEngine` 中注册插件后加入：

```swift
let channel = FlutterMethodChannel(name: "fbooks.acceptance/identity",
  binaryMessenger: engineBridge.applicationRegistrar.messenger())
channel.setMethodCallHandler { call, result in
  if call.method == "bundleIdentifier" { result(Bundle.main.bundleIdentifier) }
  else { result(FlutterMethodNotImplemented) }
}
```

仅修改仓库外的独立宿主，bundle 为
`com.github.vonhezhou.fbooks.flowConversionAcceptance`；正式 iOS 工程未修改。
复制当前 lib、工具、test/support、资产和锁定依赖，以相同离线锁定命令安装依赖，
再执行：

```bash
flutter build ios --simulator --debug --no-pub -t tool/probe_flow_cache_guard.dart
python3 tool/probe_flow_cache_guard_ios.py --simulator <dedicated-simulator-udid> \
  --app <host>/build/ios/iphonesimulator/Runner.app --output <result.json>
```

[驱动](../tool/probe_flow_cache_guard_ios.py)安装前检查实际 Info.plist，拒绝产品包；
只重置当前探针子目录，外部进程持门锁／租约并完成请求握手，最终停止测试 App。
不可同时启动多个驱动操作同一探针目录。本轮定向 17 项、静态分析及全量
**4219 项 Flutter 测试通过**；新增身份回归覆盖 UUID 容器、缺失／正式／未知身份
和越界名字，Python 正式包安装前拒绝也通过。初次无提权的设备发现因宿主沙盒
无法访问 CoreSimulator/CoreDevice 服务失败，使用所需系统服务权限后恢复；无
业务代码变更，无 UI、播放或性能验收。本轮结束已停止测试 App 并关闭本轮启动的模拟器。

## 缓存阅读与装配

[ConvertedFlowReadingSession](../lib/application/reader/converted_flow_reading_session.dart)
只消费领域快照，提供阅读、无渲染资源的搜索正文、锚点和脚注接口；关闭后
拒绝新请求。它不解析原始 CSS／HTML，不持有打开的 EPUB 或文件句柄。
A6 已按需注册内嵌字体、保持失败回退，并通过旧身份视图和旧音频委托保护
存量记录与配音位置；详见正式接线路径及其验证边界。

`flowConversionArtifactsProvider` 和 `flowPublicationConverterProvider` 分别提供
可替换的仓储与转换端口。正式 `flowReadingSessionFactoryProvider` 已接入预检
工厂，通过时使用新语义会话；缓存身份不写入用户已有书籍。

## 实际验证

- 编码：真实复杂 EPUB 归约树往返后稳定引文、盒样式、合并格、公式、链接和
  资源保留；字体去重，显式空集合保留；未知版本／字段、坏资源和过深 JSON 拒绝。
- 磁盘：新仓储实例恢复正文、锚点、脚注和诊断；清单写入失败、提交前取消、
  并发发布期间读取、损坏后重建、规范版本隔离、指针越界和符号链接根保护。
- 服务：真实 isolate 的原件→派生缓存；原件与 metadata／资产 URI 不变；
  缓存命中无需改写产物，坏文件重试，后台取消、来源编辑及原件缺失保护。
- 快照：嵌套盒和表格中的脚注链接、传统 name 别名，以及重复／缺失锚点拒绝。
- 这些是纯规则、实际临时文件和真实 isolate 验证；不代表正式导入界面、原生
  文件授权、手机真机、全书大样本性能或旧定位迁移已验收。

A4 阶段静态分析无问题，全量 4128 项测试通过。最终审阅另覆盖空成功产物和
负内边距等损坏尺寸输入，避免无效产物进入阅读布局。

代码与测试入口：
[领域产物端口](../lib/domain/reading/flow_conversion_artifact.dart)、
[编码测试](../test/data/reader/flow_document_codec_test.dart)、
[存储测试](../test/data/reader/local_flow_conversion_artifacts_test.dart)、
[回收与跨进程测试](../test/data/reader/flow_conversion_cache_maintenance_test.dart)、
[服务测试](../test/data/reader/local_epub_flow_conversion_test.dart)、
[缓存会话测试](../test/application/reader/converted_flow_reading_session_test.dart)。
