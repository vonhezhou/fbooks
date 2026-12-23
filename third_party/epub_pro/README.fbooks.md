# Fbooks 固定的 epub_pro

上游发布版本 5.6.0，许可证见 [LICENSE](LICENSE)，来源与逐文件摘要见
[UPSTREAM.json](UPSTREAM.json)。本地版本为 5.6.0+fbooks.1。

## Archive 入口与资源类型

[EpubReader.openArchive](lib/src/epub_reader.dart) 接受已解码的 `Archive`。
`openBook` 解码后委托该入口，使用默认参数。直接传入 Archive 的调用方负责
管理它及底层文件流的生命周期，失败时也须关闭。
[最初的 Archive 入口差异](../../docs/validation/epub-open-archive-api-prototype-20261124.patch)
仅记录该入口引入时的改动。

2026-12-01 另将公开 EPUB 使用的 `image/x-ms-bmp` 归入已有 BMP 资源类型，
不改变图像字节或增加格式依赖；回归见
[公开 EPUB 图像兼容测试](../../test/data/reader/epub_public_image_compatibility_test.dart)。

## 可选的 spine 降级

[Fbooks 共享入口](../../lib/data/reader/epub_book_opener.dart)调用
`EpubReader.openArchive(archive, allowSpineFallback: true)`。该参数默认关闭。

- [SchemaReader](lib/src/readers/schema_reader.dart) 先读取容器入口和 OPF。
  仅在开启降级且读取目录抛出 `Exception` 时，以 `navigation == null` 继续。
  默认调用仍向上传递目录异常。容器入口和 OPF 的解析错误始终向上传递。
- [NavigationReader](lib/src/readers/navigation_reader.dart) 按 XML 空白拆分
  `properties`，要求唯一的清单项包含完整的 `nav` 标记。`nav scripted` 有效，
  `navx` 无效。目录的直接子元素中须有唯一的 `ol`。无需临时改写 OPF。
- [ChapterReader](lib/src/readers/chapter_reader.dart) 在目录为空值时按 spine
  顺序关联清单与 HTML 引用，建立章节引用时不预读全部正文。有目录时，跳过
  URI 解码失败或找不到 HTML 引用的目录项，沿用原有的 spine 补齐逻辑。

后两项解析规则也适用于默认调用。文件可用性检查和目录标题生成由 Fbooks
负责，见[目录兼容规则](../../docs/epub-conversion-pipeline.md#顺序目录和规范身份)
及[回归测试](../../test/data/reader/epub_book_opener_test.dart)。

## 升级检查

升级时先对照原始发布版本与本地补丁，保留许可证和来源，
重跑字节／文件流等价、失败、取消、
原件变化和既有 EPUB 回归；不得用不受控的上游更新覆盖本地入口。
