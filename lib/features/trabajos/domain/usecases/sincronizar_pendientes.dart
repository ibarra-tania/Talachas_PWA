import '../entities/reporte_sync.dart';
import '../repositories/sync_queue_repository.dart';

/// Caso de uso **HU-04**: vaciar la cola offline hacia Supabase.
///
/// Recorre la cola por lotes hasta que no quede nada listo o un lote no
/// avance (sin red, o todos en backoff), evitando ciclos infinitos.
class SincronizarPendientes {
  /// Crea el caso de uso.
  const SincronizarPendientes(
    this._cola, {
    this.tamanoLote = 10,
    this.maxLotes = 10,
  });

  final SyncQueueRepository _cola;

  /// Elementos por lote.
  final int tamanoLote;

  /// Tope de lotes por ejecución (protege batería y tiempo del worker).
  final int maxLotes;

  /// Ejecuta la sincronización y devuelve el acumulado.
  Future<ReporteSync> call() async {
    var enviados = 0, fallidos = 0, omitidos = 0, restantes = 0;
    for (var i = 0; i < maxLotes; i++) {
      final r = await _cola.procesarCola(maxElementos: tamanoLote);
      enviados += r.enviados;
      fallidos += r.fallidos;
      omitidos += r.omitidos;
      restantes = r.restantes;
      if (r.enviados == 0 || r.restantes == 0) break;
    }
    return ReporteSync(
      enviados: enviados,
      fallidos: fallidos,
      restantes: restantes,
      omitidos: omitidos,
    );
  }
}
