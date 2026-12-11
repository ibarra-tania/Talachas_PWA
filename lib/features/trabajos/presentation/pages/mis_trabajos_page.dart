import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/sello.dart';
import '../../../../core/ui/skeleton.dart';
import '../../domain/entities/trabajo.dart';
import '../../domain/repositories/trabajo_repository.dart';
import '../bloc/sync_bloc.dart';
import '../widgets/tarjeta_trabajo.dart';

/// Filtros de la lista (también usados como enlace desde el tablero de Inicio:
/// `/trabajos?f=confirmar`).
enum FiltroTrabajos {
  /// Todos.
  todos('Todos'),

  /// Subidos pero sin confirmación del cliente.
  confirmar('Por confirmar'),

  /// Confirmados por el cliente.
  verificados('Verificados'),

  /// Aún no suben a la nube (o fallaron).
  telefono('En el teléfono');

  const FiltroTrabajos(this.etiqueta);

  /// Texto del chip.
  final String etiqueta;

  /// Lee el parámetro `f` de la URL.
  static FiltroTrabajos desdeParametro(String? f) =>
      FiltroTrabajos.values.firstWhere((v) => v.name == f, orElse: () => FiltroTrabajos.todos);

  /// `true` si [t] pertenece al filtro.
  bool incluye(Trabajo t) => switch (this) {
    FiltroTrabajos.todos => true,
    FiltroTrabajos.confirmar =>
      t.estadoSync == EstadoSync.sincronizado && t.estado == EstadoTrabajo.pendienteConfirmacion,
    FiltroTrabajos.verificados => t.estado == EstadoTrabajo.verificado,
    FiltroTrabajos.telefono => t.estadoSync != EstadoSync.sincronizado,
  };
}

/// Panel "Trabajos": todos los registros con su estado, filtrables.
class MisTrabajosPage extends StatefulWidget {
  /// Crea la página.
  const MisTrabajosPage({super.key, this.filtroInicial = FiltroTrabajos.todos});

  /// Filtro con el que abre (desde el tablero).
  final FiltroTrabajos filtroInicial;

  @override
  State<MisTrabajosPage> createState() => _MisTrabajosPageState();
}

class _MisTrabajosPageState extends State<MisTrabajosPage> {
  final _repo = sl<TrabajoRepository>();
  late final Stream<List<Trabajo>> _trabajos = _repo.observarMisTrabajos();
  late FiltroTrabajos _filtro = widget.filtroInicial;

  @override
  void didUpdateWidget(MisTrabajosPage old) {
    super.didUpdateWidget(old);
    if (old.filtroInicial != widget.filtroInicial) _filtro = widget.filtroInicial;
  }

  Future<void> _actualizar() async {
    context.read<SyncBloc>().add(const SyncSolicitado());
    await _repo.refrescarEstados();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis trabajos'),
        actions: [IconButton(tooltip: 'Actualizar', onPressed: _actualizar, icon: const Icon(Icons.sync_rounded))],
      ),
      body: StreamBuilder<List<Trabajo>>(
        stream: _trabajos,
        builder: (context, snap) {
          if (!snap.hasData) {
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, _) => const Skeleton(height: 104),
            );
          }
          final todos = snap.data!;
          if (todos.isEmpty) return const _SinTrabajos();
          final visibles = todos.where(_filtro.incluye).toList();
          final compacto = context.claseTamano == ClaseTamano.compacta;
          final ancho = MediaQuery.sizeOf(context).width;
          final margen = Espacio.margen(ancho);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Espacio.anchoMaximo),
              child: Column(
                children: [
                  SizedBox(
                    height: 56,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.fromLTRB(margen, 8, margen, 8),
                      children: [
                        for (final f in FiltroTrabajos.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('${f.etiqueta} (${todos.where(f.incluye).length})'),
                              selected: _filtro == f,
                              showCheckmark: false,
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _filtro == f ? context.colores.fondo : context.colores.tinta,
                              ),
                              onSelected: (_) => setState(() => _filtro = f),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _actualizar,
                      child: visibles.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                const SizedBox(height: 80),
                                Center(
                                  child: Text(
                                    'No hay trabajos en "${_filtro.etiqueta}".',
                                    style: TextStyle(color: context.colores.tintaSuave),
                                  ),
                                ),
                              ],
                            )
                          : compacto
                          ? ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(margen, 4, margen, 104),
                              itemCount: visibles.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 12),
                              itemBuilder: (_, i) => TarjetaTrabajo(visibles[i]),
                            )
                          : GridView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(margen, 4, margen, 32),
                              itemCount: visibles.length,
                              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 520,
                                mainAxisExtent: 122,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                              ),
                              itemBuilder: (_, i) => TarjetaTrabajo(visibles[i]),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SinTrabajos extends StatelessWidget {
  const _SinTrabajos();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Sello.vacio(),
          const SizedBox(height: 24),
          Text('Registra tu primer trabajo', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Toma fotos del antes, durante y después. Funciona aunque no tengas señal.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.colores.tintaSuave),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => context.push('/captura'),
            icon: const Icon(Icons.photo_camera_rounded),
            label: const Text('Nuevo trabajo'),
          ),
        ],
      ),
    ),
  );
}
