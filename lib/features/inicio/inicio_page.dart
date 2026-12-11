import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/catalogos.dart';
import '../../core/di/injector.dart';
import '../../core/security/accion_critica.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/componentes.dart';
import '../../core/ui/skeleton.dart';
import '../perfil/data/mi_perfil_repository.dart';
import '../perfil/domain/mi_perfil.dart';
import '../trabajos/domain/entities/trabajo.dart';
import '../trabajos/domain/repositories/trabajo_repository.dart';
import '../trabajos/presentation/bloc/sync_bloc.dart';
import '../trabajos/presentation/pages/mis_trabajos_page.dart';
import '../trabajos/presentation/widgets/tarjeta_trabajo.dart';

/// Panel "Inicio": resumen del maestro y el siguiente paso más útil.
class InicioPage extends StatefulWidget {
  /// Crea la página.
  const InicioPage({super.key});

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  final _repo = sl<TrabajoRepository>();
  final _perfil = sl<MiPerfilRepository>();
  late final Stream<List<Trabajo>> _trabajos = _repo.observarMisTrabajos();

  Future<void> _actualizar() async {
    context.read<SyncBloc>().add(const SyncSolicitado());
    await Future.wait([_repo.refrescarEstados(), _perfil.refrescar()]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _actualizar,
          child: StreamBuilder<List<Trabajo>>(
            stream: _trabajos,
            builder: (context, snap) {
              final trabajos = snap.data;
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
                children: [
                  ValueListenableBuilder<MiPerfil?>(
                    valueListenable: _perfil.actual,
                    builder: (_, p, _) => _Encabezado(p),
                  ),
                  const SizedBox(height: 16),
                  const SizedBox(height: 16),
                  if (trabajos == null)
                    const Skeleton(height: 180)
                  else ...[
                    _Metricas(trabajos),
                    const SizedBox(height: 20),
                    _SiguientePaso(trabajos),
                    ValueListenableBuilder<MiPerfil?>(
                      valueListenable: _perfil.actual,
                      builder: (_, p, _) => p == null || p.pendientes.isEmpty
                          ? const SizedBox.shrink()
                          : _CompletarPerfil(p),
                    ),
                    const SizedBox(height: 8),
                    const TituloSeccion('¿Cómo se verifica un trabajo?'),
                    const _ComoFunciona(),
                    if (trabajos.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      TituloSeccion(
                        'Recientes',
                        accion: TextButton(
                          onPressed: () => context.go('/trabajos'),
                          child: const Text('Ver todos'),
                        ),
                      ),
                      for (final t in trabajos.take(3))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TarjetaTrabajo(t),
                        ),
                    ],
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado(this.p);

  final MiPerfil? p;

  @override
  Widget build(BuildContext context) {
    final nombre = p?.nombre ?? 'Maestro';
    final oficio = p?.oficio == null ? null : oficios[p!.oficio];
    return Row(
      children: [
        AvatarIniciales(nombre, tamano: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hola,',
                style: TextStyle(color: context.colores.tintaSuave),
              ),
              Text(
                nombre,
                style: Theme.of(context).textTheme.titleLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (oficio != null)
                Text(
                  oficio,
                  style: TextStyle(
                    color: context.colores.tintaSuave,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Metricas extends StatelessWidget {
  const _Metricas(this.trabajos);

  final List<Trabajo> trabajos;

  @override
  Widget build(BuildContext context) {
    int cuenta(FiltroTrabajos f) => trabajos.where(f.incluye).length;
    void ir(FiltroTrabajos f) => context.go('/trabajos?f=${f.name}');
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.9,
      children: [
        TarjetaMetrica(
          valor: trabajos.length,
          etiqueta: 'Trabajos registrados',
          icono: Icons.construction_rounded,
          color: context.colores.primario,
          onTap: () => ir(FiltroTrabajos.todos),
        ),
        TarjetaMetrica(
          valor: cuenta(FiltroTrabajos.verificados),
          etiqueta: 'Verificados por clientes',
          icono: Icons.verified_rounded,
          color: context.colores.sello,
          onTap: () => ir(FiltroTrabajos.verificados),
        ),
        TarjetaMetrica(
          valor: cuenta(FiltroTrabajos.confirmar),
          etiqueta: 'Esperan confirmación',
          icono: Icons.qr_code_2_rounded,
          color: context.colores.alerta,
          onTap: () => ir(FiltroTrabajos.confirmar),
        ),
        TarjetaMetrica(
          valor: cuenta(FiltroTrabajos.telefono),
          etiqueta: 'Sin subir (en el teléfono)',
          icono: Icons.phone_android_rounded,
          color: context.colores.ladrillo,
          onTap: () => ir(FiltroTrabajos.telefono),
        ),
      ],
    );
  }
}

/// La acción con más impacto ahora mismo.
class _SiguientePaso extends StatelessWidget {
  const _SiguientePaso(this.trabajos);

  final List<Trabajo> trabajos;

  @override
  Widget build(BuildContext context) {
    final porConfirmar = trabajos
        .where(FiltroTrabajos.confirmar.incluye)
        .toList();
    final sinSubir = trabajos.where(FiltroTrabajos.telefono.incluye).length;

    final (
      IconData icono,
      Color color,
      String titulo,
      String texto,
      String boton,
      VoidCallback accion,
    ) = switch ((trabajos.isEmpty, porConfirmar.isNotEmpty, sinSubir > 0)) {
      (true, _, _) => (
        Icons.photo_camera_rounded,
        context.colores.primario,
        'Registra tu primer trabajo',
        'Toma fotos del antes, durante y después. Quedan selladas con hora y ubicación.',
        'Nuevo trabajo',
        () => context.push('/captura'),
      ),
      (_, true, _) => (
        Icons.qr_code_2_rounded,
        context.colores.alerta,
        porConfirmar.length == 1
            ? '1 trabajo espera a tu cliente'
            : '${porConfirmar.length} trabajos esperan a tu cliente',
        'Muéstrale el QR de "${porConfirmar.first.titulo}". Al escanearlo, el trabajo queda verificado y aparece en tu perfil.',
        'Mostrar QR',
        () async {
          final ok = await AccionCritica.confirmar(
            context,
            motivo: 'Confirma que eres tú para generar el código del cliente',
          );
          if (ok && context.mounted)
            unawaited(context.push('/trabajo/${porConfirmar.first.id}/qr'));
        },
      ),
      (_, _, true) => (
        Icons.cloud_upload_rounded,
        context.colores.ladrillo,
        '$sinSubir sin subir',
        'Están seguros en tu teléfono. Se suben solos con señal; puedes intentarlo ahora.',
        'Enviar ahora',
        () => context.read<SyncBloc>().add(const SyncSolicitado()),
      ),
      _ => (
        Icons.add_a_photo_rounded,
        context.colores.sello,
        '¡Todo al día!',
        'Cada trabajo verificado sube tu reputación. Registra el siguiente al terminar.',
        'Nuevo trabajo',
        () => context.push('/captura'),
      ),
    };

    return Card(
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: color, width: 3)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color.withValues(alpha: 0.12), Colors.transparent],
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icono, color: color, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    titulo,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              texto,
              style: TextStyle(color: context.colores.tintaSuave, height: 1.4),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: accion,
              child: Text(boton),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompletarPerfil extends StatelessWidget {
  const _CompletarPerfil(this.p);

  final MiPerfil p;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/editar-perfil'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.badge_outlined, color: context.colores.primario),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Completa tu perfil',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Text(
                    '${(p.completitud * 100).round()} %',
                    style: TextStyle(
                      color: context.colores.primario,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: p.completitud,
                  minHeight: 8,
                  backgroundColor: context.colores.borde,
                  color: context.colores.primario,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Falta: ${p.pendientes.join(', ')}',
                style: TextStyle(
                  color: context.colores.tintaSuave,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Explica el recorrido completo de la evidencia (la duda más común).
class _ComoFunciona extends StatelessWidget {
  const _ComoFunciona();

  static const _pasos = [
    (
      Icons.photo_camera_rounded,
      'Tomas las fotos',
      'Antes, durante y después, con la cámara de la app. Se sellan con hora y GPS.',
    ),
    (
      Icons.cloud_upload_rounded,
      'Se suben solas',
      'Con señal se suben al servidor. Sin señal esperan seguras en tu teléfono.',
    ),
    (
      Icons.qr_code_scanner_rounded,
      'Tu cliente confirma',
      'Abre el trabajo y muestra el QR. Tu cliente lo escanea con su cámara.',
    ),
    (
      Icons.public_rounded,
      'Aparece en tu perfil',
      'Solo los trabajos confirmados se publican. Así nadie puede inventar evidencia.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < _pasos.length; i++)
            ListTile(
              leading: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    backgroundColor: context.colores.superficieAlta,
                    child: Icon(
                      _pasos[i].$1,
                      color: context.colores.primario,
                      size: 22,
                    ),
                  ),
                  Positioned(
                    right: -4,
                    top: -4,
                    child: CircleAvatar(
                      radius: 9,
                      backgroundColor: context.colores.primario,
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          color: context.colores.sobrePrimario,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              title: Text(
                _pasos[i].$2,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                _pasos[i].$3,
                style: TextStyle(
                  color: context.colores.tintaSuave,
                  height: 1.35,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
