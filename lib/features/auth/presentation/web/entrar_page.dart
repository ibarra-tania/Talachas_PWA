import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/auth_repository.dart';
import 'componentes_acceso.dart';

/// Acceso en la web (`/entrar`): correo y contraseña, o el celular con el
/// que el maestro se registró en la app (código por SMS).
///
/// Al iniciar sesión no navega: el router escucha la sesión y lleva a
/// `?desde=` o a `/cuenta`.
class EntrarPage extends StatefulWidget {
  /// Crea la página.
  const EntrarPage({super.key});

  @override
  State<EntrarPage> createState() => _EntrarPageState();
}

class _EntrarPageState extends State<EntrarPage>
    with SingleTickerProviderStateMixin {
  late final _pestanas = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _pestanas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MarcoAcceso(
      titulo: 'Entra a tu cuenta',
      pie: const EnlaceAcceso(
        prefijo: '¿Todavía no tienes cuenta?',
        texto: 'Crear cuenta',
        ruta: '/registro',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(
            controller: _pestanas,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelPadding: const EdgeInsets.only(right: Espacio.s3),
            tabs: const [
              Tab(text: 'Con correo'),
              Tab(text: 'Con celular'),
            ],
          ),
          const SizedBox(height: Espacio.s3),
          AnimatedBuilder(
            animation: _pestanas,
            builder: (_, _) => IndexedStack(
              index: _pestanas.index,
              sizing: StackFit.loose,
              children: [
                Visibility(
                  visible: _pestanas.index == 0,
                  maintainState: true,
                  child: const _FormCorreo(),
                ),
                Visibility(
                  visible: _pestanas.index == 1,
                  maintainState: true,
                  child: const _FormCelular(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormCorreo extends StatefulWidget {
  const _FormCorreo();

  @override
  State<_FormCorreo> createState() => _FormCorreoState();
}

class _FormCorreoState extends State<_FormCorreo> {
  final _auth = sl<AuthRepository>();
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _cargando = true);
    final r = await _auth.entrarConCorreo(
      correo: _correo.text,
      contrasena: _contrasena.text,
    );
    if (!mounted) return;
    setState(() => _cargando = false);
    if (r case Err(:final failure)) {
      await HapticFeedback.mediumImpact();
      setState(() => _error = failure.mensaje);
    } else {
      TextInput.finishAutofillContext();
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampoCorreo(controlador: _correo),
        const SizedBox(height: Espacio.s2),
        CampoContrasena(controlador: _contrasena, alEnviar: _entrar),
        const Align(
          alignment: Alignment.centerRight,
          child: EnlaceAcceso(
            texto: '¿Olvidaste tu contraseña?',
            ruta: '/recuperar',
          ),
        ),
        const SizedBox(height: Espacio.s1),
        ErrorFormulario(_error),
        BotonEnviar(texto: 'Entrar', cargando: _cargando, alTocar: _entrar),
      ],
    ),
  );
}

class _FormCelular extends StatefulWidget {
  const _FormCelular();

  @override
  State<_FormCelular> createState() => _FormCelularState();
}

class _FormCelularState extends State<_FormCelular> {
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

  Future<void> _continuar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final r = _codigoEnviado
        ? await _auth.verificarOtpSms(telefonoE164: _e164, codigo: _codigo.text)
        : await _auth.enviarOtpSms(_e164);
    if (!mounted) return;
    setState(() => _cargando = false);
    switch (r) {
      case Ok():
        if (!_codigoEnviado) setState(() => _codigoEnviado = true);
      case Err(:final failure):
        await HapticFeedback.mediumImpact();
        setState(() => _error = failure.mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Para maestros que se registraron en la app con su número.',
          style: t.bodyMedium?.copyWith(color: c.tintaSuave),
        ),
        const SizedBox(height: Espacio.s2),
        AnimatedSwitcher(
          duration: Duracion.media,
          child: !_codigoEnviado
              ? TextField(
                  key: const ValueKey('tel'),
                  controller: _tel,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onSubmitted: (_) => _continuar(),
                  decoration: const InputDecoration(
                    labelText: 'Celular a 10 dígitos',
                    prefixText: '+52 ',
                  ),
                )
              : Column(
                  key: const ValueKey('otp'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _codigo,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      textAlign: TextAlign.center,
                      onSubmitted: (_) => _continuar(),
                      style: AppTheme.cifras(t.headlineMedium)
                          .copyWith(letterSpacing: 8),
                      decoration: const InputDecoration(
                        labelText: 'Código de 6 dígitos',
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() {
                          _codigoEnviado = false;
                          _codigo.clear();
                        }),
                        child: Text('Cambiar el número ${_tel.text}'),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: Espacio.s2),
        ErrorFormulario(_error),
        BotonEnviar(
          texto: _codigoEnviado ? 'Entrar' : 'Enviarme el código',
          cargando: _cargando,
          alTocar: _continuar,
        ),
      ],
    );
  }
}
