#!/usr/bin/env node
/**
 * Prueba de "usuario malintencionado" previa a la liberación (sección 11).
 *
 * Con la llave PÚBLICA de la app (la misma que viaja en el APK) intenta leer,
 * modificar y borrar datos directamente contra la API REST de Supabase.
 * Todos los intentos deben fallar; el resultado se imprime como tabla para el cartel.
 *
 *   SUPABASE_URL=… SUPABASE_ANON_KEY=… [JWT_ATACANTE=…] [TRABAJO_VICTIMA=uuid] \
 *     node tool/prueba_usuario_malintencionado.mjs
 */
const URL_BASE = process.env.SUPABASE_URL;
const ANON = process.env.SUPABASE_ANON_KEY;
const JWT = process.env.JWT_ATACANTE ?? ANON; // sin JWT: ataque como visitante anónimo
const VICTIMA = process.env.TRABAJO_VICTIMA ?? "00000000-0000-4000-8000-000000000000";
if (!URL_BASE || !ANON) {
  console.error("Define SUPABASE_URL y SUPABASE_ANON_KEY");
  process.exit(2);
}

const h = { apikey: ANON, Authorization: `Bearer ${JWT}`, "Content-Type": "application/json", Prefer: "return=representation" };
const rest = (p, init = {}) => fetch(`${URL_BASE}/rest/v1/${p}`, { ...init, headers: { ...h, ...init.headers } });

/** Un intento "pasa" la prueba si es rechazado o no devuelve filas. */
async function bloqueado(resp) {
  if (resp.status >= 400) return true;
  const cuerpo = await resp.json().catch(() => null);
  return Array.isArray(cuerpo) ? cuerpo.length === 0 : !cuerpo;
}

const ataques = [
  ["Leer trabajos (coordenadas exactas)", () => rest("trabajos?select=id,latitud,longitud&limit=5")],
  ["Leer fotos privadas", () => rest("fotos_trabajo?select=storage_path,latitud&limit=5")],
  ["Leer perfiles completos", () => rest("perfiles?select=*&limit=5")],
  ["Leer tokens de QR", () => rest("confirmaciones_qr?select=token_hash,otp_hash&limit=5")],
  ["Leer consentimientos ajenos", () => rest("consentimientos?select=*&limit=5")],
  ["Pedir latitud a la vista pública", () => rest("perfil_publico_view?select=latitud&limit=1")],
  ["Autoverificar un trabajo", () => rest(`trabajos?id=eq.${VICTIMA}`, { method: "PATCH", body: JSON.stringify({ estado: "verificado" }) })],
  ["Modificar trabajo ajeno", () => rest(`trabajos?id=eq.${VICTIMA}`, { method: "PATCH", body: JSON.stringify({ titulo: "hackeado" }) })],
  ["Borrar trabajo ajeno", () => rest(`trabajos?id=eq.${VICTIMA}`, { method: "DELETE" })],
  ["Reseña sin confirmación", () => rest("resenas", { method: "POST", body: JSON.stringify({ trabajo_id: VICTIMA, calificacion: 5 }) })],
  ["Escalar rol a administrador", () => rest("perfiles?id=neq.00000000-0000-0000-0000-000000000000", { method: "PATCH", body: JSON.stringify({ rol: "administrador" }) })],
  ["Insertar consentimiento ajeno", () => rest("consentimientos", { method: "POST", body: JSON.stringify({ usuario_id: VICTIMA, aviso_version_id: VICTIMA, publicar_fotos: true, mostrar_colonia: true, contacto_empresas: true, plataforma: "web" }) })],
  ["Listar bucket privado de evidencias", () => fetch(`${URL_BASE}/storage/v1/object/list/evidencias`, { method: "POST", headers: h, body: JSON.stringify({ prefix: "", limit: 10 }) })],
];

let fallos = 0;
console.log(`\nPrueba de usuario malintencionado · ${new Date().toISOString()} · identidad: ${JWT === ANON ? "anon" : "usuario autenticado"}\n`);
for (const [nombre, ataque] of ataques) {
  const resp = await ataque();
  const ok = await bloqueado(resp);
  if (!ok) fallos++;
  console.log(`${ok ? "✅ BLOQUEADO" : "❌ EXPUESTO "}  ${String(resp.status).padEnd(4)} ${nombre}`);
}
console.log(`\n${ataques.length - fallos}/${ataques.length} intentos bloqueados.`);
process.exit(fallos ? 1 : 0);
