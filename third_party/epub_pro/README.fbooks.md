# Fbooks 固定的 epub_pro

上游发布版本 5.6.0，许可证见 [LICENSE](LICENSE)，来源与逐文件摘要见
[UPSTREAM.json](UPSTREAM.json)。本地版本为 5.6.0+fbooks.1。

仅新增公开 `EpubReader.openArchive(Archive)`：原 `openBook` 解码后委托它，
schema／metadata／content refs 构造保持原样。调用方负责 Archive 及底层文件流
的生命周期，失败时也须关闭。补丁见 [已审核差异](../../docs/validation/epub-open-archive-api-prototype-20261124.patch)。

不在此复制 Fbooks 的输入预算、清洗、缓存发布或兼容规则。升级时先对照原始
发布版本与本补丁，保留许可证和来源，重跑字节／文件流等价、失败、取消、
原件变化和既有 EPUB 回归；不得用不受控的上游更新覆盖本地入口。
