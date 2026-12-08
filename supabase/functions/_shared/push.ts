/**
 * Envío de notificaciones Web Push (VAPID) a los dispositivos de un usuario.
 * Compatible con Chrome/FCM, Firefox (Mozilla Push) y Safari 16.4+.
 * @module
 */
import webpush from "npm:web-push@3.6.7";
import { clienteAdmin } from "./clientes.ts";

webpush.setVapidDetails(
  Deno.env.get("VAPID_SUBJECT") ?? "mailto:soporte@talachas.app",
  Deno.env.get("VAPID_PUBLIC_KEY")!,
  Deno.env.get("VAPID_PRIVATE_KEY")!,
);

/** Contenido mínimo de la notificación; nunca incluye datos personales. */
export interface NotificacionPush {
  titulo: string;
  cuerpo: string;
  url: string;
  tag?: string;
}

/**
 * Envía `notif` a todas las suscripciones de `usuarioId` y elimina las que el
 * servicio de push reporta como caducadas (404/410).
 * @returns número de entregas exitosas.
 */
export async function enviarPush(usuarioId: string, notif: NotificacionPush): Promise<number> {
  const admin = clienteAdmin();
  const { data: subs, error } = await admin
    .from("push_suscripciones")
    .select("id, endpoint, p256dh, auth")
    .eq("usuario_id", usuarioId);
  if (error || !subs?.length) return 0;

  const payload = JSON.stringify(notif);
  let entregadas = 0;
  await Promise.all(subs.map(async (s) => {
    try {
      await webpush.sendNotification(
        { endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } },
        payload,
        { TTL: 60 * 60, urgency: "high" },
      );
      entregadas++;
    } catch (e) {
      const status = (e as { statusCode?: number }).statusCode;
      if (status === 404 || status === 410) {
        await admin.from("push_suscripciones").delete().eq("id", s.id);
      } else {
        console.error("push_fallido", { status });
      }
    }
  }));
  return entregadas;
}
