# The code

<p>
  <img height="21" alt="Flutter 3.47" src="https://img.shields.io/badge/Flutter-3.47-02569B?style=for-the-badge&labelColor=0D1117&logo=flutter&logoColor=white" />
  <img height="21" alt="Dart 3.13" src="https://img.shields.io/badge/Dart-3.13-0175C2?style=for-the-badge&labelColor=0D1117&logo=dart&logoColor=white" />
  <img height="21" alt="Kotlin 2.4" src="https://img.shields.io/badge/Kotlin-2.4-7F52FF?style=for-the-badge&labelColor=0D1117&logo=kotlin&logoColor=white" />
  <img height="21" alt="Gradle 9.3" src="https://img.shields.io/badge/Gradle-9.3-02303A?style=for-the-badge&labelColor=0D1117&logo=gradle&logoColor=white" />
  <img height="21" alt="SVG SMIL" src="https://img.shields.io/badge/SVG-SMIL-FFB13B?style=for-the-badge&labelColor=0D1117&logo=svg&logoColor=white" />
  <img height="21" alt="CSS animations" src="https://img.shields.io/badge/CSS-animations-663399?style=for-the-badge&labelColor=0D1117&logo=css&logoColor=white" />
  <img height="21" alt="Material Design 3" src="https://img.shields.io/badge/Material%20Design-3-6750A4?style=for-the-badge&labelColor=0D1117&logo=materialdesign&logoColor=white" />
</p>

How the app is built. The rules for changing it, the commands and the guide for
new interfaces are in [AGENTS.md](../AGENTS.md); what the app does for its users
is in the [main README](../README.md).

## The parts

It is one Flutter app split into four modules, each using only the ones below it:

```text
lib/                      the app: screens, state, phone files
packages/design_system/   theme and widgets that know nothing about SVG
packages/svg_view/        draws and plays an SVG
packages/svg_core/        reads and edits SVG text (pure Dart, no Flutter)
```

`svg_view` uses `svg_core`; `design_system` uses neither.

| Other folder | What it holds |
|---|---|
| `android/` | The Android project. `MainActivity.kt` asks for file access and finds the storage folders |
| `assets/` | The sample SVGs and the icons |
| `test/` | App tests; each package has its own `test/` |
| `tool/` | Scripts for the checks, the signing key and the release notes |

## Inside `lib/src`

| Folder | What it does | Start reading at |
|---|---|---|
| `features/` | The screens: gallery, viewer, editor and settings | `gallery/gallery_screen.dart` |
| `state/` | What is on screen and the actions on it | `library_controller.dart` |
| `data/` | Documents, preferences and the app's own storage | `svg_document.dart` |
| `services/` | The phone's files, and sharing | `device_storage.dart` |
| `widgets/` | Widgets used by more than one screen | |
| `color/` | Color adjustments and ready-made palettes | |
| `l10n/` | Texts in Portuguese and English | `app_pt.arb` |

`main.dart` creates the services once, and screens reach them through
`AppScope.of(context)`.

## How it works

**Listing the files.** `LibraryController` is the single list the screens show. It
joins the files on the phone (`DeviceCatalog`) with the ones still inside the app
(`SvgRepository`), which only exist until file access is allowed: then
`LibraryMigrator` turns them into real files. Changes run one at a time, through
`AsyncLock`, so a search for files never undoes a rename.

**Drawing an SVG.** `SvgView` receives the text and prepares it: removes what is
unsafe, picks the light or dark version and applies the repeat setting. A WebView
then plays it, as a browser would. Still previews and tests use `flutter_svg`.
`SvgPlaybackController` carries play, pause and seek.

**Editing.** Each edit is a function in `svg_core` that takes the SVG text and
returns a new one:

```text
finger on a slider → panel → svg_core edit → EditorController → SvgView
```

`EditorController` keeps the document, the selected layers and the undo history.
While the finger moves it only shows a preview; letting go adds one undo step.
The Code tab changes the same document. *Save* writes over the file.

## Tests

`./tool/check.sh` runs all of them. App tests use fakes in memory in place of the
phone (`MemoryDeviceStorage`, `MemorySvgStorage`), set up by `test/support/`. The
WebView only exists on Android, so animations must also be checked on a device.
