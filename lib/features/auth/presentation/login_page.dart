import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/di/injector.dart';
import '../../../core/error/result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/sello.dart';
import '../../../core/ui/haptics.dart';
import '../domain/auth_repository.dart';

/// Registro / acceso del trabajador con su celular (HU-01).
///
/// Dos pasos: número → código SMS. El número nunca aparece en el perfil.
class LoginPage extends StatefulWidget {
  /// Crea la página.
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _auth = sl<AuthRepository>();
  final _tel = TextEditingController();
  final _codigo = TextEditingController();
  bool _codigoEnviado = false;
  bool _cargando = false;
  String? _error;

  String get _e164 => '+52${_tel.text.replaceAll(RegExp(r'\D'), '')}';

  @override
  void dispose() {
    _tel.dispose();
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _ejecutar(
    Future<Result<void>> Function() f, {
    VoidCallback? alExito,
  }) async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final r = await f();
    if (!mounted) return;
    setState(() => _cargando = false);
    switch (r) {
      case Ok():
        await Haptics.exito();
        alExito?.call();
      case Err(:final failure):
        await Haptics.advertencia();
        setState(() => _error = failure.mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Sello(
                    tamano: 104,
                    semilla: 'talachas',
                    arriba: 'PASAPORTE DE OFICIOS',
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Talachas',
                  style: t.displaySmall?.copyWith(
                    color: context.colores.primario,
                  ),
                ),
                Text('Tu trabajo habla por ti.', style: t.titleMedium),
                const SizedBox(height: 32),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: !_codigoEnviado
                      ? TextField(
                          key: const ValueKey('tel'),
                          controller: _tel,
                          keyboardType: TextInputType.phone,
                          autofillHints: const [
                            AutofillHints.telephoneNumberNational,
                          ],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Celular (10 dígitos)',
                            prefixText: '+52 ',
                            errorText: _error,
                          ),
                        )
                      : TextField(
                          key: const ValueKey('otp'),
                          controller: _codigo,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 28,
                            letterSpacing: 10,
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Código que te llegó por SMS',
                            errorText: _error,
                          ),
                        ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _cargando
                      ? null
                      : () => !_codigoEnviado
                            ? _ejecutar(
                                () => _auth.enviarOtpSms(_e164),
                                alExito: () =>
                                    setState(() => _codigoEnviado = true),
                              )
                            : _ejecutar(
                                () => _auth.verificarOtpSms(
                                  telefonoE164: _e164,
                                  codigo: _codigo.text,
                                ),
                              ),
                  child: _cargando
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : Text(_codigoEnviado ? 'Entrar' : 'Enviarme el código'),
                ),
                if (_codigoEnviado)
                  TextButton(
                    onPressed: () => setState(() => _codigoEnviado = false),
                    child: const Text('Cambiar número'),
                  ),
                const SizedBox(height: 24),
                Text(
                  'Tu número solo sirve para entrar. Nunca se muestra en tu perfil.',
                  style: TextStyle(color: context.colores.tintaSuave),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
