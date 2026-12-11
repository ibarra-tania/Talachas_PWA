import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/catalogos.dart';
import '../../../core/di/injector.dart';
import '../../../core/error/result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/componentes.dart';
import '../../../core/ui/haptics.dart';
import '../data/mi_perfil_repository.dart';

/// Edición del perfil público (nombre, oficio, colonia, municipio, bio).
///
/// Las mismas reglas que impone la BD (`CHECK` de longitudes y catálogo de
/// oficios) se validan aquí para dar el error en el campo correcto.
class EditarPerfilPage extends StatefulWidget {
  /// Crea la página.
  const EditarPerfilPage({super.key});

  @override
  State<EditarPerfilPage> createState() => _EditarPerfilPageState();
}

class _EditarPerfilPageState extends State<EditarPerfilPage> {
  final _repo = sl<MiPerfilRepository>();
  final _form = GlobalKey<FormState>();
  late final _p = _repo.actual.value;
  late final _nombre = TextEditingController(
    text: _esGenerico ? '' : _p?.nombre,
  );
  late final _colonia = TextEditingController(text: _p?.colonia);
  late final _municipio = TextEditingController(text: _p?.municipio);
  late final _bio = TextEditingController(text: _p?.bio);
  late String? _oficio = _p?.oficio;
  bool _guardando = false;

  bool get _esGenerico =>
      _p?.pendientes.contains('Escribe tu nombre real o de negocio') ?? false;

  @override
  void dispose() {
    for (final c in [_nombre, _colonia, _municipio, _bio]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    if (_oficio == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Elige tu oficio')));
      return;
    }
    setState(() => _guardando = true);
    final r = await _repo.actualizar(
      nombre: _nombre.text,
      oficio: _oficio,
      colonia: _colonia.text,
      municipio: _municipio.text,
      bio: _bio.text,
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    switch (r) {
      case Ok():
        await Haptics.exito();
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Perfil actualizado')));
        context.pop();
      case Err(:final failure):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.mensaje)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_p == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar perfil')),
        body: const Center(
          child: Text('Conéctate a internet para cargar tu perfil.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Editar perfil')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const TituloSeccion('Cómo te ven tus clientes'),
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.words,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Nombre o nombre de tu negocio',
                hintText: 'Ej. Juan Pérez o Plomería Pérez',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              validator: (v) => (v ?? '').trim().length < 2
                  ? 'Escribe al menos 2 letras'
                  : null,
            ),
            const SizedBox(height: 8),
            Text(
              'Oficio principal',
              style: TextStyle(
                color: context.colores.tintaSuave,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final MapEntry(key: llave, value: nombre)
                    in oficios.entries)
                  ChoiceChip(
                    label: Text(nombre),
                    selected: _oficio == llave,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _oficio == llave
                          ? context.colores.sobrePrimario
                          : context.colores.tinta,
                    ),
                    onSelected: (_) => setState(() => _oficio = llave),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const TituloSeccion('Zona de trabajo'),
            TextFormField(
              controller: _colonia,
              textCapitalization: TextCapitalization.words,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Colonia',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _municipio,
              textCapitalization: TextCapitalization.words,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Municipio',
                prefixIcon: Icon(Icons.location_city_outlined),
              ),
            ),
            const AvisoInfo(
              icono: Icons.lock_outline_rounded,
              texto: 'Tu colonia solo se publica si lo permites en Privacidad. Tu domicilio y teléfono nunca se muestran.',
            ),
            const SizedBox(height: 20),
            const TituloSeccion('Presentación'),
            TextFormField(
              controller: _bio,
              maxLength: 500,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Ej. 15 años instalando tinacos, calentadores y drenaje. Trabajo limpio y con garantía.',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _guardando ? null : _guardar,
            icon: _guardando
                ? SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.colores.sobrePrimario,
                    ),
                  )
                : const Icon(Icons.check_rounded),
            label: const Text('Guardar'),
          ),
        ),
      ),
    );
  }
}
