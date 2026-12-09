/**
 * Edge Function: contactar-whatsapp (pública, sin cuenta)
 *
 * Devuelve el enlace `wa.me` del maestro SOLO cuando el visitante pulsa
 * "Contactar por WhatsApp" y SOLO si el maestro dio el permiso granular
 * `contacto_whatsapp`. El teléfono vive en auth.users y jamás aparece en
 * vistas, en el HTML del perfil ni en respuestas a rastreadores.
 *
 * Anti-extracción: máx. 20 enlaces por IP por hora y 3 por maestro por día.
 * Es POST (no GET) para que ni rastreadores ni la precarga de enlaces la invoquen.
 *
 * Entrada:  { "slug": "m-1a2b3c4d5e6f", "mensaje"?: string }
 * Salida:   200 { "url": "https://wa.me/52…?text=…" } · 404 · 429
 * @module
 */
import { json, preflight } from "../_shared/http.ts";
import { clienteAdmin } from "../_shared/clientes.ts";
import { dentroDeLimite, maestroPorSlug } from "../_shared/limites.ts";

const SITIO = Deno.env.get("PUBLIC_BASE_URL") ?? "https://talachas-drab.vercel.app";

Deno.serve(async (req) => {
  const pre = preflight(req);
  if (pre) return pre;
  if (req.method !== "POST") return json({ error: "METODO_NO_PERMITIDO" }, 405);

  const body = await req.json().catch(() => ({}));
  const slug = typeof body?.slug === "string" ? body.slug : "";
  if (!/^[a-z0-9-]{3,60}$/.test(slug)) return json({ error: "ENTRADA_INVALIDA" }, 400);
  const extra = typeof body?.mensaje === "string" ? body.mensaje.trim().slice(0, 300) : "";

  const maestro = await maestroPorSlug(slug);
  if (!maestro?.acepta_whatsapp) return json({ error: "NO_DISPONIBLE" }, 404);

  if (!(await dentroDeLimite("whatsapp", maestro.id, req, 20, 3))) {
    return json({ error: "DEMASIADAS_SOLICITUDES" }, 429);
  }

  const { data, error } = await clienteAdmin().auth.admin.getUserById(maestro.id);
  const telefono = (data?.user?.phone ?? "").replace(/\D/g, "");
  if (error || telefono.length < 10) return json({ error: "NO_DISPONIBLE" }, 404);

  const texto =
    `Hola ${maestro.nombre_publico}, vi tu perfil en Talachas (${SITIO}/m/${slug}) ` +
    `y me gustaría pedirte un trabajo.${extra ? `\n\n${extra}` : ""}`;

  return json({ url: `https://wa.me/${telefono}?text=${encodeURIComponent(texto)}` });
});
