import 'package:flutter/material.dart';

import '../../../../core/catalogos.dart';
import '../../../../core/theme/app_colors.dart';

/// Datos capturados en el formulario del trabajo.
class DatosTrabajo {
  /// Crea los datos.
  const DatosTrabajo({
    required this.titulo,
    required this.oficio,
    this.descripcion,
    this.colonia,
    this.municipio,
  });

  /// Título.
  final String titulo;

  /// Oficio (clave del catálogo).
  final String oficio;

  /// Descripción.
  final String? descripcion;

  /// Colonia.
  final String? colonia;

  /// Municipio.
  final String? municipio;
}

/// Hoja inferior para describir el trabajo antes de guardarlo.
class FormularioTrabajoSheet extends StatefulWidget {
  /// Crea la hoja.
  const FormularioTrabajoSheet({super.key});

  @override
  State<FormularioTrabajoSheet> createState() => _FormularioTrabajoSheetState();
}

class _FormularioTrabajoSheetState extends State<FormularioTrabajoSheet> {
  final _form = GlobalKey<FormState>();
  final _titulo = TextEditingController();
  final _descripcion = TextEditingController();
  final _colonia = TextEditingController();
  final _municipio = TextEditingController();
  String _oficio = 'plomero';

  @override
  void dispose() {
    for (final c in [_titulo, _descripcion, _colonia, _municipio]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _limpio(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Datos del trabajo',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tu cliente verá esto en tu perfil. La ubicación exacta nunca se publica.',
                      style: TextStyle(color: context.colores.tintaSuave),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _titulo,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 120,
                      decoration: const InputDecoration(
                        labelText: '¿Qué hiciste?',
                        hintText: 'Cambio de tinaco de 1100 L',
                      ),
                      validator: (v) => (v ?? '').trim().length < 3
                          ? 'Escribe al menos 3 letras'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _oficio,
                      decoration: const InputDecoration(labelText: 'Oficio'),
                      items: [
                        for (final e in oficios.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: (v) => setState(() => _oficio = v ?? _oficio),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _colonia,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Colonia',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _municipio,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Municipio',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descripcion,
                      maxLines: 3,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Detalles (opcional)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('Guardar trabajo'),
                      onPressed: () {
                        if (!_form.currentState!.validate()) return;
                        Navigator.of(context).pop(
                          DatosTrabajo(
                            titulo: _titulo.text.trim(),
                            oficio: _oficio,
                            descripcion: _limpio(_descripcion),
                            colonia: _limpio(_colonia),
                            municipio: _limpio(_municipio),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
