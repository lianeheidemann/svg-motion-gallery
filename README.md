<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="code/assets/icon/icon-svg-gallery-v2-5.png" />
    <source media="(prefers-color-scheme: light)" srcset="code/assets/icon/icon-svg-gallery-v2-5.png" />
    <img src="code/assets/icon/icon-svg-gallery-v2-5.png" alt="SVG Motion Gallery logo" width="160" />
  </picture>
</p>

<div align="center">

# SVG Motion Gallery

<p><em>View, animate and edit SVG files on Android.</em></p>

<img width="220" alt="Status: under construction" src="docs/badge/badge_under-construction_v2.svg" /><br>

<p align="center">
  <a href="https://github.com/lianeheidemann/svg-motion-gallery/actions/workflows/ci.yml"><img height="21" alt="CI" src="https://img.shields.io/github/actions/workflow/status/lianeheidemann/svg-motion-gallery/ci.yml?branch=main&style=for-the-badge&logo=githubactions&logoColor=white&label=CI&labelColor=0D1117" /></a>
  <a href="https://github.com/lianeheidemann/svg-motion-gallery/actions/workflows/release.yml"><img height="21" alt="Release" src="https://img.shields.io/github/actions/workflow/status/lianeheidemann/svg-motion-gallery/release.yml?branch=main&style=for-the-badge&logo=githubactions&logoColor=white&label=Release&labelColor=0D1117" /></a>
  <a href="https://github.com/lianeheidemann/svg-motion-gallery/releases/latest"><img height="21" alt="Latest release" src="https://img.shields.io/github/v/release/lianeheidemann/svg-motion-gallery?include_prereleases&style=for-the-badge&logo=github&logoColor=white&label=release&labelColor=0D1117&color=2563EB" /></a>
  <img height="21" alt="Flutter 3.47" src="https://img.shields.io/badge/Flutter-3.47-02569B?style=for-the-badge&labelColor=0D1117&logo=flutter&logoColor=white" />
  <img height="21" alt="Dart 3.13" src="https://img.shields.io/badge/Dart-3.13-0175C2?style=for-the-badge&labelColor=0D1117&logo=dart&logoColor=white" />
  <img height="21" alt="Kotlin 2.4" src="https://img.shields.io/badge/Kotlin-2.4-7F52FF?style=for-the-badge&labelColor=0D1117&logo=kotlin&logoColor=white" />
  <img height="21" alt="Gradle 9.3" src="https://img.shields.io/badge/Gradle-9.3-02303A?style=for-the-badge&labelColor=0D1117&logo=gradle&logoColor=white" />
  <img height="21" alt="SVG SMIL" src="https://img.shields.io/badge/SVG-SMIL-FFB13B?style=for-the-badge&labelColor=0D1117&logo=svg&logoColor=white" />
  <img height="21" alt="CSS animations" src="https://img.shields.io/badge/CSS-animations-663399?style=for-the-badge&labelColor=0D1117&logo=css&logoColor=white" />
  <img height="21" alt="Material Design 3" src="https://img.shields.io/badge/Material%20Design-3-6750A4?style=for-the-badge&labelColor=0D1117&logo=materialdesign&logoColor=white" />
  <img height="21" alt="Platform: Android" src="https://img.shields.io/badge/platform-Android-3DDC84?style=for-the-badge&labelColor=0D1117&logo=android&logoColor=white" />
  <img height="21" alt="Languages: Portuguese and English" src="https://img.shields.io/badge/languages-PT%20%C2%B7%20EN-8B5CF6?style=for-the-badge&labelColor=0D1117" />
</p>

</div>

Most phone galleries show no preview of an SVG, much less play its animation.
This one shows every SVG on the phone, plays it, and edits it visually or in code.

<div align="center">

<img width="100%" alt="The gallery, the viewer and the editor" src="docs/interface/svg-gallery-interface-v8.webp" />

</div>

## Features

- **Every SVG on the phone** in one list, newest first. Rename, edit, duplicate,
  share or delete them, one or several at a time.
- **Animations play** (CSS and SMIL), in the list and in full screen, with pause,
  repeat and a seek bar.
- **Light and dark SVGs** are recognized and shown in either version or side by side.
- **A visual editor** with undo:

  | Tab | What it does |
  |---|---|
  | Layers | Select, reorder, duplicate, hide or delete; edit texts |
  | Transform | Position, size, rotation and opacity |
  | Window | Crop and margin of the drawing |
  | Align | Line layers up with the canvas |
  | Colors | Solid colors and gradients, palette, eyedropper and adjustments |
  | Animation | Speed, or a new effect: spin, pulse, float, sway, fade |
  | Insert, Text | New shapes and texts |
  | Code | The source, with colors, search and error checking |

- **Light and dark app theme**, Portuguese and English, and an interface size from
  50% to 120%.

## Install

1. Download the APK from the [latest release](https://github.com/lianeheidemann/svg-motion-gallery/releases/latest) and open it on the phone.
2. Allow access to files when the app asks. On Android 11 or later that is the
   system's *All files access* screen.

Without the permission the app still works, but only with its own samples.

## Your files

- The app works on the real files: renaming, saving an edit or deleting changes
  the file on the phone.
- **There are no backups.** To keep the original, use *Duplicate* before editing.
- Copies and samples are saved in the `SVG Gallery` folder. They stay on the
  phone if the app is uninstalled.
- Hidden folders and the private folders of other apps (`Android/data` and
  `Android/obb`) are not shown.

## Development

The app is in `code/`, explained in [its own README](code/README.md). It needs Flutter **3.47.5**.

```bash
cd code
flutter pub get
flutter run          # on an Android device or emulator
./tool/check.sh      # format, analysis and every test
```

[AGENTS.md](AGENTS.md) has the structure, the rules and the guide for new
interfaces. An SVG added to `code/assets/svgs/` becomes a sample of the next
version.

Every push runs the checks and builds an APK, found in the run under
[Actions](https://github.com/lianeheidemann/svg-motion-gallery/actions/workflows/ci.yml).

## Releasing

1. Change `version` in `code/pubspec.yaml`.
2. Describe the version in [CHANGELOG.md](CHANGELOG.md), under `## [x.y.z]`.
3. Run *Actions → Release → Run workflow*. The workflow is listed once its file
   is on `main`.

**Signing key.** Android only updates an app signed with the same key, which is
kept in two repository secrets (*Settings → Secrets and variables → Actions*):
`ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`. Keep a copy outside
GitHub: a lost key cannot be recreated, and everyone would have to uninstall the
app to get a new version. Without the secrets, the APK ends in `-test` and does
not install over another one.

## Limits

- Android only.
- An SVG cannot be opened from another app's *Share* or *Open with*.
- Points of a path cannot be edited, nor the center and radius of a radial gradient.
- With *Autoplay* or *High-quality previews* off, the list shows still pictures
  without filters.

## License

The source code can be read and studied; any other use needs written approval
from the author. The app is free for personal use. See [LICENSE](LICENSE).
