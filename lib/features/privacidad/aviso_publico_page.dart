import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/error/result.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/markdown_simple.dart';
import '../../core/ui/skeleton.dart';
import 'privacidad_repository.dart';

/// Aviso de privacidad vigente en modo lectura, accesible sin cuenta
/// (lo enlaza el formulario de cotización y el pie del directorio).
class AvisoPublicoPage extends StatelessWidget {
  /// Crea la página.
  const AvisoPublicoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Aviso de privacidad')),
      body: FutureBuilder<Result<AvisoPrivacidad>>(
        future: sl<PrivacidadRepository>().avisoVigente(),
        builder: (context, snap) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 16),
                switch (snap.data) {
                  null => const Skeleton(height: 320),
                  Ok(:final value) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Versión ${value.version}',
                        style: TextStyle(color: context.colores.tintaSuave),
                      ),
                      const SizedBox(height: 12),
                      MarkdownSimple(value.contenido),
                    ],
                  ),
                  Err(:final failure) => Text(failure.mensaje),
                },
              ],
            ),
          ),
        ),
      ),
    );
  }
}
