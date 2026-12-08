import '../../../../core/error/result.dart';
import '../entities/foto_evidencia.dart';
import '../entities/fuente_foto.dart';
import '../entities/trabajo.dart';

/// Contrato de acceso a trabajos (Repository Pattern).
///
/// La capa de presentación no sabe si los datos vienen de SQLite o de
/// Supabase: el repositorio es **offline-first**, siempre escribe primero en
/// local y deja el envío a [SyncQueueRepository].
abstract interface class TrabajoRepository {
  /// Persiste [trabajo] y sus fotos en el dispositivo y lo encola para subir.
  ///
  /// Nunca requiere red. Devuelve el trabajo con `estadoSync = pendiente`.
  Future<Result<Trabajo>> registrarOffline(Trabajo trabajo);

  /// Trabajos del usuario (locales y sincronizados), más recientes primero.
  /// Emite de nuevo con cada cambio en la base local.
  Stream<List<Trabajo>> observarMisTrabajos();

  /// Un trabajo por id (`null` si no existe). Emite con cada cambio local.
  Stream<Trabajo?> observarTrabajo(String id);

  /// Consulta al servidor el estado de verificación de los trabajos ya
  /// subidos y actualiza la copia local (p. ej. cuando el cliente confirmó).
  ///
  /// Devuelve cuántos trabajos cambiaron de estado.
  Future<Result<int>> refrescarEstados();

  /// Resuelve de dónde mostrar cada foto: archivo local o URL firmada.
  Future<Map<String, FuenteFoto>> fuentesFotos(List<FotoEvidencia> fotos);
}
