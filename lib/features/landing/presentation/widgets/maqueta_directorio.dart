import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/sello.dart';
import '../../../perfil_publico/domain/perfil_publico.dart';
import '../../../perfil_publico/presentation/widgets/tarjeta_maestro.dart';

/// Vista previa del directorio dentro de un teléfono, hecha con los widgets
/// reales (`TarjetaMaestro`, `Sello`): lo que se ve aquí es lo que se usa.
///
/// El único movimiento de la portada ocurre aquí: al cargar, el sello cae
/// sobre la primera ficha. Con "reducir movimiento" aparece ya puesto.
class MaquetaDirectorio extends StatefulWidget {
  /// Crea la maqueta.
  const MaquetaDirectorio({super.key, this.ancho = 320, this.alTocar});

  /// Ancho del teléfono en pantalla (el contenido se escala desde 360).
  final double ancho;

  /// Al tocar cualquier ficha.
  final VoidCallback? alTocar;

  @override
  State<MaquetaDirectorio> createState() => _MaquetaDirectorioState();
}

class _MaquetaDirectorioState extends State<MaquetaDirectorio>
    with SingleTickerProviderStateMixin {
  late final _sello = AnimationController(
    vsync: this,
    duration: Duracion.sello,
  );
  Timer? _espera;

  // Ejemplos de muestra: la maqueta es una ilustración de la interfaz.
  static final _ejemplos = [
    PerfilPublico(
      slug: 'muestra-plomeria-hernandez',
      nombre: 'Plomería Hernández',
      oficio: 'plomero',
      colonia: 'Narvarte Poniente',
      municipio: 'Benito Juárez',
      reputacion: 4.9,
      numResenas: 31,
      trabajosVerificados: 12,
      numAvales: 4,
      insigniaAvalado: true,
      verificado: true,
      aceptaWhatsapp: true,
      miembroDesde: DateTime(2025, 3),
    ),
    PerfilPublico(
      slug: 'muestra-joel-ramirez',
      nombre: 'Joel Ramírez',
      oficio: 'plomero',
      colonia: 'Narvarte Oriente',
      municipio: 'Benito Juárez',
      reputacion: 4.8,
      numResenas: 12,
      trabajosVerificados: 7,
      numAvales: 1,
      insigniaAvalado: false,
      verificado: true,
      aceptaWhatsapp: true,
      miembroDesde: DateTime(2025, 8),
    ),
    PerfilPublico(
      slug: 'muestra-instalaciones-ortiz',
      nombre: 'Instalaciones Ortiz',
      oficio: 'plomero',
      colonia: 'Del Valle Centro',
      municipio: 'Benito Juárez',
      reputacion: 5,
      numResenas: 2,
      trabajosVerificados: 3,
      numAvales: 0,
      insigniaAvalado: false,
      verificado: true,
      miembroDesde: DateTime(2026, 6),
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sello.isAnimating || _sello.isCompleted || _espera != null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _sello.value = 1;
    } else {
      _espera = Timer(
        const Duration(milliseconds: 650),
        () => mounted ? _sello.forward() : null,
      );
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _sello.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final t = Theme.of(context).textTheme;
    const anchoLogico = 360.0;
    const altoLogico = 680.0;
    final escala = widget.ancho / (anchoLogico + 24);
    final marco = c.esOscuro
        ? const Color(0xFF334155)
        : const Color(0xFF0F172A);

    final pantalla = SizedBox(
      width: anchoLogico,
      height: altoLogico,
      child: ColoredBox(
        color: c.fondo,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Espacio.s2,
            Espacio.s3,
            Espacio.s2,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Talachas',
                style: AppTheme.rotulo(
                  TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: c.tinta,
                  ),
                ),
              ),
              const SizedBox(height: Espacio.s3),
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Busco un '),
                    TextSpan(
                      text: 'plomero',
                      style: TextStyle(
                        decoration: TextDecoration.underline,
                        decorationColor: c.tinta,
                        decorationThickness: 2,
                      ),
                    ),
                    const TextSpan(text: ' en '),
                    TextSpan(
                      text: 'Narvarte',
                      style: TextStyle(
                        decoration: TextDecoration.underline,
                        decorationColor: c.tinta,
                        decorationThickness: 2,
                      ),
                    ),
                  ],
                ),
                style: t.headlineMedium,
              ),
              const SizedBox(height: Espacio.s3),
              Text(
                '3 plomeros en Narvarte',
                style: t.labelMedium?.copyWith(color: c.tintaSuave),
              ),
              const SizedBox(height: Espacio.s1),
              for (final (i, p) in _ejemplos.indexed) ...[
                if (i > 0) const SizedBox(height: Espacio.s1),
                TarjetaMaestro(
                  perfil: p,
                  enRejilla: false,
                  onTap: widget.alTocar ?? () {},
                  // La primera ficha recibe el sello animado en su lugar de siempre.
                  selloPropio: i == 0
                      ? _SelloQueCae(animacion: _sello, perfil: p)
                      : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return Semantics(
      label: 'Vista previa del directorio: tres plomeros en Narvarte con sus trabajos verificados',
      child: ExcludeSemantics(
        child: SizedBox(
          width: widget.ancho,
          height: (altoLogico + 24) * escala,
          child: FittedBox(
            fit: BoxFit.contain,
            alignment: Alignment.topCenter,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: marco,
                borderRadius: BorderRadius.circular(44),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: pantalla,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// El sello entra grande y transparente y "golpea" la ficha: escala 1.9 → 1
/// con un ligero rebote, como un sello de goma.
class _SelloQueCae extends StatelessWidget {
  const _SelloQueCae({required this.animacion, required this.perfil});

  final Animation<double> animacion;
  final PerfilPublico perfil;

  @override
  Widget build(BuildContext context) {
    final escala = Tween(
      begin: 1.9,
      end: 1.0,
    ).chain(CurveTween(curve: Curves.easeOutBack)).animate(animacion);
    final opacidad = CurvedAnimation(
      parent: animacion,
      curve: const Interval(0, 0.35, curve: Curves.easeOut),
    );
    return FadeTransition(
      opacity: opacidad,
      child: ScaleTransition(
        scale: escala,
        child: Sello(
          tamano: 58,
          semilla: perfil.slug,
          centro: '${perfil.trabajosVerificados}',
          arriba: 'TRABAJOS VERIFICADOS',
        ),
      ),
    );
  }
}
