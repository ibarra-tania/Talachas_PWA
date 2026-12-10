import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/sesion_notifier.dart';
import '../../features/auth/data/auth_repository_impl.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/confirmacion/data/confirmacion_repository_impl.dart';
import '../../features/confirmacion/domain/repositories/confirmacion_repository.dart';
import '../../features/confirmacion/domain/usecases/casos_confirmacion.dart';
import '../../features/confirmacion/presentation/cubit/confirmar_servicio_cubit.dart';
import '../../features/confirmacion/presentation/cubit/qr_confirmacion_cubit.dart';
import '../../features/contacto/contacto_repository.dart';
import '../../features/cuenta/data/cuenta_repository.dart';
import '../../features/evidencia/data/detector_rostros.dart';
import '../../features/evidencia/data/difuminador_rostros.dart';
import '../../features/evidencia/data/procesador_evidencia.dart';
import '../../features/evidencia/data/servicio_ubicacion.dart';
import '../../features/evidencia/presentation/cubit/captura_cubit.dart';
import '../../features/perfil/data/mi_perfil_repository.dart';
import '../../features/perfil_publico/data/perfil_cache_datasource.dart';
import '../../features/perfil_publico/data/perfil_repository_impl.dart';
import '../../features/perfil_publico/domain/perfil_publico.dart';
import '../../features/privacidad/privacidad_repository.dart';
import '../../features/trabajos/data/datasources/local_database_service.dart';
import '../../features/trabajos/data/datasources/trabajo_remote_datasource.dart';
import '../../features/trabajos/data/repositories/sync_queue_repository_impl.dart';
import '../../features/trabajos/data/repositories/trabajo_repository_impl.dart';
import '../../features/trabajos/domain/repositories/sync_queue_repository.dart';
import '../../features/trabajos/domain/repositories/trabajo_repository.dart';
import '../../features/trabajos/domain/usecases/registrar_trabajo_offline.dart';
import '../../features/trabajos/domain/usecases/sincronizar_pendientes.dart';
import '../../features/trabajos/presentation/bloc/sync_bloc.dart';
import '../config/env.dart';
import '../network/servicio_conectividad.dart';
import '../platform/archivos.dart';
import '../platform/puente_web.dart';
import '../security/almacen_sesion_seguro.dart';
import '../security/boveda_sesion.dart';
import '../security/servicio_biometrico.dart';
import '../theme/preferencia_tema.dart';

/// Localizador de servicios (composición de dependencias en un solo lugar).
///
/// Regla: `presentation` pide cubits/blocs; `domain` nunca usa [sl]
/// (recibe sus dependencias por constructor y es 100 % testeable).
final GetIt sl = GetIt.instance;

/// Inicializa infraestructura y registra dependencias compartidas por
/// móvil y web; después, las exclusivas de la app nativa.
Future<void> configurarDependencias() async {
  // Móvil: la bóveda retiene tokens expirados hasta pasar la biometría.
  // Web: almacén cifrado normal (no hay biometría en la PWA).
  final boveda = kIsWeb ? null : BovedaSesion();
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey:
        Env.supabaseAnonKey, // sb_publishable_… o la anon JWT clásica
    authOptions: FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      localStorage: boveda ?? AlmacenSesionSeguro(),
    ),
  );
  if (boveda != null) sl.registerSingleton(boveda);
  await Hive.initFlutter(); // IndexedDB en web
  final client = Supabase.instance.client;

  sl
    ..registerSingleton<SupabaseClient>(client)
    ..registerSingleton<PuenteWeb>(crearPuenteWeb())
    ..registerSingleton(await PreferenciaTema.abrir())
    ..registerLazySingleton(
      () => ServicioConectividad(
        sondaUrl: Uri.parse('${Env.supabaseUrl}/auth/v1/health'),
        anonKey: Env.supabaseAnonKey,
      ),
    )
    ..registerLazySingleton(ServicioBiometrico.new)
    ..registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl(client))
    ..registerLazySingleton(() => PrivacidadRepository(client))
    ..registerLazySingleton(() => SesionNotifier(sl(), sl(), sl()))
    // Perfil público (PWA)
    ..registerSingleton(await PerfilCacheDataSource.abrir())
    ..registerSingleton(
      MiPerfilRepository(client, await MiPerfilRepository.abrirCaja()),
    )
    ..registerLazySingleton<PerfilRepository>(
      () => PerfilRepositoryImpl(PerfilRemoteDataSource(client), sl()),
    )
    // Contacto sin cuenta (WhatsApp / cotización)
    ..registerLazySingleton(() => ContactoRepository(client))
    // Cuenta: WhatsApp privado y direcciones guardadas
    ..registerLazySingleton(() => CuentaRepository(client))
    // Confirmación QR
    ..registerLazySingleton<ConfirmacionRepository>(
      () => ConfirmacionRepositoryImpl(client, sl()),
    )
    ..registerFactory(
      () =>
          QrConfirmacionCubit(generar: GenerarQrConfirmacion(sl()), repo: sl()),
    )
    ..registerFactory(
      () => ConfirmarServicioCubit(
        confirmar: ConfirmarServicio(sl()),
        resenar: PublicarResena(sl()),
      ),
    );

  if (!kIsWeb) await _registrarMovil(client);
}

/// Dependencias de la app nativa: SQLite, cola offline, cámara y GPS.
Future<void> _registrarMovil(SupabaseClient client) async {
  final local = await LocalDatabaseService.abrir();
  sl
    ..registerSingleton(local)
    ..registerLazySingleton<TrabajoRepository>(
      () =>
          TrabajoRepositoryImpl(local, remoto: TrabajoRemoteDataSource(client)),
    )
    ..registerLazySingleton<SyncQueueRepository>(
      () => SyncQueueRepositoryImpl(
        local: local,
        remoto: TrabajoRemoteDataSource(client),
        leerArchivo: leerArchivo,
        borrarArchivo: borrarArchivo,
      ),
    )
    ..registerLazySingleton(
      () => SyncBloc(
        red: sl(),
        cola: sl(),
        sincronizar: SincronizarPendientes(sl()),
      )..add(const SyncIniciado()),
      dispose: (b) => b.close(),
    )
    ..registerLazySingleton(ServicioUbicacion.new)
    ..registerFactory(
      () => CapturaCubit(
        ubicacion: sl(),
        procesador: const ProcesadorEvidencia(),
        registrar: RegistrarTrabajoOffline(
          sl(),
          precisionMaximaM: Env.gpsPrecisionMaximaM,
        ),
        precisionMaximaM: Env.gpsPrecisionMaximaM,
        detector:
            crearDetectorRostros(), // uno por pantalla; se cierra con el cubit
        difuminador: const DifuminadorConRespaldo(),
      ),
    );
}
