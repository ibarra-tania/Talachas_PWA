import 'dart:async';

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
        uri: Uri(path: '/', queryParameters: {
          'oficio': ?o,
          if (_colonia.text.trim().isNotEmpty) 'colonia': _colonia.text.trim(),
        }),
        replace: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocBuilder<DirectorioCubit, DirectorioState>(
        builder: (context, s) {
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.extentAfter < 600) unawaited(context.read<DirectorioCubit>().masResultados());
              return false;
            },
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _Portada(colonia: _colonia, estado: s, onBuscar: _buscar)),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverToBoxAdapter(child: _Centrado(child: _Encabezado(s))),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: (MediaQuery.sizeOf(context).width - 1200).clamp(40, double.infinity) / 2,
                  ),
                  sliver: switch (s) {
                    DirectorioState(cargando: true) => SliverAdaptativo(
                        cantidad: 6,
                        constructor: (_, _, rejilla) => TarjetaMaestroSkeleton(enRejilla: rejilla),
                      ),
                    DirectorioState(maestros: []) => SliverToBoxAdapter(child: _SinResultados(sinConexion: s.sinConexion)),
                    _ => SliverAdaptativo(
                        cantidad: s.maestros.length,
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
                      ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
                      : const SizedBox(height: 24),
                ),
                const SliverToBoxAdapter(child: _Pie()),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Centrado extends StatelessWidget {
  const _Centrado({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1160), child: child));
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
    final hueco = frase.copyWith(color: AppColors.primario);

    return _Centrado(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, compacta ? 24 : 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Talachas', style: AppTheme.rotulo(const TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
                const Spacer(),
                TextButton(onPressed: () => context.push('/confirmar'), child: const Text('Confirmar un trabajo')),
              ],
            ),
            SizedBox(height: compacta ? 24 : 56),
            Semantics(
              header: true,
              label: 'Busca un maestro por oficio y colonia',
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text('Busco un', style: frase),
                  _HuecoOficio(
                    valor: estado.oficio,
                    estilo: hueco,
                    onCambio: (o) => onBuscar(oficio: () => o),
                  ),
                  Text('en', style: frase),
                  SizedBox(
                    width: compacta ? 230 : 340,
                    child: TextField(
                      controller: colonia,
                      style: hueco,
                      cursorColor: AppColors.primario,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => onBuscar(),
                      decoration: InputDecoration(
                        hintText: 'mi colonia',
                        hintStyle: frase.copyWith(color: AppColors.borde),
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.only(bottom: 4),
                        enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.tinta, width: 2)),
                        focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.primario, width: 3)),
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
                style: t.bodyLarge?.copyWith(color: AppColors.tintaSuave),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => onBuscar(),
              icon: const Icon(Icons.search_rounded),
              label: const Text('Buscar maestros'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Palabra subrayada dentro de la frase; al tocarla se elige el oficio.
class _HuecoOficio extends StatelessWidget {
  const _HuecoOficio({required this.valor, required this.estilo, required this.onCambio});

  final String? valor;
  final TextStyle estilo;
  final ValueChanged<String?> onCambio;

  static const _cualquiera = '';

  @override
  Widget build(BuildContext context) {
    final palabra = valor == null ? 'maestro' : oficios[valor]!.toLowerCase();
    return PopupMenuButton<String>(
      tooltip: 'Cambiar oficio',
      initialValue: valor ?? _cualquiera,
      onSelected: (v) => onCambio(v == _cualquiera ? null : v),
      itemBuilder: (_) => [
        const PopupMenuItem(value: _cualquiera, child: Text('Cualquier oficio')),
        for (final e in oficios.entries.where((e) => e.key != 'otro')) PopupMenuItem(value: e.key, child: Text(e.value)),
      ],
      child: Semantics(
        button: true,
        label: 'Oficio: $palabra. Toca para cambiarlo',
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.only(bottom: 4),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.tinta, width: 2))),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(palabra, style: estilo),
                Icon(Icons.expand_more_rounded, color: AppColors.primario, size: (estilo.fontSize ?? 32) * 0.8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
/// "plomero" → "plomeros", "albañil" → "albañiles".
String _plural(String? oficio) {
  final o = oficios[oficio]?.toLowerCase();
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
            : '${s.maestros.length}${s.hayMas ? '+' : ''} ${_plural(s.oficio)}'
                '${s.colonia.isEmpty ? '' : ' en ${s.colonia}'}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: Semantics(liveRegion: true, child: Text(texto, style: const TextStyle(color: AppColors.tintaSuave, fontWeight: FontWeight.w700))),
      ),
    );
  }
}

class _SinResultados extends StatelessWidget {
  const _SinResultados({required this.sinConexion});

  final bool sinConexion;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Icon(sinConexion ? Icons.cloud_off_rounded : Icons.search_off_rounded, size: 56, color: AppColors.borde),
            const SizedBox(height: 12),
            Text(
              sinConexion ? 'Sin conexión. Intenta de nuevo en un momento.' : 'No encontramos maestros con esos filtros.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.tintaSuave),
            ),
          ],
        ),
      );
}

class _Pie extends StatelessWidget {
  const _Pie();

  @override
  Widget build(BuildContext context) => Container(
        color: AppColors.superficie,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: _Centrado(
          child: Wrap(
            spacing: 24,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('¿Eres maestro? Registra tus trabajos en la app y comparte tu perfil.',
                  style: TextStyle(color: AppColors.tintaSuave)),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(onPressed: () => context.push('/aviso'), child: const Text('Aviso de privacidad')),
                  TextButton(onPressed: () => context.push('/confirmar'), child: const Text('Confirmar un trabajo')),
                ],
              ),
            ],
          ),
        ),
      );
}
