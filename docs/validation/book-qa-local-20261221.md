# LATER-05 当前书籍问答本地预验

2026-12-21。现有检索结果可用于回查流式原文。**相同内容的两本书能通过同一份范围校验**，所以切书时还要校验书籍身份。
本轮仅在隔离工程验证检索、引用和模型可用性，未接入问答界面、调用生成接口或向云端发送正文。

## 检索与引用

在 iPhone 17 模拟器上打开[两份 Alice 原件](kf8-html-original-evaluation-20261220.md#原件与对照)。
用 [BookTextSearch](../../lib/application/reader/book_text_search.dart) 检索字面词组 `White Rabbit`。
将每个命中的 `TextOffsetLocator` 经[定位编解码器](../../lib/data/persistence/reading_locator_codec.dart)编码，关闭标准会话后重新打开。
解码后按章节和规范范围读取原文，逐项对照搜索时的实际命中文字。

| 检查项 | KF8 | 本地 HTML 托管包 |
| --- | ---: | ---: |
| 命中并还原原文 | 22/22 | 22/22 |
| 同章节文本末尾追加字符后返回 `changedContent` | 22/22 | 22/22 |
| 相同原件改用另一书籍 ID，单独校验范围仍为 `resolved` | 22/22 | 22/22 |

不存在的测试词两书均无命中。另检索 `Alice`，收到首个更新即取消，两书均只收到一次更新。
这些结果覆盖字面检索与取消，没有验证自然语言问题的相关性、回答质量或点击跳转。

后续应将 `publicationId` 和当前请求身份与证据一起保存。切书时取消旧请求，展示答案及跳转前拒绝过期结果。
同书再用 [FlowTextIndex](../../lib/application/reader/flow_text_index.dart) 校验章节、修订和范围。依据不足时提示用户，不把检索摘要当作核实后的原文。

## 端侧模型

用本地 Xcode 的 iOS 27.3 模拟器 SDK 编译独立 Swift 探针，读取 `SystemLanguageModel.default.availability`。
在两个 iOS 27.2 模拟器上通过 `simctl spawn` 执行，同一源文件另编译为 Mac 可执行程序。

| 环境 | 本次返回 |
| --- | --- |
| iPhone 17 模拟器 | `unavailable(modelNotReady)` |
| iPhone 18 Pro Max 模拟器 | `unavailable(modelNotReady)` |
| 当前 Mac | `unavailable(deviceNotEligible)` |

结果只描述本次运行环境。未验证模型就绪后的语言支持或生成。产品应按运行时状态提示，不能因模型不可用自动切换到云端。
