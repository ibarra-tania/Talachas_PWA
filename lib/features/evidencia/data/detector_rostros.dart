/// Detector de rostros: ML Kit en Android/iOS; en web no existe captura de
/// evidencia, así que el stub nunca se invoca.
library;

export 'detector_rostros_stub.dart'
    if (dart.library.io) 'detector_rostros_mlkit.dart';
