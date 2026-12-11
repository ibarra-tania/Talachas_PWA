import 'package:flutter/widgets.dart';

/// En web no existen archivos locales de evidencia.
Widget imagenLocal(
  String ruta, {
  BoxFit fit = BoxFit.cover,
  int? anchoCache,
  ImageErrorWidgetBuilder? error,
}) => const SizedBox.shrink();
