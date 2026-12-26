import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../services/device_storage.dart';
import '../../state/library_controller.dart';

/// Shown when no document matches the filter and the search: says why and,
/// when there is one, offers the way out.
class GalleryEmptyState extends StatelessWidget {
  const GalleryEmptyState({super.key, required this.library});

  final LibraryController library;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (library.query.isNotEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: l10n.emptySearchTitle,
        message: l10n.emptySearchMessage,
      );
    }
    return switch (library.filter) {
      GalleryFilter.favorites => EmptyState(
        icon: Icons.favorite_border_rounded,
        title: l10n.emptyFavoritesTitle,
        message: l10n.emptyFavoritesMessage,
      ),
      GalleryFilter.recent => EmptyState(
        icon: Icons.history_rounded,
        title: l10n.emptyRecentTitle,
        message: l10n.emptyRecentMessage,
      ),
      GalleryFilter.adaptive => EmptyState(
        icon: Icons.contrast_rounded,
        title: l10n.emptyAdaptiveTitle,
        message: l10n.emptyAdaptiveMessage,
      ),
      GalleryFilter.all => switch (library.deviceAccess) {
        DeviceAccess.denied => EmptyState(
          icon: Icons.sd_storage_outlined,
          title: l10n.emptyLibraryTitle,
          message: l10n.emptyDeviceDeniedMessage,
          action: FilledButton(
            onPressed: library.requestDeviceAccess,
            child: Text(l10n.deviceAllow),
          ),
        ),
        _ => EmptyState(
          icon: Icons.collections_outlined,
          title: l10n.emptyLibraryTitle,
          message: l10n.emptyLibraryMessage,
          action: library.supportsDevice
              ? FilledButton(onPressed: library.refreshDevice, child: Text(l10n.deviceSearchAgain))
              : null,
        ),
      },
    };
  }
}
