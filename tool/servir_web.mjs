#!/usr/bin/env node
/**
 * Servidor local mínimo para probar la PWA compilada (sin dependencias).
 * Imita a Vercel: sirve build/web y devuelve index.html en rutas de la SPA
 * (/m/<slug>, /directorio…), con los tipos MIME que exige Flutter (wasm, mjs).
 *
 *   node tool/servir_web.mjs [puerto] [carpeta]   →  http://localhost:8080
 */
import { createServer } from "node:http";
import { readFile, stat } from "node:fs/promises";
import { extname, join, normalize, resolve } from "node:path";

const puerto = Number(process.argv[2] ?? 8080);
const raiz = resolve(process.argv[3] ?? "build/web");
const tipos = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".mjs": "text/javascript",
  ".json": "application/json", ".wasm": "application/wasm", ".png": "image/png", ".svg": "image/svg+xml",
  ".css": "text/css", ".otf": "font/otf", ".ttf": "font/ttf", ".bin": "application/octet-stream",
  ".txt": "text/plain; charset=utf-8", ".ico": "image/x-icon",
};

createServer(async (req, res) => {
  const ruta = decodeURIComponent(new URL(req.url, "http://x").pathname);
  let archivo = normalize(join(raiz, ruta));
  if (!archivo.startsWith(raiz)) return res.writeHead(403).end();
  try {
    if ((await stat(archivo)).isDirectory()) archivo = join(archivo, "index.html");
  } catch {
    // Ruta de la SPA (sin extensión): la resuelve el router de Flutter.
    archivo = extname(ruta) ? archivo : join(raiz, "index.html");
  }
  try {
    const cuerpo = await readFile(archivo);
    res.writeHead(200, {
      "Content-Type": tipos[extname(archivo)] ?? "application/octet-stream",
      "Cache-Control": archivo.endsWith("sw.js") ? "no-cache" : "no-store",
      // Igual que deploy/vercel.json. Sin COEP a propósito: con aislamiento,
      // skwasm dibuja en un worker y en navegadores integrados (p. ej. el de
      // WhatsApp) la pantalla puede quedar en blanco.
      "Cross-Origin-Opener-Policy": "same-origin",
    });
    res.end(cuerpo);
  } catch {
    res.writeHead(404).end("No encontrado");
  }
}).listen(puerto, () => console.log(`PWA en http://localhost:${puerto} (sirviendo ${raiz})`));
