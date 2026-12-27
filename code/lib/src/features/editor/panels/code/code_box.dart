import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

const _fonts = ['RobotoMono', 'Menlo', 'Courier New', 'Courier'];

/// How the source is written at [fontSize].
TextStyle codeStyle(double fontSize, Color color) => TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: _fonts,
  fontSize: fontSize,
  height: 1.45,
  color: color,
);

/// The real width of one monospace character in [style].
double glyphWidth(TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: 'M' * 20, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width / 20;
  painter.dispose();
  return width;
}

/// The framed, scrollable area around the code field [child], with line
/// numbers when long lines are not wrapped.
class CodeBox extends StatelessWidget {
  const CodeBox({
    super.key,
    required this.vertical,
    required this.horizontal,
    required this.wrap,
    required this.lines,
    required this.style,
    required this.child,
  });

  final ScrollController vertical;
  final ScrollController horizontal;
  final bool wrap;
  final int lines;
  final TextStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = GalleryColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.codeBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
        child: SingleChildScrollView(
          controller: vertical,
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!wrap)
                Container(
                  padding: const EdgeInsets.only(left: 8, right: 10),
                  child: Text(
                    List.generate(lines, (i) => '${i + 1}').join('\n'),
                    textAlign: TextAlign.right,
                    style: style.copyWith(color: colors.codeGutter),
                  ),
                ),
              Expanded(
                child: wrap
                    ? Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: child)
                    // The app scroll behavior adds the draggable scrollbar.
                    : LayoutBuilder(
                        builder: (context, constraints) => SingleChildScrollView(
                          controller: horizontal,
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(right: 16, bottom: 12),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: constraints.maxWidth - 16),
                            child: IntrinsicWidth(child: child),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
