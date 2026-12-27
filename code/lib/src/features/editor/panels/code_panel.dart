import 'dart:async';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:svg_core/svg_core.dart';

import '../../../app_scope.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import 'code/code_box.dart';
import 'code/code_buttons.dart';
import 'code/code_check.dart';
import 'code/code_controller.dart';
import 'code/code_problem_bar.dart';
import 'code/code_search_bar.dart';
import 'code/keep_indent_formatter.dart';

export 'code/code_controller.dart';
export 'code/keep_indent_formatter.dart';

/// Source editor with highlighting, line numbers, optional wrapping, a font
/// size slider and formatting. Typing is only validated and applied to the
/// preview when the user taps Apply (or Format).
class CodePanel extends StatefulWidget {
  const CodePanel({super.key, required this.editor});

  final EditorController editor;

  @override
  State<CodePanel> createState() => _CodePanelState();
}

class _CodePanelState extends State<CodePanel> {
  late final _code = SvgCodeController(text: widget.editor.code);

  /// The text the field held when it was last loaded from the editor or
  /// applied to it. Typing moves the field away from it; that is "pending".
  /// (Comparing with the wrapped document instead would flag an edit whenever
  /// the line width changes, and wrapping again can move a break.)
  late String _loaded = widget.editor.code;
  final _vertical = ScrollController();
  final _horizontal = ScrollController();
  late int _revision;
  var _wrap = false;
  var _fontSize = 11.0;
  var _checkedAuto = false;

  /// The search bar under the buttons, its text and the match being shown.
  var _searching = false;
  final _query = TextEditingController();
  var _matchIndex = 0;

  /// What the live check found in the text. Checked again a moment after
  /// typing stops, which is cheap: one read of the text.
  late CodeCheck _checked;
  var _hintIndex = 0;
  Timer? _checkTimer;
  static const _checkDelay = Duration(milliseconds: 500);

  /// True from an edit until the next check: what [_checked] says is old.
  var _stale = false;

  /// Shows "Applied" in the button for a moment after text is applied.
  var _justApplied = false;
  Timer? _appliedTimer;

  /// What was last reported to the editor, so Save can explain itself.
  bool _reportedPending = false;
  SvgIssue? _reportedError;

  /// Width of the text area, in characters, used to break long lines.
  var _columns = 0;

  /// [code] as the field shows it: with wrapping on, long lines are really
  /// broken (continuing with a deeper indent), so the indent survives.
  String _view(String code) => _wrap && _columns > 0 ? wrapSvgLines(code, _columns) : code;

  /// Changes [change] and re-lays out the text, unless the user has typed
  /// something that was not applied yet.
  void _relayout(VoidCallback change) {
    final pending = _hasPending;
    setState(change);
    if (!pending) {
      _load(_view(widget.editor.code));
      _check();
    }
  }

  bool get _auto => AppScope.of(context).settings.value.autoFormatCode;

  @override
  void initState() {
    super.initState();
    _revision = widget.editor.revision;
    widget.editor.flushCode = _flush;
    _check();
  }

  /// Applies the typed text when it is valid (nothing happens when it is
  /// broken: it is never applied). Used before saving and when leaving.
  void _flush() {
    if (!_hasPending) return;
    final text = _code.text;
    if (validateSvg(text).isValid) {
      widget.editor.updateCode(text);
      _loaded = text;
    }
    _check();
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedAuto) {
      _checkedAuto = true;
      _autoFormat();
    }
  }

  @override
  void didUpdateWidget(covariant CodePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editor.revision != _revision) {
      _revision = widget.editor.revision;
      _load(_view(widget.editor.code));
      _check();
      _autoFormat();
    }
  }

  /// With automatic formatting on, brings the document to one tag per line.
  /// Never touches text the user is still typing, and is a no-op once the
  /// document is already formatted. Deferred: the editor notifies listeners.
  void _autoFormat() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_auto || _hasPending) return;
      final formatted = formatSvg(widget.editor.code);
      if (formatted != null && formatted != widget.editor.code) widget.editor.formatCode();
    });
  }

  @override
  void dispose() {
    // Keep typing that has not reached the editor yet (e.g. when switching
    // tabs). Deferred because listeners must not rebuild during disposal.
    final pending = _code.text;
    final editor = widget.editor;
    if (editor.flushCode == _flush) editor.flushCode = null;
    if (_hasPending) Future.microtask(() => editor.updateCode(pending));
    _code.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    _query.dispose();
    _checkTimer?.cancel();
    _appliedTimer?.cancel();
    Future.microtask(() => editor.setCodeState(pending: false));
    super.dispose();
  }

  bool get _hasPending => _code.text != _loaded;

  /// Puts [text] in the field as the state the editor has.
  void _load(String text) {
    _code.text = text;
    _loaded = text;
  }

  /// Tells the editor whether typed text is waiting and what is wrong with it,
  /// so the Save button can say why it will not save. Done after the frame:
  /// the editor must not notify while this panel is building.
  void _reportToEditor() {
    final pending = _hasPending;
    final error = _stale ? null : _checked.error;
    if (pending == _reportedPending && identical(error, _reportedError)) return;
    _reportedPending = pending;
    _reportedError = error;
    final editor = widget.editor;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) editor.setCodeState(pending: pending, error: error);
    });
  }

  /// Checks the text now and underlines what is wrong.
  void _check() {
    _checked = CodeCheck.of(_code.text);
    _hintIndex = 0;
    _stale = false;
    _code.problems = _checked.problems;
  }

  SvgIssue? get _shown => _checked.shown(_hintIndex);

  List<TextRange> _findMatches() => _searching ? findInCode(_code.text, _query.text) : const [];

  /// Called on every edit: the old underlines no longer sit where the
  /// problems are, so they go at once; the check runs when typing pauses.
  void _typed() {
    _code.problems = const [];
    _stale = true;
    _justApplied = false;
    _checkTimer?.cancel();
    _checkTimer = Timer(_checkDelay, () {
      if (mounted) setState(_check);
    });
  }

  /// "Applied" in the button for a moment.
  void _flashApplied() {
    _appliedTimer?.cancel();
    setState(() => _justApplied = true);
    _appliedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _justApplied = false);
    });
  }

  /// Jumps to the problem in the bar; for hints, each tap goes to the next.
  void _goToProblem() {
    final issue = _shown;
    if (issue == null) return;
    final range = svgIssueRange(_code.text, issue);
    if (range != null) _scrollToOffset(range.$1);
    if (_checked.more > 0) {
      setState(() => _hintIndex = (_hintIndex + 1) % _checked.hints.length);
    }
  }

  /// Rewrites the color in the bar from `#AARRGGBB` to the SVG `#RRGGBBAA`.
  void _convertColor() {
    final issue = _shown;
    final range = issue == null ? null : svgIssueRange(_code.text, issue);
    if (range == null) return;
    final text = _code.text;
    final converted = svgArgbToRgba(text.substring(range.$1, range.$2));
    if (converted == null) return;
    _code.text = text.replaceRange(range.$1, range.$2, converted);
    _typed();
    setState(_check);
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      _matchIndex = 0;
    });
    if (_searching) _scrollToMatch();
  }

  void _go(int step) {
    final count = _findMatches().length;
    if (count == 0) return;
    setState(() => _matchIndex = (_matchIndex + step) % count);
    _scrollToMatch();
  }

  /// Brings the current match into view.
  void _scrollToMatch() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final found = _findMatches();
      if (found.isEmpty) return;
      _scrollToOffset(found[_matchIndex.clamp(0, found.length - 1)].start);
    });
  }

  /// Scrolls the code so the character at [offset] sits a third of the way
  /// down the box (and a third across, when lines are not wrapped).
  void _scrollToOffset(int offset) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_vertical.hasClients) return;
      final before = _code.text.substring(0, offset.clamp(0, _code.text.length));
      final line = '\n'.allMatches(before).length;
      final column = before.length - (before.lastIndexOf('\n') + 1);
      final lineHeight = _fontSize * 1.45;
      final top = 10 + line * lineHeight - _vertical.position.viewportDimension / 3;
      _vertical.animateTo(
        top.clamp(0, _vertical.position.maxScrollExtent),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
      if (!_wrap && _horizontal.hasClients) {
        final x = column * _fontSize * 0.6 - _horizontal.position.viewportDimension / 3;
        _horizontal.animateTo(
          x.clamp(0, _horizontal.position.maxScrollExtent),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _apply() {
    if (_auto) {
      // The typed text is formatted as it is applied.
      final formatted = formatSvg(_code.text);
      if (formatted != null) _code.text = _view(formatted);
    }
    widget.editor.updateCode(_code.text);
    _loaded = _code.text;
    _checkTimer?.cancel();
    setState(_check);
    // Problems are told under the code; a clean apply shows in the button.
    if (widget.editor.validation.isValid) _flashApplied();
  }

  void _format() {
    _apply();
    if (widget.editor.validation.isValid) widget.editor.formatCode();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = GalleryColors.of(context);
    _code.colors = colors;
    final style = codeStyle(_fontSize, colors.codeText);
    _reportToEditor();
    final found = _findMatches();
    if (_matchIndex >= found.length) _matchIndex = 0;
    _code
      ..matches = found
      ..current = found.isEmpty ? -1 : _matchIndex;

    final field = TextField(
      key: const Key('code-field'),
      controller: _code,
      inputFormatters: const [KeepIndentFormatter()],
      onChanged: (_) {
        setState(() {});
        _typed();
      },
      maxLines: null,
      style: style,
      keyboardType: TextInputType.multiline,
      autocorrect: false,
      enableSuggestions: false,
      decoration: const InputDecoration.collapsed(hintText: null),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Side padding 16 + 16, text padding 10 + 10, border 2, and a column
        // of slack so the field never wraps a line again by itself (which
        // would put the rest at the left margin, losing the indent).
        final glyph = glyphWidth(style);
        _columns = glyph > 0 ? math.max(((constraints.maxWidth - 54) / glyph).floor() - 1, 0) : 0;
        return _body(l10n, style, field, found.length);
      },
    );
  }

  Widget _body(AppLocalizations l10n, TextStyle style, Widget field, int found) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton(
                      style: compactButton,
                      onPressed: _format,
                      child: Text(l10n.formatCode),
                    ),
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      labelPadding: const EdgeInsets.only(right: 4),
                      avatar: Icon(
                        Icons.wrap_text_rounded,
                        size: 18,
                        color: _wrap ? Colors.white : null,
                      ),
                      label: Text(
                        l10n.wrapLines,
                        style: TextStyle(color: _wrap ? Colors.white : null),
                      ),
                      selected: _wrap,
                      side: BorderSide(color: Theme.of(context).colorScheme.outline),
                      onSelected: (value) => _relayout(() => _wrap = value),
                    ),
                    IconButton(
                      key: const Key('code-search'),
                      tooltip: l10n.searchCode,
                      visualDensity: VisualDensity.compact,
                      isSelected: _searching,
                      onPressed: _toggleSearch,
                      icon: const Icon(Icons.search_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              ApplyCodeButton(
                pending: _hasPending,
                applied: _justApplied,
                hasError: _checked.error != null && !_stale,
                onApply: _apply,
                onShowError: _goToProblem,
              ),
            ],
          ),
          if (_searching)
            CodeSearchBar(
              query: _query,
              count: found,
              index: _matchIndex,
              onChanged: () {
                setState(() => _matchIndex = 0);
                _scrollToMatch();
              },
              onStep: _go,
              onClose: _toggleSearch,
            ),
          SliderField(
            label: l10n.fontSize,
            value: _fontSize,
            min: 7,
            max: 24,
            unit: 'pt',
            onChanged: (v) => _relayout(() => _fontSize = v.roundToDouble()),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: CodeBox(
              vertical: _vertical,
              horizontal: _horizontal,
              wrap: _wrap,
              lines: '\n'.allMatches(_code.text).length + 1,
              style: style,
              child: field,
            ),
          ),
          if (_shown case final issue?)
            CodeProblemBar(
              issue: issue,
              isError: _checked.error != null,
              more: _checked.more,
              onGo: _goToProblem,
              onConvert: _convertColor,
            ),
        ],
      ),
    );
  }
}
