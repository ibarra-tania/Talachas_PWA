import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:camera/camera.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../../../core/platform/archivos.dart' as archivos;
import '../../../../core/ui/haptics.dart';
import '../../../trabajos/domain/entities/foto_evidencia.dart';
import '../../../trabajos/domain/entities/geo_sello.dart';
import '../../../trabajos/domain/entities/trabajo.dart';
import '../../../trabajos/domain/usecases/registrar_trabajo_offline.dart';
import '../../data/difuminador_rostros.dart';
import '../../data/procesador_evidencia.dart';
import '../../data/servicio_ubicacion.dart';
import '../../domain/protector_rostros.dart';

/// Fases del flujo de captura.
enum FaseCaptura {
  /// Abriendo cámara y GPS.
  inicializando,

  /// Visor listo para disparar.
  lista,

  /// Procesando la última foto (marca de agua + compresión).
  procesando,

  /// Guardando el trabajo en SQLite.
  guardando,

  /// Trabajo guardado y encolado.
  guardado,

  /// Permiso de cámara denegado.
  sinPermisoCamara,
}

/// Estado inmutable de la pantalla de captura.
final class CapturaState extends Equatable {
  /// Crea el estado.
  const CapturaState({
    required this.trabajoId,
    this.fase = FaseCaptura.inicializando,
    this.etapa = EtapaFoto.antes,
    this.fotos = const [],
    this.miniaturas = const {},
    this.precisionGps,
    this.aviso,
    this.rostrosUltimaFoto = 0,
  });

  /// Rostros difuminados en la última foto (para avisar al trabajador).
  final int rostrosUltimaFoto;

  /// UUID del trabajo en curso (generado en el dispositivo).
  final String trabajoId;

  /// Fase actual.
  final FaseCaptura fase;

  /// Etapa seleccionada para la próxima foto.
  final EtapaFoto etapa;

  /// Fotos ya procesadas.
  final List<FotoEvidencia> fotos;

  /// JPEG procesado por id de foto (para miniaturas sin leer disco).
  final Map<String, Uint8List> miniaturas;

  /// Precisión GPS en vivo (m) o `null` si aún no hay lectura.
  final double? precisionGps;

  /// Mensaje transitorio para el usuario (se consume con un SnackBar).
  final Failure? aviso;

  /// `true` si se puede guardar (al menos una foto de "después").
  bool get completo => fotos.any((f) => f.etapa == EtapaFoto.despues);

  /// Copia con cambios. [limpiarAviso] borra el aviso actual.
  CapturaState copyWith({
    FaseCaptura? fase,
    EtapaFoto? etapa,
    List<FotoEvidencia>? fotos,
    Map<String, Uint8List>? miniaturas,
    double? precisionGps,
    Failure? aviso,
    bool limpiarAviso = false,
    int? rostrosUltimaFoto,
  }) => CapturaState(
    trabajoId: trabajoId,
    rostrosUltimaFoto: rostrosUltimaFoto ?? this.rostrosUltimaFoto,
    fase: fase ?? this.fase,
    etapa: etapa ?? this.etapa,
    fotos: fotos ?? this.fotos,
    miniaturas: miniaturas ?? this.miniaturas,
    precisionGps: precisionGps ?? this.precisionGps,
    aviso: limpiarAviso ? null : (aviso ?? this.aviso),
  );

  @override
  List<Object?> get props => [
    trabajoId,
    fase,
    etapa,
    fotos,
    miniaturas.keys.toList(),
    precisionGps,
    aviso,
    rostrosUltimaFoto,
  ];
}

/// Controla cámara, GPS y procesamiento de evidencia (HU-03).
///
/// **Antifraude:** no existe ninguna ruta de código que acepte imágenes de la
/// galería; el proyecto ni siquiera depende de `image_picker`. Cada foto nace
/// de [CameraController.takePicture] y se sella en el mismo instante.
class CapturaCubit extends Cubit<CapturaState> {
  /// Crea el cubit.
  CapturaCubit({
    required ServicioUbicacion ubicacion,
    required ProcesadorEvidencia procesador,
    required RegistrarTrabajoOffline registrar,
    required int precisionMaximaM,
    required DetectorRostros detector,
    required Difuminador difuminador,
    Future<List<CameraDescription>> Function()? camaras,
    Future<String> Function(String nombre, Uint8List bytes)? guardarArchivo,
  }) : _ubicacion = ubicacion,
       _procesador = procesador,
       _registrar = registrar,
       _precisionMaximaM = precisionMaximaM,
       _detector = detector,
       _difuminador = difuminador,
       _camaras = camaras ?? availableCameras,
       _guardar = guardarArchivo ?? archivos.guardarEvidencia,
       super(CapturaState(trabajoId: const Uuid().v4()));

  final ServicioUbicacion _ubicacion;
  final DetectorRostros _detector;
  final Difuminador _difuminador;
  final ProcesadorEvidencia _procesador;
  final RegistrarTrabajoOffline _registrar;
  final int _precisionMaximaM;
  final Future<List<CameraDescription>> Function() _camaras;
  final Future<String> Function(String, Uint8List) _guardar;

  CameraController? _camara;
  StreamSubscription<double>? _subGps;

  /// Controlador activo (null mientras se inicializa o en pausa).
  CameraController? get camara => _camara;

  /// Abre la cámara trasera y el flujo de precisión GPS.
  Future<void> inicializar() async {
    emit(state.copyWith(fase: FaseCaptura.inicializando, limpiarAviso: true));

    final permisoGps = await _ubicacion.asegurarPermiso();
    if (permisoGps case Err(:final failure)) emit(state.copyWith(aviso: failure));

    try {
      final lista = await _camaras();
      final trasera = lista.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => lista.first);
      final ctrl = CameraController(
        trasera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await ctrl.initialize();
      await ctrl.setFlashMode(FlashMode.off);
      // Si la persona salió de la pantalla mientras la cámara abría, `close()`
      // ya corrió: soltarla aquí y no abrir el GPS, o quedan encendidos.
      if (isClosed) {
        await ctrl.dispose();
        return;
      }
      _camara = ctrl;
      _subGps ??= _ubicacion.precisionEnVivo().listen((p) => emit(state.copyWith(precisionGps: p)), onError: (_) {});
      emit(state.copyWith(fase: FaseCaptura.lista));
    } on CameraException catch (e) {
      final denegado = e.code.contains('AccessDenied') || e.code.contains('Restricted');
      emit(
        state.copyWith(
          fase: denegado ? FaseCaptura.sinPermisoCamara : FaseCaptura.lista,
          aviso: PermissionFailure(
            denegado ? 'Necesitamos la cámara para tomar la evidencia.' : 'No se pudo abrir la cámara.',
            permanente: e.code.contains('Restricted'),
          ),
        ),
      );
    } on StateError {
      emit(state.copyWith(aviso: const PermissionFailure('Este dispositivo no tiene cámara.')));
    }
  }

  /// Cambia la etapa de la siguiente foto.
  void seleccionarEtapa(EtapaFoto etapa) {
    unawaited(Haptics.seleccion());
    emit(state.copyWith(etapa: etapa));
  }

  /// Dispara, sella con GPS, procesa y guarda la foto en el sandbox de la app.
  Future<void> capturar() async {
    final ctrl = _camara;
    if (ctrl == null || state.fase != FaseCaptura.lista || ctrl.value.isTakingPicture) return;
    if (state.fotos.length >= RegistrarTrabajoOffline.maxFotos) {
      emit(state.copyWith(aviso: const ValidationFailure('Máximo 9 fotos por trabajo.')));
      return;
    }

    unawaited(Haptics.obturador());
    emit(state.copyWith(fase: FaseCaptura.procesando, limpiarAviso: true));

    // Foto y GPS en paralelo: el sello corresponde al mismo instante.
    final (XFile, Result<GeoSello>) disparo;
    try {
      disparo = await (ctrl.takePicture(), _ubicacion.obtenerSello(precisionMaximaM: _precisionMaximaM)).wait;
    } on Object {
      emit(state.copyWith(fase: FaseCaptura.lista, aviso: const CacheFailure('No se pudo tomar la foto.')));
      return;
    }
    final (archivo, sello) = disparo;

    switch (sello) {
      case Err(:final failure):
        unawaited(archivos.borrarArchivo(archivo.path));
        unawaited(Haptics.advertencia());
        emit(state.copyWith(fase: FaseCaptura.lista, aviso: failure));
      case Ok(value: final geo):
        try {
          final fotoId = const Uuid().v4();
          // 1. Enderezar y redimensionar (isolate) + detectar rostros (ML Kit) en paralelo.
          final (preparada, deteccion) = await (
            _procesador.preparar(await archivo.readAsBytes()),
            _detector.detectar(archivo.path),
          ).wait;
          // La foto original sin difuminar no debe quedar en la caché del teléfono.
          unawaited(archivos.borrarArchivo(archivo.path));

          // 2. Falla cerrado: si no se pudo revisar, la foto no se acepta.
          final List<Rect> cajas;
          switch (deteccion) {
            case Err(:final failure):
              unawaited(Haptics.advertencia());
              emit(state.copyWith(fase: FaseCaptura.lista, aviso: failure));
              return;
            case Ok(:final value):
              cajas = value;
          }

          // 3. Difuminar rostros ANTES de comprimir y de tocar el disco.
          final zonas = ZonasPrivadas.desdeDetecciones(
            cajas,
            escala: preparada.escala,
            ancho: preparada.ancho,
            alto: preparada.alto,
          );
          final privada = zonas.isEmpty
              ? preparada
              : preparada.conPixeles(await _difuminador.difuminar(preparada, zonas));

          // 4. Marca de agua + compresión ≤ 500 KB (isolate).
          final procesada = await _procesador.finalizar(
            privada,
            MarcaAgua(
              fechaLocal: geo.capturadoEn.toLocal(),
              ubicacionAproximada: geo.aproximado,
              precisionM: geo.precisionM,
              idCorto: fotoId.substring(0, 6),
            ),
          );
          final ruta = await _guardar('$fotoId.jpg', procesada.bytes);
          final foto = FotoEvidencia(
            id: fotoId,
            trabajoId: state.trabajoId,
            etapa: state.etapa,
            rutaLocal: ruta,
            sha256: procesada.sha256,
            phashHex: procesada.phashHex,
            tamanoBytes: procesada.bytes.length,
            sello: geo,
          );
          emit(
            state.copyWith(
              fase: FaseCaptura.lista,
              fotos: [...state.fotos, foto],
              miniaturas: {...state.miniaturas, fotoId: procesada.bytes},
              rostrosUltimaFoto: zonas.length,
              // Avanza sola: antes → durante → después.
              etapa: state.etapa == EtapaFoto.antes ? EtapaFoto.durante : state.etapa,
            ),
          );
        } on Object {
          emit(state.copyWith(fase: FaseCaptura.lista, aviso: const CacheFailure('No pudimos procesar la foto.')));
        }
    }
  }

  /// Descarta una foto antes de guardar.
  Future<void> eliminarFoto(String fotoId) async {
    final foto = state.fotos.where((f) => f.id == fotoId).firstOrNull;
    if (foto == null) return;
    await archivos.borrarArchivo(foto.rutaLocal);
    emit(
      state.copyWith(
        fotos: state.fotos.where((f) => f.id != fotoId).toList(),
        miniaturas: Map.of(state.miniaturas)..remove(fotoId),
      ),
    );
  }

  /// Guarda el trabajo offline-first y lo deja en la cola de sincronización.
  Future<Result<Trabajo>> guardar({
    required String titulo,
    required String oficio,
    String? descripcion,
    String? colonia,
    String? municipio,
  }) async {
    if (state.fotos.isEmpty) return const Err(ValidationFailure('Toma al menos una foto.'));
    emit(state.copyWith(fase: FaseCaptura.guardando, limpiarAviso: true));
    final resultado = await _registrar(
      Trabajo(
        id: state.trabajoId,
        titulo: titulo,
        descripcion: descripcion,
        oficio: oficio,
        colonia: colonia,
        municipio: municipio,
        sello: state.fotos.first.sello,
        fotos: state.fotos,
      ),
    );
    switch (resultado) {
      case Ok():
        unawaited(Haptics.exito());
        emit(state.copyWith(fase: FaseCaptura.guardado));
      case Err(:final failure):
        unawaited(Haptics.advertencia());
        emit(state.copyWith(fase: FaseCaptura.lista, aviso: failure));
    }
    return resultado;
  }

  /// Libera la cámara al pasar la app a segundo plano.
  Future<void> pausar() async {
    final ctrl = _camara;
    _camara = null;
    await ctrl?.dispose();
  }

  /// Reabre la cámara al volver a primer plano.
  Future<void> reanudar() async {
    if (!isClosed && _camara == null && state.fase != FaseCaptura.guardado) await inicializar();
  }

  /// Las operaciones async (permisos, cámara, GPS) pueden terminar después de
  /// cerrar la pantalla; ese estado ya no le importa a nadie.
  @override
  void emit(CapturaState state) {
    if (!isClosed) super.emit(state);
  }

  @override
  Future<void> close() async {
    await _subGps?.cancel();
    await _detector.cerrar();
    await _camara?.dispose();
    return super.close();
  }
}
