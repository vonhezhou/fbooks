# Fbooks

Fbooks is a local-first reader for comics and ebooks. It is designed around
local libraries and OPDS catalogs, offline and opt-in online read-aloud playback, and
contextual AI questions reserved as a later extension.

Read aloud defaults to offline system voices. To use online speech, open the
read-aloud panel, select a source and choose **Enable for this session**.

- **Edge** fetches the voice list from Microsoft. This experimental integration
  uses an [Edge package](https://github.com/vonhezhou/dart_edge_tts/blob/cd02058c512e1beca5ec69eb83889304e97ea182/README.md)
  marked for non-commercial use only.
- **MiMo** requires a Xiaomi MiMo API key. Save it in the device's secure
  storage, then enable MiMo separately. Both previews and reading may incur
  charges. Use the key button to replace or delete the key. Either action
  switches active MiMo playback back to the system source.

Previews send a fixed sample. During playback, Fbooks sends only the current
passage to the selected service and streams the audio through
[`tts_flow`](https://github.com/vonhezhou/tts_flow/tree/v0.4.0). Switching
sources pauses playback. Resume to replay the current passage. Restarting
the app restores offline mode.

## Status

This repository is a clean implementation with a working first reading slice:

- import and read local CBZ, EPUB, PDF, TXT, unencrypted MOBI/KF7/KF8, and FB2 publications;
- read reflowable, unencrypted KF8 books across chapters in [original layout](docs/architecture.md#epub-双引擎规划) on iOS, Android, macOS, Windows and Linux. Standard reading remains the default. The [earlier device checks](docs/validation/kf8-original-preview-20261223.md) covered single chapters.
- import a Markdown or restricted HTML folder by selecting its entry document,
  with referenced chapters, images, CSS, and fonts copied into managed storage.
- import an image folder as an app-managed CBZ with natural page ordering,
  leaving the source unchanged and preserving progress on repeated imports.
- drag book files or document folders into the desktop library to import.
- receive document-open requests on macOS/iOS, resume a single book, and keep
  multiple-file imports in the library, with desktop startup arguments supported.
- receive shared book files on iOS and Android through a persistent import queue,
  retaining failed batches for retry and recognizing repeated shared files.
- receive CBZ, EPUB, PDF, TXT, MOBI, FB2 and MP3/M4A/M4B files through a manually enabled
  Wi-Fi browser upload page, with a session code and a durable import queue.
- open chapter images, zoom and reset the view in the original EPUB reader.
  Reflowable full chapters offer four reading backgrounds and the book's own colors.
- play local EPUB chapter audio and video on Android, iOS, macOS, Windows and Linux from
  the standard reader’s Chapter media menu or links in the original layout.
- play EPUB Media Overlays with packaged audio, canonical passage highlighting,
  optional text following, per-book clocks and paused restart recovery.
- import MP3/M4A/M4B as standalone audiobooks, with a dedicated player,
  library filter, format-specific progress and repairable primary tracks.
- extract embedded ID3 and MP4 audiobook metadata and JPEG/PNG covers, falling back
  to a dedicated library cover; group explicitly matching album/author files into
  ordered tracks while retaining existing book identities and playback clocks.
- explicitly import selected local audio files as one audiobook, append them to an existing
  audiobook, or keep them separate; preview numeric file order before importing.
- organize audiobook tracks after import, preserving files and playback positions when
  reordering or moving tracks, and browse series across ebook and audio formats.
- keep audiobooks grouped by series in the library, with direct entries for standalone
  books; switch ordinary books between individual and series views with a saved preference.
- choose ink-wash or color default covers independently for books and audiobooks in Settings,
  retaining real covers and including preferences in backups.
- browse audiobooks by series, book, track and supported embedded chapter, with
  numeric volume ordering and Audiobookshelf series and offline cover support.
- navigate supported Nero/QuickTime embedded M4A/M4B chapters, keeping the
  current play/pause state and the same durable audio clock.
- pair local MP3/M4A/M4B tracks with an existing book, with managed files,
  independent playback progress, speed, media controls and backup support.
- read flow publications aloud using system voices, Edge TTS or MiMo.
  The player supports a durable queue, passage highlighting and background media controls.
- download supported book files from HTTP(S) links into managed storage, with
  cancellation, duplicate detection, and missing-file recovery.
- clip a static web article and its supported raster/SVG images from the same URL entry into
  an offline document, retaining search, annotations, reading progress, and backups.
- choose [fixed-layout EPUB reading](docs/epub-rendering-profile.md#固定版式正文) globally or per book.
  Reflowable reading remains the default. Supported pages can use the original layout,
  including landscape spreads for explicitly paired bitmap pages.
- read [supported vertical EPUB chapters](docs/epub-rendering-profile.md#竖排正文) in columns,
  follow the author by default, or choose horizontal or vertical text globally or per book.
  Unsupported layouts fall back to horizontal text with a chapter notice.
- follow EPUB page-progression declarations, with per-book direction overrides,
  RTL spreads and navigation, and mixed RTL/LTR text selection.
- render supported Presentation MathML formulas in EPUB, managed documents, and
  clipped articles using bundled offline fonts.
- render supported SVG illustrations in EPUB and managed text documents, including
  packaged raster resources and generated local SVG covers.
- add a read-only WebDAV folder in Settings → Sources → WebDAV. Enter the final HTTPS
  directory URL and a Basic account with a password or app password. The certificate
  must be trusted by the system. Redirects are disabled. Browse one directory at a time
  and select a supported file to import a local copy. Removing the copy leaves the server
  file intact. See [WebDAV compatibility](docs/architecture.md#webdav).
- browse SMB network shares on Android, iOS and macOS and import individual supported
  book and audio files for offline use. Enter a server hostname or IPv4 address, a share
  name and an account in Settings → Sources. SMB3 encryption is required by default.
  The optional SMB 2.1 mode signs traffic without encrypting file contents.
  See [SMB setup and limitations](docs/smb-client-evaluation.md).
- choose the book icon beside a CBZ on WebDAV or SMB to read online. Selecting the
  file row still downloads a full copy. Reopening an online book needs a connection.
  See [direct reading limits](docs/architecture.md#远程-cbz-直接阅读).
- browse OPDS 1 / OPDS 2 catalogs and download readable acquisitions;
- connect built-in Kavita libraries with a securely stored Auth Key, browse and search series,
  download individual EPUB/CBZ/PDF originals for local reading, and stream supported
  single-file CBZ chapters online without reporting prefetched pages as read, and manually
  preview and confirm two-way progress sync for verified single-original CBZ/PDF chapters;
- connect Audiobookshelf with a securely stored API token, browse book libraries,
  search and download supported MP3/M4A/M4B multi-track audiobooks for offline playback.
  Open a downloaded book’s details and select **Sync playback progress** to compare
  positions and explicitly upload or adopt one. End playback first. Confirmation streams
  all tracks again to check SHA-256 without keeping a second copy. To share listening
  history, enable **Report listening history** in the server editor. It defaults to off.
  Pausing, switching tracks or stopping queues listening times and positions. Offline
  sessions retry while the app runs and when the player initializes. Reports can update
  server progress. Turning reporting off discards unsent sessions for that server.
  Select **Download companion ebook** in the audiobook
  details to import the primary ebook for the same item. Once paired, open either
  edition from the other’s details. Reading and playback resume independently;
- resume comics by page and text publications by chapter and scroll position;
- see the last reading position from the local library;
- rate books and edit their metadata with per-field source overrides, keeping user
  edits across source refreshes and backups, and sort the library by rating;
- search within reflowable publications and PDF text, save bookmarks in supported
  formats, and highlight or annotate stable text passages.
- distinguish confirmed, pending and unlocatable annotations using verified source evidence,
  retaining historical quotes and notes for editing, export and backup.
- share book copies and effective metadata, export portable document/audio ZIPs,
  and reveal resolved local files in the desktop file manager;
- manage OPDS, Mansou and Audiobookshelf connections in Settings, including
  credentials, connection tests and removal; browse supported catalogs in Browse.
- search the library, searchable OPDS catalogs, and Mansou comic/novel sources.
- manage enabled and favorite Mansou server sources, including disabled or limited
  sources, filters, batch changes and partial-failure retries with explicit targets.
- install, update and remove Mansou comic plugins, import and remove novel JSON rules,
  and maintain comic/novel subscriptions with explicit server targets and built-in protection;
  representative native acceptance and platform limits are recorded in [the backlog](tasks/reader-feature-backlog.md).
- install declarative HTTP/JSON source plugins with explicit network permissions and isolated
  Bearer credentials, browse/search new catalogs and download EPUB/CBZ/PDF/TXT originals
  for local reading; protocol and limits are described in [source plugins](docs/source-plugins.md).
- manage shared Mansou source accounts with advertised password/Cookie login, Cookie
  import/clearing, dynamic settings and explicit callback confirmations; source secrets
  are not persisted locally, while the trusted server may retain them.
- read Mansou chapters online or create server downloads and import CBZ/EPUB
  exports for offline reading, retaining chapter identities when available.

CBR, CBT, and CB7 remain deferred. Contextual AI is planned for a later milestone.
Sources also connects to Mansou servers using an optional Bearer API Token
stored in secure storage. Open Completed downloads to import comic CBZ files or
novel EPUB/TXT files, then open the imported book from its details or the library.
Server URLs can include a reverse-proxy path prefix or end in `/api/v1`.
The server must expose both comic and novel APIs. See [the roadmap](docs/roadmap.md)
for completed capabilities and pending real-device acceptance.

## Navigation

The confirmed navigation order is Library, Collections, Browse, Search, and Settings.
Source management lives in Settings, with a shortcut from Browse. Browse hosts
supported catalogs, SMB shares and WebDAV folders and retains directory navigation across
tabs. Files, folders, links, and Wi-Fi transfers share the library’s Add books
entry. The library toolbar opens Transfers, with All, Downloads and Wi-Fi tabs.
Wi-Fi browser batches upload and import each book before continuing; closing the
receiver window does not block import. Received files survive import failures for retry.
Remaining acceptance is tracked in [the backlog](tasks/reader-feature-backlog.md).

## Development

Use the project SDK entry point. It keeps Flutter 3.47.9 and its engine, with
the pinned upstream semantics fix and local semantics geometry cache fix in
[the patch manifest](tool/flutter_patches/manifest.json). The shared SDK is
unchanged; the independent copy stays in Git-ignored `.toolchains/flutter/`.
On macOS, preparation uses APFS copy-on-write; other hosts use a full copy.

```bash
# Once, from an unmodified Flutter 3.47.9 SDK:
tool/flutter --prepare --source /path/to/flutter
tool/flutter pub get --enforce-lockfile
tool/flutter analyze
tool/flutter test
```

Use `tool/flutter` for run/build commands too. Set the IDE's Flutter SDK to the
prepared SDK directory printed by `--prepare`; a plain shared `flutter` command
does not include these fixes. After changing the prepared SDK, rerun
`tool/flutter pub get --enforce-lockfile`; the entry point rejects stale Flutter
package paths before analysis, tests, or builds. If a later stable SDK includes
these fixes, remove the patches only after the affected native reading and
cold-recovery checks pass.
The SDK guard resolves file URIs using host path rules and rejects remote Flutter
package roots, including remote URIs with a matching local path.
Keep `PUB_HOSTED_URL` consistent with `pubspec.lock` when resolving dependencies.
On Windows, use `python tool/flutter_sdk.py` in place of `tool/flutter`.

### Desktop builds

Desktop original-layout reading uses the [native WebView hosts](docs/validation/desktop-original-20261224.md).
Windows builds fetch the pinned WebView2 SDK from NuGet and require the WebView2 Runtime to open chapters.

Linux builds require `webkit2gtk-4.1` version 2.40 or newer (`libwebkit2gtk-4.1-dev` on Ubuntu).
On Ubuntu 24.04, install the [streaming audio and decoder dependencies](https://github.com/vonhezhou/tts_flow/blob/v0.4.0/packages/tts_flow_flutter/README.md#linux-构建)
as well, even if you plan to keep online speech disabled.

```sh
sudo apt install libpulse-dev libavcodec-dev libavutil-dev libswresample-dev \
  libopus-dev libopusfile-dev libogg-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev
```

When copying a Linux bundle to another Ubuntu machine, check the player's
runtime dependencies with `ldd lib/libstream_audio_linux.so` from the bundle
directory. Ubuntu's `libopusfile0` provides `libopusfile.so.0`.
Streaming playback needs a PulseAudio server or PipeWire's PulseAudio
compatibility service (`pipewire-pulse`) in the user's session.

See [the architecture notes](docs/architecture.md) for dependency rules and
product invariants. See [the roadmap](docs/roadmap.md) for the current plan,
completed milestones, and acceptance criteria.
