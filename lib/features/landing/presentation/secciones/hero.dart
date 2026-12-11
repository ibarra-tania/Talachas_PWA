import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/web/estructura_web.dart';
import '../../../descarga/presentation/descarga.dart';
import '../../../perfil_publico/presentation/widgets/hueco_oficio.dart';
import '../widgets/maqueta_directorio.dart';

/// Primera pantalla: qué es Talachas, la búsqueda en forma de frase (es la
/// acción real, no un adorno) y la maqueta del directorio con el sello.
class HeroLanding extends StatefulWidget {
  /// Crea el hero.
  const HeroLanding({super.key});

  @override
  State<HeroLanding> createState() => _HeroLandingState();
}

class _HeroLandingState extends State<HeroLanding> {
  final _colonia = TextEditingController();
  String? _oficio;

  @override
  void dispose() {
    _colonia.dispose();
    super.dispose();
  }

  void _comenzar() {
    final colonia = _colonia.text.trim();
    context.go(
      Uri(
        path: '/directorio',
        queryParameters: {
          'oficio': ?_oficio,
          if (colonia.isNotEmpty) 'colonia': colonia,
        },
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final clase = context.claseTamano;
    final amplio = clase == ClaseTamano.expandida;
    final compacto = clase == ClaseTamano.compacta;

    final titulo = Semantics(
      header: true,
      child: Text(
        'Maestros de oficio con trabajos que sus clientes confirmaron.',
        style: (amplio
            ? t.displayLarge
            : (compacto ? t.displaySmall : t.displayMedium)),
      ),
    );

    final frase = (compacto ? t.headlineSmall : t.headlineMedium)!;
    final buscador = Container(
      padding: const EdgeInsets.all(Espacio.s3),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(Radios.ficha),
        border: Border.all(color: c.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: 'Busca un maestro por oficio y colonia',
            explicitChildNodes: true,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: Espacio.s1,
              runSpacing: Espacio.s1,
              children: [
                Text('Busco un', style: frase),
                HuecoOficio(
                  valor: _oficio,
                  estilo: frase,
                  onCambio: (o) => setState(() => _oficio = o),
                ),
                Text('en', style: frase),
                SizedBox(
                  width: compacto ? 200 : 216,
                  child: TextField(
                    controller: _colonia,
                    style: frase,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _comenzar(),
                    decoration: InputDecoration(
                      hintText: 'mi colonia',
                      hintStyle: frase.copyWith(
                        color: c.tintaSuave.withValues(alpha: 0.55),
                      ),
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.only(
                        bottom: Espacio.s05,
                      ),
                      border: UnderlineInputBorder(
                        borderSide: BorderSide(color: c.tinta, width: 2),
                      ),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: c.tinta, width: 2),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: c.primario, width: 3),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Espacio.s3),
          Wrap(
            spacing: Espacio.s1,
            runSpacing: Espacio.s1,
            children: [
              FilledButton(
                onPressed: _comenzar,
                child: const Text('Comenzar en la web'),
              ),
              const BotonDescarga(),
            ],
          ),
        ],
      ),
    );

    final texto = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titulo,
        const SizedBox(height: Espacio.s3),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            'Cada trabajo lleva fotos selladas en la obra y la confirmación del cliente con un código QR. '
            'Busca por oficio y colonia, y escríbele al maestro sin crear cuenta.',
            style: t.bodyLarge?.copyWith(color: c.tintaSuave),
          ),
        ),
        const SizedBox(height: Espacio.s4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SizedBox(width: double.infinity, child: buscador),
        ),
      ],
    );

    return Seccion(
      arriba: amplio ? Espacio.s12 : Espacio.s6,
      child: amplio
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 7, child: texto),
                const SizedBox(width: Espacio.s6),
                Expanded(
                  flex: 5,
                  child: Center(
                    child: MaquetaDirectorio(
                      ancho: 340,
                      alTocar: () => context.go('/directorio?oficio=plomero'),
                    ),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                texto,
                const SizedBox(height: Espacio.s6),
                Center(
                  child: MaquetaDirectorio(
                    ancho: compacto ? 300 : 340,
                    alTocar: () => context.go('/directorio?oficio=plomero'),
                  ),
                ),
              ],
            ),
    );
  }
}
