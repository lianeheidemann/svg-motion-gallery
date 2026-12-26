/// Parses an SMIL clock value (`2s`, `.75s`, `500ms`, `1.5`, `0:02`,
/// `00:01:30.5`, `1min`, `1h`) into seconds. Returns null for `indefinite`,
/// event-based values and anything else that is not a plain duration.
double? parseClockValue(String? raw) {
  if (raw == null) return null;
  final value = raw.trim();
  if (value.isEmpty) return null;
  final timed = RegExp(r'^(\d*\.?\d+)\s*(h|min|s|ms)?$').firstMatch(value);
  if (timed != null) {
    final number = double.parse(timed.group(1)!);
    return switch (timed.group(2)) {
      'h' => number * 3600,
      'min' => number * 60,
      'ms' => number / 1000,
      _ => number,
    };
  }
  final clock = RegExp(r'^(?:(\d+):)?(\d{1,2}):(\d{2}(?:\.\d+)?)$').firstMatch(value);
  if (clock != null) {
    final hours = int.parse(clock.group(1) ?? '0');
    final minutes = int.parse(clock.group(2)!);
    final seconds = double.parse(clock.group(3)!);
    return hours * 3600 + minutes * 60 + seconds;
  }
  return null;
}

/// Formats seconds as a compact SMIL clock value, e.g. `1.5s`.
String formatClockValue(double seconds) {
  var text = seconds.toStringAsFixed(3);
  text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '${text}s';
}

final _offset = RegExp(r'^(.*?)([+-]?)(\s*)([\d.:]+\s*(?:h|min|s|ms)?)(\s*)$');

/// Multiplies the time in a SMIL `dur`, `begin` or `end` value by [factor]:
/// a plain time (`2s`), a negative one (`-1s`) or the offset from an event or
/// another animation (`a.end+1s`). A value without a time stays as it is.
String scaleClockValue(String value, double factor) {
  final match = _offset.firstMatch(value);
  final seconds = parseClockValue(match?.group(4));
  if (match == null || seconds == null) return value;
  final before = match.group(1)!;
  final sign = match.group(2)!;
  // Digits at the end of a name (`click2`) are not a time.
  if (before.trim().isNotEmpty && sign.isEmpty) return value;
  return '$before$sign${match.group(3)}${formatClockValue(seconds * factor)}${match.group(5)}';
}
