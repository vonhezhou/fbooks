// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get epubSyncTitle => 'WebDAV 同步进度与书签';

  @override
  String get textSyncTitle => 'WebDAV 同步进度、书签与高亮';

  @override
  String get highlightPrivacy => '高亮只同步范围和颜色，摘录从本机原文生成，笔记留在本机。';

  @override
  String get compareHighlights => '比较高亮';

  @override
  String get highlightSyncInfo => '合并不会传播删除。另一端仍有的高亮会重新出现。';

  @override
  String highlightConflicts(int count) {
    return '有 $count 处颜色不同。请选择这些范围统一采用哪一端的颜色。';
  }

  @override
  String get mergeLocalColors => '合并并保留本机颜色';

  @override
  String get mergeRemoteColors => '合并并采用远端颜色';

  @override
  String get mergeHighlights => '合并高亮';

  @override
  String get highlightsEqual => '两端高亮一致';

  @override
  String get highlightsDone => '已合并高亮';

  @override
  String get highlightsChanged => '书籍或高亮已变化，请重新比较。';

  @override
  String get highlightsFailed => '无法确认高亮合并结果，请重新比较。';

  @override
  String get highlightsInvalid => '无法核实高亮。请检查原件版本、原文定位和同一范围的重复颜色。';

  @override
  String syncBookmarkName(int chapter, int offset) {
    return '第 $chapter 章 · 字符偏移 $offset';
  }

  @override
  String get syncCompareBookmarks => '比较书签';

  @override
  String get syncMergeBookmarks => '合并书签';

  @override
  String get syncBookmarksInfo => '仅合并位置，名称留在本机。不会同步删除，已删除的位置可能从另一端恢复。';

  @override
  String syncBookmarksCounts(int download, int upload) {
    return '本机将新增 $download 个位置，远端将新增 $upload 个位置。';
  }

  @override
  String get syncBookmarksEqual => '两端书签位置一致';

  @override
  String get syncBookmarksDone => '已合并书签';

  @override
  String get syncBookmarksFailed => '未确认书签合并结果，请重新比较。';

  @override
  String get autoProgress => '自动同步本书进度';

  @override
  String get autoProgressInfo =>
      '打开时采用无冲突的远端进度，退出时上传本机进度。书签和高亮仍需手动合并。替换或忘记连接会关闭所有书的自动同步。';

  @override
  String get autoProgressChecking => '正在核对 WebDAV 进度…';

  @override
  String get autoProgressSkip => '本次仅在本机阅读';

  @override
  String get autoProgressOffline => '本次未能同步进度，已使用本机位置。';

  @override
  String get autoProgressFailed => '进度未上传，请在书籍详情中手动比较。';

  @override
  String get autoProgressChanged => '远端进度已变化，请在书籍详情中手动比较。';

  @override
  String get epubSyncInfo =>
      '请使用独立的 HTTPS 目录。手动比较时只读取对应记录，确认后才同步。书籍指纹用于匹配原件，书签名称留在本机。比较成功后可在本机安全存储中保存一组连接信息。';

  @override
  String get epubSyncSave => '在本机保存连接';

  @override
  String get epubSyncReplace => '替换已保存的连接';

  @override
  String get epubSyncForget => '忘记已保存的连接';

  @override
  String get epubSyncSaved => '已在本机保存连接';

  @override
  String get epubSyncStorageError => '无法读写已保存的连接，仍可手动填写。';

  @override
  String get epubSyncRoot => '同步目录地址';

  @override
  String get epubSyncCompare => '比较进度';

  @override
  String get epubSyncConflict => '两端进度存在冲突，请选择要保留的位置。';

  @override
  String get epubSyncUpload => '保留本机进度并上传';

  @override
  String get epubSyncDownload => '采用远端进度';

  @override
  String get epubSyncEqual => '两端进度一致';

  @override
  String get epubSyncDone => '进度已同步';

  @override
  String get epubSyncLocal => '本机';

  @override
  String get epubSyncRemote => '远端';

  @override
  String get epubSyncNone => '暂无进度';

  @override
  String epubSyncPosition(int chapter, int percent, int start) {
    return '第 $chapter 章 · 章内 $percent% · 字符偏移 $start';
  }

  @override
  String get epubSyncDir => '请输入独立的 HTTPS 目录，不能与 WebDAV 文件来源重叠。';

  @override
  String get epubSyncAuth => '请检查账号、密码和目录权限。';

  @override
  String get epubSyncBusy => '请关闭阅读器或等待当前同步结束。';

  @override
  String get epubSyncChanged => '书籍或进度已变化，请重新比较。';

  @override
  String get epubSyncMissing => '未找到远端进度，请检查目录或先在本机阅读。';

  @override
  String get epubSyncInvalid => '无法核实书籍版本、位置或 ETag，已停止同步。';

  @override
  String get epubSyncSecureConnection => '安全连接失败，请检查网址、证书和设备时间。';

  @override
  String get epubSyncCorrupt => '本机同步记录已损坏。重新比较后，进度一致时会重建记录，不一致时由你选择保留的位置。';

  @override
  String get epubSyncRecover => '重新比较并恢复';

  @override
  String get epubSyncBaseline => '本机同步记录不可用，请检查存储后重新比较。';

  @override
  String get epubSyncNetwork => '连接失败或超时，请检查网络后重新比较进度。';

  @override
  String get epubSyncFailed => '同步结果未确认，请检查 WebDAV 服务后重新比较。';

  @override
  String get readerCompatibilityLayout => '兼容排版';

  @override
  String get readerCompatibilityConversion =>
      '暂时无法为这本书准备新排版，已保留原文件和阅读记录。下次打开时会重新检查。';

  @override
  String get readerCompatibilityContent =>
      '新排版暂时无法完整保留章节与链接位置，这本书继续使用兼容排版并保留阅读记录。下次打开时会重新检查。';

  @override
  String get readerCompatibilityRecords =>
      '部分已保存的阅读位置暂时无法核实，这本书继续使用兼容排版并保留阅读记录。下次打开时会重新检查。';

  @override
  String get readerCompatibilityAudio =>
      '暂时无法核实新排版中的同步配音位置，这本书继续使用兼容排版并保留配音。下次打开时会重新检查。';

  @override
  String get readerCurlRenderer => '仿真翻页渲染';

  @override
  String get openingFiles => '正在打开文件…';

  @override
  String get dropPublications => '松开以导入书籍文件或文档文件夹';

  @override
  String get importDocumentFolder => '导入文档文件夹';

  @override
  String get appTitle => 'fBooks';

  @override
  String get library => '书库';

  @override
  String get collections => '书单';

  @override
  String get collapseSidebar => '收起侧栏';

  @override
  String get expandSidebar => '展开侧栏';

  @override
  String get searchPlugins => '搜索插件';

  @override
  String get noPluginsFound => '未找到匹配的插件';

  @override
  String get plugins => '插件';

  @override
  String get settings => '设置';

  @override
  String get system => '跟随系统';

  @override
  String get light => '浅色';

  @override
  String get dark => '深色';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get delete => '删除';

  @override
  String get edit => '编辑';

  @override
  String get close => '关闭';

  @override
  String get minimizeWindow => '最小化窗口';

  @override
  String get maximizeWindow => '最大化窗口';

  @override
  String get restoreWindow => '还原窗口';

  @override
  String get closeWindow => '关闭窗口';

  @override
  String get retry => '重试';

  @override
  String get remove => '移除';

  @override
  String get add => '添加';

  @override
  String get back => '返回';

  @override
  String get next => '下一步';

  @override
  String get previous => '上一步';

  @override
  String get done => '完成';

  @override
  String get noItems => '暂无内容';

  @override
  String unableToLoad(String error) {
    return '无法加载：$error';
  }

  @override
  String booksCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '共 $count 本书',
      zero: '暂无书籍',
    );
    return '$_temp0';
  }

  @override
  String collectionsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '共 $count 个自建书单',
      zero: '暂无自建书单',
    );
    return '$_temp0';
  }

  @override
  String get language => '语言';

  @override
  String get languageDescription => '跟随设备语言，或选择应用语言。';

  @override
  String get languageSystem => '系统默认';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageChineseSimplified => '简体中文';

  @override
  String get appearance => '外观';

  @override
  String get colorMode => '颜色模式';

  @override
  String get colorModeDescription => '跟随系统，或固定使用一种阅读环境。';

  @override
  String get about => '关于';

  @override
  String get reading => '阅读';

  @override
  String get localLibrary => '本地书库';

  @override
  String get comicReadingMode => '漫画阅读模式';

  @override
  String get comicReadingModeDescription => '可在漫画阅读器工具栏选择方向与双页显示。';

  @override
  String get appDescription => '一款本地优先的漫画和电子书阅读器。';

  @override
  String get version => '版本';

  @override
  String get newCollection => '新建书单';

  @override
  String get yourLists => '你的书单';

  @override
  String createdCollections(int count) {
    return '自建书单 $count';
  }

  @override
  String get collectionActions => '书单操作';

  @override
  String get addBooks => '添加书籍';

  @override
  String get editCollection => '编辑书单';

  @override
  String get deleteCollection => '删除书单';

  @override
  String get collectionName => '书单名称';

  @override
  String get collectionNameHint => '为书单命名';

  @override
  String get collectionDescription => '描述';

  @override
  String get collectionDescriptionHint => '可选的书单说明';

  @override
  String get createCollection => '创建书单';

  @override
  String get saveCollection => '保存书单';

  @override
  String get emptyCollectionsTitle => '创建你的第一个书单';

  @override
  String get emptyCollectionsDescription => '把想放在一起的书分组管理。';

  @override
  String get emptyCollectionTitle => '这个书单还是空的';

  @override
  String get emptyCollectionDescription => '从书库中添加书籍后即可开始阅读。';

  @override
  String get startReading => '开始阅读';

  @override
  String get manageBooks => '管理书籍';

  @override
  String get removeBookFromCollection => '从书单中移除';

  @override
  String get addBookToCollection => '添加到书单';

  @override
  String get libraryEmptyTitle => '你的书库还是空的';

  @override
  String get libraryEmptyDescription =>
      '导入 CBZ、EPUB、PDF、TXT、MOBI/KF8、FB2、MP3、M4A 或 M4B 文件后即可开始阅读或收听。';

  @override
  String get importBooks => '导入书籍';

  @override
  String get importingBooks => '正在导入…';

  @override
  String get searchBooks => '搜索书籍';

  @override
  String get clearSearch => '清除搜索';

  @override
  String get allSources => '全部来源';

  @override
  String get localSource => '本地';

  @override
  String get opdsSource => 'OPDS';

  @override
  String get allFormats => '全部格式';

  @override
  String get allPublications => '全部';

  @override
  String get ebookFormat => '电子书';

  @override
  String get enterFullScreen => '进入全屏';

  @override
  String get exitFullScreen => '退出全屏';

  @override
  String get comicFormat => '漫画';

  @override
  String get epubFormat => 'EPUB';

  @override
  String get textFormat => '文本';

  @override
  String get sortByTitleAscending => '书名：A–Z';

  @override
  String get sortByTitleDescending => '书名：Z–A';

  @override
  String get noMatchingBooks => '没有匹配的书籍';

  @override
  String get noMatchingBooksDescription => '试着调整搜索条件或筛选器。';

  @override
  String get libraryActions => '书库操作';

  @override
  String get openDetails => '打开详情';

  @override
  String get removeFromLibrary => '从书库中移除';

  @override
  String get openReader => '打开阅读器';

  @override
  String lastRead(String value) {
    return '最近阅读：$value';
  }

  @override
  String get notReadYet => '尚未阅读';

  @override
  String get unknownRoute => '该页面不存在。';

  @override
  String get backToLibrary => '返回书库';

  @override
  String get opdsRetryCatalog => '重试加载目录';

  @override
  String get opdsCatalogActions => '目录操作';

  @override
  String get editCatalog => '编辑目录';

  @override
  String get removeCatalog => '移除目录';

  @override
  String get browse => '浏览';

  @override
  String get editOpdsCatalog => '编辑 OPDS 目录';

  @override
  String get catalogName => '目录名称';

  @override
  String get catalogUrl => '目录网址';

  @override
  String get username => '用户名';

  @override
  String get password => '密码';

  @override
  String get validCatalogCredentialsRequired => '请输入有效的网址和完整凭据。';

  @override
  String get removeCatalogTitle => '移除目录？';

  @override
  String removeCatalogDescription(String name) {
    return '要从此设备移除 $name 吗？已下载的出版物会保留在书库中。';
  }

  @override
  String get catalogHasPublications => '请先移除此目录已下载的出版物。';

  @override
  String get cancelDownload => '取消下载';

  @override
  String get downloadToLibrary => '下载到书库或刷新元数据';

  @override
  String publicationAddedToLibrary(String title) {
    return '已将 $title 添加到书库。';
  }

  @override
  String get downloadCancelled => '已取消下载。';

  @override
  String unableToDownloadPublication(String error) {
    return '无法下载出版物：$error';
  }

  @override
  String get readingSettings => '阅读设置';

  @override
  String get closeSettings => '关闭设置';

  @override
  String get previousPage => '上一页';

  @override
  String get nextPage => '下一页';

  @override
  String pageProgress(int current, int total) {
    return '第 $current / $total 页';
  }

  @override
  String get readingMode => '阅读模式';

  @override
  String get textPagedMode => '左右翻页';

  @override
  String get textScrollMode => '连续滚动';

  @override
  String get doublePageSpread => '双页显示';

  @override
  String get doublePageSpreadDescription => '在横向模式下一次显示两页。';

  @override
  String get readerEmptyTitle => '没有可读内容';

  @override
  String get readerEmptyDescription => '此出版物没有可阅读的内容。';

  @override
  String get unableToOpenComic => '无法打开此漫画';

  @override
  String unableToOpenPublication(String error) {
    return '无法打开此出版物。\n$error';
  }

  @override
  String get tableOfContents => '目录';

  @override
  String get closeTableOfContents => '关闭目录';

  @override
  String get previousChapter => '上一章';

  @override
  String get nextChapter => '下一章';

  @override
  String chapterProgress(int current, int total) {
    return '第 $current / $total 章';
  }

  @override
  String unableToLoadChapter(String error) {
    return '无法加载本章。\n$error';
  }

  @override
  String get textSize => '字体大小';

  @override
  String get lineHeight => '行高';

  @override
  String get pageMargins => '页边距';

  @override
  String get readerAppearance => '外观';

  @override
  String get sepia => '护眼色';

  @override
  String get pluginTitle => '内置集成';

  @override
  String get pluginDescription => 'Fbooks 以内置、本地优先的方式提供阅读来源。';

  @override
  String get opdsPluginTitle => 'OPDS 目录';

  @override
  String get opdsPluginDescription => '浏览兼容目录并下载可阅读的出版物。';

  @override
  String get localFilesPluginTitle => '本地文件';

  @override
  String get localFilesPluginDescription => '导入并阅读储存在此设备上的文件。';

  @override
  String get notFoundTitle => '该页面不在你的书库中。';

  @override
  String get notFoundDescription => '返回书库并选择一本书继续阅读。';

  @override
  String notFoundRouteDescription(String routeName) {
    return '“$routeName”不可用。请返回书库并选择一本书继续阅读。';
  }

  @override
  String get enabled => '已启用';

  @override
  String get notAvailable => '不可用';

  @override
  String get pluginsDescription => '管理本地导入和已配置的 OPDS 目录。';

  @override
  String get localFilesDescription =>
      '导入本机的 CBZ、EPUB、PDF、TXT、MOBI/KF8、FB2、MP3、M4A、M4B 文件，或选择 Markdown/HTML 文件夹及入口文档。';

  @override
  String localLibraryBookCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '本地书库有 $count 本书',
      zero: '本地书库暂无书籍',
    );
    return '$_temp0';
  }

  @override
  String get opdsCatalogues => 'OPDS 目录';

  @override
  String get opdsCataloguesDescription => '浏览 OPDS 1 和 OPDS 2 目录，并将可阅读书籍添加到书库。';

  @override
  String get configureCatalogues => '可从书库工具栏配置目录';

  @override
  String get thirdPartyExtensions => '第三方扩展';

  @override
  String get thirdPartyExtensionsDescription => '未安装外部扩展。fBooks 不加载未经审查的阅读器代码。';

  @override
  String get thirdPartyExtensionsDetail => '插件 API 有意不纳入当前本地优先里程碑';

  @override
  String get localPdfRequired => '需要本地 PDF 文件。';

  @override
  String get pdfFileMissing => '导入的 PDF 文件不存在。';

  @override
  String unableToLoadOpdsCatalog(String error) {
    return '无法加载 OPDS 目录。\\n$error';
  }

  @override
  String get noAuthorMetadata => '没有作者元数据';

  @override
  String get usernameOptional => '用户名（可选）';

  @override
  String get passwordOptional => '密码（可选）';

  @override
  String unableToLoadLibrary(String error) {
    return '无法加载书库：$error';
  }

  @override
  String get addLocalPublications => '添加本地出版物';

  @override
  String get connectOpdsCatalog => '连接 OPDS 目录';

  @override
  String get browseOpdsCatalogs => '浏览 OPDS 目录';

  @override
  String get connect => '连接';

  @override
  String get validHttpCatalogUrlRequired => '请输入有效的 HTTP(S) 目录网址。';

  @override
  String get usernameAndPasswordRequired => '请同时输入用户名和密码。';

  @override
  String get noOpdsCatalogs => '尚未连接 OPDS 目录。';

  @override
  String get opdsCatalogs => 'OPDS 目录';

  @override
  String get yourLibrary => '你的书库';

  @override
  String get libraryWelcome => '你的书库将在这里显示。';

  @override
  String get libraryWelcomeDescription => '先导入本地出版物或连接 OPDS 来源。';

  @override
  String get searchLibrary => '搜索书库';

  @override
  String get filterSource => '筛选来源';

  @override
  String get filterFormat => '筛选格式';

  @override
  String get sortPublications => '排序出版物';

  @override
  String get noMatchingPublications => '没有匹配的出版物';

  @override
  String get noMatchingPublicationsDescription => '请尝试其他书名、作者、来源或格式。';

  @override
  String get publicationDetails => '出版物详情';

  @override
  String get collapseCollections => '收起书单';

  @override
  String get expandCollections => '展开书单';

  @override
  String importSummary(int imported, int duplicates, int unsupported) {
    return '已添加 $imported 项，$duplicates 项已在书库中，$unsupported 项不受支持。';
  }

  @override
  String unableToAddPublications(String error) {
    return '无法添加出版物：$error';
  }

  @override
  String get connectOpds => '连接 OPDS';

  @override
  String get resetZoom => '重置缩放';

  @override
  String get readerBackground => '阅读背景';

  @override
  String get readerBackgroundBlack => '黑色';

  @override
  String get readerBackgroundGray => '灰色';

  @override
  String get readerBackgroundSepia => '护眼棕色';

  @override
  String get readerPageGap => '页间距';

  @override
  String get pdfFit => '页面适配';

  @override
  String get pdfFitPage => '适合页面';

  @override
  String get pdfFitWidth => '适合宽度';

  @override
  String get pdfScrollDirection => '滚动方向';

  @override
  String get pdfVerticalScroll => '纵向';

  @override
  String get pdfHorizontalScroll => '横向';

  @override
  String get pdfPageShadow => '页面阴影';

  @override
  String get pdfInvertColors => '反转页面颜色';

  @override
  String get diagnostics => '诊断';

  @override
  String get logLevel => '日志级别';

  @override
  String get logLevelDescription => '选择本地诊断日志的详细程度。';

  @override
  String get logDebug => '调试';

  @override
  String get logInfo => '信息';

  @override
  String get logWarning => '警告';

  @override
  String get logError => '仅错误';

  @override
  String get logDirectory => '日志目录';

  @override
  String get logDirectoryDescription => '点击复制本地诊断日志路径。';

  @override
  String get logUnavailable => '本次会话无法使用本地诊断日志。';

  @override
  String get logDirectoryCopied => '已复制日志目录。';

  @override
  String get doneSelecting => '完成选择';

  @override
  String get selectBooks => '选择书籍';

  @override
  String get selectAll => '全选';

  @override
  String get manageCollections => '管理书单';

  @override
  String get removeSelectedBooks => '移除所选书籍';

  @override
  String get sortBooks => '书籍排序';

  @override
  String get sortTitle => '书名';

  @override
  String get sortAuthor => '作者';

  @override
  String get sortAdded => '添加时间';

  @override
  String get ascending => '升序';

  @override
  String get descending => '降序';

  @override
  String get showList => '列表视图';

  @override
  String get showCards => '卡片视图';

  @override
  String get removeFromCollection => '从此书单移除';

  @override
  String get systemCollection => '系统书单';

  @override
  String get customCollection => '书单';

  @override
  String get makeCollection => '创建书单';

  @override
  String get makeCollectionDescription => '整理想要重读、分享或接下来阅读的书籍。';

  @override
  String get noCollectionBooks => '书单中暂无书籍';

  @override
  String get noCollectionBooksDescription => '从书库添加书籍。';

  @override
  String get deleteCollectionTitle => '删除书单？';

  @override
  String get name => '名称';

  @override
  String get optionalDescription => '描述（可选）';

  @override
  String get create => '创建';

  @override
  String get editBooks => '编辑书籍';

  @override
  String get importBookFirst => '请先将书籍导入书库。';

  @override
  String get removeSelectedTitle => '移除所选书籍？';

  @override
  String get sourceLabel => '来源';

  @override
  String get formatLabel => '格式';

  @override
  String get sortBy => '排序方式';

  @override
  String get filterAndSort => '筛选与排序';

  @override
  String get bookActions => '书籍操作';

  @override
  String get openContinue => '打开／继续阅读';

  @override
  String get details => '详情';

  @override
  String get toggleFavorite => '切换收藏';

  @override
  String get toggleReadLater => '切换稍后阅读';

  @override
  String get toggleFinished => '切换已读状态';

  @override
  String get repairLocalFile => '修复本地文件';

  @override
  String get published => '出版日期';

  @override
  String get readingProgressLabel => '阅读进度';

  @override
  String get lastOpened => '上次打开';

  @override
  String get addedToLibrary => '添加时间';

  @override
  String get tags => '标签';

  @override
  String get noTags => '暂无标签';

  @override
  String get descriptionLabel => '内容简介';

  @override
  String get aboutBook => '书籍信息';

  @override
  String get loading => '加载中…';

  @override
  String get unavailable => '不可用';

  @override
  String get removePublicationTitle => '从书库移除？';

  @override
  String get removeKeepDownload => '移除并保留下载文件';

  @override
  String get removeDeleteDownload => '移除并删除下载文件';

  @override
  String get cbzComic => 'CBZ 漫画';

  @override
  String get comicDirectory => '漫画文件夹';

  @override
  String get epubEbook => 'EPUB 电子书';

  @override
  String get pdfDocument => 'PDF 文档';

  @override
  String get plainText => '纯文本';

  @override
  String get totalPages => '总页数';

  @override
  String get chaptersLabel => '章节数';

  @override
  String get lengthLabel => '篇幅';

  @override
  String get savedReadingPosition => '已保存阅读位置';

  @override
  String get notOpenedYet => '尚未打开';

  @override
  String get neverOpened => '尚未打开';

  @override
  String get singlePage => '单页';

  @override
  String get doublePage => '双页';

  @override
  String get endOfBook => '已到全书最后一页';

  @override
  String estimatedPageProgress(int current, int total) {
    return '第 $current / 约 $total 页';
  }

  @override
  String unableToLoadCollections(String error) {
    return '无法加载书单：$error';
  }

  @override
  String unableToLoadCollection(String error) {
    return '无法加载此书单：$error';
  }

  @override
  String collectionBooksCreated(int count, String date) {
    return '$count 本书 · 创建于 $date';
  }

  @override
  String deleteCollectionDescription(String name) {
    return '将移除“$name”，书籍会保留在书库中。';
  }

  @override
  String selectedBooksRemoval(int count) {
    return '将从书库移除 $count 本书。';
  }

  @override
  String selectedCount(int count) {
    return '已选择 $count 项';
  }

  @override
  String bookAdded(String title) {
    return '已添加“$title”。';
  }

  @override
  String fileRepaired(String title) {
    return '“$title”已使用所选文件。';
  }

  @override
  String unableToRepairFile(String error) {
    return '无法修复本地文件：$error';
  }

  @override
  String removeLocalDescription(String title) {
    return '将从 fBooks、所有书单和已保存的阅读进度中移除“$title”。原始文件会保留在设备上。';
  }

  @override
  String removeDownloadDescription(String title) {
    return '将从 fBooks、所有书单和已保存的阅读进度中移除“$title”。请选择是否保留下载文件。';
  }

  @override
  String publicationRemoved(String title) {
    return '已从书库移除“$title”。';
  }

  @override
  String publicationRemovedFileRetained(String title) {
    return '已移除“$title”，下载文件删除失败。';
  }

  @override
  String unableToRemovePublication(String error) {
    return '无法移除书籍：$error';
  }

  @override
  String pagesCount(int count) {
    return '$count 页';
  }

  @override
  String chaptersCount(int count) {
    return '$count 章';
  }

  @override
  String pageNumber(int page) {
    return '第 $page 页';
  }

  @override
  String chapterNumber(int chapter) {
    return '第 $chapter 章';
  }

  @override
  String resumePageNumber(int page) {
    return '从第 $page 页继续';
  }

  @override
  String resumeChapterNumber(int chapter) {
    return '从第 $chapter 章继续';
  }

  @override
  String pageOfTotal(int current, int total) {
    return '第 $current / $total 页';
  }

  @override
  String chapterOfTotal(int current, int total) {
    return '第 $current / $total 章';
  }

  @override
  String get readLaterCollection => '稍后阅读';

  @override
  String get favoritesCollection => '收藏';

  @override
  String get finishedCollection => '已读完';

  @override
  String get continueReading => '继续阅读';

  @override
  String get unknownAuthor => '未知作者';

  @override
  String get comicLeftToRight => '从左向右';

  @override
  String get comicRightToLeft => '从右向左';

  @override
  String get comicVerticalScroll => '垂直滚动';

  @override
  String get comicDoublePageHorizontalOnly => '仅在横向阅读模式下可用。';

  @override
  String get comicArchiveFileNameEncoding => '压缩包文件名编码';

  @override
  String get comicEncodingAutomatic => '自动识别';

  @override
  String get comicEncodingEucKrUnavailable => 'EUC-KR（不可用）';

  @override
  String get comicEncodingCp737Greek => 'CP737（希腊文）';

  @override
  String get showTimeInFullscreen => '全屏时显示时间';

  @override
  String get viewLocalLibrary => '查看本地书籍';

  @override
  String get catalogListLoadFailed => '无法加载已配置的目录。';

  @override
  String get catalogSaveFailed => '无法更新目录，请重试。';

  @override
  String get catalogCredentialsLoadFailed => '无法读取凭据，请重试后编辑。';

  @override
  String get catalogAlreadyExists => '该目录已配置，请编辑已有目录。';

  @override
  String get catalogConnectionSucceeded => '连接成功';

  @override
  String get testCatalogConnection => '测试连接';

  @override
  String currentReadingPosition(String position) {
    return '当前位置 · $position';
  }

  @override
  String get mansouDescription => '连接 Mansou 服务器，将已完成下载的漫画和小说导入书库。';

  @override
  String get mansouAddServer => '添加 Mansou 服务器';

  @override
  String get mansouEditServer => '编辑服务器';

  @override
  String get mansouRemoveServer => '移除服务器';

  @override
  String get mansouServerUrl => '服务器地址';

  @override
  String get mansouApiToken => 'API Token（可选）';

  @override
  String get mansouTokenHelp =>
      '在 Mansou 账号设置中创建 API Token。服务器使用 AUTH_MODE=none 时可留空。';

  @override
  String get mansouNoServers => '尚未配置 Mansou 服务器。';

  @override
  String get mansouDuplicateServer => '该 Mansou 服务器已配置。';

  @override
  String get mansouInvalidServerUrl => '请输入 HTTP(S) 服务器地址，账号、查询参数和片段需留空。';

  @override
  String get mansouServerHasBooks => '移除服务器前，请先从书库移除从该服务器导入的书籍。';

  @override
  String get mansouAuthenticationFailed => '认证失败，请检查 API Token 及其有效期。';

  @override
  String get mansouRequestFailed => 'Mansou 请求失败，请检查连接和服务器版本后重试。';

  @override
  String get mansouCompletedDownloads => '已完成下载';

  @override
  String get mansouNoDownloads => '暂无已完成下载。请在 Mansou 中完成漫画或小说下载后刷新。';

  @override
  String get mansouViewBook => '查看已导入书籍';

  @override
  String mansouImportFormat(String format) {
    return '导入 $format';
  }

  @override
  String get mansouServersLoadFailed => '无法加载 Mansou 服务器，点击重试。';

  @override
  String get readerHorizontalScroll => '左右滚动';

  @override
  String get readerVerticalScroll => '上下滚动';

  @override
  String get readerPaperCurl => '纸张翻页';

  @override
  String get readerReadingDirection => '阅读方向';

  @override
  String get sourcesTitle => '书源';

  @override
  String get sourceName => '名称';

  @override
  String get addSource => '添加书源';

  @override
  String get searchTitle => '搜索';

  @override
  String get searchHistory => '搜索历史';

  @override
  String get clearSearchHistory => '清除搜索历史';

  @override
  String get searchHistoryLoadFailed => '无法加载搜索历史，请重试。';

  @override
  String get searchHistorySaveFailed => '无法更新搜索历史，请重试。';

  @override
  String get searchScope => '搜索范围';

  @override
  String get searchAllSources => '书库与全部书源';

  @override
  String get searchPrompt => '搜索书名或作者';

  @override
  String get searchSubmit => '搜索';

  @override
  String get searchStop => '停止';

  @override
  String get searchMore => '加载更多';

  @override
  String get sourceBrowseOnly => '仅支持浏览目录';

  @override
  String get sourceSearchFailed => '此书源请求失败，可以重试';

  @override
  String get sourceNoResults => '没有找到相关作品';

  @override
  String get sourceAddHelp => '添加书目、书库服务器或网络文件夹';

  @override
  String get sourceLocal => '本机文件';

  @override
  String get sourceManage => '管理书源';

  @override
  String get remoteComicUnavailable => '暂时无法在线阅读此漫画。请检查连接或下载到本机。';

  @override
  String get onlineRead => '在线阅读';

  @override
  String get addToLibrary => '加入书库';

  @override
  String get downloadToDevice => '下载到本机';

  @override
  String get serverDownload => '服务器下载';

  @override
  String get sourceDownloads => '下载任务';

  @override
  String get sourceChapters => '章节';

  @override
  String get sourceOnlineAvailable => '在线可读';

  @override
  String get sourceDownloaded => '已下载';

  @override
  String get sourceNotDownloaded => '尚未下载';

  @override
  String get sourceChoose => '选择书源';

  @override
  String get sourceAllTypes => '全部';

  @override
  String get sourceComics => '漫画';

  @override
  String get sourceBooks => '书籍';

  @override
  String get sourceRemoveFailed => '移除失败，已有书库作品引用此书源或配置暂不可用';

  @override
  String get sourceConnectionTest => '测试连接';

  @override
  String get sourceCancelSearch => '搜索已停止，已返回结果仍可查看';

  @override
  String get sourcePending => '正在搜索…';

  @override
  String get sourceSearchDone => '搜索完成';

  @override
  String get sourceOpenLibrary => '查看书库作品';

  @override
  String get searchSources => '搜索书源';

  @override
  String get serverTaskQueued => '等待服务器处理';

  @override
  String get serverTaskRunning => '服务器正在下载';

  @override
  String get serverTaskPaused => '服务器下载已暂停';

  @override
  String get serverTaskCompleted => '服务器下载完成';

  @override
  String get serverTaskFailed => '服务器下载失败';

  @override
  String get serverTaskCancelled => '服务器下载已取消';

  @override
  String get serverTaskPause => '暂停服务器下载';

  @override
  String get serverTaskResume => '继续服务器下载';

  @override
  String get serverTaskCancel => '取消服务器下载';

  @override
  String get readingPositionSaveFailed => '保存阅读位置失败，请重试';

  @override
  String get mansouSaveFailed => 'Mansou 服务器保存失败，请重试。';

  @override
  String get credentialStorageUnavailable => '系统凭据存储访问失败，请重试。';

  @override
  String get readingPositionUnavailable => '原阅读位置无法恢复，已显示本章开头。继续阅读后将保存新位置。';

  @override
  String get comicReadingPositionUnavailable =>
      '原阅读页面无法唯一找回，已显示开头。继续阅读后将保存新位置。';

  @override
  String get searchInBook => '书内搜索';

  @override
  String bookSearchCount(int count) {
    return '$count 个结果';
  }

  @override
  String bookSearchLimited(int count) {
    return '已显示前 $count 个结果，请缩小搜索范围。';
  }

  @override
  String get bookSearchFailed => '搜索失败，点击重试';

  @override
  String get bookSearchStopped => '搜索已停止';

  @override
  String get bookSearchNoResults => '未找到匹配内容';

  @override
  String get bookmarks => '书签';

  @override
  String get addBookmark => '添加书签';

  @override
  String get renameBookmark => '重命名书签';

  @override
  String get bookmarkName => '书签名称';

  @override
  String get bookmarkNameRequired => '请输入书签名称';

  @override
  String get noBookmarks => '暂无书签';

  @override
  String get bookmarksLoadFailed => '书签加载失败，点击重试';

  @override
  String get bookmarkWriteFailed => '书签保存失败，请重试';

  @override
  String get bookmarkPositionUnavailable => '请等待当前阅读位置加载完成';

  @override
  String get footnote => '脚注';

  @override
  String get showFootnoteInText => '在正文中查看';

  @override
  String get returnToReference => '返回引用位置';

  @override
  String get openFootnoteTarget => '打开链接';

  @override
  String get readingLinkUnavailable => '无法定位此链接，已保留当前阅读位置。';

  @override
  String get annotations => '批注';

  @override
  String get lookupSelection => '查词';

  @override
  String get dictionaryNoResult => '未找到释义，请检查系统中已安装的词典。';

  @override
  String get dictionaryUnavailable => '系统词典暂时不可用。';

  @override
  String get dictionaryShortSelection => '请选择不超过 64 个字符的单词或短语。';

  @override
  String get highlightSelection => '高亮';

  @override
  String get addNote => '添加笔记';

  @override
  String get annotationNote => '笔记';

  @override
  String get noAnnotations => '暂无批注';

  @override
  String get annotationsLoadFailed => '批注加载失败，点击重试';

  @override
  String get annotationWriteFailed => '批注保存失败，请重试';

  @override
  String get pairedNavigationEnable => '联动阅读位置';

  @override
  String get pairedNavigationDisable => '停止位置联动';

  @override
  String get pairedNavigationFailed => '无法跟随另一本书，请重新开启联动重试。';

  @override
  String get pdfSelectText => '选择文本';

  @override
  String get pdfFinishSelection => '结束选文';

  @override
  String get epubSelectText => '请先在正文中选中要批注的文字。';

  @override
  String get epubHighlightsUnavailable => '部分高亮无法在原版中显示，仍可在批注列表中查看和编辑。';

  @override
  String get selectionPositionUnavailable => '当前选文无法映射到稳定文本范围。';

  @override
  String get highlightYellow => '黄色';

  @override
  String get highlightGreen => '绿色';

  @override
  String get highlightBlue => '蓝色';

  @override
  String get highlightPink => '粉色';

  @override
  String get readingActions => '阅读操作';

  @override
  String get exportAnnotations => '导出当前筛选批注';

  @override
  String get annotationsExported => '批注已导出';

  @override
  String get annotationExportFailed => '批注导出失败，请重试';

  @override
  String get allAnnotationColors => '全部颜色';

  @override
  String get notesOnly => '仅有笔记';

  @override
  String get noMatchingAnnotations => '没有符合筛选条件的批注';

  @override
  String get readerFont => '正文字体';

  @override
  String get readerFallbackFont => '缺字后备字体';

  @override
  String get readerFontSystem => '系统默认';

  @override
  String get readerFontSerif => '衬线字体';

  @override
  String get readerFontMono => '等宽字体';

  @override
  String get readerFontImport => '导入 TTF / OTF';

  @override
  String get readerFontImportFailed =>
      '字体导入失败，请选择 40 MiB 以内的有效 TTF 或 OTF 文件后重试。';

  @override
  String get readerFontsRetry => '字体加载失败，点击重试';

  @override
  String get readerFontUnavailable => '不可用';

  @override
  String get readerFontFallbackNotice => '所选字体不可用，当前使用系统后备字体。';

  @override
  String get readerPreferencesRetry => '阅读设置加载失败，点击重试';

  @override
  String get readerBookOnly => '仅为本书设置';

  @override
  String get readerBookOverrideHint => '本书使用独立设置，关闭后恢复当前全局默认值。';

  @override
  String get readerGlobalHint => '修改将保存为所有继承书籍的全局默认值。';

  @override
  String get readerParagraphSpacing => '段距';

  @override
  String get readerFirstLineIndent => '首行缩进（字）';

  @override
  String get readerLetterSpacing => '字距';

  @override
  String get readerTopMargin => '上边距';

  @override
  String get readerBottomMargin => '下边距';

  @override
  String get readerAlignment => '对齐方式';

  @override
  String get readerAlignStart => '起始对齐';

  @override
  String get readerAlignJustify => '两端对齐';

  @override
  String get readerAlignCenter => '居中';

  @override
  String get readerAlignDefault => '默认';

  @override
  String get readerFontDefault => '出版物 / 系统默认';

  @override
  String get dataManagement => '数据管理';

  @override
  String get remoteBackup => 'WebDAV 加密备份';

  @override
  String get remoteBackupUpload => '加密并上传';

  @override
  String get remoteBackupPreview => '下载并预览';

  @override
  String get remoteBackupInfo =>
      '仅手动上传。包含笔记、摘录、搜索历史、来源路径、封面和字体，不含书籍原件。加密后上限 32 MiB。';

  @override
  String get remoteBackupSecret => '编号对服务器可见。请另存编号和独立口令，口令遗失后无法恢复。';

  @override
  String get remoteBackupId => '备份编号';

  @override
  String get remoteBackupRoot => '独立 HTTPS 备份目录';

  @override
  String get remoteBackupPassword => 'WebDAV 密码';

  @override
  String get remoteBackupPassphrase => '备份口令（至少 12 个字符）';

  @override
  String get remoteBackupRepeat => '再次输入备份口令';

  @override
  String get remoteBackupMismatch => '两次输入的备份口令不一致。';

  @override
  String get remoteBackupInput =>
      '请填全信息。编号限 1 至 48 个英文字母、数字、短横线或下划线。上传请使用至少 12 个字符的独立口令。';

  @override
  String get remoteBackupDirectory => '请使用独立的 HTTPS 目录，不能与文件来源或进度目录重叠。';

  @override
  String get remoteBackupExists => '编号已存在，未覆盖。请更换编号。';

  @override
  String get remoteBackupMissing => '找不到备份，请核对目录和编号。';

  @override
  String get remoteBackupLimit => '备份超过 32 MiB 或服务器的大小限制。';

  @override
  String get remoteBackupInvalid => '口令不正确或备份损坏，未恢复。';

  @override
  String get remoteBackupFailed => '操作未完成，请检查网络、目录权限和本机存储。';

  @override
  String get remoteBackupPending => '无法确认上传结果。请按此编号下载预览，勿重复上传。';

  @override
  String get remoteBackupVerified => '已上传并回读校验。请保存备份编号';

  @override
  String get remoteBackupSending => '正在加密、上传并校验…';

  @override
  String get remoteBackupReceiving => '正在下载、解密并校验…';

  @override
  String get backupRestore => '备份与恢复';

  @override
  String get backupExportTitle => '导出备份';

  @override
  String get backupRestoreTitle => '从备份恢复';

  @override
  String get backupContents => '包含书库、进度、集合、书签、批注、阅读统计、设置与字体。';

  @override
  String get backupIncludeBooks => '打包可用的本地书籍文件';

  @override
  String get backupMergePolicy => '恢复采用合并，冲突记录保留本机数据。安全存储的账号凭据需重新填写。';

  @override
  String get backupExport => '导出到文件夹或系统分享';

  @override
  String get backupChoose => '选择备份并校验';

  @override
  String get backupApply => '合并恢复';

  @override
  String get backupCreating => '正在生成备份…';

  @override
  String get backupChecking => '正在校验备份…';

  @override
  String get backupRestoring => '正在恢复…';

  @override
  String get backupSaved => '备份已保存到所选文件夹。';

  @override
  String get backupShared => '备份已交给系统分享。';

  @override
  String get backupSettingsPending => '书库已保留，部分设置恢复待重试。';

  @override
  String get backupRecoveryDone => '待完成的恢复已处理。';

  @override
  String get backupRelinkHint => '未打包或不可用的书籍保留来源提示，可从书库的修复入口重新选择文件。';

  @override
  String backupFailed(String error) {
    return '备份操作失败，$error';
  }

  @override
  String backupRestored(int added, int kept) {
    return '新增 $added 本书，保留本机 $kept 本书。';
  }

  @override
  String backupPreview(
    int books,
    int bookmarks,
    int notes,
    int files,
    int missing,
  ) {
    return '$books 本书 · $bookmarks 个书签 · $notes 条批注\n$files 个打包文件 · $missing 个未打包或不可用的文件';
  }

  @override
  String get readerAssistance => '阅读辅助与按键';

  @override
  String get readerAutoScroll => '自动滚动';

  @override
  String get readerAutoScrollHint =>
      '适用于连续滚动模式。手动操作、打开面板或进入后台后暂停，恢复需重新启动。漫画到当前章末暂停。';

  @override
  String get readerRuler => '阅读尺';

  @override
  String get readerFocusBand => '焦点阅读带';

  @override
  String get readerStartScroll => '开始自动滚动';

  @override
  String get readerPauseScroll => '暂停自动滚动';

  @override
  String get readerAutoScrollFailed => '滚动失败，请重新启动。';

  @override
  String get readerAssistanceSaveFailed => '辅助设置保存失败，请重试。';

  @override
  String get readerGuidePosition => '阅读带位置';

  @override
  String get readerFocusHeight => '阅读带高度';

  @override
  String get readerInputBindings => '阅读按键';

  @override
  String get readerVolumeKeys => '音量键翻页';

  @override
  String get readerVolumeKeysHint => '音量上键上一页，下键下一页，每次按下翻一页。';

  @override
  String get readerVolumeKeysFailed => '音量键设置失败，请关闭后重新开启以重试。';

  @override
  String get readerInputHint => '点击动作后按下新按键或组合键。文本输入与弹出面板保留自身按键。部分设备按键由系统接管。';

  @override
  String get readerPressShortcut => '按下要绑定的按键或组合键，Esc 取消。';

  @override
  String get readerShortcutConflict => '该按键已用于其他阅读动作，请选择其他按键。';

  @override
  String get readerShortcutDisabled => '已禁用';

  @override
  String get readerDisableShortcut => '禁用此按键';

  @override
  String get readerResetShortcuts => '恢复默认阅读按键';

  @override
  String get readingStatistics => '阅读统计';

  @override
  String get readingTimerPreparing => '等待正文';

  @override
  String get readingTimerCounting => '计时中';

  @override
  String get readingTimerIdle => '闲置暂停';

  @override
  String get readingTimerManualPause => '手动暂停';

  @override
  String get readingTimerWaiting => '等待阅读操作';

  @override
  String get readingTimerPause => '暂停计时';

  @override
  String get readingTimerResume => '继续计时';

  @override
  String get readingStatsSavePending => '统计待保存';

  @override
  String get readingStatsOperationFailed => '统计操作失败，请重试。';

  @override
  String get readingStatsRules => '统计规则';

  @override
  String get readingStatsPolicy =>
      '切到后台或打开面板时，计时暂停。再次操作正文后自动恢复。手动暂停后，请点「继续计时」。\n\n每页读满 3 秒计 1 页次，重读另计。文字页数随排版变化。';

  @override
  String get readingIdleTimeout => '闲置多久后暂停计时';

  @override
  String readingIdleSummary(int minutes) {
    return '闲置 $minutes 分钟后暂停';
  }

  @override
  String readingIdleMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get readingCurrentSession => '本次阅读';

  @override
  String get readingStatsHistory => '阅读历史';

  @override
  String get readingTimerSettings => '计时设置';

  @override
  String readingStatsTotals(String duration, int pages) {
    return '累计 $duration  ·  $pages 页次';
  }

  @override
  String readingEstimatedRemaining(String duration) {
    return '约剩 $duration';
  }

  @override
  String get readingEstimateUnavailable => '读满 3 页后估算剩余时间';

  @override
  String get readingStatsEmpty => '暂无历史记录';

  @override
  String get readingStatsClear => '清除全部统计';

  @override
  String get readingStatsClearConfirm => '清除所有书籍的阅读统计与历史，正在阅读的会话从零重新累计。';

  @override
  String get readingStatsUnavailable => '统计不可用，点此重试';

  @override
  String get parallelReading => '双书阅读';

  @override
  String get openCompanionBook => '并排打开另一本书';

  @override
  String get closeActiveBook => '关闭当前书籍';

  @override
  String get noCompanionBooks => '没有其他可阅读的书籍';

  @override
  String get sharedImportRetained => '分享文件已保留在待导入队列，可重试或下次打开应用时继续。';

  @override
  String get urlImportTitle => '从链接导入';

  @override
  String get urlImportAddress => '书籍或文章链接';

  @override
  String get urlImportInvalid => '请输入 HTTP 或 HTTPS 链接。';

  @override
  String get urlImportDownloading => '正在下载…';

  @override
  String get urlImportWebDocument => 'Markdown 链接需要配套资源，请通过文档文件夹导入。';

  @override
  String get readerFormulaUnavailable => '公式暂不支持';

  @override
  String get readerDirection => '阅读方向';

  @override
  String get readerDirectionAutomatic => '书内声明 / 全局默认';

  @override
  String get readerDirectionLtr => '从左向右';

  @override
  String get readerDirectionRtl => '从右向左';

  @override
  String get previewVerticalLayout => '预览竖排';

  @override
  String get verticalSelectEnd => '点选终点';

  @override
  String get verticalGoToText => '回正文';

  @override
  String get previewFixedLayout => '预览布局';

  @override
  String get readerFixedLayoutNotice => '本章声明固定版式。当前按可重排版式显示，图文位置可能改变。';

  @override
  String get epubZoomToSelect => '相邻文字太近，请放大后再点选。';

  @override
  String get epubPageLayout => 'EPUB 页面布局';

  @override
  String get epubReflow => '可重排';

  @override
  String get epubAutoLayout => '自动（已核对的固定页）';

  @override
  String get epubPreferFixed => '优先固定版式';

  @override
  String get plainTextVertical => 'TXT、MOBI、FB2 纯文字章节竖排';

  @override
  String get epubEngine => 'EPUB / KF8 打开方式';

  @override
  String get epubFlutter => '标准阅读';

  @override
  String get epubAutoEngine => '自动选择';

  @override
  String get epubOriginalResume => '关闭时接续到可核对的原文位置。';

  @override
  String get epubOriginalPosition => '原版按章显示，关闭后返回原阅读位置。';

  @override
  String get epubOpenChapter => '在标准阅读中打开本章';

  @override
  String get epubOriginal => '原版阅读';

  @override
  String get epubStandard => '返回标准阅读';

  @override
  String get epubOriginalFailed => '无法载入本章原版内容，已保留原阅读位置。';

  @override
  String get epubWritingMode => 'EPUB 排版';

  @override
  String get epubFollowAuthor => '跟随作者';

  @override
  String get epubHorizontal => '强制横排';

  @override
  String get epubVertical => '强制竖排';

  @override
  String get epubVerticalUnavailable => '本章内容暂不支持竖排，已按横排显示。';

  @override
  String get readerVerticalLayoutNotice => '本章声明竖排，当前按横排显示。';

  @override
  String get readerFixedAndVerticalLayoutNotice =>
      '本章声明固定版式和竖排。当前按可重排横排显示，图文位置与列序可能改变。';

  @override
  String get audioPlaying => '正在播放';

  @override
  String get audioPaused => '已暂停';

  @override
  String get audioCompleted => '播放结束';

  @override
  String get audioFailedStatus => '播放失败';

  @override
  String get epubImages => '本章图片';

  @override
  String get epubBookColors => '原书配色';

  @override
  String get epubMedia => '本章音视频';

  @override
  String get epubMediaEmpty => '本章没有音视频。';

  @override
  String get epubMediaUnavailable => '资源缺失或当前设备无法播放，可关闭后继续阅读。';

  @override
  String get epubAudio => '音频';

  @override
  String get epubVideo => '视频';

  @override
  String get audioPlay => '播放';

  @override
  String get audioPause => '暂停';

  @override
  String get mediaMute => '静音';

  @override
  String get mediaUnmute => '取消静音';

  @override
  String get audioStop => '结束播放';

  @override
  String get audioPreviousTrack => '上一音轨';

  @override
  String get audioNextTrack => '下一音轨';

  @override
  String get audioTitle => '有声书';

  @override
  String get audioImport => '导入音频文件';

  @override
  String get audioPairingHint =>
      '为本书导入 MP3、M4A 或 M4B 音轨，音频与正文分别续播续读。音轨缺失时可重新导入源文件修复。';

  @override
  String get audioEmpty => '本书尚未配对音频。';

  @override
  String get audioFailed => '音频操作失败，请重试播放或重新导入源文件。';

  @override
  String get audioRestart => '从头播放';

  @override
  String get audioStartOnly => '仅从头播放';

  @override
  String get audioStartOnlyHint => '此文件无法跳转或在重新打开后续播，将从头播放；已有进度不会倒退。';

  @override
  String get speechSystem => '系统';

  @override
  String get speechEnable => '本次启用';

  @override
  String get speechOffline => '切回系统离线朗读';

  @override
  String get speechEdgeName => 'Edge';

  @override
  String get speechEdge => 'Edge 线上朗读（实验性）';

  @override
  String get speechEdgeConfirm => '启用 Edge 线上朗读（实验性）？';

  @override
  String get speechEdgePrivacy =>
      '仅限非商业使用。启用后将联网获取语音。播放时会把队列中当前朗读的正文逐段发送给 Microsoft，试听只发送固定示例。切回系统或重启应用后恢复离线朗读。';

  @override
  String get speechEdgeError => '线上朗读失败。请检查网络和书籍文件，或切回离线朗读后继续。';

  @override
  String get speechMimo => 'MiMo';

  @override
  String get speechMimoConfirm => '启用小米 MiMo 朗读？';

  @override
  String get speechMimoPrivacy =>
      '播放时会把队列中当前朗读的正文逐段发送给小米 MiMo，试听只发送固定示例。试听和朗读都可能产生费用。密钥保存在本机安全存储中。重启应用后恢复系统离线朗读。';

  @override
  String get speechMimoKey => 'MiMo API 密钥';

  @override
  String get speechMimoKeyInvalid => '请检查 MiMo API 密钥是否含空格或无效字符。';

  @override
  String get speechMimoKeySaved => '已保存 MiMo API 密钥';

  @override
  String get speechMimoKeyDelete => '删除本机保存的 MiMo API 密钥？';

  @override
  String get speechMimoKeyChange => '更改或删除密钥会暂停 MiMo 朗读并切回系统。';

  @override
  String get speechMimoError => 'MiMo 朗读失败。请检查密钥、余额和网络后重试，或切回系统离线朗读。';

  @override
  String get speechTitle => '朗读';

  @override
  String get speechPause => '暂停朗读';

  @override
  String get speechPlay => '继续朗读';

  @override
  String get speechStop => '结束播放并清空队列';

  @override
  String get speechPlaying => '正在朗读';

  @override
  String get speechPaused => '朗读已暂停';

  @override
  String get speechCompleted => '朗读已结束';

  @override
  String get speechFailed => '朗读失败';

  @override
  String get speechFromHere => '从当前位置朗读';

  @override
  String get speechAddQueue => '加入朗读队列';

  @override
  String get speechErrorHint => '请检查已安装的离线语音和书籍文件后重试。';

  @override
  String get speechPrevious => '上一段';

  @override
  String get speechNext => '下一段';

  @override
  String get speechFollow => '跟随朗读段落';

  @override
  String get speechRate => '语速';

  @override
  String get voicePicker => '选择音色';

  @override
  String get voiceLanguages => '语言与地区';

  @override
  String get voiceAllLanguages => '全部语言';

  @override
  String get voiceAll => '全部';

  @override
  String get voiceFemale => '女声';

  @override
  String get voiceMale => '男声';

  @override
  String get voiceSearch => '搜索音色、语言或代码';

  @override
  String get voiceRecent => '最近使用';

  @override
  String get voicePreview => '试听';

  @override
  String get voiceStop => '停止试听';

  @override
  String get voiceEmpty => '没有匹配的音色';

  @override
  String get voiceReset => '清除筛选';

  @override
  String get voicePreviewFailed => '试听失败，请重试';

  @override
  String get voiceUnavailable => '无法加载音色，请重试';

  @override
  String get speechVoice => '离线语音';

  @override
  String get speechSystemVoice => '系统语言语音';

  @override
  String get speechQueue => '播放队列';

  @override
  String get wifiTransferTitle => 'Wi-Fi 传书';

  @override
  String get wifiTransferHelp =>
      '电脑连接同一局域网，在浏览器打开地址并输入连接口令。支持 CBZ、EPUB、PDF、TXT、MOBI、FB2、MP3、M4A 和 M4B，单文件最大 2 GiB。传输未加密，请在可信局域网使用。空闲 10 分钟后自动关闭，上传和导入期间暂停计时。';

  @override
  String get wifiCopyAddress => '复制地址';

  @override
  String get wifiConnectionCode => '连接口令';

  @override
  String get wifiTransferRunning => '已开启接收。手机端请保持 Fbooks 在前台，收到的书籍会自动导入。';

  @override
  String get wifiNoAddress => '未找到局域网 IPv4 地址，请连接 Wi-Fi 后重试。';

  @override
  String get wifiNetworkAddress => '网络地址';

  @override
  String get wifiQueueHelp => '收到的文件自动导入，失败文件会保留，可在传输任务中重试。';

  @override
  String get wifiTransferError => '传书失败，请检查局域网连接和存储空间后重试。';

  @override
  String get wifiStopTransfer => '停止接收';

  @override
  String get wifiStartTransfer => '开启接收';

  @override
  String wifiPendingFiles(int count) {
    return '$count 个文件待导入';
  }

  @override
  String get mediaOverlayTitle => '书内配音';

  @override
  String get mediaOverlayStart => '播放书内配音';

  @override
  String get mediaOverlayRestart => '从头播放书内配音';

  @override
  String get mediaOverlayFollow => '跟随配音段落';

  @override
  String get mediaOverlayCue => '配音片段';

  @override
  String get audioOpenPlayer => '打开播放器';

  @override
  String get audiobookshelfAddServer => '添加 Audiobookshelf 服务器';

  @override
  String get audiobookshelfApiToken => 'API Token';

  @override
  String get audiobookshelfReportListening => '上报收听历史';

  @override
  String get audiobookshelfReportListeningHelp =>
      '暂停或结束播放时发送收听时间、时长和位置。离线记录会自动补传，可能更新服务器进度。关闭后清除待上传记录。';

  @override
  String get audiobookshelfTokenHelp =>
      '填写 Audiobookshelf 的 API Token，下载权限由服务器账号决定。';

  @override
  String get audiobookshelfLibraries => '有声书书库';

  @override
  String get audiobookshelfSaveFailed => 'Audiobookshelf 服务器保存失败，请重试。';

  @override
  String get audiobookshelfTokenRequired => '请填写 API Token。';

  @override
  String get audiobookshelfDuplicateServer => '该 Audiobookshelf 服务器已配置。';

  @override
  String get metadataEdit => '编辑书籍信息';

  @override
  String get metadataTitle => '书名';

  @override
  String get metadataAuthors => '作者';

  @override
  String get metadataDescription => '简介';

  @override
  String get metadataPublisher => '出版社';

  @override
  String get metadataLanguage => '语言';

  @override
  String get metadataIdentifier => 'ISBN / GTIN';

  @override
  String get metadataSeries => '丛书';

  @override
  String get metadataSeriesNumber => '丛书序号';

  @override
  String get metadataRating => '评分';

  @override
  String get metadataUnrated => '未评分';

  @override
  String get metadataClearRating => '清除评分';

  @override
  String get metadataFollowSource => '恢复来源值';

  @override
  String get metadataOnePerLine => '每行填写一项';

  @override
  String get metadataDateHint => 'YYYY-MM-DD';

  @override
  String get metadataInvalidTitle => '请填写书名。';

  @override
  String get metadataInvalidDate => '请按 YYYY-MM-DD 填写有效日期。';

  @override
  String get metadataSaveFailed => '保存失败，已保留编辑内容，请重试。';

  @override
  String get metadataConflict => '书籍信息已在其他位置修改，请重新打开编辑器载入最新内容。';

  @override
  String get metadataMissing => '此书已不在书库中。';

  @override
  String get sortRating => '评分';

  @override
  String get metadataOverrideHint => '编辑后的字段会保留，不被书源刷新覆盖。点击字段旁的恢复按钮可重新跟随来源。';

  @override
  String get publicationShareFile => '分享书籍文件';

  @override
  String get publicationShareMetadata => '分享书籍信息';

  @override
  String get publicationSaveFile => '导出书籍副本';

  @override
  String get publicationSaveMetadata => '导出书籍信息';

  @override
  String get publicationReveal => '在文件管理器中显示';

  @override
  String get publicationFileMenu => '书籍文件操作';

  @override
  String get publicationFileBusy => '正在准备文件…';

  @override
  String get publicationFileFailed => '文件操作失败，请检查本地文件是否可用后重试。';

  @override
  String get publicationCopySaved => '副本已导出。';

  @override
  String get publicationFileLocation => '本地文件';

  @override
  String get publicationManagedFile => '应用托管文件';

  @override
  String get publicationOriginalFile => '原始本地文件';

  @override
  String get publicationNoLocalFile => '本机暂无文件';

  @override
  String get importFolder => '导入文件夹';

  @override
  String get importImageFolder => '导入图片文件夹';

  @override
  String get imageFolderDescription => '将受支持的图片复制为漫画，保留原文件夹。';

  @override
  String get collectionMembershipLoadFailed => '无法读取书单归属，请重试后再修改。';

  @override
  String get collectionMembershipSaveFailed => '书单更新失败，本次修改未保存。请重试。';

  @override
  String get browseSourceChanged => '书源配置已变更，请重新打开书源继续浏览。';

  @override
  String get browseNoSources => '在来源管理中添加书目、书库服务器或网络文件夹，即可浏览。';

  @override
  String get importLocalFiles => '本地文件';

  @override
  String get mansouManageSources => '管理服务器内部源';

  @override
  String mansouAdministrationScope(String server) {
    return '服务器：$server。修改将影响使用此服务器的所有客户端；搜索范围仅为本机偏好。';
  }

  @override
  String get mansouAllEnabledStates => '全部启用状态';

  @override
  String get mansouSourceEnabled => '已启用';

  @override
  String get mansouSourceDisabled => '已停用';

  @override
  String get mansouFavoriteSources => '收藏';

  @override
  String mansouSourcesSelected(int count) {
    return '已选 $count 项';
  }

  @override
  String get mansouEnableSources => '启用';

  @override
  String get mansouDisableSources => '停用';

  @override
  String mansouSourceChangesFailed(int count) {
    return '$count 项修改失败，重试将保持原操作目标。';
  }

  @override
  String get mansouHealthUnknown => '健康状态未知';

  @override
  String get mansouHealthAvailable => '近期可用';

  @override
  String get mansouHealthUnstable => '偶发异常';

  @override
  String get mansouHealthSuspectedBroken => '疑似失效';

  @override
  String get mansouHealthRestricted => '访问受限';

  @override
  String get mansouSourceLimited => '能力受限';

  @override
  String get mansouQualityObserving => '观察中';

  @override
  String get mansouQualityNormal => '质量正常';

  @override
  String get mansouQualityPreferred => '质量优选';

  @override
  String get mansouQualityDegraded => '质量降级';

  @override
  String get mansouQualityIsolated => '质量冷却中';

  @override
  String get mansouSearchSelectionUnavailable => '部分已选服务器内部源已不可用，请重新检查搜索范围。';

  @override
  String get mansouNoSources => '没有符合条件的内部源';

  @override
  String get collapsePlayback => '收起播放器';

  @override
  String get expandPlayback => '展开播放器';

  @override
  String get transferTasks => '传输任务';

  @override
  String get transferAll => '全部';

  @override
  String get transferDownloads => '下载';

  @override
  String get transferClearFinished => '清除已结束任务';

  @override
  String get transferEmpty => '暂无传输任务';

  @override
  String get transferWaiting => '等待传输';

  @override
  String get transferReceiving => '接收中';

  @override
  String get transferWaitingImport => '等待导入';

  @override
  String get transferCompleted => '已加入书库';

  @override
  String get transferDuplicate => '书库已存在';

  @override
  String get transferFailed => '失败';

  @override
  String get transferCancelled => '已取消';

  @override
  String get transferSkipped => '已跳过';

  @override
  String get transferSkip => '跳过';

  @override
  String get transferFailureHelp => '处理失败，请重试。';

  @override
  String get transferStorageLow => '设备空间不足，请释放空间后重试。';

  @override
  String get transferStorageUnavailable => '暂时无法检查设备可用空间，已暂停接收，请稍后重试。';

  @override
  String get wifiTransferSecurity => '传输未加密，请在可信局域网使用。';

  @override
  String get transferWaitingUpload => '等待浏览器上传';

  @override
  String get transferImportFailureHelp => '原文件已保留，可重试导入；跳过会移除这份待导入文件。';

  @override
  String get transferUploadFailureHelp => '上传未完成，请在原浏览器继续，或跳过这本书。';

  @override
  String get audioSeries => '有声书系列';

  @override
  String get audioStandalone => '独立有声书';

  @override
  String audioBooksCount(int count) {
    return '$count 本书';
  }

  @override
  String audioTracksCount(int count) {
    return '$count 条音轨';
  }

  @override
  String get defaultCovers => '默认封面';

  @override
  String get defaultCoversDescription => '仅用于没有可用封面的书籍，不替换真实封面。';

  @override
  String get bookDefaultCover => '书籍默认封面';

  @override
  String get audiobookDefaultCover => '有声书默认封面';

  @override
  String get coverStyleInk => '水墨';

  @override
  String get coverStyleColor => '彩色';

  @override
  String get coverStyleSaveFailed => '封面选择保存失败，请重试。';

  @override
  String get bookSeries => '系列';

  @override
  String get booksWithoutSeries => '未分系列';

  @override
  String seriesBooksCount(int count) {
    return '$count 本书';
  }

  @override
  String get audioImportOrganization => '整理音频导入';

  @override
  String get audioImportOrganizationHint => '音频文件可以是一本书的多个音轨，请确认归属。';

  @override
  String get audioImportAsBook => '作为一本有声书';

  @override
  String get audioImportToBook => '加入已有有声书';

  @override
  String get audioImportSeparately => '每个文件分别导入';

  @override
  String get audioChooseTargetBook => '选择目标有声书';

  @override
  String get audioImportOrderHint => '已按文件名数字顺序排列，可调整播放顺序。';

  @override
  String get audioMoveUp => '上移';

  @override
  String get audioMoveDown => '下移';

  @override
  String get audioConfirmImport => '确认导入';

  @override
  String get audioOrganizeTracks => '整理音轨';

  @override
  String get audioOrganizationHint => '调整播放顺序，或选择音轨移入其他有声书。整理会停止相关播放并保留位置。';

  @override
  String get audioOrganizationConflict => '书籍或音轨已变化，或目标含相同内容的音轨。请检查后重新整理。';

  @override
  String get audioOrganizationFailed => '整理未完成，请检查文件和书籍状态后重试。';

  @override
  String get audioMoveTracks => '移入其他有声书';

  @override
  String get audioNoTargetBook => '还没有其他已下载的有声书。请先导入目标书籍。';

  @override
  String audioMoveTracksConfirmation(int count, String title) {
    return '将 $count 条音轨移入《$title》？保留音轨文件和播放位置。若原书不再有音轨，将合并阅读历史和书单关系，并移除空书条目；目标书籍的资料保持不变。';
  }

  @override
  String get openSeries => '打开系列';

  @override
  String get selectSeriesBooks => '选择系列内书籍';

  @override
  String get seriesActions => '系列操作';

  @override
  String get groupBooksBySeries => '普通书籍：按系列显示';

  @override
  String get showIndividualBooks => '普通书籍：按单本显示';

  @override
  String get bookGroupingSaveFailed => '书库视图保存失败，请重试。';

  @override
  String get ordinaryBooksLabel => '书籍';

  @override
  String get annotationValid => '有效';

  @override
  String get annotationPending => '待确认';

  @override
  String get annotationUnlocatable => '无法定位';

  @override
  String get annotationPendingDescription => '尚未确认当前内容与原批注一致，原批注已保留。';

  @override
  String get annotationUnlocatableDescription => '内容或位置已变化，原批注已保留。';

  @override
  String get versionReaderSuspended => '此书版本已切换，请关闭并重新打开阅读器。';

  @override
  String get publicationVersions => '版本与更新';

  @override
  String get versionAdd => '添加新版本';

  @override
  String get versionStoragePolicy =>
      '更新期间暂留旧原件，用于批注迁移和失败恢复。检查批注后可完成更新并清理；长期保留旧版是可选项。原始引文和迁移记录始终保留。';

  @override
  String get versionFinishUpdate => '完成更新并清理旧原件';

  @override
  String get versionHistoryEmpty => '尚无版本历史。添加新版本时会先保存当前可取得的原件。';

  @override
  String versionNumber(int number) {
    return '版本 $number';
  }

  @override
  String get versionCurrent => '当前阅读版本';

  @override
  String get versionOriginalMissing => '原件未保留';

  @override
  String get versionKeepOriginal => '长期保留此原件';

  @override
  String get versionUseOriginal => '切换到此版本';

  @override
  String get versionSwitchMessage => '切换前会保存阅读位置并停止本书朗读。各版本进度独立，旧阅读器需要重新打开。';

  @override
  String get versionClearOriginals => '清理旧原件';

  @override
  String versionCleanupMessage(int count, String size) {
    return '将清理 $count 份原件，释放约 $size。请先检查新版批注。原批注、引文和迁移记录会保留，但无法再回看这些版本的全文，也无法完整撤销版本更新。此操作无法撤销。';
  }

  @override
  String get versionOperationFailed => '操作未完成。请关闭本书阅读器、检查原件后重新打开此页面。';

  @override
  String get annotationMigrationChoose => '新建或迁移批注';

  @override
  String get annotationCreateNew => '新建批注';

  @override
  String get annotationMigrationPreview => '确认批注的新位置';

  @override
  String get annotationMigrationExplanation =>
      '这是你选定的新位置。原批注和引文不会被覆盖；确认后使用此目标定位，可在批注菜单撤销。';

  @override
  String get annotationOriginalQuote => '原始引文';

  @override
  String get annotationTargetQuote => '目标引文';

  @override
  String get annotationConfirmMigration => '确认新位置';

  @override
  String get annotationMigrationConfirmed => '已确认新位置，原始引文已保留';

  @override
  String get annotationUndoMigration => '撤销此迁移';

  @override
  String get annDifferencesTitle => '检查并迁移批注';

  @override
  String get annDifferencesExplanation =>
      '唯一且未修改的选文会自动恢复；修改或歧义内容需由你确认。原批注和引文始终保留。';

  @override
  String annDifferencesProgress(int completed, int total) {
    return '正在检查批注：$completed / $total';
  }

  @override
  String get annDifferencesSaving => '正在保存已验证的位置…';

  @override
  String annDifferencesSummary(
    int restored,
    int valid,
    int pending,
    int missing,
  ) {
    return '已恢复：$restored · 已有效：$valid · 待确认：$pending · 无法定位：$missing';
  }

  @override
  String get annDifferencesCancelled => '已取消检查，未保存迁移。';

  @override
  String get annDifferencesRestored => '已自动恢复';

  @override
  String get annDifferencesUndo => '撤销本批自动迁移';

  @override
  String get annDifferencesUndone => '已撤销本批迁移，原批注和迁移历史仍保留。';

  @override
  String get annDifferencesOpenReader => '打开最新版，选择新的批注位置';

  @override
  String get annDifferencesManualHelp =>
      '在正文中选择新位置，点“高亮”或“添加笔记”，再选择原批注，核对新旧引文后确认。';

  @override
  String get annDifferencesCurrentContext => '当前版本对照内容';

  @override
  String get annDifferencesSourceQuote => '来源版本中的引文';

  @override
  String get annDifferencesTruncated => '此处仅展示部分内容，可打开最新版查看全文。';

  @override
  String get annDifferencesChapterAmbiguous => '无法唯一确定对应的章节或页面。';

  @override
  String get annDifferencesChanged => '选文已修改、删除，或存在多个可能的位置。';

  @override
  String get annDifferencesBudget => '此段内容需要人工检查后确认位置。';

  @override
  String get annDifferencesOrder => '选文跨章节或页面的顺序已改变，请重新选择范围确认。';

  @override
  String get annDifferencesNone => '没有需要迁移的批注。';

  @override
  String get annDifferencesPreviousDecision => '此版本已有确认或撤销记录。请明确选择新位置后再确认更改。';

  @override
  String get epubCfiTitle => 'CFI 定位';

  @override
  String get epubCfiInput => '粘贴 EPUB CFI';

  @override
  String get epubCfiValidate => '验证并预览';

  @override
  String get epubCfiJump => '跳转到此处';

  @override
  String get epubCfiHint => '请核对预览正文与目标书籍版本，确认后再跳转。';

  @override
  String get epubCfiFailure => '无法在当前书籍中可靠转换此位置。';

  @override
  String get kavitaAddServer => '添加 Kavita 服务器';

  @override
  String get kavitaApiToken => 'Auth Key';

  @override
  String get kavitaTokenHelp => '填写 Kavita 用户设置中的 Auth Key。';

  @override
  String get kavitaLibraries => '书库';

  @override
  String get kavitaSaveFailed => '无法保存 Kavita 服务器。';

  @override
  String get kavitaTokenRequired => '请填写 Auth Key。';

  @override
  String get kavitaDuplicateServer => '此 Kavita 服务器已存在。';

  @override
  String get kavitaDiscoveryOnly => '选择章节中的原始文件，可下载到本地阅读。';

  @override
  String get kavitaAuthenticationFailed => '认证失败，请检查 Auth Key 和书库权限后重试。';

  @override
  String get kavitaSearchPrompt => '搜索作品名称';

  @override
  String get kavitaOriginalChanged => '服务器原件已变化，已保留现有阅读记录。请通过明确的版本更新流程处理。';

  @override
  String get kavitaDownloadAndRead => '下载并阅读';

  @override
  String get kavitaDownloadDenied => '当前账号无权下载此文件，请检查服务器的下载权限。';

  @override
  String kavitaPageStream(int count, String page) {
    return '在线页数：$count · 服务器位置：$page';
  }

  @override
  String get absEbookDownload => '下载配套电子书';

  @override
  String get absEbookOpen => '打开配套电子书';

  @override
  String get absEbookAudio => '打开有声书';

  @override
  String get absEbookRepair => '本地文件缺失，重新下载配套电子书';

  @override
  String get absEbookAbsent => '此条目没有配套电子书。';

  @override
  String get absEbookUnsupported => '无法导入此电子书，请检查文件格式和完整性。';

  @override
  String get absEbookDenied => '请检查账号及下载权限。';

  @override
  String get absEbookFailed => '下载失败，请检查连接和来源后重试。';

  @override
  String get absSyncTitle => '同步播放进度';

  @override
  String get absSyncHelp => '预览只读取位置。确认后会从服务器重新读取整本音频以核对内容，不额外保存副本。建议使用无线局域网。';

  @override
  String get absSyncPlaying => '请先结束本书播放，再预览进度。';

  @override
  String get absSyncUnsupported => '请确认已下载整本书，且两端音轨内容、顺序与时长相符。';

  @override
  String get absSyncChoose => '两端位置不同，请选择要保留的位置。';

  @override
  String get absSyncEmpty => '尚无播放进度。';

  @override
  String get absSyncFinished => '已听完';

  @override
  String get absSyncVerify => '同步前将重新读取整本音频。';

  @override
  String get kavitaSyncTitle => '同步阅读进度';

  @override
  String get kavitaSyncVerify => '预览进度';

  @override
  String get kavitaSyncHelp => '比较两端位置后选择同步方向，不会自动同步。核验会临时下载原件（最多 256 MiB）。';

  @override
  String get kavitaSyncRace => '确认期间其他客户端仍可能改变服务器位置。';

  @override
  String get kavitaSyncLocal => '本机';

  @override
  String get kavitaSyncRemote => '服务器';

  @override
  String get kavitaSyncNoLocal => '尚无已保存位置';

  @override
  String get kavitaSyncUnread => '未读';

  @override
  String get kavitaSyncComplete => '已读完';

  @override
  String get kavitaSyncUpload => '上传本机位置';

  @override
  String get kavitaSyncAdopt => '采用服务器位置';

  @override
  String get kavitaSyncUploadConfirm => '将服务器位置替换为上方显示的本机位置？这可能影响其他客户端。';

  @override
  String get kavitaSyncAdoptConfirm => '将本机已保存位置替换为上方显示的服务器位置？';

  @override
  String get kavitaSyncFirst => '首次同步，请选择保留哪端位置。';

  @override
  String get kavitaSyncSame => '两端位置一致。';

  @override
  String get kavitaSyncLocalChanged => '上次同步后仅本机位置变化。';

  @override
  String get kavitaSyncRemoteChanged => '上次同步后仅服务器位置变化。';

  @override
  String get kavitaSyncConflict => '两端位置均已变化，请选择保留哪端。';

  @override
  String get kavitaSyncPending => '上次上传结果尚未确认。请重新预览后选择方向，不会自动重试。';

  @override
  String get kavitaSyncSuccess => '进度同步成功。';

  @override
  String get kavitaSyncChanged => '来源、原件或进度已变化，请重新预览后确认。';

  @override
  String get kavitaSyncUnsupported =>
      '此原件无法可靠映射。当前仅支持经核验的单原件 CBZ 和 PDF 章节；EPUB 位置保留在本机。';

  @override
  String get kavitaSyncFailure => '未能核实结果，已保存的本机进度仍保留。恢复连接后请重新预览，上传不会自动重试。';

  @override
  String get kavitaSyncBefore => '上次确认前的位置';

  @override
  String kavitaSyncPage(int page, int total) {
    return '第 $page 页，共 $total 页';
  }

  @override
  String get kavitaSyncUnbound => '此在线位置缺少可核验的原件基线。上传前请先下载原件，或确认采用服务器位置。';

  @override
  String get mansouMaintenance => '安装与订阅';

  @override
  String get mansouInstalled => '已安装源';

  @override
  String get mansouAvailable => '可安装漫画源';

  @override
  String get mansouSubscriptions => '订阅';

  @override
  String get mansouImportRules => '导入小说规则 JSON';

  @override
  String get mansouInstall => '安装';

  @override
  String get mansouInstallVersion => '安装此版本';

  @override
  String get mansouRemoveSources => '删除所选服务器源';

  @override
  String get mansouSelectFiltered => '选择全部筛选结果';

  @override
  String get mansouAddSubscription => '添加订阅';

  @override
  String get mansouEditSubscription => '编辑订阅';

  @override
  String get mansouRemoveSubscription => '删除订阅';

  @override
  String get mansouRefreshSubscription => '刷新此订阅';

  @override
  String get mansouSubscriptionName => '订阅名称';

  @override
  String get mansouSubscriptionUrl => '订阅地址';

  @override
  String get mansouSubscriptionCdn => '脚本 CDN 基地址（可选）';

  @override
  String get mansouSubscriptionEnabled => '启用订阅';

  @override
  String mansouMaintenanceConfirm(String server, String targets) {
    return '服务器：$server\n目标：\n$targets';
  }

  @override
  String get mansouInstallWarning => '插件将在该服务器上运行，请仅安装可信来源。';

  @override
  String get mansouRemoteRemoveWarning =>
      '从该服务器移除书源，会影响其他客户端。本地已导入书籍和阅读位置保留；下载繁忙或内置源会阻止移除。';

  @override
  String get mansouComicSubscriptionRemoveWarning => '移除该索引订阅，服务器已安装的插件保留。';

  @override
  String get mansouNovelSubscriptionRemoveWarning =>
      '删除该服务器订阅及其规则；本地已导入书籍和阅读位置保留。';

  @override
  String get mansouNovelRefreshWarning =>
      '按订阅更新服务器规则，新列表中缺失的规则可能移除；本地已导入书籍仍可使用。';

  @override
  String get mansouMutationUnknown => '尚无法确认结果，请先刷新核对服务器再操作；不会自动重试。';

  @override
  String get mansouOperationComplete => '服务器操作已完成。';

  @override
  String get mansouMaintenanceLoadFailed => '无法读取服务器当前状态，已保留旧列表；修改前请刷新。';

  @override
  String get mansouBuiltinProtected => '内置源无法删除，请改为停用。';

  @override
  String get mansouDownloadBusy => '请先暂停或取消该源的服务器下载，再移除。';

  @override
  String get mansouInvalidOperation => '服务器拒绝了参数或当前书源状态。';

  @override
  String get mansouUnsupportedRule => '服务器暂不支持这些规则。';

  @override
  String get mansouSourceMissing => '该书源或订阅已不存在，请刷新列表。';

  @override
  String mansouImportSummary(int imported, int rejected) {
    return '已导入 $imported 个，拒绝 $rejected 个。';
  }

  @override
  String get mansouRuleBrowser => '下载规则依赖浏览器，暂不支持。';

  @override
  String get mansouRuleMissingDownload => '缺少必要的下载规则。';

  @override
  String get mansouRuleUnsupportedDownload => '下载规则暂不支持。';

  @override
  String get mansouRulesJson => '小说规则 JSON（最多 8 MiB）';

  @override
  String get mansouSubscriptionIssue => '该订阅有索引或规则提示，请核对书源并按需刷新。';

  @override
  String get mansouNoUpdates => '已是该版本';

  @override
  String mansouVersionDetails(String available, String installed) {
    return '可用：$available · 已安装：$installed';
  }

  @override
  String mansouSourceCount(int count) {
    return '$count 个源';
  }

  @override
  String get mansouSourceAccount => '书源账号';

  @override
  String get mansouAccountShared =>
      '这是当前 Mansou 服务器上的共享书源账号，与服务器 API Token 不同；操作会影响其他客户端。本机不保存密码或 Cookie 值，服务器可能保存这些信息，请确认已启用存储加密。';

  @override
  String get mansouSourceLogin => '登录书源';

  @override
  String get mansouSourceLogout => '退出并清除会话';

  @override
  String get mansouSourceLoggedIn => '已登录此书源';

  @override
  String get mansouSourceLoggedOut => '未登录此书源';

  @override
  String get mansouLoginMethod => '登录方式';

  @override
  String get mansouPasswordLogin => '账号密码';

  @override
  String get mansouCookieLogin => 'Cookie 登录';

  @override
  String get mansouLoginUnsupported => '此书源未提供可用的登录方式。';

  @override
  String get mansouWebviewUnsupported => '此书源的网页交互登录尚不受支持。';

  @override
  String get mansouAccountFieldRequired => '请填写此项。';

  @override
  String get mansouSourceLoginFailed => '书源登录失败，请检查输入或书源服务状态。';

  @override
  String get mansouAccountStateUnknown => '无法确认书源账号状态，请刷新后重试。';

  @override
  String mansouAccountQuota(int used, int limit, int remaining) {
    return '今日已用 $used / $limit 次，剩余 $remaining 次';
  }

  @override
  String get mansouSourceCookies => 'Cookie 管理';

  @override
  String get mansouCookieMetadataOnly =>
      '这里只展示 Cookie 名称和域名。清理 Cookie 不会执行书源账号退出。';

  @override
  String get mansouCookieUrl => 'Cookie 对应的网站地址';

  @override
  String get mansouCookieText => 'Cookie 内容';

  @override
  String get mansouNoCookies => '没有已保存的 Cookie。';

  @override
  String get mansouImportCookies => '导入 Cookie';

  @override
  String get mansouClearCookies => '清理 Cookie';

  @override
  String get mansouSourceSettings => '书源设置';

  @override
  String get mansouResetSettings => '恢复书源默认设置';

  @override
  String get mansouRunSetting => '执行';

  @override
  String get mansouNoSettings => '此书源没有可配置项。';

  @override
  String get mansouSettingsInvalid => '设置未通过书源校验，请检查输入。';

  @override
  String get mansouSettingExpired => '确认操作已过期，请重新执行源操作。';

  @override
  String get mansouAccountRequestFailed => '书源账号请求失败。';

  @override
  String get pluginSource => '书源插件';

  @override
  String get pluginImport => '选择插件 JSON 文件';

  @override
  String get pluginDefinition => '插件定义';

  @override
  String get pluginPermissions => '确认插件权限';

  @override
  String get pluginPermissionHelp =>
      '仅安装可信的插件定义。列出的服务器可接收目录请求，Bearer Token 仅发送给连接服务器。不执行脚本，不跟随重定向；更新须为同一插件的更高版本。';

  @override
  String get pluginInvalid => '无法保存插件，请检查定义、网络权限、版本和凭据。';

  @override
  String get pluginAuthFailed => '认证失败，请编辑连接凭据后重试。';

  @override
  String get davAddress => 'HTTPS 目录地址';

  @override
  String get davInvalid => '请填写 HTTPS 目录地址，账号和密码请分开填写。';

  @override
  String get davHelp => '使用账号和密码或应用专用密码。只读访问，需系统信任的证书，不跟随重定向。';

  @override
  String get davUnavailable => '连接失败，请检查目录地址、证书和网络。';

  @override
  String get smbShare => 'SMB 网络共享';

  @override
  String get smbHost => '服务器名称或 IPv4 地址';

  @override
  String get smbShareName => '共享名称';

  @override
  String get smbLegacy => '使用 SMB 2.1 签名';

  @override
  String get smbLegacyHelp => '仅签名，传输内容不加密。请仅在可信网络中使用。';

  @override
  String get smbEncrypted => '默认要求 SMB 3 加密，不会自动降级。';

  @override
  String get smbCredentials => '请检查账号、密码和共享访问权限。';

  @override
  String get smbUnavailable => '无法连接，请检查服务器、共享名、网络和 SMB 模式。';

  @override
  String get smbChanged => '文件或共享已变化，请刷新并核对原件后重试。';

  @override
  String get smbInvalid => '请填写服务器和单个共享名，不要填写路径。';

  @override
  String get smbDuplicate => '此共享已配置，请在来源管理中编辑。';

  @override
  String get smbEmpty => '此处没有目录或支持的文件。';

  @override
  String get smbSpace => '空间不足，无法同时保存下载文件和书库副本。';

  @override
  String get smbImportFailed => '下载或导入失败，请检查文件后重试。';

  @override
  String get smbReady => '已在书库中，可离线阅读';

  @override
  String get smbReenter => '更新共享时请重新输入账号和密码。';
}
