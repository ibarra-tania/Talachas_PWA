#!/usr/bin/env node
/**
 * Post-proceso de `flutter build web` (equivalente ligero a workbox injectManifest):
 *
 *  1. Calcula un BUILD_ID a partir del hash de los archivos del App Shell, para
 *     que cada despliegue invalide la caché "shell" y "estaticos" del SW.
 *  2. Inyecta en build/web/sw.js la lista real de archivos a precachear
 *     (incluye main.dart.js / main.dart.wasm / main.dart.mjs según el build).
 *  3. Sustituye el placeholder de preconnect por el host real de Supabase.
 *
 * Uso: node tool/stamp_sw.mjs [build/web]   (SUPABASE_URL de la variable de entorno o de .env)
 */
import { execSync } from "node:child_process";
import { createHash } from "node:crypto";
import { readFileSync, writeFileSync, existsSync, readdirSync, statSync } from "node:fs";
import { join, relative, sep } from "node:path";

const dir = process.argv[2] ?? "build/web";
const swPath = join(dir, "sw.js");
if (!existsSync(swPath)) {
  console.error(`No existe ${swPath}. Ejecuta antes: flutter build web`);
  process.exit(1);
}

const SHELL_CANDIDATOS = [
  "index.html", "offline.html", "manifest.json", "flutter_bootstrap.js", "flutter.js",
  "main.dart.js", "main.dart.wasm", "main.dart.mjs",
  "js/idb.js", "js/outbox.js", "js/arranque.js", "js/instalar.js", "js/imagen.js",
  "favicon.png", "icons/Icon-192.png", "icons/Icon-512.png",
  "assets/FontManifest.json", "assets/AssetManifest.bin.json",
];

/** Archivos pesados que se cachean bajo demanda (Cache-First), no en install. */
function listar(base, sub = "") {
  return readdirSync(join(base, sub)).flatMap((n) => {
    const r = join(sub, n);
    return statSync(join(base, r)).isDirectory() ? listar(base, r) : [r.split(sep).join("/")];
  });
}

const precache = ["./", ...SHELL_CANDIDATOS.filter((f) => existsSync(join(dir, f)))];
const hash = createHash("sha256");
for (const f of precache.slice(1)) hash.update(readFileSync(join(dir, f)));
let sw = readFileSync(swPath, "utf8");
// Idempotente: si el sw.js ya fue sellado, conserva su BUILD_ID (index.html cambia al sellar
// y el hash daría otro valor, dejando version.json y sw.js desalineados).
const yaSellado = sw.match(/BUILD_ID = "([0-9a-f]{12})"/)?.[1];
const buildId = yaSellado ?? hash.digest("hex").slice(0, 12);
sw = sw.replace('"__BUILD_ID__"', JSON.stringify(buildId));
sw = sw.replace(/\/\* __PRECACHE__ \*\/ \[[\s\S]*?\];/, `${JSON.stringify(precache)};`);
writeFileSync(swPath, sw);

// En CI llega por variable de entorno; en local se toma de .env (solo esta clave, valor público).
const supabase = process.env.SUPABASE_URL
  || (existsSync(".env") ? readFileSync(".env", "utf8").match(/^SUPABASE_URL=(\S+)/m)?.[1] : undefined);
const indexPath = join(dir, "index.html");
if (supabase) {
  const host = new URL(supabase).origin;
  writeFileSync(indexPath, readFileSync(indexPath, "utf8").replace("https://SUPABASE_PROJECT_REF.supabase.co", host));
}

// Versión identificable del artefacto: la verifica el pipeline tras desplegar.
let commit = process.env.GITHUB_SHA ?? "";
if (!commit) {
  try { commit = execSync("git rev-parse HEAD", { stdio: ["ignore", "pipe", "ignore"] }).toString().trim(); } catch { commit = "local"; }
}
const pubspec = existsSync("pubspec.yaml") ? readFileSync("pubspec.yaml", "utf8") : "";
const version = process.env.VERSION ?? `v${pubspec.match(/^version:\s*([\d.]+)/m)?.[1] ?? "0.0.0"}`;
writeFileSync(join(dir, "version.json"), JSON.stringify({ version, commit, build_id: buildId, fecha: new Date().toISOString() }, null, 2));

const total = listar(dir).length;
console.log(`sw.js → BUILD_ID=${buildId}, precache=${precache.length} archivos (de ${total} en ${relative(".", dir)})`);
console.log(`version.json → ${version} (${commit.slice(0, 7)})`);
