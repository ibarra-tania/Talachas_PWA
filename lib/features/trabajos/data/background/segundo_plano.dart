/// Sincronización con la app cerrada (WorkManager en Android, BGTaskScheduler
/// en iOS). En web la cubre Background Sync del Service Worker.
library;

export 'segundo_plano_stub.dart'
    if (dart.library.io) 'segundo_plano_movil.dart';
