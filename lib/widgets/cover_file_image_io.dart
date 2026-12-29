import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// Відображає локальний файл користувацької обкладинки на нативних платформах.
Widget buildCustomCoverFileImage({
  required Key key,
  required String path,
  required double size,
  required Widget Function() fallbackBuilder,
}) {
  return Image.file(
    File(path),
    key: key,
    width: size,
    height: size,
    fit: BoxFit.cover,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) => fallbackBuilder(),
  );
}
