import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/di/injector.dart';
import '../core/network/estado_red.dart';
import '../core/network/servicio_conectividad.dart';
import '../core/security/boveda_sesion.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/preferencia_tema.dart';
import '../features/auth/domain/auth_repository.dart';
import '../core/ui/banner_conectividad.dart';
import '../features/auth/presentation/candado_biometrico.dart';
import '../features/trabajos/presentation/bloc/sync_bloc.dart';
import 'router.dart';
import 'sesion_notifier.dart';

/// Raíz de la aplicación (móvil y PWA comparten este árbol).
class TalachasApp extends StatefulWidget {
  /// Crea la app.
  const TalachasApp({super.key});

  @override
  State<TalachasApp> createState() => _TalachasAppState();
}

class _TalachasAppState extends State<TalachasApp> {
  late final SesionNotifier _sesion = sl<SesionNotifier>();
  late final GoRouter _router = crearRouter(_sesion);
  final _tema = sl<PreferenciaTema>();
  StreamSubscription<void>? _recuperacion;

  @override
  void initState() {
    super.initState();
    // El enlace de "olvidé mi contraseña" abre sesión y emite este evento.
    if (kIsWeb)
      _recuperacion = sl<AuthRepository>().recuperacionAbierta.listen(
        (_) => _router.go('/nueva-contrasena'),
      );
  }

  @override
  void dispose() {
    unawaited(_recuperacion?.cancel());
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: _tema,
      builder: (context, modo, _) => MaterialApp.router(
        title: 'Talachas',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.claro,
        darkTheme: AppTheme.oscuro,
        themeMode: modo,
        routerConfig: _router,
        locale: const Locale('es', 'MX'),
        supportedLocales: const [Locale('es', 'MX'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => kIsWeb
            ? _ShellWeb(child: child!)
            : _ShellMovil(sesion: _sesion, child: child!),
      ),
    );
  }
}

/// Móvil: SyncBloc global + candado biométrico.
class _ShellMovil extends StatelessWidget {
  const _ShellMovil({required this.sesion, required this.child});

  final SesionNotifier sesion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SyncBloc>.value(
      value: sl<SyncBloc>(),
      child: CandadoBiometrico(
        servicio: sl(),
        boveda: sl<BovedaSesion>(),
        // recoverSession usa el refresh token y, al renovar, la bóveda persiste el nuevo JWT.
        onSesionLiberada: (json) =>
            sl<SupabaseClient>().auth.recoverSession(json),
        child: child,
      ),
    );
  }
}

/// Web: banner de conectividad sobre cualquier ruta.
class _ShellWeb extends StatelessWidget {
  const _ShellWeb({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final red = sl<ServicioConectividad>();
    return Column(
      children: [
        StreamBuilder<EstadoRed>(
          stream: red.cambios,
          initialData: red.actual,
          builder: (_, s) => Material(
            child: BannerConectividad(red: s.data ?? EstadoRed.enLinea),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
