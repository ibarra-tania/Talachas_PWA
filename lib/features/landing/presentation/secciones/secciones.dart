import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/config/env.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/sello.dart';
import '../../../../core/ui/web/estructura_web.dart';
import '../../../descarga/presentation/descarga.dart';

/// Encabezado de sección: título y, opcionalmente, una línea de contexto.
class _Titulo extends StatelessWidget {
  const _Titulo(this.titulo, {this.bajada});

  final String titulo;
  final String? bajada;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final compacto = context.claseTamano == ClaseTamano.compacta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            titulo,
            style: compacto ? t.headlineMedium : t.headlineLarge,
          ),
        ),
        if (bajada != null) ...[
          const SizedBox(height: Espacio.s1),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Espacio.anchoLectura),
            child: Text(
              bajada!,
              style: t.bodyLarge?.copyWith(color: context.colores.tintaSuave),
            ),
          ),
        ],
      ],
    );
  }
}

/// Fila de beneficio: ícono, título y una línea. Separadas por divisores.
class _Fila extends StatelessWidget {
  const _Fila(this.icono, this.titulo, this.texto, {this.primera = false});

  final IconData icono;
  final String titulo;
  final String texto;
  final bool primera;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Espacio.s3),
      decoration: BoxDecoration(
        border: primera ? null : Border(top: BorderSide(color: c.borde)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icono, size: 24, color: c.tinta),
          ),
          const SizedBox(width: Espacio.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: t.titleMedium),
                const SizedBox(height: Espacio.s05),
                Text(texto, style: t.bodyMedium?.copyWith(color: c.tintaSuave)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Qué ofrecemos
// -----------------------------------------------------------------------------

/// Beneficios separados por a quién le sirven: quien busca y quien trabaja.
class QueOfrecemos extends StatelessWidget {
  /// Crea la sección.
  const QueOfrecemos({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final amplio = context.claseTamano != ClaseTamano.compacta;
    final host = Uri.parse(Env.publicBaseUrl).host;

    Widget columna(String titulo, List<_Fila> filas) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: t.titleLarge),
        const SizedBox(height: Espacio.s1),
        ...filas,
      ],
    );

    final clientes = columna('Si buscas un maestro', const [
      _Fila(
        Icons.manage_search_rounded,
        'Busca por oficio y colonia',
        'Plomeros, electricistas, albañiles, herreros y más, ordenados por trabajos confirmados.',
        primera: true,
      ),
      _Fila(
        Icons.photo_library_outlined,
        'Trabajos comprobados, no promesas',
        'Ves las fotos de antes, durante y después de cada trabajo que un cliente confirmó.',
      ),
      _Fila(
        Icons.forum_outlined,
        'Contacto sin intermediarios',
        'Escríbele por WhatsApp o pídele una cotización con un formulario. No necesitas cuenta.',
      ),
    ]);
    final maestros = columna('Si eres maestro', [
      const _Fila(
        Icons.photo_camera_outlined,
        'Tu portafolio se arma en la obra',
        'Las fotos quedan selladas con la ubicación y la hora, aunque no haya señal.',
        primera: true,
      ),
      const _Fila(
        Icons.qr_code_2_rounded,
        'Tus clientes te respaldan',
        'Al terminar, tu cliente escanea un QR y el trabajo se suma a tu perfil.',
      ),
      _Fila(
        Icons.link_rounded,
        'Un enlace para compartir',
        'Manda tu perfil por WhatsApp: $host/m/tu-nombre. Se ve bien en cualquier teléfono.',
      ),
    ]);

    return Seccion(
      bordeSuperior: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Titulo('Lo que encuentras en Talachas'),
          const SizedBox(height: Espacio.s4),
          if (amplio)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: clientes),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Espacio.s4),
                    child: VerticalDivider(color: c.borde, width: 1),
                  ),
                  Expanded(child: maestros),
                ],
              ),
            )
          else ...[
            clientes,
            const SizedBox(height: Espacio.s4),
            maestros,
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Cómo funciona
// -----------------------------------------------------------------------------

/// Los tres pasos reales, cada uno con un fragmento de la interfaz real.
class ComoFunciona extends StatelessWidget {
  /// Crea la sección.
  const ComoFunciona({super.key});

  @override
  Widget build(BuildContext context) {
    final amplio = context.claseTamano == ClaseTamano.expandida;
    const pasos = [
      _Paso(
        numero: 1,
        titulo: 'El maestro registra el trabajo',
        texto:
            'Toma fotos de antes, durante y después. La app sella cada una con la ubicación '
            '(margen de 50 m o menos) y la hora del servidor, no la del teléfono.',
        muestra: _FotoSellada(),
      ),
      _Paso(
        numero: 2,
        titulo: 'El cliente lo confirma',
        texto:
            'Escanea el QR que le muestra el maestro o escribe el código de 6 dígitos. '
            'Cada código sirve una sola vez y vence en 48 horas.',
        muestra: _QrConfirmacion(),
      ),
      _Paso(
        numero: 3,
        titulo: 'Se suma a su perfil público',
        texto:
            'El trabajo aparece con sus fotos y cuenta en la reputación. '
            'Nadie puede sumarse trabajos sin un cliente que los confirme.',
        muestra: _SelloFinal(),
      ),
    ];
    return Seccion(
      bordeSuperior: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Titulo(
            'Cómo funciona',
            bajada: 'De la obra al perfil público, en tres pasos.',
          ),
          const SizedBox(height: Espacio.s6),
          if (amplio)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, p) in pasos.indexed) ...[
                  if (i > 0) const SizedBox(width: Espacio.s4),
                  Expanded(child: p),
                ],
              ],
            )
          else
            Column(
              children: [
                for (final (i, p) in pasos.indexed) ...[
                  if (i > 0) const SizedBox(height: Espacio.s6),
                  p,
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({
    required this.numero,
    required this.titulo,
    required this.texto,
    required this.muestra,
  });

  final int numero;
  final String titulo;
  final String texto;
  final Widget muestra;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Semantics(
      container: true,
      label: 'Paso $numero de 3',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 224,
            width: double.infinity,
            decoration: BoxDecoration(
              color: c.fondoAlterno,
              borderRadius: BorderRadius.circular(Radios.ficha),
              border: Border.all(color: c.borde),
            ),
            child: Center(child: ExcludeSemantics(child: muestra)),
          ),
          const SizedBox(height: Espacio.s3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: Espacio.s4,
                child: Text(
                  '$numero',
                  style: AppTheme.cifras(t.titleLarge)
                      .copyWith(color: c.tintaSuave),
                ),
              ),
              Expanded(child: Text(titulo, style: t.titleLarge)),
            ],
          ),
          const SizedBox(height: Espacio.s1),
          Padding(
            padding: const EdgeInsets.only(left: Espacio.s4),
            child: Text(
              texto,
              style: t.bodyMedium?.copyWith(color: c.tintaSuave),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paso 1: una foto de azulejo recién colocado con su sello de ubicación.
class _FotoSellada extends StatelessWidget {
  const _FotoSellada();

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final t = Theme.of(context).textTheme;
    return Container(
      width: 200,
      height: 160,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radios.control),
        border: Border.all(color: c.borde),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _Azulejo(
              base: c.esOscuro
                  ? const Color(0xFF3A4A60)
                  : const Color(0xFFDCE4EA),
              junta: c.superficie,
            ),
          ),
          Positioned(
            left: Espacio.s1,
            top: Espacio.s1,
            child: _Etiqueta(texto: 'Después', fondo: c.tinta, color: c.fondo),
          ),
          Positioned(
            left: Espacio.s1,
            right: Espacio.s1,
            bottom: Espacio.s1,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Espacio.s1,
                vertical: Espacio.s05,
              ),
              decoration: BoxDecoration(
                color: AppColors.visorPanel,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.place_rounded,
                    size: 14,
                    color: AppColors.visorTexto,
                  ),
                  const SizedBox(width: Espacio.s05),
                  Expanded(
                    child: Text(
                      'Narvarte, ±8 m',
                      style: t.labelSmall?.copyWith(
                        color: AppColors.visorTexto,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '10:42',
                    style: AppTheme.cifras(t.labelSmall)
                        .copyWith(color: AppColors.visorTexto),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Azulejo extends CustomPainter {
  const _Azulejo({required this.base, required this.junta});

  final Color base;
  final Color junta;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final p = Paint()
      ..color = junta
      ..strokeWidth = 2;
    const lado = 40.0;
    for (var x = lado; x < size.width; x += lado) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = lado; y < size.height; y += lado) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Azulejo old) => old.base != base || old.junta != junta;
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta({
    required this.texto,
    required this.fondo,
    required this.color,
  });

  final String texto;
  final Color fondo;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Espacio.s1, vertical: 2),
    decoration: BoxDecoration(
      color: fondo,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      texto,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
    ),
  );
}

/// Paso 2: QR de confirmación con su código de respaldo.
class _QrConfirmacion extends StatelessWidget {
  const _QrConfirmacion();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(Espacio.s1),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(Radios.control),
          ),
          child: QrImageView(
            data: '${Env.publicBaseUrl}/confirmar',
            size: 120,
            padding: EdgeInsets.zero,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: Color(0xFF0F172A),
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
        const SizedBox(width: Espacio.s2),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('o escribe', style: t.bodySmall),
            const SizedBox(height: Espacio.s05),
            Text(
              '482 917',
              style: AppTheme.cifras(t.headlineSmall)
                  .copyWith(letterSpacing: 1),
            ),
            const SizedBox(height: Espacio.s1),
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 16, color: c.tintaSuave),
                const SizedBox(width: Espacio.s05),
                Text('vence en 48 h', style: t.bodySmall),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Paso 3: el sello con el conteo de trabajos verificados.
class _SelloFinal extends StatelessWidget {
  const _SelloFinal();

  @override
  Widget build(BuildContext context) => const Sello(
    tamano: 132,
    semilla: 'paso-3',
    centro: '13',
    arriba: 'TRABAJOS VERIFICADOS',
  );
}

// -----------------------------------------------------------------------------
// Confianza y seguridad
// -----------------------------------------------------------------------------

/// Qué protege a quien contrata y a quien trabaja, con los datos reales.
class Confianza extends StatelessWidget {
  /// Crea la sección.
  const Confianza({super.key});

  @override
  Widget build(BuildContext context) {
    final amplio = context.claseTamano == ClaseTamano.expandida;
    const bloques = [
      _Bloque(
        icono: Icons.my_location_rounded,
        titulo: 'Ubicación verificada',
        texto:
            'Una foto solo se acepta si el GPS la ubica con un margen de 50 metros o menos. '
            'La ubicación exacta nunca se publica: el perfil muestra la colonia, y solo si el maestro lo permite.',
      ),
      _Bloque(
        icono: Icons.qr_code_scanner_rounded,
        titulo: 'Confirmación de un solo uso',
        texto:
            'El código vence en 48 horas, lo puede usar un solo cliente y se bloquea tras varios intentos fallidos. '
            'Si una foto se repite en otro trabajo, el sistema lo detiene para revisión.',
      ),
      _Bloque(
        icono: Icons.lock_outline_rounded,
        titulo: 'Contacto directo y privado',
        texto:
            'El botón de WhatsApp aparece solo si el maestro lo autoriza, y su número no está escrito en la página. '
            'Las cotizaciones le llegan solo a él y se borran a los 90 días.',
      ),
    ];
    return Seccion(
      fondo: context.colores.fondoAlterno,
      bordeSuperior: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Titulo(
            'Confianza y seguridad',
            bajada: 'Cómo cuidamos a quien contrata y a quien trabaja.',
          ),
          const SizedBox(height: Espacio.s6),
          if (amplio)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, b) in bloques.indexed) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Espacio.s4,
                        ),
                        child: VerticalDivider(
                          width: 1,
                          color: context.colores.borde,
                        ),
                      ),
                    Expanded(child: b),
                  ],
                ],
              ),
            )
          else
            for (final (i, b) in bloques.indexed) ...[
              if (i > 0) ...[
                const SizedBox(height: Espacio.s3),
                const Divider(),
                const SizedBox(height: Espacio.s3),
              ],
              b,
            ],
        ],
      ),
    );
  }
}

class _Bloque extends StatelessWidget {
  const _Bloque({
    required this.icono,
    required this.titulo,
    required this.texto,
  });

  final IconData icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 28, color: c.tinta),
        const SizedBox(height: Espacio.s2),
        Text(titulo, style: t.titleLarge),
        const SizedBox(height: Espacio.s1),
        Text(texto, style: t.bodyMedium?.copyWith(color: c.tintaSuave)),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Para maestros
// -----------------------------------------------------------------------------

/// Banda de cierre para maestros: la única superficie invertida de la página.
class ParaMaestros extends StatelessWidget {
  /// Crea la banda.
  const ParaMaestros({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    // Invertida: tinta de fondo en claro; superficie elevada en oscuro.
    final fondo = c.esOscuro ? c.superficie : c.tinta;
    final texto = c.esOscuro ? c.tinta : c.fondo;
    final suave = c.esOscuro ? c.tintaSuave : const Color(0xFFCBD5E1);
    final amplio = context.claseTamano == ClaseTamano.expandida;

    final copia = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('¿Eres maestro?', style: t.titleMedium?.copyWith(color: suave)),
        const SizedBox(height: Espacio.s1),
        Semantics(
          header: true,
          child: Text(
            'Que tu trabajo hable por ti.',
            style: (amplio ? t.displaySmall : t.headlineLarge)?.copyWith(
              color: texto,
            ),
          ),
        ),
        const SizedBox(height: Espacio.s2),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            'Registra tus trabajos con la app y comparte un perfil que tus clientes ya confirmaron. '
            'Con la cámara de la app, cada foto queda sellada aunque estés sin señal.',
            style: t.bodyLarge?.copyWith(color: suave),
          ),
        ),
      ],
    );
    final acciones = Wrap(
      spacing: Espacio.s1,
      runSpacing: Espacio.s1,
      children: [
        const BotonDescarga(estilo: EstiloBotonDescarga.principal),
        OutlinedButton(
          onPressed: () => context.go('/registro?rol=trabajador'),
          style: OutlinedButton.styleFrom(
            foregroundColor: texto,
            backgroundColor: Colors.transparent,
            side: BorderSide(color: texto.withValues(alpha: 0.4)),
          ),
          child: const Text('Crear cuenta en la web'),
        ),
      ],
    );

    return Seccion(
      fondo: fondo,
      child: amplio
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: copia),
                const SizedBox(width: Espacio.s6),
                acciones,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                copia,
                const SizedBox(height: Espacio.s4),
                acciones,
              ],
            ),
    );
  }
}
