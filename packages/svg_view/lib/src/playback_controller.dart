import 'dart:async';
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';

/// Implemented by renderers that can execute playback commands.
abstract interface class SvgPlaybackTarget {
  void invoke(String method, [List<Object?> arguments]);
}

/// Controls and observes the animation of an interactive `SvgView`.
///
/// Renderers without scripting (the static fallback) never attach, so
/// [isAttached] stays false and commands are ignored.
class SvgPlaybackController extends ChangeNotifier {
  SvgPlaybackController({this.cycle, bool autoplay = true}) : _playing = autoplay;

  /// Length of one animation cycle (from `SvgMetadata.cycleDuration`).
  Duration? cycle;

  /// Whether the animation starts over at the end of the [cycle].
  bool loops = true;

  /// The views driven together (light and dark side by side). Only the first
  /// one is listened to and measured.
  final _targets = <SvgPlaybackTarget>[];
  SvgPlaybackTarget? get _target => _targets.firstOrNull;

  void _invokeAll(String method, [List<Object?> arguments = const []]) {
    for (final target in _targets) {
      target.invoke(method, arguments);
    }
  }

  bool _playing;
  double _seconds = 0;

  /// Time since the last report or command; the renderer reports only every
  /// 200 ms, so the UI extrapolates from it to move smoothly in between.
  final _sinceReport = Stopwatch()..start();

  /// The renderer's next report after a seek may still carry the time from
  /// before it; reports in this window are ignored so a slider being dragged
  /// is not pulled back by them.
  static const _seekSettle = Duration(milliseconds: 400);
  final _sinceSeek = Stopwatch();

  List<int>? _selection;
  List<List<int>> _also = const [];
  List<Rect> _selectionBoxes = const [];

  /// Where the selected element is drawn, as fractions (0..1) of the rendered
  /// view, or null when nothing is selected or the renderer cannot tell
  /// (renderers without scripting never report it).
  Rect? get selectionBounds => _selectionBoxes.firstOrNull;

  /// Where the selected element and the [selectElement] `also` ones are
  /// drawn (the selected one first); the ones the renderer cannot find are
  /// left out.
  List<Rect> get selectionBoxes => _selectionBoxes;

  /// Asks the renderer to track the element at [indices] (child indices from
  /// the `<svg>` root); null clears it. [also] are more elements to outline
  /// (multi-selection).
  void selectElement(List<int>? indices, {List<List<int>> also = const []}) {
    final extra = indices == null ? const <List<int>>[] : also;
    if (listEquals(indices, _selection) && _sameElements(extra, _also)) return;
    _selection = indices == null ? null : List.unmodifiable(indices);
    _also = [for (final path in extra) List.unmodifiable(path)];
    _selectionBoxes = const [];
    _invokeAll('select', [_selection, _also]);
    notifyListeners();
  }

  static bool _sameElements(List<List<int>> a, List<List<int>> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!listEquals(a[i], b[i])) return false;
    }
    return true;
  }

  Completer<Rect?>? _measuring;

  /// Measures what is drawn, in the svg's own units ([Rect] of x, y, width,
  /// height), or null when nothing is drawn or the renderer cannot measure
  /// (no scripting). With a [cycle], every animation is stepped through that
  /// length of time in [samples] steps and the boxes are joined, so what
  /// moves counts everywhere it goes. The playback position is kept.
  Future<Rect?> measureContent({Duration? cycle, int samples = 24}) {
    final target = _target;
    if (target == null) return Future.value();
    _measuring?.complete();
    final done = _measuring = Completer<Rect?>();
    final seconds = cycle == null ? 0 : cycle.inMicroseconds / Duration.microsecondsPerSecond;
    target.invoke('measure', [seconds, samples]);
    return done.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        if (identical(_measuring, done)) _measuring = null;
        return null;
      },
    );
  }

  /// How far the selected element has to move, in the units of its parent, to
  /// line up with the canvas: [horizontal] and [vertical] are `start`,
  /// `center`, `end` or empty to leave that axis alone. Null when nothing is
  /// selected or the renderer cannot tell.
  Future<Offset?> alignmentOffset({String horizontal = '', String vertical = ''}) {
    final target = _target;
    if (target == null || _selection == null) return Future.value();
    _measuring?.complete();
    final done = _measuring = Completer<Rect?>();
    target.invoke('alignSelection', [horizontal, vertical]);
    return done.future
        .timeout(
          const Duration(seconds: 5),
          onTimeout: () {
            if (identical(_measuring, done)) _measuring = null;
            return null;
          },
        )
        .then((box) => box == null ? null : Offset(box.left, box.top));
  }

  /// Called by renderers with the answer to [measureContent].
  @internal
  void reportMeasure(List<double>? box) {
    final pending = _measuring;
    _measuring = null;
    final valid = box != null && box.length == 4;
    pending?.complete(valid ? Rect.fromLTWH(box[0], box[1], box[2], box[3]) : null);
  }

  bool get isAttached => _target != null;
  bool get isPlaying => _playing;

  /// Seconds reported by the document timeline.
  double get seconds => _seconds;

  /// Position inside the current cycle, 0..1.
  double get progress => _fraction(_seconds);

  /// Like [progress] but advanced by the time elapsed since the last report
  /// while playing, so a slider driven by it glides instead of stepping.
  double get smoothProgress => _fraction(_now);

  double get _now =>
      _seconds + (_playing && isAttached ? _sinceReport.elapsedMicroseconds / 1e6 : 0);

  double _fraction(double seconds) {
    final length = cycle == null ? 0 : cycle!.inMicroseconds / Duration.microsecondsPerSecond;
    if (length <= 0) return 0;
    return loops ? (seconds % length) / length : (seconds / length).clamp(0.0, 1.0);
  }

  void play() {
    _playing = true;
    _invokeAll('play');
    notifyListeners();
  }

  void pause() {
    _playing = false;
    _invokeAll('pause');
    notifyListeners();
  }

  void toggle() => _playing ? pause() : play();

  /// Jumps to [fraction] (0..1) of the cycle.
  void seekFraction(double fraction) {
    final length = cycle == null ? 0 : cycle!.inMicroseconds / Duration.microsecondsPerSecond;
    final seconds = fraction.clamp(0, 1) * length;
    _seconds = seconds.toDouble();
    _sinceReport.reset();
    _sinceSeek
      ..reset()
      ..start();
    _invokeAll('seek', [seconds]);
    notifyListeners();
  }

  void restart() {
    _playing = true;
    _seconds = 0;
    _sinceReport.reset();
    _invokeAll('restart');
    notifyListeners();
  }

  /// Called by renderers when they are ready. One that joins another starts
  /// where that one is.
  @internal
  void attach(SvgPlaybackTarget target) {
    if (!_targets.contains(target)) _targets.add(target);
    if (!identical(target, _target)) target.invoke('seek', [_now]);
    target.invoke(_playing ? 'play' : 'pause');
    if (_selection != null) target.invoke('select', [_selection, _also]);
  }

  @internal
  void detach(SvgPlaybackTarget target) => _targets.remove(target);

  /// Called by renderers with the timeline state. What comes [from] a view
  /// other than the first one is ignored.
  @internal
  void report({
    required double seconds,
    required bool paused,
    List<double>? box,
    SvgPlaybackTarget? from,
  }) {
    if (from != null && !identical(from, _target)) return;
    final settling = _sinceSeek.isRunning && _sinceSeek.elapsed < _seekSettle;
    final next = settling ? _seconds : seconds;
    // Four numbers (left, top, right, bottom) per outlined element.
    final bounds = _selection == null || box == null || box.length < 4 || box.length % 4 != 0
        ? const <Rect>[]
        : [
            for (var i = 0; i < box.length; i += 4)
              Rect.fromLTRB(box[i], box[i + 1], box[i + 2], box[i + 3]),
          ];
    final boundsChanged = !listEquals(bounds, _selectionBoxes);
    _selectionBoxes = bounds;
    final changed = (next - _seconds).abs() > 0.001 || paused == _playing || boundsChanged;
    _seconds = next;
    if (!settling) _sinceReport.reset();
    _playing = !paused;
    if (changed) notifyListeners();
  }
}
