import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/avisos.dart';
import '../../../../core/ui/skeleton.dart';
import '../../domain/direccion.dart';
import '../direcciones_cubit.dart';
import '../widgets/formulario_direccion.dart';

/// Direcciones guardadas: lista, alta, edición, borrado y predeterminada.
class SeccionDirecciones extends StatelessWidget {
  /// Crea la sección.
  const SeccionDirecciones({super.key});

  Future<void> _agregar(BuildContext context) async {
    final cubit = context.read<DireccionesCubit>();
    final ok = await editarDireccion(context, guardar: cubit.guardar);
    if (ok && context.mounted)
      Avisos.mostrar(context, 'Dirección guardada', tipo: TipoAviso.exito);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return BlocBuilder<DireccionesCubit, DireccionesState>(
      builder: (context, s) {
        if (s.cargando) {
          return Column(
            children: [
              for (var i = 0; i < 2; i++) ...[
                const Skeleton(height: 120, radius: Radios.ficha),
                const SizedBox(height: Espacio.s2),
              ],
            ],
          );
        }
        if (s.direcciones.isEmpty) {
          return _Vacio(
            error: s.error?.mensaje,
            alAgregar: () => _agregar(context),
            alReintentar: () => context.read<DireccionesCubit>().cargar(),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.direcciones.length == 1
                        ? '1 dirección'
                        : '${s.direcciones.length} direcciones',
                    style: t.bodyMedium?.copyWith(
                      color: context.colores.tintaSuave,
                    ),
                  ),
                ),
                if (s.direcciones.length < 10)
                  OutlinedButton.icon(
                    onPressed: () => _agregar(context),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Agregar'),
                  ),
              ],
            ),
            const SizedBox(height: Espacio.s2),
            for (final d in s.direcciones) ...[
              _FichaDireccion(d),
              const SizedBox(height: Espacio.s2),
            ],
          ],
        );
      },
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio({
    required this.alAgregar,
    required this.alReintentar,
    this.error,
  });

  final VoidCallback alAgregar;
  final VoidCallback alReintentar;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Container(
      padding: const EdgeInsets.all(Espacio.s4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radios.ficha),
        border: Border.all(color: c.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            error == null
                ? Icons.add_location_alt_outlined
                : Icons.cloud_off_rounded,
            size: 32,
            color: c.tinta,
          ),
          const SizedBox(height: Espacio.s2),
          Text(
            error == null
                ? 'Guarda la dirección de tu casa o de una obra'
                : 'No se cargaron tus direcciones',
            style: t.titleLarge,
          ),
          const SizedBox(height: Espacio.s1),
          Text(
            error ?? 'Así no la escribes cada vez que pidas una cotización, y el maestro llega directo.',
            style: t.bodyMedium?.copyWith(color: c.tintaSuave),
          ),
          const SizedBox(height: Espacio.s3),
          if (error == null)
            FilledButton.icon(
              onPressed: alAgregar,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Agregar dirección'),
            )
          else
            OutlinedButton(
              onPressed: alReintentar,
              child: const Text('Reintentar'),
            ),
        ],
      ),
    );
  }
}

enum _Accion { editar, predeterminar, borrar }

class _FichaDireccion extends StatelessWidget {
  const _FichaDireccion(this.d);

  final Direccion d;

  Future<void> _accion(BuildContext context, _Accion a) async {
    final cubit = context.read<DireccionesCubit>();
    switch (a) {
      case _Accion.editar:
        final ok = await editarDireccion(
          context,
          inicial: d,
          guardar: cubit.guardar,
        );
        if (ok && context.mounted)
          Avisos.mostrar(
            context,
            'Dirección actualizada',
            tipo: TipoAviso.exito,
          );
      case _Accion.predeterminar:
        final r = await cubit.predeterminar(d.id!);
        if (!context.mounted) return;
        if (r case Err(:final failure)) {
          Avisos.fallo(context, failure);
        } else {
          Avisos.mostrar(
            context,
            '"${d.etiqueta}" es tu dirección principal',
            tipo: TipoAviso.exito,
          );
        }
      case _Accion.borrar:
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text('¿Borrar "${d.etiqueta}"?'),
            content: Text('${d.lineaCalle}\n${d.lineaZona}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: context.colores.peligro,
                  foregroundColor: context.colores.sobrePrimario,
                ),
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Borrar'),
              ),
            ],
          ),
        );
        if (ok != true) return;
        final r = await cubit.borrar(d.id!);
        if (!context.mounted) return;
        if (r case Err(:final failure)) {
          Avisos.fallo(context, failure);
        } else {
          Avisos.mostrar(context, 'Dirección borrada');
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Espacio.s3,
        Espacio.s2,
        Espacio.s1,
        Espacio.s2,
      ),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(Radios.ficha),
        border: Border.all(
          color: d.predeterminada ? c.tinta : c.borde,
          width: d.predeterminada ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: Espacio.s05),
            child: Icon(switch (d.etiqueta.toLowerCase()) {
              'casa' => Icons.home_outlined,
              'trabajo' || 'oficina' => Icons.work_outline_rounded,
              'taller' => Icons.handyman_outlined,
              _ => Icons.place_outlined,
            }, color: c.tinta),
          ),
          const SizedBox(width: Espacio.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: Espacio.s1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(d.etiqueta, style: t.titleMedium),
                    if (d.predeterminada)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Espacio.s1,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.acento,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Principal',
                          style: t.labelSmall?.copyWith(color: c.sobreAcento),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: Espacio.s05),
                Text(d.lineaCalle, style: t.bodyMedium),
                Text(
                  d.lineaZona,
                  style: t.bodyMedium?.copyWith(color: c.tintaSuave),
                ),
                if ((d.referencias ?? '').isNotEmpty) ...[
                  const SizedBox(height: Espacio.s05),
                  Text(d.referencias!, style: t.bodySmall),
                ],
              ],
            ),
          ),
          PopupMenuButton<_Accion>(
            tooltip: 'Opciones de ${d.etiqueta}',
            onSelected: (a) => _accion(context, a),
            itemBuilder: (_) => [
              const PopupMenuItem(value: _Accion.editar, child: Text('Editar')),
              if (!d.predeterminada)
                const PopupMenuItem(
                  value: _Accion.predeterminar,
                  child: Text('Usar como principal'),
                ),
              PopupMenuItem(
                value: _Accion.borrar,
                child: Text('Borrar', style: TextStyle(color: c.peligro)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
