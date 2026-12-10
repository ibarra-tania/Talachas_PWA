import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/web/entrar_page.dart';
import '../features/auth/presentation/web/recuperacion_pages.dart';
import '../features/auth/presentation/web/registro_page.dart';
import '../features/cuenta/presentation/bienvenida_page.dart';
import '../features/cuenta/presentation/cuenta_page.dart';
import '../features/landing/presentation/landing_page.dart';
import '../features/confirmacion/presentation/pages/confirmar_servicio_page.dart';
import '../features/contacto/cotizaciones_page.dart';
import '../features/confirmacion/presentation/pages/generar_qr_page.dart';
import '../features/evidencia/presentation/pages/captura_evidencia_page.dart';
import '../features/inicio/inicio_page.dart';
import '../features/perfil/presentation/editar_perfil_page.dart';
import '../features/perfil/presentation/mi_perfil_page.dart';
import '../features/perfil_publico/presentation/directorio_page.dart';
import '../features/perfil_publico/presentation/perfil_publico_page.dart';
import '../features/privacidad/aviso_publico_page.dart';
import '../features/privacidad/consentimiento_page.dart';
import '../features/trabajos/presentation/pages/detalle_trabajo_page.dart';
import '../features/trabajos/presentation/pages/mis_trabajos_page.dart';
import 'sesion_notifier.dart';
import 'shell_navegacion.dart';

/// Rutas de la app. Las mismas URL funcionan en la PWA (path URL strategy)
/// y como deep links en la app nativa.
///
/// | Ruta                         | Acceso     | Plataforma | Notas                      |
/// |------------------------------|------------|------------|----------------------------|
/// | `/`                          | público web / sesión móvil | ambas | móvil: pestaña Inicio |
/// | `/trabajos[?f=filtro]`       | trabajador | móvil      | pestaña Trabajos           |
/// | `/perfil`                    | trabajador | móvil      | pestaña Perfil             |
/// | `/trabajo/:id`               | trabajador | móvil      | detalle y galería          |
/// | `/trabajo/:id/qr`            | trabajador | móvil      | QR para el cliente         |
/// | `/captura`, `/editar-perfil` | trabajador | móvil      |                            |
/// | `/m/:slug`                   | público    | ambas      | perfil público + contacto  |
/// | `/directorio[?oficio&colonia]` | público | ambas      | búsqueda sin registro      |
/// | `/aviso`                     | público    | ambas      | aviso de privacidad (lectura) |
/// | `/cotizaciones`              | trabajador | móvil      | solicitudes de clientes    |
/// | `/m/:slug/confirmar`         | cliente    | web        |                            |
/// | `/confirmar[/:token]`        | cliente    | web        |                            |
/// | `/login`, `/privacidad`      | —          | ambas      | web: `/login` → `/entrar`  |
/// | `/` (web)                    | público    | web        | landing                    |
/// | `/descargar`                 | público    | web        | landing + opciones de descarga (QR) |
/// | `/entrar`, `/registro`, `/recuperar` | sin sesión | web | acceso con correo o celular |
/// | `/nueva-contrasena`          | enlace     | web        | destino del correo de recuperación |
/// | `/bienvenida`                | sesión     | web        | primeros pasos             |
/// | `/cuenta[/:seccion]`         | sesión     | web        | perfil, direcciones, ajustes |
GoRouter crearRouter(SesionNotifier sesion) => GoRouter(
  refreshListenable: sesion,
  redirect: (context, state) {
    final ruta = state.matchedLocation;
    // Solo tienen sentido sin sesión: con sesión se salta a la cuenta.
    final soloSinSesion =
        kIsWeb && const {'/entrar', '/registro', '/recuperar'}.contains(ruta);
    // Directorio, perfiles, aviso y confirmación: abiertos a visitantes sin cuenta.
    final publica =
        ruta.startsWith('/m/') ||
        ruta.startsWith('/confirmar') ||
        ruta == '/directorio' ||
        ruta == '/aviso' ||
        (kIsWeb &&
            const {'/', '/descargar', '/nueva-contrasena'}.contains(ruta));
    if (!sesion.autenticado) {
      if (kIsWeb && ruta == '/login') return '/entrar';
      if (publica || soloSinSesion || ruta == '/login') return null;
      return kIsWeb
          ? Uri(
              path: '/entrar',
              queryParameters: {'desde': state.uri.toString()},
            ).toString()
          : '/login';
    }
    if (sesion.requiereConsentimiento && ruta != '/privacidad' && !publica) {
      return Uri(
        path: '/privacidad',
        queryParameters: {'desde': state.uri.toString()},
      ).toString();
    }
    // Aviso aceptado tras una redirección: volver a donde iba.
    if (ruta == '/privacidad' && !sesion.requiereConsentimiento) {
      final desde = state.uri.queryParameters['desde'];
      if (desde != null && desde.startsWith('/') && !desde.startsWith('//'))
        return desde;
    }
    if (ruta == '/registro') return '/bienvenida';
    if (ruta == '/login' || soloSinSesion) {
      final desde = state.uri.queryParameters['desde'];
      if (desde != null && desde.startsWith('/') && !desde.startsWith('//'))
        return desde;
      return kIsWeb ? '/cuenta' : '/';
    }
    return null;
  },
  routes: [
    if (kIsWeb) ...[
      GoRoute(
        path: '/',
        pageBuilder: (_, s) => _pagina(s, const LandingPage()),
      ),
      GoRoute(
        path: '/descargar',
        pageBuilder: (_, s) =>
            _pagina(s, const LandingPage(abrirDescarga: true)),
      ),
      GoRoute(
        path: '/entrar',
        pageBuilder: (_, s) => _pagina(s, const EntrarPage()),
      ),
      GoRoute(
        path: '/registro',
        pageBuilder: (_, s) => _pagina(
          s,
          RegistroPage(
            rolInicial: s.uri.queryParameters['rol'] == 'trabajador'
                ? RolCuenta.trabajador
                : RolCuenta.cliente,
          ),
        ),
      ),
      GoRoute(
        path: '/recuperar',
        pageBuilder: (_, s) => _pagina(s, const RecuperarPage()),
      ),
      GoRoute(
        path: '/nueva-contrasena',
        pageBuilder: (_, s) => _pagina(s, const NuevaContrasenaPage()),
      ),
      GoRoute(
        path: '/bienvenida',
        pageBuilder: (_, s) => _pagina(s, const BienvenidaPage()),
      ),
      GoRoute(path: '/cuenta', redirect: (_, _) => '/cuenta/perfil'),
      GoRoute(
        path: '/cuenta/:seccion',
        pageBuilder: (_, s) => NoTransitionPage<void>(
          key: const ValueKey('cuenta'),
          child: CuentaPage(
            seccion: SeccionCuenta.desde(s.pathParameters['seccion']),
          ),
        ),
      ),
    ] else
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => ShellNavegacion(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                pageBuilder: (_, s) => _pestana(s, const InicioPage()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/trabajos',
                pageBuilder: (_, s) => _pestana(
                  s,
                  MisTrabajosPage(
                    filtroInicial: FiltroTrabajos.desdeParametro(
                      s.uri.queryParameters['f'],
                    ),
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/perfil',
                pageBuilder: (_, s) => _pestana(s, const MiPerfilPage()),
              ),
            ],
          ),
        ],
      ),
    GoRoute(
      path: '/directorio',
      pageBuilder: (_, s) => _pagina(s, _directorio(s)),
    ),
    GoRoute(
      path: '/aviso',
      pageBuilder: (_, s) => _pagina(s, const AvisoPublicoPage()),
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (_, s) => _pagina(s, const LoginPage()),
    ),
    GoRoute(
      path: '/privacidad',
      pageBuilder: (_, s) => _pagina(s, const ConsentimientoPage()),
    ),
    // Pantallas solo del maestro. `kIsWeb` es constante: en la PWA el compilador
    // elimina estas rutas y todo lo que arrastran (cámara, ML Kit, `image`,
    // SQLite), lo que reduce main.dart.js y el bloqueo del hilo principal (TBT).
    if (!kIsWeb) ...[
      GoRoute(
        path: '/cotizaciones',
        pageBuilder: (_, s) => _pagina(s, const CotizacionesPage()),
      ),
      GoRoute(
        path: '/captura',
        pageBuilder: (_, s) => _pagina(s, const CapturaEvidenciaPage()),
      ),
      GoRoute(
        path: '/editar-perfil',
        pageBuilder: (_, s) => _pagina(s, const EditarPerfilPage()),
      ),
      GoRoute(
        path: '/trabajo/:id',
        pageBuilder: (_, s) =>
            _pagina(s, DetalleTrabajoPage(trabajoId: s.pathParameters['id']!)),
        routes: [
          GoRoute(
            path: 'qr',
            pageBuilder: (_, s) =>
                _pagina(s, GenerarQrPage(trabajoId: s.pathParameters['id']!)),
          ),
        ],
      ),
    ],
    GoRoute(
      path: '/m/:slug',
      pageBuilder: (_, s) =>
          _pagina(s, PerfilPublicoPage(slug: s.pathParameters['slug']!)),
      routes: [
        GoRoute(
          path: 'confirmar',
          pageBuilder: (_, s) =>
              _pagina(s, ConfirmarServicioPage(slug: s.pathParameters['slug'])),
        ),
      ],
    ),
    GoRoute(
      path: '/confirmar',
      pageBuilder: (_, s) => _pagina(s, const ConfirmarServicioPage()),
    ),
    GoRoute(
      path: '/confirmar/:token',
      pageBuilder: (_, s) =>
          _pagina(s, ConfirmarServicioPage(token: s.pathParameters['token'])),
    ),
  ],
);

/// Directorio con los filtros de la URL (enlaces compartibles y sitemap).
DirectorioPage _directorio(GoRouterState s) => DirectorioPage(
  oficio: s.uri.queryParameters['oficio'],
  colonia: s.uri.queryParameters['colonia'],
);

/// Pestañas: sin animación de entrada (el cambio debe sentirse inmediato).
/// La llave incluye la URL para que `/trabajos?f=…` aplique el filtro nuevo.
Page<void> _pestana(GoRouterState s, Widget child) =>
    NoTransitionPage<void>(key: ValueKey(s.uri.toString()), child: child);

/// Transición uniforme: desvanecido + desplazamiento vertical corto.
/// Respeta "reducir movimiento" del sistema.
Page<void> _pagina(GoRouterState s, Widget child) => CustomTransitionPage<void>(
  key: s.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 260),
  transitionsBuilder: (context, anim, _, child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curva = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curva,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(curva),
        child: child,
      ),
    );
  },
);
