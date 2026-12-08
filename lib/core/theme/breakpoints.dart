import 'package:flutter/widgets.dart';

/// Clases de tamaño para el diseño adaptativo (móvil, tableta, escritorio).
enum ClaseTamano {
  /// < 600 dp: teléfonos.
  compacta,

  /// 600–1023 dp: tabletas y teléfonos plegables abiertos.
  media,

  /// ≥ 1024 dp: escritorio / PWA en monitor.
  expandida;

  /// Clasifica un ancho lógico.
  static ClaseTamano de(double ancho) => ancho >= 1024
      ? ClaseTamano.expandida
      : ancho >= 600
          ? ClaseTamano.media
          : ClaseTamano.compacta;
}

/// Atajos sobre [BuildContext] para decisiones de layout.
extension BreakpointsContext on BuildContext {
  /// Clase de tamaño de la ventana actual.
  ClaseTamano get claseTamano => ClaseTamano.de(MediaQuery.sizeOf(this).width);

  /// `true` cuando el sistema pide reducir animaciones (accesibilidad).
  bool get sinAnimaciones => MediaQuery.disableAnimationsOf(this);
}
