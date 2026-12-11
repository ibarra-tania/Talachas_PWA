/// Normalización de teléfonos a E.164 (`+525512345678`).
///
/// Única fuente de verdad para validar el número de WhatsApp del perfil; el
/// `WhatsAppService` de la fase 2 la usa para construir `wa.me/<numero>`.
library;

/// Convierte lo que escriba la persona a E.164, o `null` si no es válido.
///
/// Acepta espacios, guiones, paréntesis y puntos. Sin código de país se
/// asume México (+52). Quita prefijos heredados: `044`/`045` y el `1` que
/// WhatsApp exigía antes para celulares mexicanos (`+52 1 55…`).
String? normalizarTelefono(String entrada) {
  final limpio = entrada.trim();
  if (limpio.isEmpty) return null;
  var digitos = limpio.replaceAll(RegExp(r'\D'), '');
  final internacional = limpio.startsWith('+') || digitos.startsWith('00');
  if (digitos.startsWith('00')) digitos = digitos.substring(2);

  // México: 10 dígitos nacionales.
  if (!internacional) {
    if (digitos.length == 13 &&
        (digitos.startsWith('044') || digitos.startsWith('045'))) {
      digitos = digitos.substring(3);
    }
    if (digitos.length == 10) return '+52$digitos';
    if (digitos.length == 12 && digitos.startsWith('52')) return '+$digitos';
    if (digitos.length == 13 && digitos.startsWith('521'))
      return '+52${digitos.substring(3)}';
    return null;
  }

  if (digitos.startsWith('521') && digitos.length == 13)
    return '+52${digitos.substring(3)}';
  if (digitos.startsWith('52'))
    return digitos.length == 12 ? '+$digitos' : null;
  // Otros países: E.164 permite de 8 a 15 dígitos; exigimos 11+ para evitar
  // números nacionales sin código de país.
  if (digitos.length >= 11 && digitos.length <= 15 && !digitos.startsWith('0'))
    return '+$digitos';
  return null;
}

/// Mensaje de error para un campo de teléfono, o `null` si es válido o vacío.
String? validarTelefono(String? entrada, {bool obligatorio = false}) {
  final v = (entrada ?? '').trim();
  if (v.isEmpty) return obligatorio ? 'Escribe tu número de WhatsApp.' : null;
  return normalizarTelefono(v) == null
      ? 'Escribe 10 dígitos, o el código de país con + si no es de México.'
      : null;
}

/// Formato legible: `+52 55 1234 5678` (México) o `+<código> <resto>`.
String formatearTelefono(String e164) {
  if (e164.startsWith('+52') && e164.length == 13) {
    final n = e164.substring(3);
    return '+52 ${n.substring(0, 2)} ${n.substring(2, 6)} ${n.substring(6)}';
  }
  return e164;
}
