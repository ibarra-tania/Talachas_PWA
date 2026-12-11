import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/di/injector.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/breakpoints.dart';
import '../core/theme/tokens.dart';
import '../core/ui/banner_conectividad.dart';
import '../core/ui/haptics.dart';
import '../features/perfil/data/mi_perfil_repository.dart';
import '../features/trabajos/domain/repositories/trabajo_repository.dart';
import '../features/trabajos/presentation/bloc/sync_bloc.dart';

/// Estructura de la app nativa: tres paneles con barra de navegación inferior.
///
/// * **Inicio**: resumen y siguiente paso.
/// * **Trabajos**: lista filtrable → detalle → QR.
/// * **Perfil**: datos, enlace público, privacidad y cuenta.
///
/// Cada panel conserva su propio historial (`StatefulShellRoute.indexedStack`):
/// cambiar de pestaña no pierde el scroll ni la pantalla abierta.
class ShellNavegacion extends StatefulWidget {
  /// Crea el shell.
  const ShellNavegacion({super.key, required this.shell});

  /// Navegador por ramas de go_router.
  final StatefulNavigationShell shell;

  @override
  State<ShellNavegacion> createState() => _ShellNavegacionState();
}

class _ShellNavegacionState extends State<ShellNavegacion> {
  @override
  void initState() {
    super.initState();
    _refrescarDesdeServidor();
  }

  /// Trae lo que cambió en el servidor: confirmaciones de clientes y perfil.
  void _refrescarDesdeServidor() {
    unawaited(sl<TrabajoRepository>().refrescarEstados());
    unawaited(sl<MiPerfilRepository>().refrescar());
  }

  static const _destinos = [
    (Icons.home_outlined, Icons.home_rounded, 'Inicio'),
    (Icons.construction_outlined, Icons.construction_rounded, 'Trabajos'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Perfil'),
  ];

  void _seleccionarDestino(int indiceActual, int destino) {
    unawaited(Haptics.seleccion());
    // Tocar la pestaña activa regresa a su pantalla inicial.
    widget.shell.goBranch(destino, initialLocation: destino == indiceActual);
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.shell.currentIndex;
    final clase = context.claseTamano;
    final compacto = clase == ClaseTamano.compacta;
    final expandido = clase == ClaseTamano.expandida;

    final banner = BlocBuilder<SyncBloc, SyncState>(
      builder: (_, s) => BannerConectividad(red: s.red, sincronizando: s.sincronizando, pendientes: s.pendientes),
    );

    return BlocListener<SyncBloc, SyncState>(
      // Tras cada sincronización (o al recuperar señal) se consulta el estado
      // de verificación: así "Falta confirmación" cambia a "Verificado" solo.
      listenWhen: (a, b) => a.ultimaSync != b.ultimaSync || a.red != b.red,
      listener: (_, _) => _refrescarDesdeServidor(),
      child: compacto
          ? Scaffold(
              body: widget.shell,
              floatingActionButton: i == 2
                  ? null
                  : FloatingActionButton.extended(
                      heroTag: 'nuevo-trabajo',
                      onPressed: () => context.push('/captura'),
                      icon: const Icon(Icons.photo_camera_rounded),
                      label: const Text('Nuevo trabajo'),
                    ),
              bottomNavigationBar: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  banner,
                  NavigationBar(
                    selectedIndex: i,
                    onDestinationSelected: (n) => _seleccionarDestino(i, n),
                    destinations: [
                      for (final (icono, seleccionado, etiqueta) in _destinos)
                        NavigationDestination(icon: Icon(icono), selectedIcon: Icon(seleccionado), label: etiqueta),
                    ],
                  ),
                ],
              ),
            )
          : Scaffold(
              body: Row(
                children: [
                  NavigationRail(
                    selectedIndex: i,
                    extended: expandido,
                    labelType: expandido ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                    onDestinationSelected: (n) => _seleccionarDestino(i, n),
                    leading: i == 2
                        ? const SizedBox(height: Espacio.s2)
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(Espacio.s1, Espacio.s2, Espacio.s1, Espacio.s2),
                            child: expandido
                                ? FilledButton.icon(
                                    onPressed: () => context.push('/captura'),
                                    icon: const Icon(Icons.photo_camera_rounded),
                                    label: const Text('Nuevo trabajo'),
                                  )
                                : FloatingActionButton(
                                    heroTag: 'nuevo-trabajo-rail',
                                    tooltip: 'Nuevo trabajo',
                                    onPressed: () => context.push('/captura'),
                                    child: const Icon(Icons.photo_camera_rounded),
                                  ),
                          ),
                    destinations: [
                      for (final (icono, seleccionado, etiqueta) in _destinos)
                        NavigationRailDestination(
                          icon: Icon(icono),
                          selectedIcon: Icon(seleccionado),
                          label: Text(etiqueta),
                        ),
                    ],
                  ),
                  VerticalDivider(width: 1, color: context.colores.borde),
                  Expanded(
                    child: Column(
                      children: [
                        banner,
                        Expanded(child: widget.shell),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
