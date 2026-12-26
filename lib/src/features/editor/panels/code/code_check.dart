import 'package:flutter/services.dart';
import 'package:svg_core/svg_core.dart';

import 'code_controller.dart';

/// What is wrong with a text: an error (the SVG is broken) or hints (it works
/// but a value looks wrong).
class CodeCheck {
  const CodeCheck._(this.error, this.hints, this.problems);

  /// Checks [text]: parser errors first, then values that look wrong.
  factory CodeCheck.of(String text) {
    final validation = validateSvg(text);
    final hints = [?validation.warning, ...lintSvgValues(text)];
    return CodeCheck._(validation.issue, hints, _underlines(text, validation.issue, hints));
  }

  final SvgIssue? error;
  final List<SvgIssue> hints;

  /// Where to underline (sorted, not overlapping).
  final List<CodeProblem> problems;

  /// The issue to talk about: the error, else the hint number [hint].
  SvgIssue? shown(int hint) => error ?? (hints.isEmpty ? null : hints[hint % hints.length]);

  /// How many hints there are besides the one shown.
  int get more => error == null && hints.isNotEmpty ? hints.length - 1 : 0;

  static List<CodeProblem> _underlines(String text, SvgIssue? error, List<SvgIssue> hints) {
    final found = <CodeProblem>[];
    for (final issue in [?error, ...hints]) {
      final range = svgIssueRange(text, issue);
      if (range == null || range.$2 <= range.$1) continue;
      found.add(
        CodeProblem(
          TextRange(start: range.$1, end: range.$2.clamp(0, text.length)),
          error: identical(issue, error),
        ),
      );
    }
    found.sort((a, b) => a.range.start.compareTo(b.range.start));
    final clean = <CodeProblem>[];
    for (final problem in found) {
      if (clean.isEmpty || problem.range.start >= clean.last.range.end) clean.add(problem);
    }
    return clean;
  }
}
