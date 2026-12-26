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

<p>
  <a href="https://github.com/lianeheidemann/svg-motion-gallery/actions/workflows/ci.yml"><img height="21" alt="CI" src="https://img.shields.io/github/actions/workflow/status/lianeheidemann/svg-motion-gallery/ci.yml?branch=main&style=for-the-badge&logo=githubactions&logoColor=white&label=CI&labelColor=0D1117" /></a>
  <a href="https://github.com/lianeheidemann/svg-motion-gallery/actions/workflows/release.yml"><img height="21" alt="Release" src="https://img.shields.io/github/actions/workflow/status/lianeheidemann/svg-motion-gallery/release.yml?branch=main&style=for-the-badge&logo=githubactions&logoColor=white&label=Release&labelColor=0D1117" /></a>
  <a href="https://github.com/lianeheidemann/svg-motion-gallery/releases/latest"><img height="21" alt="Latest release" src="https://img.shields.io/github/v/release/lianeheidemann/svg-motion-gallery?include_prereleases&style=for-the-badge&logo=github&logoColor=white&label=release&labelColor=0D1117&color=2563EB" /></a>
  <br>
  <img height="21" alt="Flutter 3.47" src="https://img.shields.io/badge/Flutter-3.47-02569B?style=for-the-badge&labelColor=0D1117&logo=flutter&logoColor=white" />
  <img height="21" alt="Dart 3.13" src="https://img.shields.io/badge/Dart-3.13-0175C2?style=for-the-badge&labelColor=0D1117&logo=dart&logoColor=white" />
  <img height="21" alt="Platform: Android" src="https://img.shields.io/badge/platform-Android-3DDC84?style=for-the-badge&labelColor=0D1117&logo=android&logoColor=white" />
  <img height="21" alt="Languages: Portuguese and English" src="https://img.shields.io/badge/languages-PT%20%C2%B7%20EN-8B5CF6?style=for-the-badge&labelColor=0D1117" />
</p>

</div>



<p align="justify">SVG (Scalable Vector Graphics) is an XML-based vector format supporting resolution-independent graphics and animations through CSS and SMIL. Rendering performance depends on graphical complexity, filters, and animation behavior.</p>

<p align="justify">Despite its widespread use in web development, many mobile galleries lack native SVG previews and animation support.</p>

<p align="justify">SVG Motion Gallery was designed to address these limitations: animated SVGs play directly within the gallery, making files easier to identify at a glance.</p>

<p align="justify">It also includes a visual editor and a code editor for modifying SVG files (see <a href="#the-editor">The editor</a>).</p>

<p align="justify">The project aims to simplify SVG visualization, editing, experimentation, and reuse, particularly for animated icons and interface elements.</p>

<p align="justify"><strong>Tech stack:</strong> Flutter · Dart · XML · CSS · SMIL</p>






<div align="center">
    
<img width="100%" src="docs/interface/svg-gallery-interface-v8.webp" />

</div>






## Highlights

- **Real animations**: thumbnails and the viewer run CSS/SMIL (system WebView), with automatic playback that can be turned off in favor of static previews to reduce processing load.
- **Light and dark SVGs**: detects `prefers-color-scheme`, `light-dark()`, `currentColor` and theme selectors; the viewer shows *App theme*, *Light*, *Dark* or *Side by side*.
- **Full editor** with undo/redo: nine tabs (see [The editor](#the-editor)) for layers, transform, window, alignment, colors, animation, shapes, text and code with highlighting and live validation.
- **Gradients**: paint a layer with a linear or radial gradient, edit it stop by stop (color, opacity, position, angle) and, when several layers are selected, choose between one gradient on each shape or one continuous gradient across the whole selection.
- **Every SVG on the phone**: asks for file access, lists every `.svg` on the device (a file just downloaded shows at the top of *All*) and lets you edit, rename, duplicate, share and delete them, several at once included.
- **Slider settings** across the app, including the **interface size** (50% to 120%, default 80%).
- **Light/dark theme and Portuguese/English** switched with buttons on the home screen; all texts come from ARB files.

## The editor

On SVGs with light and dark variants, a small *Light*/*Dark* label in the bottom corner of the stage tells which version is on screen and being edited, on every tab.

| Tab | What it does |
|---|---|
| **Layers** | Layer tree with single or multiple selection (folders tick all their children), ordering, duplicate, show/hide and delete. Hiding a folder greys out and locks its layers. On light/dark SVGs a button switches the theme being edited, and each layer shows a sun, a moon or both (outlined and marked "inherits" when set by a parent group). |
| **Transform** | Position, scale (with proportion lock), width and height, rotation and opacity. Move/rotation and preset motion live in two editor groups around the layer (`data-sm-edit`, `data-sm-anim`) and are reused on each edit instead of stacking. |
| **Window** | Crop of the drawing: aspect ratio (1:1, 4:3, 3:4, 16:9, 9:16), width, height and a margin around the content. |
| **Align** | Aligns the layer to the canvas. |
| **Colors** | **Solid / Linear / Radial** fills with palette, free picker, hex, eyedropper and an adjustment row (hue, saturation, lightness, brightness, contrast…). Gradients have draggable stops, reverse, angle, stop opacity and a toggle to span one gradient across the whole selection. Shared gradients are copied before editing, and light/dark SVGs paint one theme at a time. Outline-only shapes get their stroke painted. |
| **Animation** | Works on what is selected (the whole drawing when nothing is): **Animation** shows its length and changes its speed or removes it; **Effects** (spin, pulse, float, sway, fade) replace whatever animation the selected layers had. |
| **Insert** / **Text** | Add shapes and text. Color, size, width, height, outline and "Filled" stay greyed out until a shape (or text) from that tab is selected. |
| **Code** | Editor with highlighting, line numbers, search, format and **Wrap lines**, which keeps the line's indent. |

## Architecture

Monorepo with [pub workspaces](https://dart.dev/tools/pub/workspaces). Dependencies always point downward:

```text
                app (lib/)
     ┌─────────────┼──────────────┐
     ▼               ▼                ▼
design_system     svg_view ─────▶ svg_core
(Flutter UI)     (rendering)      (pure Dart)
```

| Module | Responsibility |
|---|---|
| `packages/svg_core` | Pure Dart: validation, metadata, theme resolution, sanitizing, immutable edits (`String → String`, gradients and geometry included) and history. |
| `packages/svg_view` | `SvgView` and playback control (WebView or `flutter_svg`). |
| `packages/design_system` | Tokens, themes, `UiScale` and reusable widgets. |
| `lib/` | Screens (`gallery`, `viewer`, `editor`, `settings`), `ChangeNotifier` state, data, services and i18n. |

## Getting started

Requires Flutter **3.47.5**, the same version as CI.

```bash
flutter pub get
flutter run              # on an Android device or emulator
./tool/check.sh          # formatting, analysis and all tests (what CI runs)
```

## Sample SVGs

The samples live in **`assets/svgs/`**. Any `.svg` added to or removed from that folder goes in or out of the next APK; `butterfly` and `sun-moon` (the two theme-adaptive ones) come first and the rest in alphabetical order. Today there are fifteen: `butterfly`, `sun-moon`, `blocks-wave-white-36`, `bounce-trio`, `bouncing-dots`, `dots-right`, `dots-up`, `grid-pulse`, `hoop-ring`, `matrix-dots`, `orbit-loader`, `particle-orbit`, `radial-bars`, `twin-orbit` and `wave`.

The samples are copied to the gallery **on first launch** or via *Settings → Restore samples*. Anyone who already has the app installed keeps the files they had.

## File permission (Android)

- **Android 11+**: the app opens the system "All files access" screen, where you turn the switch on. **Android 10 or earlier**: regular storage permission.
- Hidden folders and `Android/data` are left out.
- The file is the source of truth: renaming, editing or deleting in the app changes the real file. Deleting is permanent and always asks for confirmation.
- The samples (and files imported with older versions) become real files in the **`SVG Gallery`** folder as soon as access is allowed. Until then they stay inside the app. They remain on the phone if the app is uninstalled.
- *Duplicate* makes a copy that can be edited without touching the original: a new file in the **`SVG Gallery`** folder of the phone's storage (`name-2.svg`, `name-3.svg`…). Without file access the copy stays in the app's library instead.
- *All* lists the newest files first, so a file just downloaded is at the top.
- The Play Store restricts this permission; it only matters if you publish there.

## Continuous integration

| Workflow | Purpose |
|---|---|
| `ci.yml` | On every push and PR: checks and the APK as an artifact. |
| `release.yml` | *Actions → Release → Run workflow*: publishes a version (see [Releasing](#releasing)). Only listed once the file is on the default branch. |
| `checks.yml`, `android-build.yml` | Reusable parts. |

Dependabot updates packages and actions weekly.

## Releasing

1. Change `version` in `pubspec.yaml`, the only place the version is written.
2. Add a `## [x.y.z]` section to [CHANGELOG.md](CHANGELOG.md).
3. Run *Actions → Release*. It publishes `v<version>-build<n>` with that section as the description, or with the `notes` text (Markdown or HTML, e.g. an image) when given. It stops if the section or the signing key is missing.

Android installs an update only if it has the **same signing key** and a **higher versionCode** than the installed app:

- The key lives in two repository secrets, `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD` (*Settings → Secrets and variables → Actions*), never in the code. **Keep a copy outside GitHub**: a lost key cannot be recreated, and everyone would have to uninstall the app to get a new version.
- Without the secrets (forks, Dependabot) CI signs the APK with a one-off key and ends its name in `-test`. It works, but does not install over another version.
- The versionCode is the build time in minutes, so it always grows.

## Limitations

- The lightweight mode (`flutter_svg`) does not run animations or filters.
- Editing `path` nodes and opening files through Android's "Share/Open with" do not exist yet.
- Gradients: the center and radius of a radial gradient, `spreadMethod` and `gradientTransform` are kept but not editable. The continuous mode works from the markup (shape and path boxes, transforms, editor groups), so it ignores stroke width, text metrics and animations.
- Android only: there are no iOS or web versions.

## Other Previews

<div align="center">

<img width="220" src="docs/interface/svg-gallery-interface-v4.webp">

</div>

## License

- **Source code:** all rights reserved. You may view and study it, but any other use requires prior written approval from the author.
- **App (APK):** anyone may install and use it freely for personal use.

See [LICENSE](LICENSE) for the full terms.
