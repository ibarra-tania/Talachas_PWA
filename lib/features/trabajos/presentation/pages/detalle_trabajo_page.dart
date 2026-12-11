import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/catalogos.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/security/accion_critica.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/ui/componentes.dart';
import '../../../../core/ui/skeleton.dart';
import '../../../perfil/data/mi_perfil_repository.dart';
import '../../domain/entities/foto_evidencia.dart';
import '../../domain/entities/fuente_foto.dart';
import '../../domain/entities/trabajo.dart';
import '../../domain/repositories/trabajo_repository.dart';
import '../bloc/sync_bloc.dart';
import '../widgets/estado_visual.dart';
import '../widgets/foto_trabajo.dart';
import '../widgets/linea_tiempo_trabajo.dart';
import '../widgets/tarjeta_trabajo.dart';
import '../widgets/visor_fotos.dart';

/// Detalle de un trabajo: galería por etapa, en qué paso va y qué sigue.
///
/// Es la respuesta a "registré evidencia y no aparece": muestra las fotos
/// (del teléfono o, si ya se subieron, de la nube) y explica por qué todavía
/// no es pública.
class DetalleTrabajoPage extends StatefulWidget {
  /// Crea la página.
  const DetalleTrabajoPage({super.key, required this.trabajoId});

  /// Id del trabajo.
  final String trabajoId;

  @override
  State<DetalleTrabajoPage> createState() => _DetalleTrabajoPageState();
}

class _DetalleTrabajoPageState extends State<DetalleTrabajoPage> {
  final _repo = sl<TrabajoRepository>();
  late final Stream<Trabajo?> _trabajo = _repo.observarTrabajo(
    widget.trabajoId,
  );
  Map<String, FuenteFoto> _fuentes = const {};
  String _firmaFotos = '';

  @override
  void initState() {
    super.initState();
    // Por si el cliente ya confirmó mientras la app estaba cerrada.
    unawaited(_repo.refrescarEstados());
  }

  /// Resuelve las fuentes cuando cambian las fotos (p. ej. al terminar de subir).
  void _resolverFotos(Trabajo t) {
    final firma = t.fotos.map((f) => '${f.id}:${f.subida}').join(',');
    if (firma == _firmaFotos) return;
    _firmaFotos = firma;
    unawaited(
      _repo.fuentesFotos(t.fotos).then((f) {
        if (mounted) setState(() => _fuentes = f);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Trabajo?>(
      stream: _trabajo,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return Scaffold(
            appBar: AppBar(),
            body: const Padding(
              padding: EdgeInsets.all(16),
              child: Skeleton(height: 260),
            ),
          );
        }
        final t = snap.data;
        if (t == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: Text('Este trabajo ya no está en el teléfono.'),
            ),
          );
        }
        _resolverFotos(t);
        final e = EstadoVisual.de(t, context.colores);
        final portada = portadaDe(t);

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: () async {
              await _repo.refrescarEstados();
              _firmaFotos = '';
              _resolverFotos(t);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 280,
                  backgroundColor: context.colores.fondo,
                  flexibleSpace: FlexibleSpaceBar(
                    titlePadding: const EdgeInsetsDirectional.only(
                      start: 56,
                      bottom: 14,
                      end: 16,
                    ),
                    title: Text(
                      t.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (portada != null)
                          GestureDetector(
                            onTap: () =>
                                _abrirVisor(t.fotos, t.fotos.indexOf(portada)),
                            child: FotoTrabajo(fuente: _fuentes[portada.id]),
                          )
                        else
                          ColoredBox(color: context.colores.superficie),
                        // Degradado para que el título se lea sobre cualquier foto.
                        const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0x66000000),
                                  Color(0x00000000),
                                  Color(0xE612161C),
                                ],
                                stops: [0, 0.4, 1],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  sliver: SliverList.list(
                    children: [
                      _TarjetaEstado(trabajo: t, estado: e),
                      const SizedBox(height: 20),
                      const TituloSeccion('Evidencia'),
                      _Galeria(
                        trabajo: t,
                        fuentes: _fuentes,
                        onAbrir: (i) => _abrirVisor(t.fotos, i),
                      ),
                      const SizedBox(height: 20),
                      const TituloSeccion('Recorrido'),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: LineaTiempoTrabajo(e),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const TituloSeccion('Datos del registro'),
                      _Datos(t),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _abrirVisor(List<FotoEvidencia> fotos, int i) =>
      VisorFotos.abrir(context, fotos: fotos, fuentes: _fuentes, inicial: i);
}

/// Estado actual, explicación y la acción que corresponde.
class _TarjetaEstado extends StatelessWidget {
  const _TarjetaEstado({required this.trabajo, required this.estado});

  final Trabajo trabajo;
  final EstadoVisual estado;

  @override
  Widget build(BuildContext context) {
    final t = trabajo;
    final slug = sl<MiPerfilRepository>().actual.value?.slug;
    final accion = switch ((t.estadoSync, t.estado)) {
      (EstadoSync.pendiente || EstadoSync.fallido, _) => FilledButton.icon(
        onPressed: () {
          context.read<SyncBloc>().add(const SyncSolicitado());
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Intentando subir… si no hay señal, se reintenta solo.',
              ),
            ),
          );
        },
        icon: const Icon(Icons.cloud_upload_rounded),
        label: const Text('Enviar ahora'),
      ),
      (EstadoSync.sincronizado, EstadoTrabajo.pendienteConfirmacion) =>
        FilledButton.icon(
          // Acción crítica: quien genera el QR podría autoconfirmar el trabajo.
          onPressed: () async {
            final ok = await AccionCritica.confirmar(
              context,
              motivo: 'Confirma que eres tú para generar el código del cliente',
            );
            if (ok && context.mounted)
              unawaited(context.push('/trabajo/${t.id}/qr'));
          },
          icon: const Icon(Icons.qr_code_2_rounded),
          label: const Text('Pedir confirmación al cliente'),
        ),
      (EstadoSync.sincronizado, EstadoTrabajo.verificado) when slug != null =>
        OutlinedButton.icon(
          onPressed: () => context.push('/m/$slug'),
          icon: const Icon(Icons.public_rounded),
          label: const Text('Ver en mi perfil público'),
        ),
      _ => null,
    };

    return Card(
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: estado.color, width: 3)),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: PastillaEstado(
                texto: estado.etiqueta,
                color: estado.color,
                icono: estado.icono,
              ),
            ),
            const SizedBox(height: 12),
            Text(estado.siguiente, style: const TextStyle(height: 1.45)),
            if (accion != null) ...[const SizedBox(height: 16), accion],
          ],
        ),
      ),
    );
  }
}

/// Fotos agrupadas por etapa: antes / durante / después.
class _Galeria extends StatelessWidget {
  const _Galeria({
    required this.trabajo,
    required this.fuentes,
    required this.onAbrir,
  });

  final Trabajo trabajo;
  final Map<String, FuenteFoto> fuentes;
  final void Function(int indice) onAbrir;

  @override
  Widget build(BuildContext context) {
    final fotos = trabajo.fotos;
    final pendientesDeFirmar = fotos.any(
      (f) => fuentes[f.id] is FotoNoDisponible,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final etapa in EtapaFoto.values)
          if (fotos.any((f) => f.etapa == etapa)) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${etapa.etiqueta} (${fotos.where((f) => f.etapa == etapa).length})',
                style: TextStyle(
                  color: context.colores.tintaSuave,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final f in fotos.where((f) => f.etapa == etapa))
                  Semantics(
                    button: true,
                    label: 'Foto ${etapa.etiqueta}',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: InkWell(
                        onTap: () => onAbrir(fotos.indexOf(f)),
                        child: FotoTrabajo(
                          fuente: fuentes[f.id],
                          anchoCache: 360,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
          ],
        if (pendientesDeFirmar)
          const AvisoInfo(
            icono: Icons.cloud_off_rounded,
            texto:
                'Estas fotos ya se subieron y se borraron del teléfono para ahorrar espacio. '
                'Se ven en cuanto haya señal.',
          ),
      ],
    );
  }
}

class _Datos extends StatelessWidget {
  const _Datos(this.t);

  final Trabajo t;

  @override
  Widget build(BuildContext context) {
    final lugar = [
      t.colonia,
      t.municipio,
    ].where((s) => s != null && s.trim().isNotEmpty).join(', ');
    return Card(
      child: Column(
        children: [
          _Fila(
            Icons.handyman_rounded,
            'Oficio',
            oficios[t.oficio] ?? t.oficio,
          ),
          _Fila(
            Icons.schedule_rounded,
            'Capturado',
            DateFormat.yMMMMd('es_MX')
                .add_Hm()
                .format(t.sello.capturadoEn.toLocal()),
          ),
          _Fila(
            Icons.gps_fixed_rounded,
            'Precisión GPS',
            '± ${t.sello.precisionM.round()} m',
          ),
          if (lugar.isNotEmpty) _Fila(Icons.place_outlined, 'Zona', lugar),
          if ((t.descripcion ?? '').trim().isNotEmpty)
            _Fila(Icons.notes_rounded, 'Descripción', t.descripcion!),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: context.colores.tintaSuave,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'La ubicación exacta solo sirve como prueba antifraude; nunca se publica.',
                    style: TextStyle(
                      color: context.colores.tintaSuave,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.icono, this.etiqueta, this.valor);

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icono, color: context.colores.primario),
    title: Text(
      etiqueta,
      style: TextStyle(color: context.colores.tintaSuave, fontSize: 13),
    ),
    subtitle: Text(
      valor,
      style: TextStyle(
        color: context.colores.tinta,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
