import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/foto_evidencia.dart';
import '../../domain/entities/fuente_foto.dart';
import 'foto_trabajo.dart';

/// Visor a pantalla completa: deslizar entre fotos y pellizcar para acercar.
class VisorFotos extends StatefulWidget {
  /// Crea el visor.
  const VisorFotos({
    super.key,
    required this.fotos,
    required this.fuentes,
    this.inicial = 0,
  });

  /// Abre el visor sobre la ruta actual.
  static Future<void> abrir(
    BuildContext context, {
    required List<FotoEvidencia> fotos,
    required Map<String, FuenteFoto> fuentes,
    int inicial = 0,
  }) => Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, _, _) =>
          VisorFotos(fotos: fotos, fuentes: fuentes, inicial: inicial),
      transitionsBuilder: (_, anim, _, child) =>
          FadeTransition(opacity: anim, child: child),
    ),
  );

  /// Fotos a mostrar.
  final List<FotoEvidencia> fotos;

  /// Origen de cada foto por id.
  final Map<String, FuenteFoto> fuentes;

  /// Índice inicial.
  final int inicial;

  @override
  State<VisorFotos> createState() => _VisorFotosState();
}

class _VisorFotosState extends State<VisorFotos> {
  late final _pagina = PageController(initialPage: widget.inicial);
  late int _indice = widget.inicial;

  @override
  void dispose() {
    _pagina.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final foto = widget.fotos[_indice];
    final sello = foto.sello;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          '${foto.etapa.etiqueta}, foto ${_indice + 1} de ${widget.fotos.length}',
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pagina,
              itemCount: widget.fotos.length,
              onPageChanged: (i) => setState(() => _indice = i),
              itemBuilder: (_, i) => InteractiveViewer(
                maxScale: 5,
                child: Center(
                  child: FotoTrabajo(
                    fuente: widget.fuentes[widget.fotos[i].id],
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_user_rounded,
                    color: context.colores.primario,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sellada ${DateFormat.yMMMd('es_MX').add_Hm().format(sello.capturadoEn.toLocal())}'
                      ', GPS ±${sello.precisionM.round()} m',
                      style: TextStyle(
                        color: context.colores.tintaSuave,
                        fontSize: 13,
                      ),
                    ),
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
