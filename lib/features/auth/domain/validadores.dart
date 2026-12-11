/// Reglas de los formularios de acceso. Puras y probadas en
/// `test/features/auth/validadores_test.dart`.
library;

final _correo = RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]{2,}$");

/// Error del campo correo, o `null` si es válido.
String? validarCorreo(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return 'Escribe tu correo.';
  if (!_correo.hasMatch(s)) return 'Revisa el correo: falta la @ o el dominio.';
  return null;
}

/// Requisitos de una contraseña nueva, en el orden en que se muestran.
enum RequisitoContrasena {
  /// Al menos 8 caracteres.
  largo('8 caracteres o más'),

  /// Al menos una letra.
  letra('Una letra'),

  /// Al menos un número.
  numero('Un número');

  const RequisitoContrasena(this.texto);

  /// Texto de la lista de requisitos.
  final String texto;

  /// `true` si [contrasena] lo cumple.
  bool cumple(String contrasena) => switch (this) {
    largo => contrasena.length >= 8,
    letra => RegExp(r'[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]').hasMatch(contrasena),
    numero => RegExp(r'\d').hasMatch(contrasena),
  };
}

/// Error de una contraseña NUEVA, o `null` si cumple todos los requisitos.
String? validarContrasenaNueva(String? v) {
  final s = v ?? '';
  if (s.isEmpty) return 'Crea una contraseña.';
  final falta = RequisitoContrasena.values
      .where((r) => !r.cumple(s))
      .map((r) => r.texto.toLowerCase());
  return falta.isEmpty ? null : 'Falta: ${falta.join(', ')}.';
}

/// Error de la contraseña al ENTRAR (solo que no esté vacía).
String? validarContrasenaExistente(String? v) =>
    (v ?? '').isEmpty ? 'Escribe tu contraseña.' : null;

/// Error del nombre público, o `null` si es válido (mismo CHECK que la BD: 2–80).
String? validarNombre(String? v) {
  final s = (v ?? '').trim();
  if (s.length < 2) return 'Escribe al menos 2 letras.';
  if (s.length > 80) return 'Usa 80 caracteres o menos.';
  return null;
}
