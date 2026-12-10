import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/ui/web/estructura_web.dart';
import '../../descarga/presentation/descarga.dart';
import '../../perfil/data/mi_perfil_repository.dart';
import '../../perfil/domain/mi_perfil.dart';
import '../data/cuenta_repository.dart';
import 'secciones/seccion_perfil.dart';
import 'widgets/formulario_direccion.dart';

/// Primeros pasos tras registrarse (`/bienvenida`): foto, datos y dirección.
///
/// Cada paso se puede saltar; lo que falte se completa después en `/cuenta`.
class BienvenidaPage extends StatefulWidget {
  /// Crea la página.
  const BienvenidaPage({super.key});

  @override
  State<BienvenidaPage> createState() => _BienvenidaPageState();
}

class _BienvenidaPageState extends State<BienvenidaPage> {
  final _perfiles = sl<MiPerfilRepository>();
  int _paso = 0;
  static const _total = 3;

  @override
  void initState() {
    super.initState();
    unawaited(_perfiles.refrescar());
  }

  void _siguiente() => setState(() => _paso++);

  Future<void> _agregarDireccion() async {
    final ok = await editarDireccion(
      context,
      guardar: sl<CuentaRepository>().guardarDireccion,
    );
    if (ok && mounted) _siguiente();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final ancho = MediaQuery.sizeOf(context).width;

    return Scaffold(
      body: Column(
        children: [
          EncabezadoWeb(
            acciones: [
              if (_paso < _total)
                TextButton(
                  onPressed: () => context.go('/cuenta'),
                  child: const Text('Terminar después'),
                ),
            ],
          ),
          Expanded(
            child: ValueListenableBuilder<MiPerfil?>(
              valueListenable: _perfiles.actual,
              builder: (context, perfil, _) {
                if (perfil == null)
                  return const Center(child: CircularProgressIndicator());
                final maestro = perfil.esMaestro;
                final (titulo, bajada, cuerpo) = switch (_paso) {
                  0 => (
                    'Ponle cara a tu cuenta',
                    maestro
                        ? 'Los clientes confían más en un perfil con foto. Puede ser tu cara o el logo de tu negocio.'
                        : 'Así el maestro sabe con quién habla cuando le pides una cotización.',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AvatarEditable(),
                        const SizedBox(height: Espacio.s4),
                        Row(
                          children: [
                            FilledButton(
                              onPressed: _siguiente,
                              child: const Text('Continuar'),
                            ),
                            const SizedBox(width: Espacio.s1),
                            TextButton(
                              onPressed: _siguiente,
                              child: const Text('Saltar este paso'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  1 => (
                    maestro ? 'Tu oficio y tu zona' : 'Tus datos de contacto',
                    maestro
                        ? 'Con esto apareces en las búsquedas de tu colonia.'
                        : 'Tu nombre y tu WhatsApp para que el maestro te responda.',
                    SeccionPerfil(
                      key: ValueKey('ob-${perfil.id}'),
                      perfil: perfil,
                      enOnboarding: true,
                      alGuardar: _siguiente,
                    ),
                  ),
                  2 => (
                    maestro
                        ? '¿Dónde está tu taller?'
                        : '¿A dónde irá el maestro?',
                    maestro
                        ? 'Es opcional y privada: nunca se publica. La puedes cambiar cuando quieras.'
                        : 'Guarda tu dirección para no escribirla en cada cotización. Solo tú la ves.',
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _agregarDireccion,
                          icon: const Icon(
                            Icons.add_location_alt_outlined,
                            size: 20,
                          ),
                          label: const Text('Agregar dirección'),
                        ),
                        const SizedBox(width: Espacio.s1),
                        TextButton(
                          onPressed: _siguiente,
                          child: const Text('Lo hago después'),
                        ),
                      ],
                    ),
                  ),
                  _ => (
                    'Tu cuenta está lista',
                    maestro
                        ? 'Para registrar trabajos con fotos selladas necesitas la app en tu teléfono.'
                        : 'Ya puedes buscar maestros y pedir cotizaciones con tus datos guardados.',
                    Wrap(
                      spacing: Espacio.s1,
                      runSpacing: Espacio.s1,
                      children: [
                        if (maestro)
                          const BotonDescarga(
                            estilo: EstiloBotonDescarga.principal,
                          )
                        else
                          FilledButton(
                            onPressed: () => context.go('/directorio'),
                            child: const Text('Buscar maestros'),
                          ),
                        OutlinedButton(
                          onPressed: () => context.go('/cuenta'),
                          child: const Text('Ir a mi cuenta'),
                        ),
                      ],
                    ),
                  ),
                };

                return SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: Espacio.margen(ancho),
                    vertical: Espacio.s6,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: AnimatedSwitcher(
                        duration: Duracion.media,
                        child: Column(
                          key: ValueKey(_paso),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_paso < _total) ...[
                              _Progreso(paso: _paso, total: _total),
                              const SizedBox(height: Espacio.s4),
                            ],
                            Semantics(
                              header: true,
                              child: Text(titulo, style: t.headlineLarge),
                            ),
                            const SizedBox(height: Espacio.s1),
                            Text(
                              bajada,
                              style: t.bodyLarge?.copyWith(color: c.tintaSuave),
                            ),
                            const SizedBox(height: Espacio.s4),
                            cuerpo,
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// "Paso 2 de 3" con tres tramos: es una secuencia real, así que se numera.
class _Progreso extends StatelessWidget {
  const _Progreso({required this.paso, required this.total});

  final int paso;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final t = Theme.of(context).textTheme;
    return Semantics(
      label: 'Paso ${paso + 1} de $total',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Paso ${paso + 1} de $total',
              style: AppTheme.cifras(t.labelMedium)
                  .copyWith(color: c.tintaSuave),
            ),
            const SizedBox(height: Espacio.s1),
            Row(
              children: [
                for (var i = 0; i < total; i++) ...[
                  if (i > 0) const SizedBox(width: Espacio.s05),
                  Expanded(
                    child: AnimatedContainer(
                      duration: Duracion.media,
                      height: 4,
                      decoration: BoxDecoration(
                        color: i <= paso ? c.tinta : c.borde,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
