# Changelog

What changed in each version of the app, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the numbers follow
[Semantic Versioning](https://semver.org/): a new first number means something
was removed or works differently, the second a new feature, the third only fixes.

Versions before 3.0.0 are described in the
[releases](https://github.com/lianeheidemann/svg-motion-gallery/releases).

## [3.0.0]

### Added

- *All* shows every SVG on the phone, including the samples and the files kept
  inside the app by older versions. Those become real files in the `SVG Gallery`
  folder as soon as file access is allowed.
- A pencil next to the name in the viewer, to rename without opening the editor.
- Updates install over the installed app: every published APK is signed with the
  same key and has a higher internal number than the one before.

### Changed

- Renaming an SVG always renames the real file on the phone.
- The gallery's subtitle is shorter.

### Removed

- The *On phone* tab and *Import SVG*: everything is already in *All*.
- The phone icons on the cards and the viewer's automatic slideshow.
- The iOS and web versions. The app is Android only.
