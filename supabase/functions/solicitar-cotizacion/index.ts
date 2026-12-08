/**
 * Edge Function: solicitar-cotizacion (pública, sin cuenta)
 *
 * El visitante describe lo que necesita y cómo contactarlo; la solicitud le
 * llega SOLO al maestro (RLS) con una notificación push. El cliente acepta
 * el aviso de privacidad vigente en el mismo formulario (se guarda la versión).
 *
 * Anti-spam: campo trampa `sitio_web` (los bots lo llenan), validación
 * estricta y límite de 5 solicitudes por IP por hora y 2 por maestro por día.
 *
 * Entrada: { slug, nombre, contacto, descripcion, colonia?, acepta_aviso: true, sitio_web?: "" }
 * Salida:  201 { "ok": true } · 400 · 404 · 429
 * @module
 */
import { json, preflight } from "../_shared/http.ts";
import { clienteAdmin } from "../_shared/clientes.ts";
import { dentroDeLimite, maestroPorSlug } from "../_shared/limites.ts";
import { enviarPush } from "../_shared/push.ts";

declare const EdgeRuntime: { waitUntil(p: Promise<unknown>): void };

const TELEFONO = /^\+?[\d\s()-]{10,20}$/;
const CORREO = /^[^\s@]{1,64}@[^\s@]{1,255}\.[a-z]{2,}$/i;

const texto = (v: unknown, min: number, max: number): string | null =>
  typeof v === "string" && v.trim().length >= min && v.trim().length <= max ? v.trim() : null;

Deno.serve(async (req) => {
  const pre = preflight(req);
  if (pre) return pre;
  if (req.method !== "POST") return json({ error: "METODO_NO_PERMITIDO" }, 405);

  const b = await req.json().catch(() => ({}));

  // Trampa para bots: respondemos éxito sin guardar nada.
  if (typeof b?.sitio_web === "string" && b.sitio_web.length > 0) return json({ ok: true }, 201);

  const slug = typeof b?.slug === "string" && /^[a-z0-9-]{3,60}$/.test(b.slug) ? b.slug : null;
  const nombre = texto(b?.nombre, 2, 80);
  const contacto = texto(b?.contacto, 7, 120);
  const descripcion = texto(b?.descripcion, 10, 1000);
  const colonia = b?.colonia == null || b.colonia === "" ? null : texto(b.colonia, 2, 80);
  if (!slug || !nombre || !contacto || !descripcion || (b?.colonia && !colonia)) {
    return json({ error: "ENTRADA_INVALIDA" }, 400);
  }
  if (!TELEFONO.test(contacto) && !CORREO.test(contacto)) return json({ error: "CONTACTO_INVALIDO" }, 400);
  if (b?.acepta_aviso !== true) return json({ error: "AVISO_REQUERIDO" }, 400);

  const maestro = await maestroPorSlug(slug);
  if (!maestro?.acepta_cotizaciones) return json({ error: "NO_DISPONIBLE" }, 404);

  if (!(await dentroDeLimite("cotizacion", maestro.id, req, 5, 2))) {
    return json({ error: "DEMASIADAS_SOLICITUDES" }, 429);
  }

  const admin = clienteAdmin();
  const { data: aviso } = await admin.rpc("aviso_vigente_id");
  const { error } = await admin.from("cotizaciones").insert({
    trabajador_id: maestro.id,
    nombre_cliente: nombre,
    contacto_cliente: contacto,
    colonia,
    descripcion,
    aviso_version_id: aviso,
  });
  if (error) {
    console.error("cotizacion_insert", { code: error.code });
    return json({ error: "ERROR_INTERNO" }, 500);
  }

  EdgeRuntime.waitUntil(
    enviarPush(maestro.id, {
      titulo: "Nueva solicitud de cotización 🧰",
      cuerpo: `${nombre} quiere un presupuesto${colonia ? ` en ${colonia}` : ""}.`,
      url: "/cotizaciones",
      tag: "cotizacion",
    }).catch((e) => console.error("push_error", String(e))),
  );

  return json({ ok: true }, 201);
});
