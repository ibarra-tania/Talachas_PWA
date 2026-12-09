#!/usr/bin/env node
/**
 * Verificación posterior al despliegue de la PWA (smoke test).
 *
 *   URL_APP=https://talachas-drab.vercel.app VERSION_ESPERADA=v1.0.0 \
 *   SUPABASE_URL=… SUPABASE_ANON_KEY=… node tool/verificar_despliegue.mjs
 *
 * Comprueba lo mínimo para decir "la versión publicada funciona":
 *   1. La página responde 200 y es la App Shell de Talachas.
 *   2. /version.json corresponde a la versión que se acaba de liberar.
 *   3. El manifest permite instalar la PWA (nombre, íconos 192/512, standalone).
 *   4. El Service Worker está versionado (no quedó el marcador __BUILD_ID__).
 *   5. Una ruta profunda de la SPA (/m/<slug>) devuelve la App Shell.
 *   6. En HTTPS: cabeceras de seguridad (HSTS, CSP, nosniff).
 *   7. El backend (Supabase) está sano y el esquema público existe.
 *
 * Escribe evidencia en verificacion.json y termina con código 1 si falla un
 * chequeo crítico (el pipeline lo usa para revertir).
 */
import { writeFileSync } from "node:fs";

const app = (process.env.URL_APP ?? process.argv[2] ?? "").replace(/\/$/, "");
const versionEsperada = process.env.VERSION_ESPERADA ?? "";
const supabase = (process.env.SUPABASE_URL ?? "").replace(/\/$/, "");
const llave = process.env.SUPABASE_ANON_KEY ?? "";
if (!app) {
  console.error("Indica la URL: URL_APP=https://… node tool/verificar_despliegue.mjs");
  process.exit(2);
}

const resultados = [];
async function chequeo(nombre, critico, fn) {
  const t0 = performance.now();
  try {
    const detalle = await fn();
    resultados.push({ nombre, ok: true, critico, ms: Math.round(performance.now() - t0), detalle });
  } catch (e) {
    resultados.push({ nombre, ok: false, critico, ms: Math.round(performance.now() - t0), detalle: String(e.message ?? e) });
  }
}
const pedir = (url, init) => fetch(url, { redirect: "follow", signal: AbortSignal.timeout(15000), ...init });
const exigir = (cond, msg) => { if (!cond) throw new Error(msg); };

await chequeo("Página principal responde", true, async () => {
  const r = await pedir(`${app}/`);
  exigir(r.status === 200, `HTTP ${r.status}`);
  const html = await r.text();
  exigir(html.includes("Talachas") && html.includes("flutter_bootstrap.js"), "no es la App Shell de Talachas");
  return `HTTP 200, ${html.length} bytes`;
});

await chequeo("Versión publicada", true, async () => {
  const r = await pedir(`${app}/version.json`, { cache: "no-store" });
  exigir(r.status === 200, `HTTP ${r.status}`);
  const v = await r.json();
  if (versionEsperada) exigir(v.version === versionEsperada, `publicada ${v.version}, esperada ${versionEsperada}`);
  return `${v.version} (commit ${String(v.commit).slice(0, 7)}, ${v.fecha})`;
});

await chequeo("Manifest instalable", true, async () => {
  const m = await (await pedir(`${app}/manifest.json`)).json();
  const tamanos = (m.icons ?? []).map((i) => i.sizes);
  exigir(m.name && m.short_name && m.start_url, "faltan name/short_name/start_url");
  exigir(m.display === "standalone", `display=${m.display}`);
  exigir(tamanos.includes("192x192") && tamanos.includes("512x512"), "faltan íconos 192/512");
  return `${m.short_name}, ${m.icons.length} íconos, ${m.display}`;
});

await chequeo("Service Worker versionado", true, async () => {
  const r = await pedir(`${app}/sw.js`);
  exigir(r.status === 200, `HTTP ${r.status}`);
  const js = await r.text();
  const id = js.match(/const BUILD_ID = "([^"]+)"/)?.[1];
  exigir(id && id !== "__BUILD_ID__", "BUILD_ID sin estampar");
  return `BUILD_ID=${id}`;
});

await chequeo("Ruta profunda de la SPA (/m/<slug>)", true, async () => {
  const r = await pedir(`${app}/m/verificacion-smoke`);
  exigir(r.status === 200 && (await r.text()).includes("flutter_bootstrap.js"), `HTTP ${r.status}`);
  return "devuelve la App Shell";
});

if (app.startsWith("https://")) {
  await chequeo("Cabeceras de seguridad", false, async () => {
    const h = (await pedir(`${app}/`)).headers;
    const faltan = ["strict-transport-security", "content-security-policy", "x-content-type-options"].filter((c) => !h.get(c));
    exigir(faltan.length === 0, `faltan: ${faltan.join(", ")}`);
    return "HSTS, CSP y nosniff presentes";
  });
}

if (supabase && llave) {
  await chequeo("Backend: Auth de Supabase", true, async () => {
    const r = await pedir(`${supabase}/auth/v1/health`, { headers: { apikey: llave } });
    exigir(r.status === 200, `HTTP ${r.status}`);
    return "HTTP 200";
  });
  await chequeo("Backend: vista pública del directorio", true, async () => {
    const r = await pedir(`${supabase}/rest/v1/perfil_publico_view?select=slug&limit=1`, { headers: { apikey: llave } });
    exigir(r.status === 200, `HTTP ${r.status} (¿faltan las migraciones?)`);
    return "HTTP 200, esquema publicado";
  });
}

const fallidos = resultados.filter((r) => !r.ok && r.critico);
const resumen = {
  url: app,
  fecha: new Date().toISOString(),
  version_esperada: versionEsperada || null,
  aprobados: resultados.filter((r) => r.ok).length,
  total: resultados.length,
  latencia_portada_ms: resultados[0]?.ms ?? null,
  resultados,
};
writeFileSync("verificacion.json", JSON.stringify(resumen, null, 2));

for (const r of resultados) console.log(`${r.ok ? "OK  " : r.critico ? "FALLA" : "AVISO"}  ${String(r.ms).padStart(5)} ms  ${r.nombre}: ${r.detalle}`);
console.log(`\n${resumen.aprobados}/${resumen.total} chequeos aprobados. Evidencia en verificacion.json`);
process.exit(fallidos.length ? 1 : 0);
