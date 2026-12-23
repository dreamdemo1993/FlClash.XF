<div align="center">

<img src="assets/images/icon.png" alt="FlClash.XF" width="88">

# FlClash.XF

An independent Android fork of FlClash, built on the Concord core and focused on a personalizable home screen and a simpler arm64-v8a release.

**English** · [简体中文](README_zh_CN.md)

[![Release](https://img.shields.io/github/v/release/dreamdemo1993/FlClash.XF?style=flat-square&label=release)](https://github.com/dreamdemo1993/FlClash.XF/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/dreamdemo1993/FlClash.XF/total?style=flat-square&logo=github)](https://github.com/dreamdemo1993/FlClash.XF/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/dreamdemo1993/FlClash.XF/build.yaml?style=flat-square&label=build)](https://github.com/dreamdemo1993/FlClash.XF/actions/workflows/build.yaml)
[![License](https://img.shields.io/github/license/dreamdemo1993/FlClash.XF?style=flat-square)](LICENSE)

[Download](#download) · [What is different](#what-is-different-in-flclashxf) · [Build from source](#build-from-source) · [Credits and upstream](#credits-and-upstream)

</div>

> **FlClash.XF is an independent fork.** It is not affiliated with, maintained by, or endorsed by the upstream FlClash project. Upstream FlClash has its own applications, releases and support channels.

FlClash.XF currently tracks the upstream **FlClash v0.9.7** codebase and uses the version format `xf.<upstream version>.<fork build>`.

## What is different in FlClash.XF?

- **A personalizable home tab.** The home tab is the default page. You can choose and crop a cover image, add a short quote and author, or keep the bundled illustration. The dashboard's start button is reused on the home card.
- **Android first.** Releases are built only for Android `arm64-v8a`. The project does not publish Windows, macOS, Linux, iOS or other Android ABI builds.
- **A separate identity.** The launcher name is **FlClash.XF**, the release package ID is `com.follow.clash.xf`, and the debug build uses `com.follow.clash.xf.dev` with a separate debug label.
- **Independent XF releases.** Versions use `xf.<upstream>.<build>`, update checks point to this fork, and every release ships an APK together with its `SHA256SUMS` file. The app verifies the checksum before installing an update.
- **Home data is portable.** Quotes, author and custom covers are stored in the app's private data directory. A full backup includes the home setting and its current cover, and older home settings are migrated on first launch.
- **Android-only packaging.** The build workflow is reduced to the `version → android-arm64 → release` pipeline. Releases are signed with a fixed release key and the workflow verifies the certificate fingerprint before publishing.

## Download

Get the latest APK from [GitHub Releases](https://github.com/dreamdemo1993/FlClash.XF/releases/latest).

| Asset | Purpose |
| --- | --- |
| `FlClash-xf.<version>-android-arm64.apk` | Installable Android APK for 64-bit ARM devices (`arm64-v8a`) |
| `FlClash-xf.<version>-SHA256SUMS` | SHA-256 checksum used to verify the APK and by the in-app updater |

- **Requirements:** Android on `arm64-v8a`. There are no `armv7`, `x86` or `x86_64` artifacts.
- **Package ID:** `com.follow.clash.xf`. This is not an in-place update for the official FlClash package.
- **Updates:** Install a newer XF APK signed by the same release key. Builds from before `xf.0.9.7.5` used temporary test signatures; back up your data and reinstall if Android reports a signature conflict.
- **Checksum:** After downloading, compare the APK's SHA-256 with the first field of the matching `SHA256SUMS` file.

```powershell
Get-FileHash .\FlClash-xf.0.9.7.5-android-arm64.apk -Algorithm SHA256
Get-Content .\FlClash-xf.0.9.7.5-SHA256SUMS
```

## Build from source

Prerequisites: [Flutter](https://docs.flutter.dev/get-started/install) 3.50.3, [Go](https://go.dev/dl/) 1.27.3, [Rust](https://rustup.rs/) via rustup, and an Android SDK with NDK r28c. The pinned versions are in [`.github/workflows/build.yaml`](.github/workflows/build.yaml).

```bash
git clone --recursive https://github.com/dreamdemo1993/FlClash.XF.git
cd FlClash.XF
flutter pub get

# Debug development build: uses the .dev package ID
flutter run

# Release build: requires the fixed release signing configuration
dart tool/package.dart android --arch arm64 --env stable -v
```

Release artifacts are written to `dist/`. Formal `.xf` release builds require the signing keystore and signing properties; the build fails instead of falling back to a debug key. See [XF_GUIDE.md](XF_GUIDE.md) for the signing, versioning, home data and upstream-merge rules.

The release workflow is triggered by pushing an `xf.*` tag. A manual `workflow_dispatch` builds the same signed Android artifact without creating a GitHub Release:

```text
Version → Android arm64-v8a (build, ABI/checksum/package/signature checks) → Release (APK + SHA256SUMS)
```

## Issues and support

- Fork-specific bugs and feature requests: [FlClash.XF Issues](https://github.com/dreamdemo1993/FlClash.XF/issues).
- Upstream FlClash: [repository](https://github.com/concord-net/FlClash), [releases](https://github.com/concord-net/FlClash/releases).
- Upstream Telegram channel: [t.me/FlClash](https://t.me/FlClash). This channel belongs to the upstream community and is not official support for this fork.

Please include the XF version, Android version, device model and a log excerpt when reporting a problem. Never post proxy credentials, subscription URLs or signing secrets in an issue.

## Credits and upstream

FlClash.XF would not exist without the people and projects behind FlClash:

- **[FlClash](https://github.com/concord-net/FlClash)** — the original multi-platform proxy client and the source of this fork. Thanks to the upstream authors and all [FlClash contributors](https://github.com/concord-net/FlClash/graphs/contributors). The upstream About page credits **June2** and **Arue** for the application icon design.
- **[Concord](https://github.com/concord-net/concord)** — the core that provides routing, proxy groups, TUN and the Rust/Go native components. FlClash.XF pins the Concord revision used by its upstream baseline.
- **[prism_ui](https://github.com/chen08209/prism_ui)** — the UI component library and visual foundations used by FlClash and this fork.
- The upstream README and About page also credit the upstream package maintainers and contributors whose work is part of this fork.

The `FlClash.XF` name, home tab, Android-only packaging, XF release workflow and related fork changes are maintained separately in this repository; the launcher, splash and in-app icon artwork follows upstream. Protocol identifiers such as the `flclash://` scheme, the `FlClash` User-Agent token, WebDAV backup paths and helper/Core file names are intentionally kept compatible with upstream.

## License

FlClash.XF is distributed under the [GNU General Public License v3.0 (GPL-3.0)](LICENSE), the same license as FlClash. Original code remains copyright its upstream authors and contributors; fork modifications retain the same license. See [LICENSE](LICENSE) for the full text.

*This README and the in-app About page are maintained for FlClash.XF. For upstream documentation, downloads and announcements, use the links in [Credits and upstream](#credits-and-upstream).*
