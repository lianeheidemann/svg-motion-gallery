# Project guide

SVG Gallery is a Flutter app, Android only, that shows, plays and edits the SVG
files on the phone. This file is for whoever changes the code, person or agent.
What the app does for its users is in [README.md](README.md).

## Where things are

```text
code/                      the app; run every command from here
  lib/src/
    features/              one folder per screen: gallery, viewer, editor, settings
    state/                 controllers (ChangeNotifier)
    data/                  models, settings and storage
    services/              phone files and sharing
    widgets/               widgets used by more than one screen
    l10n/                  texts: app_pt.arb (template) and app_en.arb
  packages/
    design_system/         theme, spacing and widgets that know nothing about SVG
    svg_view/              draws and plays an SVG
    svg_core/              reads and edits SVG text; pure Dart
  assets/svgs/             samples; every .svg here ships with the app
  test/                    app tests, with helpers in test/support/
  tool/                    scripts used here and in CI
docs/                      pictures of the README
.github/                   CI and release
```

## Commands

Flutter's version is pinned in `.github/actions/setup-flutter/action.yml`.

```bash
cd code
flutter pub get
flutter gen-l10n           # after changing an .arb file
flutter run                # needs an Android device or emulator
./tool/check.sh            # format, analysis and every test: what CI runs
```

`check.sh` must pass before a push. The page width is 100 and analyzer infos
fail the build.

## Rules

1. **Dependencies only point down:** `lib` → `design_system` and `svg_view` →
   `svg_core`. A screen may open another one, but shares widgets with it only
   through `lib/src/widgets/`.
2. **SVG text is edited only in `svg_core`,** by functions that take a `String`
   and return a new one. Widgets never build or cut SVG with string operations.
3. **Texts live only in the ARB files,** in both languages. A test fails on a
   text nobody uses.
4. **Screens get what they need from `AppScope.of(context)`,** never from a
   global. Tests replace it with `testServices`.
5. **The file on the phone is the truth.** Rename, edit and delete change the
   real file. There are no backups, so anything that destroys work asks first.
6. **Check `mounted` after every `await`** before using `context` or `setState`.
7. **Never commit secrets.** The signing key exists only as repository secrets.
8. **A bug fix starts with a test that fails** without it.
9. Comments say why, not what. Delete code nobody uses.

## Building an interface

### Where it goes

| You are making | Put it in |
|---|---|
| A screen | `lib/src/features/<name>/<name>_screen.dart` |
| A part of one screen | the same folder, in its own file |
| An editor tab | `lib/src/features/editor/panels/<name>_panel.dart`, plus `EditorTab` and `EditorTabBar` in `editor_tabs.dart` and the panel in `editor_screen.dart` |
| A widget two screens use | `lib/src/widgets/` |
| A widget with no app or SVG knowledge | `packages/design_system/` |

Split a file when it holds a second idea, usually past 400 lines. Rules and
calculations go to a plain class with its own test, not into `build`.

### What to use

Look here before writing a widget. `design_system.dart` exports all of the first
group.

| Need | Use |
|---|---|
| A titled group of controls | `SectionCard` |
| A number | `SliderField` (`RulerSlider` for fine steps) |
| On or off | `SettingSwitchTile` |
| One of a few options | `ScrollableChipBar`, `AdjustTabs`, `PillTabs` |
| A color | `ColorSwatchPicker`, `ColorPaletteGrid`, `HslColorEditor`, `ColorAreaPicker` |
| A gradient | `GradientBar` |
| Name and value rows | `KeyValueTable` |
| Valid, warning or error line | `StatusBanner` |
| Nothing to show | `EmptyState` |
| The surface behind a drawing | `Stage` |
| A short message | `ScaffoldMessenger.of(context).showNotice(...)` |
| A question | `showConfirmDialog`, `showChoiceDialog`, `showTextInputDialog` |
| A still or playing SVG | `SvgPreview` |
| The menu of an SVG file | `SvgActionsMenu` |

### Look

- **Spacing:** `AppSpacing` `xs` 4, `sm` 8, `md` 12, `lg` 16, `xl` 24. The page
  margin is `pageGutter` (16), cards are `md` apart, and corners are `radius`
  (16) or `radiusSmall` (12).
- **Colors:** `Theme.of(context).colorScheme` first, then
  `GalleryColors.of(context)`: `muted` for secondary text, `success`, `danger`,
  `sun` and `moon` for light and dark versions. No fixed color in a widget; only
  a palette the user picks from may hold them.
- **Text:** styles from `Theme.of(context).textTheme`, never a font size alone.
- **Icons:** the `_rounded` or `_outlined` Material icons.
- **One main action** per screen or dialog (`FilledButton`); the others are
  `OutlinedButton` or `TextButton`. Actions that destroy something pass
  `destructive: true`.
- **Words:** short, in sentence case. A button says what it does ("Delete"), an
  error says what to do next.

### States

Every interface handles all that apply:

| State | How |
|---|---|
| Loading | `CircularProgressIndicator` in a `Center`; keep what was already on screen |
| Empty | `EmptyState`, with the action that fills it when there is one |
| Error | what happened, in `danger`, and a way to try again |
| Disabled | `onPressed: null` or `onChanged: null`; the control stays visible |
| Working | disable the button that started it, so it cannot run twice |

### Accessibility

- `tooltip` on every icon button, `Semantics(label:)` on every custom control.
- Touch areas of at least 44 × 44.
- Color never carries a meaning alone: add an icon or a text.
- The interface size goes from 50% to 120% and the phone's font can be larger:
  use `Expanded`, `Wrap` and `maxLines`, not fixed widths.

### Screen template

```dart
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../l10n/l10n.dart';

/// One sentence: what the person does here.
class ExampleScreen extends StatelessWidget {
  const ExampleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final library = AppScope.of(context).library;
    final muted = TextStyle(color: GalleryColors.of(context).muted);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.exampleTitle),
            Text(l10n.exampleSubtitle, style: Theme.of(context).textTheme.bodySmall?.merge(muted)),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) {
            final documents = library.documents;
            if (documents.isEmpty) {
              return EmptyState(icon: Icons.image_outlined, title: l10n.exampleEmpty);
            }
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.pageGutter),
              children: [
                SectionCard(
                  icon: Icons.description_outlined,
                  title: l10n.exampleSection,
                  children: [for (final document in documents) Text(document.name)],
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  key: const Key('example-refresh'),
                  onPressed: library.refreshDevice,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l10n.exampleAction),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
```

### Editor panel template

A panel reads the document from the `EditorController` and writes through it.
Dragging calls `preview`, which is not saved in the undo history; letting go
calls `apply` or `commit`, which is one step of undo.

```dart
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:svg_core/svg_core.dart';

import '../../../l10n/l10n.dart';
import '../editor_controller.dart';

/// Opacity of the selected layer.
class ExamplePanel extends StatefulWidget {
  const ExamplePanel({super.key, required this.editor});

  final EditorController editor;

  @override
  State<ExamplePanel> createState() => _ExamplePanelState();
}

class _ExamplePanelState extends State<ExamplePanel> {
  /// The value under the finger, until it is let go.
  double? _live;

  SvgEditResult _edit(double percent) {
    final editor = widget.editor;
    final now = SvgTransformEdit.read(editor.svg, editor.selection);
    return SvgTransformEdit.apply(
      editor.svg,
      editor.selection,
      now.copyWith(opacity: percent / 100),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editor = widget.editor;
    final enabled = editor.selection != null;
    final saved = SvgTransformEdit.read(editor.svg, editor.selection).opacity * 100;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        SectionCard(
          icon: Icons.opacity_rounded,
          title: l10n.exampleTitle,
          children: [
            if (!enabled)
              Text(l10n.selectLayerHint, style: TextStyle(color: GalleryColors.of(context).muted)),
            SliderField(
              key: const Key('example-opacity'),
              label: l10n.exampleOpacity,
              value: _live ?? saved,
              min: 0,
              max: 100,
              unit: '%',
              onChanged: enabled
                  ? (value) {
                      setState(() => _live = value);
                      editor.preview(_edit(value).svg);
                    }
                  : null,
              onChangeEnd: enabled
                  ? (value) {
                      _live = null;
                      editor.apply(_edit(value));
                    }
                  : null,
            ),
          ],
        ),
      ],
    );
  }
}
```

### Test template

Give a `Key` to every control a test needs. The helpers are in `test/support/`.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app.dart';

void main() {
  testWidgets('settings: the size goes back to the default', (tester) async {
    final services = await testServices(tester);
    await pumpApp(tester, services);
    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ui-scale-reset')));
    await tester.pumpAndSettle();
    expect(services.settings.value.uiScale, 0.8);
  });
}
```

### Before calling it done

- [ ] Uses the widgets, spacing and colors above; nothing fixed by hand
- [ ] Texts in `app_pt.arb` and `app_en.arb`, and they fit in both
- [ ] Every state that applies: loading, empty, error, disabled, working
- [ ] Light and dark themes; interface size at 50% and 120%
- [ ] Tooltips, labels and 44 × 44 touch areas
- [ ] Destructive actions ask first
- [ ] Tests for what it does and for what it does when it fails
- [ ] `./tool/check.sh` passes
- [ ] `CHANGELOG.md`, and `README.md` if what the app does changed

## Commits and versions

- Work on `develop`; `main` holds what was approved. One subject per commit, in
  the imperative ("Fix the seek bar after the end").
- Describe what users notice in [CHANGELOG.md](CHANGELOG.md), under the version
  being prepared.
- `version` in `code/pubspec.yaml` is the only place the number is written: first
  number when the app works in a different way, second for a feature added or
  removed, third for fixes.
- Only the *Release* workflow publishes. See [Releasing](README.md#releasing).
