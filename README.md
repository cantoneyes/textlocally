# textlocally

Version: **V0.5**

textlocally is a lightweight local-first writing and Markdown file management app for macOS.

It is designed for short-form writing before publishing. Many thoughts are worth keeping, but not every thought is ready for a social platform. textlocally gives you a quiet local space to capture fragments, drafts, reactions, and small ideas first, so they remain readable, portable, revisitable and organized before you decide whether they should be shared or followed up.

Each saved note becomes a standalone Markdown file, organized by topic folders. The app keeps the writing interface small and focused while leaving the actual files easy to manage with Finder, Git, or any Markdown editor.

## Features

- Topic-based note library.
- One note per Markdown file.
- 150 visible-character limit for newly written short notes.
- Markdown preview with common basic and extended syntax.
- Internal note references with `[[id|title]]`.
- Import `.md`, `.markdown`, and `.txt` files into a selected topic.
- Imported files may exceed the 150-character writing limit.
- Custom main library folder.
- Custom folder location for individual topics.
- Chinese / English interface switch.
- System / light / dark appearance switch.
- Editor font family and font size controls.
- macOS app bundle packaging script.

## Storage

By default, textlocally stores files in:

```text
~/Documents/textlocally/
```

Users can choose a different library folder from the app toolbar. Individual topics can also point to custom folders.

The generated default structure is:

```text
textlocally/
  Topic/
    2026/
      07/
        20260716-172301-short-title.md
```

Each Markdown file contains front matter:

```markdown
---
id: 20260716-172301-a1b2c3
topic: Inbox
title: Example Title
created: 2026-07-16 17:23:01
---

# Example Title

Body text.
```

## Requirements

- macOS 14 or later.
- Xcode 16 or compatible Swift toolchain.
- Swift 6 package support.

## Run From Source

```bash
SWIFTPM_HOME="$PWD/.build/swiftpm-home" \
CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache" \
swift run --disable-sandbox --scratch-path "$PWD/.build" --cache-path "$PWD/.build/cache"
```

Or open `Package.swift` with Xcode and run the `textlocally` target.

## Build The macOS App Bundle

```bash
./scripts/package_macos_app.sh
```

The app bundle will be created at:

```text
dist/textlocally.app
```

This script creates a local unsigned app bundle. On another Mac, macOS Gatekeeper may require manual approval unless the app is signed and notarized.

## Current Scope

V0.5 is an early local prototype. It focuses on local file organization, short-form writing, Markdown preview, importing files, and basic macOS packaging.

Planned future work may include stronger file-watching, richer import options, editing existing long imported files, and release signing/notarization.

## Acknowledgements

textlocally is inspired by social platforms, local-first Markdown tools, sidebar-based note managers, and short-form writing interfaces. It does not currently include code from those projects.

## License

textlocally V0.5 is released under the MIT License.

The author reserves the right to distribute future versions under different terms, including source-available or commercial licenses.
