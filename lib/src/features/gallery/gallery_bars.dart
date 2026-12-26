import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../widgets/app_bar_toggles.dart';
import '../settings/settings_screen.dart';

const _height = 68.0;

/// The gallery's bar: logo, pause all, search, theme, language and settings.
class GalleryBar extends StatelessWidget implements PreferredSizeWidget {
  const GalleryBar({
    super.key,
    required this.paused,
    required this.searching,
    required this.onTogglePause,
    required this.onToggleSearch,
  });

  final bool paused;
  final bool searching;
  final VoidCallback onTogglePause;
  final VoidCallback onToggleSearch;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return AppBar(
      toolbarHeight: _height,
      titleSpacing: AppSpacing.pageGutter,
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset('assets/icon/app_logo.png', width: 38, height: 38),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.appTitle, overflow: TextOverflow.ellipsis),
                Text(
                  l10n.gallerySubtitle,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: GalleryColors.of(context).muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          key: const Key('pause-all'),
          tooltip: paused ? l10n.resumeAll : l10n.pauseAll,
          onPressed: onTogglePause,
          icon: Icon(
            paused ? Icons.play_circle_outline_rounded : Icons.pause_circle_outline_rounded,
          ),
        ),
        IconButton(
          tooltip: searching ? l10n.closeSearch : l10n.search,
          onPressed: onToggleSearch,
          icon: Icon(searching ? Icons.close_rounded : Icons.search_rounded),
        ),
        const ThemeToggleButton(),
        const LanguageToggleButton(),
        IconButton(
          tooltip: l10n.settingsTitle,
          onPressed: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
          icon: const Icon(Icons.settings_outlined),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

/// Replaces [GalleryBar] while cards are selected.
class SelectionBar extends StatelessWidget implements PreferredSizeWidget {
  const SelectionBar({
    super.key,
    required this.count,
    required this.onClear,
    required this.onSelectAll,
    required this.onDelete,
  });

  final int count;
  final VoidCallback onClear;
  final VoidCallback onSelectAll;
  final VoidCallback onDelete;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppBar(
      toolbarHeight: _height,
      leading: IconButton(
        tooltip: l10n.close,
        onPressed: onClear,
        icon: const Icon(Icons.close_rounded),
      ),
      title: Text(l10n.selectedCount(count)),
      actions: [
        IconButton(
          tooltip: l10n.selectAll,
          onPressed: onSelectAll,
          icon: const Icon(Icons.select_all_rounded),
        ),
        IconButton(
          key: const Key('delete-selected'),
          tooltip: l10n.deleteSelected,
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline_rounded),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}
