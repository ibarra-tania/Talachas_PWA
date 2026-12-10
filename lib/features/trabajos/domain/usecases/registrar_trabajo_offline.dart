import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../entities/foto_evidencia.dart';
import '../entities/trabajo.dart';
import '../repositories/trabajo_repository.dart';

/// Caso de uso **HU-03 / HU-04**: registrar un trabajo con evidencia, con o
/// sin señal.
///
/// Reglas de negocio que valida antes de tocar el almacenamiento:
/// * Título de 3 a 120 caracteres.
/// * Entre 1 y [maxFotos] fotos, cada una ≤ 500 KB y del mismo trabajo.
/// * Al menos una foto de la etapa "después" (prueba del resultado).
/// * Precisión GPS dentro del umbral configurado.
class RegistrarTrabajoOffline {
  /// Crea el caso de uso.
  const RegistrarTrabajoOffline(this._repo, {this.precisionMaximaM = 50});

  final TrabajoRepository _repo;

  /// Umbral de precisión GPS en metros.
  final int precisionMaximaM;

  /// Número máximo de fotos por trabajo.
  static const int maxFotos = 9;

  /// Ejecuta el caso de uso.
  Future<Result<Trabajo>> call(Trabajo trabajo) async {
    final error = validar(trabajo);
    if (error != null) return Err(error);
    return _repo.registrarOffline(trabajo);
  }

  /// Devuelve el primer incumplimiento o `null` si el trabajo es válido.
  ValidationFailure? validar(Trabajo t) {
    final titulo = t.titulo.trim();
    if (titulo.length < 3 || titulo.length > 120) {
      return const ValidationFailure(
        'El título debe tener entre 3 y 120 letras.',
        codigo: 'TITULO',
      );
    }
    if (t.fotos.isEmpty) {
      return const ValidationFailure(
        'Toma al menos una foto del trabajo.',
        codigo: 'SIN_FOTOS',
      );
    }
    if (t.fotos.length > maxFotos) {
      return const ValidationFailure(
        'Máximo $maxFotos fotos por trabajo.',
        codigo: 'DEMASIADAS_FOTOS',
      );
    }
    if (!t.fotos.any((f) => f.etapa == EtapaFoto.despues)) {
      return const ValidationFailure(
        'Falta la foto de "Después" con el trabajo terminado.',
        codigo: 'SIN_DESPUES',
      );
    }
    for (final f in t.fotos) {
      if (f.trabajoId != t.id) {
        return const ValidationFailure(
          'Foto de otro trabajo.',
          codigo: 'FOTO_AJENA',
        );
      }
      if (f.tamanoBytes <= 0 ||
          f.tamanoBytes > FotoEvidencia.tamanoMaximoBytes) {
        return const ValidationFailure(
          'Una foto supera 500 KB.',
          codigo: 'FOTO_PESADA',
        );
      }
      if (f.sello.precisionM > precisionMaximaM) {
        return ValidationFailure(
          'La ubicación de una foto es imprecisa (±${f.sello.precisionM.round()} m).',
          codigo: 'GPS_IMPRECISO',
        );
      }
    }
    return null;
  }
}
