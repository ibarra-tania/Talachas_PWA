/**
 * Utilidades HTTP compartidas por las Edge Functions de Talachas.
 * @module
 */

/** Origen permitido para CORS: la PWA en producción (nunca "*" en prod). */
const ORIGEN = Deno.env.get("PUBLIC_BASE_URL") ?? "*";

/** Encabezados CORS estándar de Supabase Functions. */
export const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": ORIGEN,
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

/** Respuesta JSON con CORS y sin caché (las respuestas son personales). */
export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

/** Responde el preflight CORS o `null` si la petición no es OPTIONS. */
export function preflight(req: Request): Response | null {
  return req.method === "OPTIONS" ? new Response("ok", { headers: corsHeaders }) : null;
}

/** Extrae el JWT del encabezado Authorization o `null`. */
export function bearer(req: Request): string | null {
  const h = req.headers.get("Authorization") ?? "";
  return h.startsWith("Bearer ") ? h.slice(7) : null;
}
