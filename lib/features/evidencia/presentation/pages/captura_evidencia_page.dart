import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/ui/avisos.dart';
import '../../../trabajos/data/background/segundo_plano.dart';
import '../../../trabajos/domain/entities/foto_evidencia.dart';
import '../../../trabajos/presentation/bloc/sync_bloc.dart';
import '../../data/servicio_ubicacion.dart';
import '../cubit/captura_cubit.dart';
import '../widgets/formulario_trabajo_sheet.dart';
import '../widgets/visor_overlay.dart';

/// Pantalla de captura de evidencia en obra (solo app nativa).
///
/// Flujo: elegir etapa → disparar → (GPS + foto en paralelo) → marca de agua
/// y compresión en isolate → miniatura → "Continuar" → datos → guardar offline.
class CapturaEvidenciaPage extends StatelessWidget {
  /// Crea la página.
  const CapturaEvidenciaPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<CapturaCubit>()..inicializar(),
      child: const _CapturaVista(),
    );
  }
}

class _CapturaVista extends StatefulWidget {
  const _CapturaVista();

  @override
  State<_CapturaVista> createState() => _CapturaVistaState();
}

class _CapturaVistaState extends State<_CapturaVista>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// La cámara es un recurso exclusivo: se libera en segundo plano.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    final cubit = context.read<CapturaCubit>();
    if (estado == AppLifecycleState.inactive) unawaited(cubit.pausar());
    if (estado == AppLifecycleState.resumed) unawaited(cubit.reanudar());
  }

  Future<void> _continuar(BuildContext context) async {
    final cubit = context.read<CapturaCubit>();
    final datos = await showModalBottomSheet<DatosTrabajo>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colores.superficie,
      builder: (_) => const FormularioTrabajoSheet(),
    );
    if (datos == null || !context.mounted) return;
    final r = await cubit.guardar(
      titulo: datos.titulo,
      oficio: datos.oficio,
      descripcion: datos.descripcion,
      colonia: datos.colonia,
      municipio: datos.municipio,
    );
    if (r case Ok() when context.mounted) {
      context.read<SyncBloc>().add(const SyncSolicitado());
      unawaited(SincronizacionSegundoPlano.programarAlReconectar());
      Avisos.mostrar(
        context,
        'Trabajo guardado. Se enviará en cuanto haya señal.',
        tipo: TipoAviso.exito,
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<CapturaCubit, CapturaState>(
          listenWhen: (a, b) => b.aviso != null && a.aviso != b.aviso,
          listener: (context, s) {
            final f = s.aviso!;
            final permanente = f is PermissionFailure && f.permanente;
            Avisos.fallo(
              context,
              f,
              accion: permanente ? 'Ajustes' : null,
              onAccion: permanente
                  ? () => sl<ServicioUbicacion>().abrirAjustes()
                  : null,
            );
          },
        ),
        // Transparencia: el trabajador sabe que se protegió a terceros.
        BlocListener<CapturaCubit, CapturaState>(
          listenWhen: (a, b) =>
              b.fotos.length > a.fotos.length && b.rostrosUltimaFoto > 0,
          listener: (context, s) => Avisos.mostrar(
            context,
            s.rostrosUltimaFoto == 1
                ? 'Difuminamos 1 rostro para proteger su privacidad.'
                : 'Difuminamos ${s.rostrosUltimaFoto} rostros para proteger su privacidad.',
          ),
        ),
      ],
      child: Scaffold(
        backgroundColor: Colors.black,
        body: BlocBuilder<CapturaCubit, CapturaState>(
          builder: (context, s) {
            final cubit = context.read<CapturaCubit>();
            final camara = cubit.camara;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (camara != null && camara.value.isInitialized)
                  Center(child: CameraPreview(camara))
                else if (s.fase == FaseCaptura.sinPermisoCamara)
                  const _SinPermiso()
                else
                  const Center(child: CircularProgressIndicator()),
                VisorOverlay(
                  precisionGps: s.precisionGps,
                  procesando: s.fase == FaseCaptura.procesando,
                ),
                SafeArea(child: _BarraSuperior(fotos: s.fotos.length)),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    child: _PanelInferior(
                      estado: s,
                      onContinuar: s.completo
                          ? () => _continuar(context)
                          : null,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BarraSuperior extends StatelessWidget {
  const _BarraSuperior({required this.fotos});

  final int fotos;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          IconButton.filledTonal(
            tooltip: 'Cancelar',
            onPressed: () => context.pop(),
            icon: const Icon(Icons.close_rounded),
          ),
          const Spacer(),
          // Comunica la regla antifraude: no hay botón de galería.
          Semantics(
            label: 'Solo cámara. La galería está bloqueada para evitar fotos falsas.',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.visorPanel,
                borderRadius: BorderRadius.circular(100),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_rounded,
                    size: 14,
                    color: AppColors.visorTexto,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Solo cámara',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.visorTexto,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Badge.count(
            count: fotos,
            isLabelVisible: fotos > 0,
            backgroundColor: context.colores.primario,
            textColor: context.colores.sobrePrimario,
            child: const Icon(
              Icons.photo_library_outlined,
              color: AppColors.visorTextoSuave,
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelInferior extends StatelessWidget {
  const _PanelInferior({required this.estado, required this.onContinuar});

  final CapturaState estado;
  final VoidCallback? onContinuar;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CapturaCubit>();
    final ocupado =
        estado.fase == FaseCaptura.procesando ||
        estado.fase == FaseCaptura.guardando;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Color(0xE60B0D10)],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (estado.fotos.isNotEmpty)
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: estado.fotos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final f = estado.fotos[i];
                  return _Miniatura(
                    foto: f,
                    bytes: estado.miniaturas[f.id],
                    onEliminar: () => cubit.eliminarFoto(f.id),
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
          SegmentedButton<EtapaFoto>(
            segments: [
              for (final e in EtapaFoto.values)
                ButtonSegment(value: e, label: Text(e.etiqueta)),
            ],
            selected: {estado.etapa},
            showSelectedIcon: false,
            onSelectionChanged: ocupado
                ? null
                : (s) => cubit.seleccionarEtapa(s.first),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(child: SizedBox()),
              _Obturador(ocupado: ocupado, onPressed: cubit.capturar),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: ocupado ? null : onContinuar,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Seguir'),
                  ),
                ),
              ),
            ],
          ),
          if (!estado.completo && estado.fotos.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Falta una foto de "Después"',
                style: TextStyle(
                  color: AppColors.visorTexto,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Obturador con animación de presión y anillo de progreso.
class _Obturador extends StatefulWidget {
  const _Obturador({required this.ocupado, required this.onPressed});

  final bool ocupado;
  final Future<void> Function() onPressed;

  @override
  State<_Obturador> createState() => _ObturadorState();
}

class _ObturadorState extends State<_Obturador> {
  bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    final dur = context.sinAnimaciones
        ? Duration.zero
        : const Duration(milliseconds: 120);
    return Semantics(
      button: true,
      label: 'Tomar foto',
      enabled: !widget.ocupado,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _presionado = true),
        onTapCancel: () => setState(() => _presionado = false),
        onTapUp: (_) {
          setState(() => _presionado = false);
          if (!widget.ocupado) unawaited(widget.onPressed());
        },
        child: AnimatedScale(
          scale: _presionado ? 0.88 : 1,
          duration: dur,
          child: SizedBox.square(
            dimension: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.visorTexto, width: 5),
                  ),
                ),
                AnimatedContainer(
                  duration: dur,
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.ocupado
                        ? AppColors.visorTextoSuave
                        : AppColors.visorTexto,
                  ),
                ),
                if (widget.ocupado)
                  SizedBox.square(
                    dimension: 84,
                    child: CircularProgressIndicator(
                      strokeWidth: 5,
                      color: context.colores.alerta,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura({
    required this.foto,
    required this.bytes,
    required this.onEliminar,
  });

  final FotoEvidencia foto;
  final Uint8List? bytes;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: bytes == null
              ? const SizedBox.square(dimension: 64)
              : Image.memory(
                  bytes!,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  cacheWidth: 128,
                  semanticLabel: 'Foto ${foto.etapa.etiqueta}',
                ),
        ),
        Positioned(
          left: 4,
          bottom: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            color: context.colores.primario,
            child: Text(
              foto.etapa.etiqueta,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: context.colores.sobrePrimario,
              ),
            ),
          ),
        ),
        Positioned(
          right: -8,
          top: -8,
          child: IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Quitar foto',
            onPressed: onEliminar,
            icon: Icon(Icons.cancel, color: context.colores.peligro, size: 20),
          ),
        ),
      ],
    );
  }
}

class _SinPermiso extends StatelessWidget {
  const _SinPermiso();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              size: 64,
              color: AppColors.visorTexto,
            ),
            const SizedBox(height: 16),
            Text(
              'Necesitamos la cámara',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: AppColors.visorTexto),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Las fotos solo se aceptan si se toman aquí, en el momento. Así tus clientes saben que son reales.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.visorTextoSuave),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => sl<ServicioUbicacion>().abrirAjustes(),
              child: const Text('Abrir ajustes'),
            ),
          ],
        ),
      ),
    );
  }
}
