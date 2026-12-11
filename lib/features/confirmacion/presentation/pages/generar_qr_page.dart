import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/config/env.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../trabajos/domain/repositories/trabajo_repository.dart';
import '../cubit/qr_confirmacion_cubit.dart';

/// Pantalla del maestro: muestra el QR temporal para que el cliente confirme.
///
/// Se mantiene escuchando por Realtime; cuando el cliente confirma, cambia a
/// un estado de éxito con vibración, sin que el maestro toque nada.
class GenerarQrPage extends StatelessWidget {
  /// Crea la página para [trabajoId].
  const GenerarQrPage({super.key, required this.trabajoId});

  /// Trabajo a confirmar.
  final String trabajoId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<QrConfirmacionCubit>()..iniciar(trabajoId),
      child: Scaffold(
        appBar: AppBar(title: const Text('Confirmación del cliente')),
        body: SafeArea(
          child: BlocConsumer<QrConfirmacionCubit, QrState>(
            // La confirmación llega por Realtime: se refleja también en la
            // copia local para que la lista y el detalle digan "Verificado".
            listenWhen: (_, s) => s is QrConfirmado,
            listener: (_, _) => sl<TrabajoRepository>().refrescarEstados(),
            builder: (context, s) => AnimatedSwitcher(
              duration: context.sinAnimaciones ? Duration.zero : const Duration(milliseconds: 350),
              switchInCurve: Curves.easeOutBack,
              child: switch (s) {
                QrCargando() => const Center(key: ValueKey('cargando'), child: CircularProgressIndicator()),
                QrListo(:final confirmacion, :final restante) => _QrVigente(
                  key: const ValueKey('listo'),
                  datos: confirmacion.enlace(Env.publicBaseUrl).toString(),
                  otp: confirmacion.otp,
                  restante: restante,
                ),
                QrConfirmado() => const _Confirmado(key: ValueKey('ok')),
                QrExpirado() => _Mensaje(
                  key: const ValueKey('exp'),
                  icono: Icons.timer_off_rounded,
                  texto: 'El código expiró.',
                  accion: 'Generar otro código',
                  onAccion: () => context.read<QrConfirmacionCubit>().iniciar(trabajoId),
                ),
                QrError(:final failure) => _Mensaje(
                  key: const ValueKey('err'),
                  icono: Icons.cloud_off_rounded,
                  texto: '${failure.mensaje}\nEl trabajo debe estar sincronizado para generar el código.',
                  accion: 'Reintentar',
                  onAccion: () => context.read<QrConfirmacionCubit>().iniciar(trabajoId),
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _QrVigente extends StatelessWidget {
  const _QrVigente({super.key, required this.datos, required this.otp, required this.restante});

  final String datos;
  final String otp;
  final Duration restante;

  @override
  Widget build(BuildContext context) {
    final h = restante.inHours;
    final m = restante.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seg = restante.inSeconds.remainder(60).toString().padLeft(2, '0');
    final lado = MediaQuery.sizeOf(context).shortestSide.clamp(200.0, 360.0) - 48;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Pide a tu cliente que escanee este código con la cámara de su celular.',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colores.primario, width: 6),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Semantics(
                    label: 'Código QR de confirmación',
                    child: QrImageView(
                      data: datos,
                      size: lado,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                      // Tinta oscura fija sobre fondo blanco para garantizar escaneo en modo claro y oscuro.
                      eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.claro.tinta),
                      dataModuleStyle: QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: AppColors.claro.tinta,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            Text(
              '¿Sin cámara? Código de 6 dígitos:',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            SelectableText(
              '${otp.substring(0, 3)} ${otp.substring(3)}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                letterSpacing: 8,
                color: context.colores.primario,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const _Pulso(),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Esperando al cliente. Vence en ${h}h $m:$seg',
                    style: TextStyle(color: context.colores.tintaSuave),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Punto ámbar que "late" mientras se espera la confirmación en vivo.
class _Pulso extends StatefulWidget {
  const _Pulso();

  @override
  State<_Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<_Pulso> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.sinAnimaciones ? _c.stop() : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.3, end: 1.0).animate(_c),
    child: DecoratedBox(
      decoration: BoxDecoration(color: context.colores.primario, shape: BoxShape.circle),
      child: const SizedBox.square(dimension: 12),
    ),
  );
}

class _Confirmado extends StatelessWidget {
  const _Confirmado({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.4, end: 1),
            duration: context.sinAnimaciones ? Duration.zero : const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Icon(Icons.verified_rounded, size: 120, color: context.colores.sello),
          ),
          const SizedBox(height: 16),
          Text('Trabajo verificado', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text('Ya aparece en tu perfil público.', style: TextStyle(color: context.colores.tintaSuave)),
          const SizedBox(height: 24),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Listo')),
        ],
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({super.key, required this.icono, required this.texto, required this.accion, required this.onAccion});

  final IconData icono;
  final String texto;
  final String accion;
  final VoidCallback onAccion;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 64, color: context.colores.ladrillo),
          const SizedBox(height: 16),
          Text(texto, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          OutlinedButton(onPressed: onAccion, child: Text(accion)),
        ],
      ),
    ),
  );
}
