# Fbooks

Fbooks is a local-first reader for comics and ebooks. It is designed around
local libraries and OPDS catalogs, system offline read-aloud playback, and
contextual AI questions reserved as a later extension.

## Status

This repository is a clean implementation with a working first reading slice:

- import and read local CBZ, EPUB, PDF, TXT, unencrypted MOBI/KF7/KF8, and FB2 publications;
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
- play EPUB Media Overlays with packaged audio, canonical passage highlighting,
  optional text following, per-book clocks and paused restart recovery.
- import MP3/M4A/M4B as standalone audiobooks, with a dedicated player,
  library filter, format-specific progress and repairable primary tracks.
- navigate supported Nero/QuickTime embedded M4A/M4B chapters, keeping the
  current play/pause state and the same durable audio clock.
- pair local MP3/M4A/M4B tracks with an existing book, with managed files,
  independent playback progress, speed, media controls and backup support.
- read flow publications aloud using installed offline system voices, with a
  durable queue, passage highlighting and background media controls.
- download supported book files from HTTP(S) links into managed storage, with
  cancellation, duplicate detection, and missing-file recovery.
- clip a static web article and its supported raster/SVG images from the same URL entry into
  an offline document, retaining search, annotations, reading progress, and backups.
- detect supported fixed-layout and vertical-writing declarations, showing
  a chapter notice when content uses the reflowable horizontal fallback.
- follow EPUB page-progression declarations, with per-book direction overrides,
  RTL spreads and navigation, and mixed RTL/LTR text selection.
- render supported Presentation MathML formulas in EPUB, managed documents, and
  clipped articles using bundled offline fonts.
- render supported SVG illustrations in EPUB and managed text documents, including
  packaged raster resources and generated local SVG covers.
- browse OPDS 1 / OPDS 2 catalogs and download readable acquisitions;
- connect Audiobookshelf with a securely stored API token, browse book libraries,
  search and download supported MP3/M4A/M4B multi-track audiobooks for offline playback;
- resume comics by page and text publications by chapter and scroll position;
- see the last reading position from the local library;
- rate books and edit their metadata with per-field source overrides, keeping user
  edits across source refreshes and backups, and sort the library by rating;
- search within reflowable publications and PDF text, save bookmarks in supported
  formats, and highlight or annotate stable text passages.
- share book copies and effective metadata, export portable document/audio ZIPs,
  and reveal resolved local files in the desktop file manager;
- manage OPDS, Mansou and Audiobookshelf connections in Settings, including
  credentials, connection tests and removal; browse supported catalogs in Browse.
- search the library, searchable OPDS catalogs, and Mansou comic/novel sources.
- manage enabled and favorite Mansou server sources, including disabled or limited
  sources, filters, batch changes and partial-failure retries with explicit targets.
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
supported OPDS and Audiobookshelf catalogs and retains directory navigation across
tabs. Files, folders, links, and Wi-Fi transfers share the library’s Add books
entry. The library toolbar opens Transfers, with All, Downloads and Wi-Fi tabs.
Wi-Fi browser batches upload and import each book before continuing; closing the
receiver window does not block import. Received files survive import failures for retry.
Remaining acceptance is tracked in [the backlog](tasks/reader-feature-backlog.md).

## Development

```bash
flutter pub get
flutter analyze
flutter test
```

See [the architecture notes](docs/architecture.md) for dependency rules and
product invariants. See [the roadmap](docs/roadmap.md) for the current plan,
completed milestones, and acceptance criteria.
