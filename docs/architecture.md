# Fbooks architecture

Fbooks is a local-first reader for comics and ebooks. A local library and an
OPDS catalog are both library sources; neither is treated as a special case by
the reader.

## Dependency direction

```text
presentation -> application -> domain <- data / infrastructure
```

- `domain` contains stable concepts and repository ports. It must not import
  Flutter, Drift, HTTP, file-system, or TTS/AI SDK types.
- `application` coordinates import, download, and format-specific reading
  progress through domain ports. Playback and contextual questions are later
  extensions.
- `data` and `infrastructure` will implement those ports for SQLite, local
  files, OPDS, TTS, and AI providers.
- `features/*/presentation` contains widgets and feature-local state only.

## Product invariants

- Reading progress uses a format-specific `ReadingLocator`; a comic page number
  is never used as an EPUB position.
- The readable asset and the metadata record have independent lifecycles, so
  import and delete workflows can recover from partial failures.
- Future AI answers and TTS will consume extracted content with an originating
  locator, allowing the app to cite and resume at the referenced passage.
- Database schema changes require an explicit migration before the schema
  version changes; an unimplemented migration fails loudly instead of risking
  the user's library data.

## Local diagnostics

- The app records structured local diagnostics in the application-support
  `fbooks/logs` directory. Logs rotate at 10 MB and retain the active file plus
  three historical files.
- Debug builds also write colourized records to the development console. The
  user chooses the minimum level retained locally; the default is `INFO` and
  the available levels are `DEBUG`, `INFO`, `WARNING`, and `ERROR`.
- Diagnostics must never include book content or titles, local absolute paths,
  OPDS credentials, authorization headers, or complete remote URLs. Prefer
  format, operation outcome, counts, and HTTP status over user data.
- Logs are local support artifacts only. Sending them off-device needs an
  explicit product, privacy, and consent decision.

## Reflowable reading

TXT, EPUB and future reflowable formats should converge on the bounded
[flow reading core](flow-reading-core.md). Format adapters own parsing,
sanitization and format-specific locator mapping; the shared Flutter renderer
only consumes the controlled flow-document model. Page-based formats such as
comics and PDF remain outside this core.

## 统一书源与搜索

- 主导航提供书库、搜索、收藏、书源与设置。书源按用户配置的实例组织，
  本地文件、OPDS 和 Mansou 共享入口；Mansou 的内部源保留在服务器下。
- 搜索按来源独立维护结果、分页与失败状态。本地立即返回，OPDS 从目录发现
  搜索能力，Mansou 小说按 NDJSON 逐源返回；取消后忽略迟到结果。
- 搜索结果与书库出版物具有独立生命周期。只有加入书库或获取文件才持久化
  出版物，凭据仍存安全存储。作品身份包含服务器、内部源与远程作品标识。
- 远程章节通过阅读会话适配现有阅读器。阅读位置保存章节身份与章内锚点，
  保留旧本地 locator 的编解码。离线下载沿用受管文件与失败清理流程。
- OPDS 1 使用 OpenSearch 描述，OPDS 2 使用 `query` URI 模板发现搜索能力。
  缺少搜索能力的目录提供浏览入口。
- Mansou 在线漫画按章节加载图片清单与图片，小说按章加载正文；会话缓存有界，
  关闭阅读器会释放会话并取消请求。服务器任务身份随作品保存，详情页可以恢复
  状态并执行暂停、继续与取消。小说默认获取 EPUB，原有 TXT 导入入口继续可用。
- 下载任务记录目录身份快照。CBZ 章节文件夹与 EPUB 章节通过该快照映射到在线
  locator，格式变更不改变远程作品身份。无法唯一匹配的文件夹不推断章节 ID。

## macOS 凭据与网络访问

- macOS 的 Debug/Profile 与 Release 沙盒配置都需要出站网络权限，供 OPDS、
  Mansou 和远程封面访问使用。
- 当前 macOS 宿主使用 ad-hoc 签名，书源凭据通过 `fbooks/credentials` 通道访问
  系统本地登录钥匙串，使用非同步账户匹配。读写键名沿用既有书源命名空间。
  更新通过 `SecItemUpdate` 原子执行，删除不存在的条目视为成功。
- `SecureCredentialStorage` 集中装配凭据访问，Mansou 与 OPDS 共用。其他平台
  由 `flutter_secure_storage` 提供实现。诊断只记录操作与错误码。
- 凭据访问须在实际签名和沙盒构建中验证读、创建、替换、重复删除，以及留空
  Token 的配置保存。Dart 替身测试用于验证接口与界面错误恢复。
