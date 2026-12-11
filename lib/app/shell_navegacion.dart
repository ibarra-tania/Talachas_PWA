import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/di/injector.dart';
import '../core/theme/app_colors.dart';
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

  @override
  Widget build(BuildContext context) {
    final i = widget.shell.currentIndex;
    return BlocListener<SyncBloc, SyncState>(
      // Tras cada sincronización (o al recuperar señal) se consulta el estado
      // de verificación: así "Falta confirmación" cambia a "Verificado" solo.
      listenWhen: (a, b) => a.ultimaSync != b.ultimaSync || a.red != b.red,
      listener: (_, _) => _refrescarDesdeServidor(),
      child: Scaffold(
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
            BlocBuilder<SyncBloc, SyncState>(
              builder: (_, s) => BannerConectividad(
                red: s.red,
                sincronizando: s.sincronizando,
                pendientes: s.pendientes,
              ),
            ),
            NavigationBarTheme(
              data: NavigationBarThemeData(
                backgroundColor: context.colores.superficie,
                indicatorColor: context.colores.primario,
                iconTheme: WidgetStateProperty.resolveWith(
                  (s) => IconThemeData(
                    color: s.contains(WidgetState.selected)
                        ? context.colores.sobrePrimario
                        : context.colores.tintaSuave,
                  ),
                ),
                labelTextStyle: WidgetStateProperty.resolveWith(
                  (s) => TextStyle(
                    fontSize: 12,
                    fontWeight: s.contains(WidgetState.selected)
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: s.contains(WidgetState.selected)
                        ? context.colores.primario
                        : context.colores.tintaSuave,
                  ),
                ),
              ),
              child: NavigationBar(
                selectedIndex: i,
                onDestinationSelected: (n) {
                  unawaited(Haptics.seleccion());
                  // Tocar la pestaña activa regresa a su pantalla inicial.
                  widget.shell.goBranch(n, initialLocation: n == i);
                },
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Inicio',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.construction_outlined),
                    selectedIcon: Icon(Icons.construction_rounded),
                    label: 'Trabajos',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Perfil',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
