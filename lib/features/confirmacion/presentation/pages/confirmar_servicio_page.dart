import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/ui/componentes.dart';
import '../../../auth/domain/auth_repository.dart';
import '../../domain/entities/confirmacion_qr.dart';
import '../cubit/confirmar_servicio_cubit.dart';

/// Pantalla web (PWA) del cliente para confirmar un servicio.
///
/// Entradas posibles:
/// * `/confirmar/<token>`: el cliente escaneó el QR con la cámara del celular.
/// * `/confirmar`: abre el escáner dentro de la PWA.
/// * `/m/<slug>/confirmar`: captura manual del OTP de 6 dígitos.
class ConfirmarServicioPage extends StatelessWidget {
  /// Crea la página.
  const ConfirmarServicioPage({super.key, this.token, this.slug});

  /// Token leído de la URL.
  final String? token;

  /// Slug del maestro (modo OTP).
  final String? slug;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = sl<ConfirmarServicioCubit>();
        if (token != null && sl<AuthRepository>().autenticado) unawaited(cubit.conToken(token!));
        return cubit;
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Confirmar trabajo')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 20),
                if (!sl<AuthRepository>().autenticado)
                  _AccesoCliente(regreso: Uri.base)
                else
                  _Contenido(token: token, slug: slug),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({required this.token, required this.slug});

  final String? token;
  final String? slug;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConfirmarServicioCubit, ConfirmarState>(
      builder: (context, s) {
        final cubit = context.read<ConfirmarServicioCubit>();
        final hijos = <Widget>[
          if (s.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AvisoInfo(
                color: context.colores.peligro,
                icono: Icons.error_outline_rounded,
                texto: s.error!.mensaje,
              ),
            ),
        ];

        return AnimatedSwitcher(
          duration: context.sinAnimaciones ? Duration.zero : const Duration(milliseconds: 300),
          child: switch (s.fase) {
            FaseConfirmar.enviando => const Padding(
              key: ValueKey('env'),
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            ),
            FaseConfirmar.resuelto || FaseConfirmar.resenado => Column(
              key: const ValueKey('res'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...hijos,
                _TarjetaResultado(respuesta: s.respuesta!),
                if (s.fase == FaseConfirmar.resenado)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text('¡Gracias! Tu reseña ya es pública.', textAlign: TextAlign.center),
                  )
                else if (s.puedeResenar)
                  _FormularioResena(
                    onEnviar: (e, c) => cubit.resenar(estrellas: e, comentario: c),
                  ),
              ],
            ),
            FaseConfirmar.inicial => Column(
              key: const ValueKey('ini'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...hijos,
                if (slug != null)
                  _EntradaOtp(onEnviar: (otp) => cubit.conOtp(slug!, otp))
                else if (token != null)
                  FilledButton(onPressed: () => cubit.conToken(token!), child: const Text('Confirmar trabajo'))
                else
                  _Escaner(onToken: cubit.conToken),
              ],
            ),
          },
        );
      },
    );
  }
}

class _TarjetaResultado extends StatelessWidget {
  const _TarjetaResultado({required this.respuesta});

  final RespuestaConfirmacion respuesta;

  @override
  Widget build(BuildContext context) {
    final ok = respuesta.resultado.exitoso;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              ok ? Icons.verified_rounded : Icons.error_outline_rounded,
              size: 72,
              color: ok ? context.colores.sello : context.colores.ladrillo,
            ),
            const SizedBox(height: 12),
            Text(
              respuesta.resultado.mensaje,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _FormularioResena extends StatefulWidget {
  const _FormularioResena({required this.onEnviar});

  final Future<void> Function(int estrellas, String? comentario) onEnviar;

  @override
  State<_FormularioResena> createState() => _FormularioResenaState();
}

class _FormularioResenaState extends State<_FormularioResena> {
  int _estrellas = 0;
  final _comentario = TextEditingController();

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('¿Cómo quedó el trabajo?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  iconSize: 40,
                  tooltip: '$i de 5 estrellas',
                  onPressed: () => setState(() => _estrellas = i),
                  icon: Icon(
                    i <= _estrellas ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: context.colores.primario,
                  ),
                ),
            ],
          ),
          TextField(
            controller: _comentario,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(labelText: 'Comentario (opcional)'),
          ),
          FilledButton(
            onPressed: _estrellas == 0 ? null : () => widget.onEnviar(_estrellas, _comentario.text),
            child: const Text('Publicar reseña'),
          ),
        ],
      ),
    );
  }
}

class _EntradaOtp extends StatefulWidget {
  const _EntradaOtp({required this.onEnviar});

  final ValueChanged<String> onEnviar;

  @override
  State<_EntradaOtp> createState() => _EntradaOtpState();
}

class _EntradaOtpState extends State<_EntradaOtp> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Escribe el código de 6 dígitos que te muestra el maestro.'),
        const SizedBox(height: 12),
        TextField(
          controller: _c,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 32, letterSpacing: 10, fontWeight: FontWeight.w800),
          decoration: const InputDecoration(counterText: ''),
          onSubmitted: widget.onEnviar,
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => widget.onEnviar(_c.text), child: const Text('Confirmar')),
      ],
    );
  }
}

/// Escáner de QR dentro de la PWA (usa getUserMedia en el navegador).
class _Escaner extends StatefulWidget {
  const _Escaner({required this.onToken});

  final ValueChanged<String> onToken;

  @override
  State<_Escaner> createState() => _EscanerState();
}

class _EscanerState extends State<_Escaner> {
  final _ctrl = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _leido = false;

  @override
  void dispose() {
    unawaited(_ctrl.dispose());
    super.dispose();
  }

  void _onDetect(BarcodeCapture captura) {
    if (_leido) return;
    final valor = captura.barcodes.firstOrNull?.rawValue;
    final token = valor == null ? null : Uri.tryParse(valor)?.pathSegments.lastOrNull;
    if (token != null && ConfirmacionQr.formatoToken.hasMatch(token)) {
      _leido = true;
      widget.onToken(token);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Apunta al código QR del maestro.'),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: AspectRatio(
            aspectRatio: 1,
            child: MobileScanner(
              controller: _ctrl,
              onDetect: _onDetect,
              errorBuilder: (context, error) {
                final sinPermiso = error.errorCode == MobileScannerErrorCode.permissionDenied;
                return ColoredBox(
                  color: context.colores.superficieAlta,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.no_photography_outlined, size: 48, color: context.colores.tintaSuave),
                          const SizedBox(height: 12),
                          Text(
                            sinPermiso
                                ? 'Necesitamos permiso de cámara para escanear el QR.'
                                : 'No se pudo abrir la cámara en este dispositivo.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'También puedes confirmar escribiendo el código de 6 dígitos en el perfil del maestro.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: context.colores.tintaSuave, fontSize: 13),
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: () => unawaited(_ctrl.start()),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Reintentar cámara'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _AccesoCliente extends StatefulWidget {
  const _AccesoCliente({required this.regreso});

  final Uri regreso;

  @override
  State<_AccesoCliente> createState() => _AccesoClienteState();
}

class _AccesoClienteState extends State<_AccesoCliente> {
  final _correo = TextEditingController();
  bool _enviado = false;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    final r = await sl<AuthRepository>().enviarEnlaceCorreo(correo: _correo.text, redireccion: widget.regreso);
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _enviado = r.isOk;
      _error = switch (r) {
        Ok() => null,
        Err(:final failure) => failure.mensaje,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_enviado) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Te enviamos un enlace. Ábrelo desde este celular para confirmar el trabajo.'),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Antes de confirmar, dinos quién eres', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Solo para evitar confirmaciones falsas. Tu correo nunca se muestra en el perfil del maestro.',
          style: TextStyle(color: context.colores.tintaSuave),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _correo,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: InputDecoration(labelText: 'Correo', errorText: _error),
          onSubmitted: (_) => _enviar(),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _enviando ? null : _enviar,
          child: _enviando
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
              : const Text('Enviarme el enlace'),
        ),
      ],
    );
  }
}
