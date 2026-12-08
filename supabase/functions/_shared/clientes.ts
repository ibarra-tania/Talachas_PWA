/**
 * Fábricas de clientes Supabase para Edge Functions.
 *
 * - `clienteDeUsuario`: actúa CON el JWT del usuario → aplica RLS.
 * - `clienteAdmin`: usa la service_role → SOLO para tareas de servidor
 *   (enviar push, purgar cuentas). La llave nunca sale del servidor.
 * @module
 */
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2.45.4";

const URL = Deno.env.get("SUPABASE_URL")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

/** Cliente que hereda la identidad (y las políticas RLS) del llamante. */
export function clienteDeUsuario(jwt: string): SupabaseClient {
  return createClient(URL, ANON, {
    global: { headers: { Authorization: `Bearer ${jwt}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

/** Cliente privilegiado. Nunca debe usarse para responder datos al usuario. */
export function clienteAdmin(): SupabaseClient {
  return createClient(URL, SERVICE, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}
