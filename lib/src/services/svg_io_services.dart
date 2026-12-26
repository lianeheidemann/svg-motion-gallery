import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Shares an SVG file with other apps.
abstract interface class SvgSharer {
  Future<void> share(String name, String content, {Rect? origin});
}

class SharePlusSvgSharer implements SvgSharer {
  const SharePlusSvgSharer();

  @override
  Future<void> share(String name, String content, {Rect? origin}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(content), mimeType: 'image/svg+xml', name: name)],
        fileNameOverrides: [name],
        sharePositionOrigin: origin,
      ),
    );
  }
}
