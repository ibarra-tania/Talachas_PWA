/**
 * Edge Function: eliminar-cuenta (HU-12, derecho de cancelación ARCO)
 *
 * Elimina de forma total y en el momento la cuenta del usuario autenticado:
 *   1. Marca el perfil (desaparece de inmediato de todas las vistas públicas).
 *   2. Borra sus archivos de Storage (evidencias y avatar).
 *   3. Borra el usuario de auth.users → ON DELETE CASCADE purga perfiles,
 *      trabajos, fotos, consentimientos, reseñas, avales y suscripciones.
 *
 * Requiere `{ "confirmacion": "ELIMINAR" }` para evitar borrados accidentales.
 * @module
 */
import { bearer, json, preflight } from "../_shared/http.ts";
import { clienteAdmin, clienteDeUsuario } from "../_shared/clientes.ts";

/** Lista recursivamente todas las rutas de archivos bajo `prefijo`. */
async function listarRecursivo(
  admin: ReturnType<typeof clienteAdmin>,
  bucket: string,
  prefijo: string,
): Promise<string[]> {
  const rutas: string[] = [];
  const { data, error } = await admin.storage.from(bucket).list(prefijo, { limit: 1000 });
  if (error || !data) return rutas;
  for (const item of data) {
    const ruta = `${prefijo}/${item.name}`;
    // Las "carpetas" de Storage no tienen id.
    if (item.id === null) rutas.push(...await listarRecursivo(admin, bucket, ruta));
    else rutas.push(ruta);
  }
  return rutas;
}

Deno.serve(async (req) => {
  const pre = preflight(req);
  if (pre) return pre;
  if (req.method !== "POST") return json({ error: "METODO_NO_PERMITIDO" }, 405);

  const jwt = bearer(req);
  if (!jwt) return json({ error: "AUTH_REQUERIDA" }, 401);

  const body = await req.json().catch(() => ({}));
  if (body?.confirmacion !== "ELIMINAR") return json({ error: "CONFIRMACION_REQUERIDA" }, 400);

  const admin = clienteAdmin();
  const { data: { user }, error: authError } = await admin.auth.getUser(jwt);
  if (authError || !user) return json({ error: "AUTH_INVALIDA" }, 401);

  // 1. Ocultar de inmediato (con la identidad del usuario).
  await clienteDeUsuario(jwt).rpc("solicitar_eliminacion_cuenta");

  // 2. Purgar archivos.
  for (const bucket of ["evidencias", "avatares"]) {
    const rutas = await listarRecursivo(admin, bucket, user.id);
    for (let i = 0; i < rutas.length; i += 100) {
      const { error } = await admin.storage.from(bucket).remove(rutas.slice(i, i + 100));
      if (error) {
        console.error("purga_storage_fallo", { bucket });
        return json({ error: "PURGA_INCOMPLETA", reintentar: true }, 503);
      }
    }
  }

  // 3. Borrado en cascada.
  const { error: delError } = await admin.auth.admin.deleteUser(user.id);
  if (delError) {
    console.error("delete_user_fallo");
    return json({ error: "PURGA_INCOMPLETA", reintentar: true }, 503);
  }

  return json({ eliminado: true, eliminado_en: new Date().toISOString() });
});
