import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../l10n/l10n.dart';
import '../../services/device_storage.dart';
import '../../state/library_controller.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/notices.dart';
import '../viewer/viewer_screen.dart';
import 'access_banner.dart';
import 'access_prompt.dart';
import 'gallery_bars.dart';
import 'gallery_empty_state.dart';
import 'svg_card.dart';

/// Home screen: filters, search, the animated grid, the theme and language
/// toggles and every `.svg` found on the phone, with multi-select delete.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> with WidgetsBindingObserver {
  final _search = TextEditingController();
  final _grid = ScrollController();
  final _selected = <String>{};
  LibraryController? _library;
  Timer? _scrollIdle;
  var _searching = false;
  var _scrolling = false;

  /// "Pause all" button: stops every preview for now. Not a setting, so it is
  /// forgotten when the screen goes away.
  var _paused = false;
  var _promptStarted = false;
  var _bannerDismissed = false;

  bool get _selecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_library != null) return;
    _library = AppScope.of(context).library..addListener(_libraryChanged);
    _libraryChanged();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _library?.removeListener(_libraryChanged);
    _scrollIdle?.cancel();
    _search.dispose();
    _grid.dispose();
    super.dispose();
  }

  /// Back in the app: access may have been allowed, and files downloaded.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final library = _library;
    if (state != AppLifecycleState.resumed || library == null) return;
    if (library.supportsDevice) unawaited(library.refreshDevice());
  }

  /// Drops vanished files from the selection, and asks for file access the
  /// first time the app finds it is missing.
  void _libraryChanged() {
    final library = _library!;
    if (_selected.any((id) => library.byId(id) == null)) {
      setState(() => _selected.removeWhere((id) => library.byId(id) == null));
    }
    if (_promptStarted || library.isLoading || library.deviceAccess != DeviceAccess.denied) return;
    _promptStarted = true;
    unawaited(promptForDeviceAccess(context, library));
  }

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (!_searching) {
      _search.clear();
      AppScope.of(context).library.setQuery('');
    }
  }

  void _open(List<String> ids, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ViewerScreen(documentIds: ids, initialIndex: index),
      ),
    );
  }

  // ------------------------------------------------------------ selection

  void _toggle(String id) => setState(() {
    if (!_selected.remove(id)) _selected.add(id);
  });

  void _clearSelection() => setState(_selected.clear);

  void _selectAll() => setState(
    () => _selected
      ..clear()
      ..addAll(_library!.visible.map((document) => document.id)),
  );

  Future<void> _deleteSelected() async {
    final library = _library!;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final documents = [for (final id in _selected) ?library.byId(id)];
    if (documents.isEmpty) return;
    final onDevice = documents.where((document) => document.isOnDevice).length;
    final inLibrary = documents.length - onDevice;
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.deleteManyTitle(documents.length),
      message: [
        if (onDevice > 0) l10n.deleteManyDevice(onDevice),
        if (inLibrary > 0) l10n.deleteManyLibrary(inLibrary),
        if (onDevice > 0) l10n.cannotUndo,
      ].join('\n'),
      confirm: l10n.actionDelete,
      destructive: true,
    );
    if (!confirmed) return;
    final report = await library.deleteMany(documents);
    if (!mounted) return;
    setState(_selected.clear);
    messenger.showNotice(
      report.failed == 0
          ? l10n.deletedCount(report.deleted)
          : l10n.deletePartial(report.deleted, report.failed),
    );
  }

  // ------------------------------------------------------------ scrolling

  /// While the grid moves, cards that appear are drawn still and start
  /// animating shortly after it stops; cards already live are left alone.
  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification || notification is ScrollUpdateNotification) {
      _scrollIdle?.cancel();
      if (!_scrolling) setState(() => _scrolling = true);
    } else if (notification is ScrollEndNotification) {
      _scrollIdle?.cancel();
      _scrollIdle = Timer(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => _scrolling = false);
      });
    }
    return false;
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final library = AppScope.of(context).library;
    final l10n = context.l10n;
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clearSelection();
      },
      child: Scaffold(
        appBar: _selecting
            ? SelectionBar(
                count: _selected.length,
                onClear: _clearSelection,
                onSelectAll: _selectAll,
                onDelete: _deleteSelected,
              )
            : GalleryBar(
                paused: _paused,
                searching: _searching,
                onTogglePause: () => setState(() => _paused = !_paused),
                onToggleSearch: _toggleSearch,
              ),
        body: ListenableBuilder(
          listenable: library,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_searching)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    controller: _search,
                    autofocus: true,
                    onChanged: library.setQuery,
                    decoration: InputDecoration(
                      hintText: l10n.searchHint,
                      prefixIcon: const Icon(Icons.search_rounded),
                    ),
                  ),
                ),
              ScrollableChipBar<GalleryFilter>(
                selected: library.filter,
                onSelected: library.setFilter,
                options: [
                  ChipOption(GalleryFilter.all, l10n.filterAll),
                  ChipOption(GalleryFilter.favorites, l10n.filterFavorites),
                  ChipOption(GalleryFilter.recent, l10n.filterRecent),
                  ChipOption(GalleryFilter.adaptive, l10n.filterAdaptive),
                ],
              ),
              if (library.supportsDevice &&
                  library.deviceAccess == DeviceAccess.denied &&
                  !_bannerDismissed &&
                  !_selecting)
                AccessBanner(
                  onAllow: library.requestDeviceAccess,
                  onDismiss: () => setState(() => _bannerDismissed = true),
                ),
              if (library.isScanningDevice)
                Semantics(
                  label: l10n.deviceScanning,
                  child: const LinearProgressIndicator(minHeight: 2),
                ),
              Expanded(child: _content(library)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(LibraryController library) {
    final l10n = context.l10n;
    if (library.isLoading) return const Center(child: CircularProgressIndicator());
    final visible = library.visible;
    if (visible.isEmpty) return GalleryEmptyState(library: library);
    final ids = [for (final document in visible) document.id];
    final grid = GridView.builder(
      controller: _grid,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: .8,
      ),
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final document = visible[index];
        return SvgCard(
          key: ValueKey(document.id),
          document: document,
          selecting: _selecting,
          selected: _selected.contains(document.id),
          stillPreview: _scrolling,
          paused: _paused,
          onTap: () => _selecting ? _toggle(document.id) : _open(ids, index),
          onLongPress: () => _toggle(document.id),
        );
      },
    );
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: library.supportsDevice
          ? RefreshIndicator(
              onRefresh: library.refreshDevice,
              semanticsLabel: l10n.deviceScanning,
              child: grid,
            )
          : grid,
    );
  }
}
