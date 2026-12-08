/**
 * Vercel Function: HTML pre-renderizado de un perfil para rastreadores.
 *
 * Flutter Web pinta en <canvas> y los bots no ejecutan (bien) JavaScript.
 * `vercel.json` reescribe /m/:slug hacia aquí SOLO para user-agents de bots
 * (WhatsApp, Facebook, Google, Bing…); los humanos reciben la PWA normal.
 * Es "renderizado dinámico": mismo contenido que ve la persona, en HTML.
 *
 * Incluye: título/descripción, Open Graph (vista previa de WhatsApp), datos
 * estructurados schema.org (LocalBusiness + AggregateRating) y la lista de
 * trabajos verificados. Solo usa vistas públicas con la llave anon: es
 * imposible exponer teléfonos o coordenadas porque esas vistas no los tienen.
 */
const OFICIOS = {
  albanil: "Albañil", plomero: "Plomero", electricista: "Electricista", herrero: "Herrero",
  pintor: "Pintor", carpintero: "Carpintero", yesero: "Yesero", soldador: "Soldador", otro: "Maestro",
};

const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

async function vista(base, anon, ruta) {
  const r = await fetch(`${base}/rest/v1/${ruta}`, { headers: { apikey: anon, Authorization: `Bearer ${anon}` } });
  return r.ok ? r.json() : [];
}

export default async function handler(req, res) {
  const slug = String(req.query.slug ?? "");
  if (!/^[a-z0-9-]{3,60}$/.test(slug)) return res.status(400).send("slug inválido");

  const base = process.env.SUPABASE_URL;
  const anon = process.env.SUPABASE_ANON_KEY;
  const sitio = process.env.PUBLIC_BASE_URL ?? `https://${req.headers.host}`;

  const [[p], trabajos] = await Promise.all([
    vista(base, anon, `perfil_publico_view?slug=eq.${slug}&select=nombre_publico,oficio,colonia,municipio,bio,foto_path,trabajos_verificados,reputacion,num_resenas,insignia_avalado`),
    vista(base, anon, `trabajos_publicos_view?slug=eq.${slug}&select=titulo,verificado_en&order=verificado_en.desc&limit=20`),
  ]);
  if (!p) return res.status(404).send("Perfil no encontrado");

  const oficio = OFICIOS[p.oficio] ?? "Maestro";
  const lugar = [p.colonia, p.municipio].filter(Boolean).join(", ");
  const titulo = `${p.nombre_publico} · ${oficio}${lugar ? ` en ${lugar}` : ""} | Talachas`;
  const resenas = Number(p.num_resenas);
  const calif = resenas > 0 ? ` · ★ ${Number(p.reputacion).toFixed(1)} (${resenas} reseñas)` : "";
  const desc = `${p.trabajos_verificados} trabajos verificados con fotos selladas en obra${calif}. Contacto sin crear cuenta.`;
  const imagen = p.foto_path ? `${base}/storage/v1/object/public/avatares/${p.foto_path}` : `${sitio}/icons/Icon-512.png`;
  const url = `${sitio}/m/${slug}`;

  // schema.org: el promedio solo se publica si hay reseñas reales (no el valor previo bayesiano).
  const jsonLd = {
    "@context": "https://schema.org",
    "@type": "LocalBusiness",
    name: p.nombre_publico,
    description: p.bio || desc,
    image: imagen,
    url,
    areaServed: lugar || undefined,
    knowsAbout: oficio,
    ...(resenas > 0 && {
      aggregateRating: { "@type": "AggregateRating", ratingValue: Number(p.reputacion).toFixed(1), reviewCount: resenas, bestRating: 5 },
    }),
  };

  res.setHeader("Content-Type", "text/html; charset=utf-8");
  res.setHeader("Cache-Control", "public, s-maxage=600, stale-while-revalidate=86400");
  res.status(200).send(`<!DOCTYPE html><html lang="es-MX"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(titulo)}</title><meta name="description" content="${esc(desc)}">
<link rel="canonical" href="${esc(url)}">
<meta property="og:type" content="profile"><meta property="og:site_name" content="Talachas">
<meta property="og:title" content="${esc(titulo)}"><meta property="og:description" content="${esc(desc)}">
<meta property="og:image" content="${esc(imagen)}"><meta property="og:url" content="${esc(url)}">
<meta name="twitter:card" content="summary">
<script type="application/ld+json">${JSON.stringify(jsonLd).replace(/</g, "\\u003c")}</script>
</head><body>
<main>
<h1>${esc(p.nombre_publico)}</h1>
<p>${esc(oficio)}${lugar ? ` · ${esc(lugar)}` : ""}${p.insignia_avalado ? " · Maestro avalado" : ""}</p>
${p.bio ? `<p>${esc(p.bio)}</p>` : ""}
<p>${esc(desc)}</p>
<h2>Trabajos verificados</h2>
<ul>${trabajos.map((t) => `<li>${esc(t.titulo)} — confirmado ${esc(String(t.verificado_en).slice(0, 10))}</li>`).join("")}</ul>
<p><a href="${esc(url)}">Ver perfil, contactar por WhatsApp o pedir cotización</a></p>
</main></body></html>`);
}
