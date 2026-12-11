import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/catalogos.dart';
import '../../../core/di/injector.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/breakpoints.dart';
import '../../../core/ui/haptics.dart';
import '../../../core/ui/vista_adaptativa.dart';
import 'directorio_cubit.dart';
import '../../descarga/presentation/descarga.dart';
import '../../../app/sesion_notifier.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/ui/web/estructura_web.dart';
import 'widgets/hueco_oficio.dart';
import 'widgets/tarjeta_maestro.dart';

/// Directorio público de maestros (portada de la PWA, sin registro — HU-09).
///
/// * Carga de inmediato los maestros mejor calificados; no exige buscar.
/// * Filtros por oficio (chips de un toque) y colonia, reflejados en la URL
///   (`/?oficio=plomero&colonia=centro`) para compartir y para el sitemap.
/// * Lista en móvil, rejilla real en tableta/escritorio, scroll infinito.
/// * Al tocar una tarjeta, el avatar y el nombre vuelan al perfil (Hero).
class DirectorioPage extends StatelessWidget {
  /// Crea la página con los filtros iniciales de la URL.
  const DirectorioPage({super.key, this.oficio, this.colonia});

  /// Oficio inicial.
  final String? oficio;

  /// Colonia inicial.
  final String? colonia;

  @override
  Widget build(BuildContext context) {
    final oficioValido = oficios.containsKey(oficio) ? oficio : null;
    return BlocProvider(
      create: (_) => DirectorioCubit(sl())..buscar(oficio: oficioValido, colonia: colonia ?? ''),
      child: _Directorio(coloniaInicial: colonia ?? ''),
    );
  }
}

class _Directorio extends StatefulWidget {
  const _Directorio({required this.coloniaInicial});

  final String coloniaInicial;

  @override
  State<_Directorio> createState() => _DirectorioState();
}

class _DirectorioState extends State<_Directorio> {
  late final _colonia = TextEditingController(text: widget.coloniaInicial);

  @override
  void dispose() {
    _colonia.dispose();
    super.dispose();
  }

  void _buscar({String? Function()? oficio}) {
    final cubit = context.read<DirectorioCubit>();
    final o = oficio == null ? cubit.state.oficio : oficio();
    unawaited(cubit.buscar(oficio: o, colonia: _colonia.text));
    if (kIsWeb) {
      // Actualiza la barra de direcciones sin navegar (enlace compartible).
      SystemNavigator.routeInformationUpdated(
        uri: Uri(
          path: '/directorio',
          queryParameters: {'oficio': ?o, if (_colonia.text.trim().isNotEmpty) 'colonia': _colonia.text.trim()},
        ),
        replace: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lista = BlocBuilder<DirectorioCubit, DirectorioState>(
      builder: (context, s) {
        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 600) unawaited(context.read<DirectorioCubit>().masResultados());
            return false;
          },
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Portada(colonia: _colonia, estado: s, onBuscar: _buscar),
              ),
              SliverToBoxAdapter(child: _Centrado(child: _Encabezado(s))),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: _margenLateral(context)),
                sliver: switch (s) {
                  DirectorioState(cargando: true) => SliverAdaptativo(
                    cantidad: 6,
                    altoCelda: 324,
                    constructor: (_, _, rejilla) => TarjetaMaestroSkeleton(enRejilla: rejilla),
                  ),
                  DirectorioState(maestros: []) => SliverToBoxAdapter(
                    child: _SinResultados(
                      sinConexion: s.sinConexion,
                      hayFiltros: s.oficio != null || s.colonia.isNotEmpty,
                      onReintentar: () => _buscar(),
                      onLimpiarFiltros: () {
                        _colonia.clear();
                        _buscar(oficio: () => null);
                      },
                    ),
                  ),
                  _ => SliverAdaptativo(
                    cantidad: s.maestros.length,
                    altoCelda: 324,
                    constructor: (c, i, rejilla) => TarjetaMaestro(
                      perfil: s.maestros[i],
                      enRejilla: rejilla,
                      onTap: () {
                        unawaited(Haptics.seleccion());
                        c.push('/m/${s.maestros[i].slug}');
                      },
                    ),
                  ),
                },
              ),
              SliverToBoxAdapter(
                child: s.cargandoMas
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : const SizedBox(height: 24),
              ),
              const SliverToBoxAdapter(child: kIsWeb ? PieWeb() : _Pie()),
            ],
          ),
        );
      },
    );
    if (!kIsWeb) return Scaffold(body: lista);
    // Web: mismo encabezado que la portada y la cuenta.
    final sesion = sl<SesionNotifier>();
    final compacto = context.claseTamano == ClaseTamano.compacta;
    return Scaffold(
      body: Column(
        children: [
          ListenableBuilder(
            listenable: sesion,
            builder: (context, _) => EncabezadoWeb(
              acciones: [
                if (!compacto)
                  TextButton(onPressed: () => context.push('/confirmar'), child: const Text('Confirmar un trabajo')),
                if (sesion.autenticado)
                  TextButton(onPressed: () => context.go('/cuenta'), child: const Text('Mi cuenta'))
                else
                  TextButton(onPressed: () => context.go('/entrar?desde=/directorio'), child: const Text('Entrar')),
              ],
            ),
          ),
          Expanded(child: lista),
        ],
      ),
    );
  }
}

/// Margen lateral común a buscador, encabezado y fichas: el de la retícula
/// (24/32/48) o el que centra los 1200 px de contenido, el mayor.
double _margenLateral(BuildContext context) {
  final ancho = MediaQuery.sizeOf(context).width;
  return math.max(Espacio.margen(ancho), (ancho - Espacio.anchoMaximo) / 2);
}

/// Alinea su contenido al mismo borde izquierdo que la rejilla de fichas.
class _Centrado extends StatelessWidget {
  const _Centrado({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: _margenLateral(context)),
    child: SizedBox(width: double.infinity, child: child),
  );
}

/// Portada: en lugar de un eslogan, el visitante completa una frase con lo
/// que necesita — "Busco un plomero en Centro" — y esa frase ES el buscador.
class _Portada extends StatelessWidget {
  const _Portada({required this.colonia, required this.estado, required this.onBuscar});

  final TextEditingController colonia;
  final DirectorioState estado;
  final void Function({String? Function()? oficio}) onBuscar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final compacta = context.claseTamano == ClaseTamano.compacta;
    final frase = (compacta ? t.headlineMedium : t.displayMedium)!;
    final hueco = frase.copyWith(color: context.colores.tinta);

    return _Centrado(
      child: Padding(
        padding: EdgeInsets.fromLTRB(0, kIsWeb ? Espacio.s6 : Espacio.s2, 0, compacta ? Espacio.s3 : Espacio.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!kIsWeb) ...[
              Row(
                children: [
                  Text('Talachas', style: AppTheme.rotulo(const TextStyle(fontSize: 24, fontWeight: FontWeight.w700))),
                  const Spacer(),
                  TextButton(onPressed: () => context.push('/confirmar'), child: const Text('Confirmar un trabajo')),
                ],
              ),
              SizedBox(height: compacta ? Espacio.s3 : Espacio.s6),
            ],
            Semantics(
              header: true,
              label: 'Busca un maestro por oficio y colonia',
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text('Busco un', style: frase),
                  HuecoOficio(
                    valor: estado.oficio,
                    estilo: hueco,
                    onCambio: (o) => onBuscar(oficio: () => o),
                  ),
                  Text('en', style: frase),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: compacta ? 230 : 340),
                    child: TextField(
                      controller: colonia,
                      style: hueco,
                      cursorColor: context.colores.primario,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => onBuscar(),
                      decoration: InputDecoration(
                        hintText: 'mi colonia',
                        hintStyle: frase.copyWith(color: context.colores.borde),
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.only(bottom: 4),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: context.colores.tinta, width: 2),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: context.colores.primario, width: 3),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Text(
                'Aquí solo cuentan los trabajos que el cliente confirmó con un código de un solo uso. '
                'Escríbele al maestro o pídele cotización sin crear cuenta.',
                style: t.bodyLarge?.copyWith(color: context.colores.tintaSuave),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => onBuscar(),
              icon: const Icon(Icons.search_rounded),
              label: const Text('Buscar maestros'),
            ),
            if (kIsWeb) const AvisoDescarga(),
          ],
        ),
      ),
    );
  }
}

/// "plomero" → "plomeros", "albañil" → "albañiles".
String _plural(String? oficio, {int cantidad = 2}) {
  final o = oficios[oficio]?.toLowerCase();
  if (cantidad == 1) return o ?? 'maestro';
  if (o == null) return 'maestros';
  return RegExp(r'[aeiou]$').hasMatch(o) ? '${o}s' : '${o}es';
}

class _Encabezado extends StatelessWidget {
  const _Encabezado(this.s);

  final DirectorioState s;

  @override
  Widget build(BuildContext context) {
    final texto = s.cargando
        ? 'Buscando maestros…'
        : s.maestros.isEmpty
        ? ''
        : '${s.maestros.length}${s.hayMas ? '+' : ''} ${_plural(s.oficio, cantidad: s.hayMas ? 2 : s.maestros.length)}'
              '${s.colonia.isEmpty ? '' : ' en ${s.colonia}'}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: Semantics(
          liveRegion: true,
          child: Text(
            texto,
            style: TextStyle(color: context.colores.tintaSuave, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _SinResultados extends StatelessWidget {
  const _SinResultados({required this.sinConexion, this.hayFiltros = false, this.onReintentar, this.onLimpiarFiltros});

  final bool sinConexion;
  final bool hayFiltros;
  final VoidCallback? onReintentar;
  final VoidCallback? onLimpiarFiltros;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        Icon(sinConexion ? Icons.cloud_off_rounded : Icons.search_off_rounded, size: 56, color: context.colores.borde),
        const SizedBox(height: 12),
        Text(
          sinConexion ? 'Sin conexión. Intenta de nuevo en un momento.' : 'No encontramos maestros con esos filtros.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colores.tintaSuave),
        ),
        if (sinConexion && onReintentar != null) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onReintentar,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ] else if (hayFiltros && onLimpiarFiltros != null) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onLimpiarFiltros,
            icon: const Icon(Icons.filter_alt_off_rounded),
            label: const Text('Ver todos los maestros'),
          ),
        ],
      ],
    ),
  );
}

class _Pie extends StatelessWidget {
  const _Pie();

  @override
  Widget build(BuildContext context) => Container(
    color: context.colores.superficie,
    padding: const EdgeInsets.symmetric(vertical: Espacio.s3),
    child: _Centrado(
      child: Wrap(
        spacing: 24,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '¿Eres maestro? Registra tus trabajos en la app y comparte tu perfil.',
            style: TextStyle(color: context.colores.tintaSuave),
          ),
          Wrap(
            spacing: 8,
            children: [
              if (kIsWeb) const BotonDescarga(estilo: EstiloBotonDescarga.contorno, texto: 'Descargar la app'),
              TextButton(onPressed: () => context.push('/aviso'), child: const Text('Aviso de privacidad')),
              TextButton(onPressed: () => context.push('/confirmar'), child: const Text('Confirmar un trabajo')),
            ],
          ),
        ],
      ),
    ),
  );
}
