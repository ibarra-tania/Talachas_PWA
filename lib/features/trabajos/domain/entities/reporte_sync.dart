import 'package:equatable/equatable.dart';

/// Resumen de una pasada del motor de sincronización.
class ReporteSync extends Equatable {
  /// Crea un reporte.
  const ReporteSync({
    this.enviados = 0,
    this.fallidos = 0,
    this.restantes = 0,
    this.omitidos = 0,
  });

  /// Trabajos que llegaron completos a la nube.
  final int enviados;

  /// Trabajos que fallaron en esta pasada (se reintentarán con backoff).
  final int fallidos;

  /// Elementos que quedan en la cola.
  final int restantes;

  /// Elementos tomados por otro proceso (p. ej. el worker en segundo plano).
  final int omitidos;

  /// `true` si no se hizo nada.
  bool get vacio => enviados == 0 && fallidos == 0;

  @override
  List<Object?> get props => [enviados, fallidos, restantes, omitidos];
}
