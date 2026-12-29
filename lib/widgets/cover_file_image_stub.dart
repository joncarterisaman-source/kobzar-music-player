import 'package:material_ui/material_ui.dart';

/// Web-заглушка: `Image.file` недоступний у браузері, тож показуємо fallback.
Widget buildCustomCoverFileImage({
  required Key key,
  required String path,
  required double size,
  required Widget Function() fallbackBuilder,
}) {
  return fallbackBuilder();
}
