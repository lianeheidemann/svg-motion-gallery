# Changelog

What changed in each version of the app, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the numbers follow
[Semantic Versioning](https://semver.org/): a new first number means the
app works in a different way, the second a feature added or removed, the third only
fixes.

Versions before 3.0.0 are described in the
[releases](https://github.com/lianeheidemann/svg-motion-gallery/releases).

## [3.1.0]

### Changed

- The cards in the gallery show only the size of the file. Its folder is still in the
  viewer, under *Information*.
- *Auto format* in the settings is now *Format code automatically*, without the
  explanation under it.

### Removed

- *Restore samples*, in the settings. A deleted sample does not come back.

## [3.0.0]

### Added

- *All* shows every SVG on the phone, including the samples and the files kept
  inside the app by older versions. Those become real files in the `SVG Gallery`
  folder as soon as file access is allowed.
- A pencil next to the name in the viewer, to rename without opening the editor.
- Updates install over the installed app: every published APK is signed with the
  same key and has a higher internal number than the one before.

### Changed

- New blue butterfly artwork in the gallery header, Android launcher and startup screen.
- Renaming an SVG always renames the real file on the phone.
- New downloads show up when you come back to the app, without pulling the list.
- *Restore samples* only brings back the ones that are missing.
- The gallery's subtitle is shorter, and the viewer no longer explains the light and
  dark buttons in a sentence.

### Fixed

Files:

- SVGs in `Android/media`, where WhatsApp keeps documents, were missing.
- Renaming a file and downloading another with the old name could mix the two up,
  so deleting one deleted the other.
- An edit made while the file was being saved was marked as saved.
- A file that could not be read was shared as an empty SVG.
- A rename could be undone on screen by a search for files already running.
- *Restore samples* without file access duplicated them on every tap.
- The *Light/Dark* filter ignored files that arrived after it was chosen.
- The selection count included files that were already gone.

Gallery:

- The top bar did not fit at the largest interface size.

Viewer:

- Loading never ended after deleting two files in a row, or when the open file
  changed on the phone.
- Going from the last SVG to the first marked all of them as recent.
- *Side by side* ignored play, pause and the seek bar.
- Full screen stood still when autoplay was off. It now has a play button.
- With *Repeat* on, animations that start after another one never started. With it
  off, the seek bar kept running after the end.

Editor:

- Confirming a layer's text of more than 24 letters cut it.
- A duplicated layer shared its light and dark colors and its `id` with the
  original.
- Changing the strength of an effect reset its length to 2 seconds.
- Changing the speed put animations with negative delays out of step.
- Outlines and taps missed shapes with their own `transform` or sizes in `px`.
- The *Before* side of the Colors tab kept playing.
- The Code tab marked `fill="freeze"` as a wrong color.
- Color names such as `peru`, and `hsl()`, were left out of the palette.
- A comment or an `@import` in the CSS hid the rule after it, and still pictures
  ignored `!important`.

### Removed

- Backups. Saving replaces the file; use *Duplicate* first to keep the original.
  Copies made by older versions are deleted.
- The *On phone* tab and *Import SVG*: everything is already in *All*.
- The phone icons on the cards and the viewer's automatic slideshow.
- The iOS and web versions. The app is Android only.
