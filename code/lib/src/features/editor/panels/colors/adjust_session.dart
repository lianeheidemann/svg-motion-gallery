import 'package:flutter/foundation.dart';
import 'package:svg_core/svg_core.dart';

import '../../../../color/color_adjust.dart';
import 'selection_painter.dart';

/// The adjustments of the ruler since it first changed the drawing. Every
/// result is worked out again from the drawing before them, so one can be
/// taken out alone and all of them can be put back.
class AdjustSession {
  /// The drawing before the first adjustment; null while there is none.
  String? _base;
  String? _result;
  List<ElementPath> _targets = const [];
  final _amounts = <ColorAdjustment, double>{};

  bool get isActive => _base != null;

  /// What each ruler shows: the total of that adjustment, in the order they
  /// were first used (missing means 0).
  Map<ColorAdjustment, double> get amounts => Map.of(_amounts);

  /// Ends the session when something else was edited or the selection moved:
  /// the adjustments are no longer the last thing done.
  void dropIfStale(String svg, List<ElementPath> targets) {
    if (_base == null || (svg == _result && listEquals(targets, _targets))) return;
    _base = null;
    _amounts.clear();
  }

  /// [svg] as it looks with [kind] at [amount], without keeping it.
  String preview(String svg, SelectionPainter painter, ColorAdjustment kind, double amount) =>
      _apply(_base ?? svg, painter, _with(kind, amount));

  /// Sets [kind] to [amount] (0 takes it out). Null when nothing changes.
  String? commit(String svg, SelectionPainter painter, ColorAdjustment kind, double amount) =>
      amount == 0 && !_amounts.containsKey(kind) ? null : _keep(svg, painter, _with(kind, amount));

  /// Takes every adjustment out.
  String reset(String svg, SelectionPainter painter) => _keep(svg, painter, const {});

  /// What the drawing became after a [commit] or a [reset] (the editor may
  /// rewrite the markup).
  void committed(String svg) => _result = svg;

  String _keep(String svg, SelectionPainter painter, Map<ColorAdjustment, double> amounts) {
    final base = _base ?? svg;
    _base = amounts.isEmpty ? null : base;
    _targets = painter.targets;
    _amounts
      ..clear()
      ..addAll(amounts);
    return _apply(base, painter, amounts);
  }

  Map<ColorAdjustment, double> _with(ColorAdjustment kind, double amount) {
    final out = Map.of(_amounts);
    if (amount == 0) {
      out.remove(kind);
    } else {
      out[kind] = amount;
    }
    return out;
  }

  static String _apply(
    String base,
    SelectionPainter painter,
    Map<ColorAdjustment, double> amounts,
  ) {
    var svg = base;
    for (final entry in amounts.entries) {
      svg = painter.adjust(svg, entry.key, entry.value);
    }
    return svg;
  }
}
