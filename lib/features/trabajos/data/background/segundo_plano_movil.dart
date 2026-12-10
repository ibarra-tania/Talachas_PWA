import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../../../../core/config/env.dart';
import '../../../../core/platform/archivos.dart';
import '../../../../core/security/almacen_sesion_seguro.dart';
import '../../domain/usecases/sincronizar_pendientes.dart';
import '../datasources/local_database_service.dart';
import '../datasources/trabajo_remote_datasource.dart';
import '../repositories/sync_queue_repository_impl.dart';

/// Punto de entrada del isolate de segundo plano.
///
/// Corre aunque la app esté cerrada. Reconstruye solo lo necesario para
/// vaciar la cola y devuelve `false` si algo falló para que el SO reintente
/// con su propio backoff.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((tarea, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    LocalDatabaseService? local;
    try {
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey:
            Env.supabaseAnonKey, // sb_publishable_… o la anon JWT clásica
        // Sin auto-refresh: rotar el refresh token aquí podría invalidar la
        // sesión del primer plano (detección de reutilización de tokens).
        authOptions: FlutterAuthClientOptions(
          localStorage: AlmacenSesionSeguro(),
          autoRefreshToken: false,
        ),
      );
      final sesion = Supabase.instance.client.auth.currentSession;
      if (sesion == null || sesion.isExpired)
        return true; // lo hará la app al abrirse

      local = await LocalDatabaseService.abrir();
      final cola = SyncQueueRepositoryImpl(
        local: local,
        remoto: TrabajoRemoteDataSource(Supabase.instance.client),
        leerArchivo: leerArchivo,
        borrarArchivo: borrarArchivo,
      );
      final reporte = await SincronizarPendientes(cola).call();
      return reporte.fallidos == 0;
    } on Object {
      return false;
    } finally {
      await local?.cerrar();
    }
  });
}

/// Registro de tareas de WorkManager.
abstract final class SincronizacionSegundoPlano {
  /// Tarea periódica (mínimo del SO: 15 min) condicionada a tener red.
  static const tareaPeriodica = 'talachas.sync.periodica';

  /// Tarea única que el SO ejecuta en cuanto vuelve la red.
  static const tareaAlReconectar = 'talachas.sync.al_reconectar';

  static final _conRed = Constraints(networkType: NetworkType.connected);

  /// Inicializa WorkManager y agenda la tarea periódica.
  static Future<void> registrar() async {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      tareaPeriodica,
      tareaPeriodica,
      frequency: const Duration(minutes: 15),
      constraints: _conRed,
      backoffPolicy: BackoffPolicy.exponential,
    );
  }

  /// Agenda un envío "en cuanto haya red" (se llama al guardar sin conexión).
  static Future<void> programarAlReconectar() =>
      Workmanager().registerOneOffTask(
        tareaAlReconectar,
        tareaAlReconectar,
        constraints: _conRed,
        existingWorkPolicy: ExistingWorkPolicy.replace,
      );
}
