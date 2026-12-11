import 'package:flutter/material.dart';

import '../../../../core/catalogos.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/error/result.dart';
import '../../../../core/platform/puente_web.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/avisos.dart';
import '../../../../core/ui/componentes.dart';
import '../../../../core/util/telefono.dart';
import '../../../auth/domain/auth_repository.dart';
import '../../../auth/domain/validadores.dart';
import '../../../auth/presentation/web/componentes_acceso.dart';
import '../../../perfil/data/mi_perfil_repository.dart';
import '../../../perfil/domain/mi_perfil.dart';
import '../../data/cuenta_repository.dart';

/// Datos del perfil: foto, nombre, tipo de cuenta, oficio, zona, presentación
/// y el WhatsApp privado. Un solo botón guarda todo.
class SeccionPerfil extends StatefulWidget {
  /// Crea la sección.
  const SeccionPerfil({
    super.key,
    required this.perfil,
    this.alGuardar,
    this.enOnboarding = false,
  });

  /// Perfil cargado.
  final MiPerfil perfil;

  /// Tras guardar con éxito (el onboarding avanza de paso).
  final VoidCallback? alGuardar;

  /// Versión corta para `/bienvenida`: sin avance, foto ni tipo de cuenta
  /// (esos van en su propio paso o ya se eligieron al registrarse).
  final bool enOnboarding;

  @override
  State<SeccionPerfil> createState() => _SeccionPerfilState();
}

class _SeccionPerfilState extends State<SeccionPerfil> {
  final _perfiles = sl<MiPerfilRepository>();
  final _cuenta = sl<CuentaRepository>();
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(
    text: _generico ? '' : widget.perfil.nombre,
  );
  late final _colonia = TextEditingController(text: widget.perfil.colonia);
  late final _municipio = TextEditingController(text: widget.perfil.municipio);
  late final _bio = TextEditingController(text: widget.perfil.bio);
  final _telefono = TextEditingController();
  late RolCuenta _rol = widget.perfil.rol;
  late String? _oficio = widget.perfil.oficio;
  String? _telefonoGuardado;
  bool _guardando = false;

  bool get _generico =>
      widget.perfil.pendientes.contains('Escribe tu nombre real o de negocio');

  @override
  void initState() {
    super.initState();
    _cargarTelefono();
  }

  Future<void> _cargarTelefono() async {
    final r = await _cuenta.telefonoWhatsapp();
    if (!mounted) return;
    if (r case Ok(:final value?)) {
      _telefonoGuardado = value;
      _telefono.text = formatearTelefono(value);
      setState(() {});
    }
  }

  @override
  void dispose() {
    for (final c in [_nombre, _colonia, _municipio, _bio, _telefono]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cambiarRol(RolCuenta nuevo) async {
    if (nuevo == _rol) return;
    if (nuevo == RolCuenta.cliente && widget.perfil.esMaestro) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('¿Dejar de aparecer como maestro?'),
          content: const Text(
            'Tu perfil público saldrá del directorio. Tus trabajos verificados se conservan '
            'y vuelven a verse si regresas a "Soy maestro".',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Cambiar a cliente'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _rol = nuevo);
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final esMaestro = _rol == RolCuenta.trabajador;
    if (esMaestro && _oficio == null) {
      Avisos.mostrar(
        context,
        'Elige tu oficio para aparecer en el directorio.',
        tipo: TipoAviso.error,
      );
      return;
    }
    setState(() => _guardando = true);

    Result<Object?> r = const Ok(null);
    if (_rol != widget.perfil.rol) r = await _perfiles.cambiarRol(_rol);
    if (r.isOk) {
      r = await _perfiles.actualizar(
        nombre: _nombre.text,
        oficio: esMaestro ? _oficio : null,
        colonia: _colonia.text,
        municipio: _municipio.text,
        bio: esMaestro ? _bio.text : null,
      );
    }
    final telefonoNuevo = _telefono.text.trim().isEmpty
        ? null
        : normalizarTelefono(_telefono.text);
    if (r.isOk && telefonoNuevo != _telefonoGuardado) {
      r = await _cuenta.guardarTelefono(_telefono.text);
      if (r case Ok(:final String? value)) _telefonoGuardado = value;
    }

    if (!mounted) return;
    setState(() => _guardando = false);
    switch (r) {
      case Ok():
        if (!widget.enOnboarding)
          Avisos.mostrar(context, 'Perfil guardado', tipo: TipoAviso.exito);
        widget.alGuardar?.call();
      case Err(:final failure):
        Avisos.fallo(context, failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final esMaestro = _rol == RolCuenta.trabajador;
    final vistaPrevia = normalizarTelefono(_telefono.text);

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.enOnboarding) ...[
            _Avance(perfil: widget.perfil),
            const SizedBox(height: Espacio.s4),
            const _Bloque('Foto'),
            const AvatarEditable(),
            const SizedBox(height: Espacio.s4),
            const _Bloque('Tipo de cuenta'),
            SelectorRol(valor: _rol, alCambiar: _cambiarRol),
            const SizedBox(height: Espacio.s4),
            const _Bloque('Datos'),
          ],
          TextFormField(
            controller: _nombre,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            maxLength: 80,
            autovalidateMode: AutovalidateMode.onUnfocus,
            decoration: InputDecoration(
              labelText: esMaestro ? 'Nombre o nombre de tu negocio' : 'Nombre',
              hintText: esMaestro ? 'Juan Pérez o Plomería Pérez' : null,
              counterText: '',
            ),
            validator: validarNombre,
          ),
          if (esMaestro) ...[
            const SizedBox(height: Espacio.s3),
            Text('Oficio principal', style: t.labelLarge),
            const SizedBox(height: Espacio.s1),
            Wrap(
              spacing: Espacio.s1,
              runSpacing: Espacio.s1,
              children: [
                for (final MapEntry(key: llave, value: nombre)
                    in oficios.entries)
                  ChoiceChip(
                    label: Text(nombre),
                    selected: _oficio == llave,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _oficio == llave ? c.fondo : c.tinta,
                    ),
                    onSelected: (_) => setState(() => _oficio = llave),
                  ),
              ],
            ),
          ],
          const SizedBox(height: Espacio.s3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _colonia,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Colonia',
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: Espacio.s2),
              Expanded(
                child: TextFormField(
                  controller: _municipio,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Municipio o alcaldía',
                    counterText: '',
                  ),
                ),
              ),
            ],
          ),
          if (esMaestro) ...[
            const SizedBox(height: Espacio.s1),
            Text(
              'La colonia solo aparece en tu perfil público si lo permites en Privacidad.',
              style: t.bodySmall,
            ),
            const SizedBox(height: Espacio.s3),
            TextFormField(
              controller: _bio,
              maxLength: 500,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Presentación',
                hintText: '15 años instalando tinacos, calentadores y drenaje. Trabajo limpio y con garantía.',
                alignLabelWithHint: true,
              ),
            ),
          ],
          const SizedBox(height: Espacio.s4),
          const _Bloque('WhatsApp'),
          TextFormField(
            controller: _telefono,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            autovalidateMode: AutovalidateMode.onUnfocus,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Número de WhatsApp',
              hintText: '55 1234 5678',
              prefixIcon: const Icon(Icons.chat_outlined),
              helperText: vistaPrevia == null
                  ? 'A 10 dígitos. Si no es de México, empieza con +.'
                  : 'Se guardará como ${formatearTelefono(vistaPrevia)}',
            ),
            validator: (v) => validarTelefono(v),
          ),
          const SizedBox(height: Espacio.s1),
          AvisoInfo(
            icono: Icons.lock_outline_rounded,
            texto: esMaestro
                ? 'Tu número nunca se escribe en tu perfil. Si en Privacidad activas el botón de WhatsApp, '
                      'el cliente lo ve solo al abrir el chat contigo.'
                : 'Solo lo usamos para que el maestro te responda cuando le pidas una cotización.',
          ),
          const SizedBox(height: Espacio.s4),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: _guardando ? null : _guardar,
              style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
              child: Text(
                _guardando
                    ? 'Guardando…'
                    : (widget.enOnboarding
                          ? 'Guardar y seguir'
                          : 'Guardar cambios'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bloque extends StatelessWidget {
  const _Bloque(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Espacio.s2),
    child: Text(texto, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// Barra de avance con lo que falta, en palabras.
class _Avance extends StatelessWidget {
  const _Avance({required this.perfil});

  final MiPerfil perfil;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final pct = (perfil.completitud * 100).round();
    if (pct >= 100) {
      return Row(
        children: [
          Icon(Icons.check_circle_rounded, color: c.sello),
          const SizedBox(width: Espacio.s1),
          Expanded(
            child: Text('Tu perfil está completo.', style: t.bodyMedium),
          ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(Espacio.s2),
      decoration: BoxDecoration(
        color: c.fondoAlterno,
        borderRadius: BorderRadius.circular(Radios.ficha),
        border: Border.all(color: c.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Tu perfil va al', style: t.titleSmall)),
              Text('$pct %', style: AppTheme.cifras(t.titleSmall)),
            ],
          ),
          const SizedBox(height: Espacio.s1),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: perfil.completitud,
              minHeight: 8,
              color: c.acento,
              backgroundColor: c.superficieAlta,
              semanticsLabel: 'Avance del perfil',
              semanticsValue: '$pct por ciento',
            ),
          ),
          const SizedBox(height: Espacio.s1),
          Text(
            'Falta: ${perfil.pendientes.map((p) => p.toLowerCase()).join('; ')}.',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Foto de perfil con "Cambiar" y "Quitar". La compresión ocurre en el
/// navegador (WebP 512 px); en la app nativa la foto se toma en Fase 2.
class AvatarEditable extends StatefulWidget {
  /// Crea el editor.
  const AvatarEditable({super.key});

  @override
  State<AvatarEditable> createState() => _AvatarEditableState();
}

class _AvatarEditableState extends State<AvatarEditable> {
  final _repo = sl<MiPerfilRepository>();
  bool _subiendo = false;

  Future<void> _cambiar() async {
    final ImagenElegida? imagen;
    try {
      imagen = await sl<PuenteWeb>().elegirImagen();
    } on FormatException {
      if (mounted) {
        Avisos.mostrar(
          context,
          'No pudimos leer esa imagen. Usa una foto JPG o PNG.',
          tipo: TipoAviso.error,
        );
      }
      return;
    }
    if (imagen == null || !mounted) return;
    setState(() => _subiendo = true);
    final r = await _repo.subirFoto(imagen.datos, imagen.tipo);
    if (!mounted) return;
    setState(() => _subiendo = false);
    switch (r) {
      case Ok():
        Avisos.mostrar(context, 'Foto actualizada', tipo: TipoAviso.exito);
      case Err(:final failure):
        Avisos.fallo(context, failure);
    }
  }

  Future<void> _quitar() async {
    setState(() => _subiendo = true);
    final r = await _repo.quitarFoto();
    if (!mounted) return;
    setState(() => _subiendo = false);
    if (r case Err(:final failure)) Avisos.fallo(context, failure);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return ValueListenableBuilder<MiPerfil?>(
      valueListenable: _repo.actual,
      builder: (context, p, _) {
        final url = _repo.urlFoto(p);
        const lado = 96.0;
        final iniciales = AvatarIniciales(p?.nombre ?? '?', tamano: lado);
        return Row(
          children: [
            SizedBox.square(
              dimension: lado,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (url == null)
                    iniciales
                  else
                    ClipRRect(
                      borderRadius: BorderRadius.circular(lado * 0.28),
                      child: Image.network(
                        url,
                        fit: BoxFit.cover,
                        cacheWidth: 192,
                        semanticLabel: 'Tu foto de perfil',
                        errorBuilder: (_, _, _) => iniciales,
                      ),
                    ),
                  if (_subiendo)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.fondo.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(lado * 0.28),
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: Espacio.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: Espacio.s1,
                    runSpacing: Espacio.s1,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _subiendo ? null : _cambiar,
                        icon: const Icon(Icons.photo_camera_outlined, size: 20),
                        label: Text(
                          url == null ? 'Subir foto' : 'Cambiar foto',
                        ),
                      ),
                      if (url != null)
                        TextButton(
                          onPressed: _subiendo ? null : _quitar,
                          child: const Text('Quitar'),
                        ),
                    ],
                  ),
                  const SizedBox(height: Espacio.s1),
                  Text(
                    'Una foto de tu cara o de tu logo. Se recorta en cuadrado.',
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
