/**
 * Límite de abuso para endpoints públicos (visitantes sin cuenta).
 * La IP nunca se guarda: solo SHA-256(sal + IP), y la bitácora se purga a los 7 días.
 * @module
 */
import { clienteAdmin } from "./clientes.ts";

const SAL = Deno.env.get("IP_SALT") ?? "";

/** IP del visitante según el proxy de Supabase. */
export function ipDe(req: Request): string {
  return (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim() || "desconocida";
}

/** SHA-256 hexadecimal de la IP con sal secreta. */
export async function hashIp(ip: string): Promise<string> {
  const datos = new TextEncoder().encode(`${SAL}:${ip}`);
  const digest = await crypto.subtle.digest("SHA-256", datos);
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/**
 * Registra la solicitud si cabe en los límites.
 * @returns `false` si se excedió el límite por hora o por maestro por día.
 */
export async function dentroDeLimite(
  tipo: "whatsapp" | "cotizacion",
  trabajadorId: string,
  req: Request,
  porHora: number,
  porMaestroDia: number,
): Promise<boolean> {
  const { data, error } = await clienteAdmin().rpc("registrar_solicitud_contacto", {
    p_tipo: tipo,
    p_trabajador: trabajadorId,
    p_ip_hash: await hashIp(ipDe(req)),
    p_limite_ip_hora: porHora,
    p_limite_ip_maestro_dia: porMaestroDia,
  });
  if (error) {
    console.error("limite_error", { code: error.code });
    return false; // falla cerrado
  }
  return data === true;
}

/** Busca al maestro público por slug (solo columnas de la vista pública). */
export async function maestroPorSlug(slug: string) {
  const { data } = await clienteAdmin()
    .from("perfil_publico_view")
    .select("id, nombre_publico, acepta_whatsapp, acepta_cotizaciones")
    .eq("slug", slug)
    .maybeSingle();
  return data as
    | { id: string; nombre_publico: string; acepta_whatsapp: boolean; acepta_cotizaciones: boolean }
    | null;
}
