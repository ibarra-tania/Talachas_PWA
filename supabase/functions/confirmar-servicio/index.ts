/**
 * Edge Function: confirmar-servicio
 *
 * Punto de entrada único para que el cliente confirme un trabajo (HU-05),
 * ya sea en línea desde la PWA o diferido por Background Sync del Service Worker.
 *
 * 1. Valida el contrato de entrada (token de QR **o** slug + OTP).
 * 2. Llama a la RPC `confirmar_servicio` CON el JWT del cliente (aplica RLS y
 *    todas las reglas antifraude en una sola transacción).
 * 3. Si se confirmó, notifica al trabajador por Web Push sin bloquear la respuesta.
 *
 * Contrato: docs/openapi.yaml → POST /functions/v1/confirmar-servicio
 * @module
 */
import { bearer, json, preflight } from "../_shared/http.ts";
import { clienteDeUsuario } from "../_shared/clientes.ts";
import { enviarPush } from "../_shared/push.ts";

declare const EdgeRuntime: { waitUntil(p: Promise<unknown>): void };

/** Cuerpo aceptado. Exactamente una de las dos formas. */
type Entrada =
  | { token: string; slug?: never; otp?: never }
  | { token?: never; slug: string; otp: string };

/** Estados que devuelve la RPC y su código HTTP. */
const HTTP_POR_ESTADO: Record<string, number> = {
  confirmado: 200,
  ya_confirmado: 200, // idempotente para reintentos del Service Worker
  invalido: 404,
  propio: 403,
  usado: 409,
  expirado: 410,
  bloqueado: 429,
};

/** Valida y normaliza la entrada; devuelve `null` si no cumple el contrato. */
function validar(body: unknown): Entrada | null {
  if (typeof body !== "object" || body === null) return null;
  const b = body as Record<string, unknown>;
  if (typeof b.token === "string" && /^[0-9a-f]{32}$/.test(b.token)) {
    return { token: b.token };
  }
  if (
    typeof b.slug === "string" && /^[a-z0-9-]{3,60}$/.test(b.slug) &&
    typeof b.otp === "string" && /^\d{6}$/.test(b.otp)
  ) {
    return { slug: b.slug, otp: b.otp };
  }
  return null;
}

Deno.serve(async (req) => {
  const pre = preflight(req);
  if (pre) return pre;
  if (req.method !== "POST") return json({ error: "METODO_NO_PERMITIDO" }, 405);

  const jwt = bearer(req);
  if (!jwt) return json({ error: "AUTH_REQUERIDA" }, 401);

  let entrada: Entrada | null = null;
  try {
    entrada = validar(await req.json());
  } catch {
    /* cuerpo no JSON */
  }
  if (!entrada) return json({ error: "ENTRADA_INVALIDA" }, 400);

  const supabase = clienteDeUsuario(jwt);
  const { data, error } = await supabase.rpc("confirmar_servicio", {
    p_token: entrada.token ?? null,
    p_slug: entrada.slug ?? null,
    p_otp: entrada.otp ?? null,
  });

  if (error) {
    if (error.code === "28000") return json({ error: "AUTH_REQUERIDA" }, 401);
    console.error("confirmar_servicio_fallo", { code: error.code });
    return json({ error: "ERROR_INTERNO" }, 500);
  }

  const resultado = data as { estado: string; trabajo_id?: string; trabajador_id?: string };
  const status = HTTP_POR_ESTADO[resultado.estado] ?? 400;

  if (resultado.estado === "confirmado" && resultado.trabajador_id) {
    EdgeRuntime.waitUntil(
      enviarPush(resultado.trabajador_id, {
        titulo: "¡Trabajo verificado! ✅",
        cuerpo: "Tu cliente confirmó el trabajo. Ya aparece en tu perfil.",
        url: `/trabajos/${resultado.trabajo_id}`,
        tag: `confirmacion-${resultado.trabajo_id}`,
      }).catch((e) => console.error("push_error", String(e))),
    );
  }

  // No se devuelve trabajador_id al cliente: minimización de datos.
  return json({ estado: resultado.estado, trabajo_id: resultado.trabajo_id ?? null }, status);
});
