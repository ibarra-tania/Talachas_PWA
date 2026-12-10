import 'dart:io';

import 'package:flutter/widgets.dart';

/// Muestra un JPEG del almacenamiento privado de la app.
Widget imagenLocal(
  String ruta, {
  BoxFit fit = BoxFit.cover,
  int? anchoCache,
  ImageErrorWidgetBuilder? error,
}) => Image.file(
  File(ruta),
  fit: fit,
  cacheWidth: anchoCache,
  errorBuilder: error,
  gaplessPlayback: true,
);
