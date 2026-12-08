import '../entities/reporte_sync.dart';

/// Contrato de la cola de sincronización offline (patrón Outbox).
///
/// Garantías que toda implementación debe cumplir:
/// 1. **Al menos una vez**: un elemento solo sale de la cola tras confirmarse
///    en el servidor.
/// 2. **Idempotencia**: reenviar un elemento nunca crea duplicados (las llaves
///    primarias se generan en el dispositivo y se usa upsert / ON CONFLICT).
/// 3. **Exclusión**: dos procesos (UI y worker en segundo plano) nunca envían
///    el mismo elemento a la vez (arrendamiento por fila).
/// 4. **Backoff exponencial** con tope, para no drenar batería sin señal.
abstract interface class SyncQueueRepository {
  /// Número de elementos pendientes en este momento.
  Future<int> contarPendientes();

  /// Flujo con el número de pendientes; emite en cada cambio de la cola.
  Stream<int> observarPendientes();

  /// Procesa hasta [maxElementos] elementos listos para enviarse.
  Future<ReporteSync> procesarCola({int maxElementos = 20});
}
