/**
 * Vercel Function: /sitemap.xml dinámico con todos los perfiles públicos
 * (solo los que la vista pública expone: consentimiento vigente y sin baja).
 * También lista el directorio filtrado por oficio para que se indexe
 * "plomero", "electricista", etc.
 */
const OFICIOS = ["albanil", "plomero", "electricista", "herrero", "pintor", "carpintero", "yesero", "soldador"];

export default async function handler(req, res) {
  const base = process.env.SUPABASE_URL;
  const anon = process.env.SUPABASE_ANON_KEY;
  const sitio = process.env.PUBLIC_BASE_URL ?? `https://${req.headers.host}`;

  const r = await fetch(
    `${base}/rest/v1/perfil_publico_view?select=slug,miembro_desde&order=trabajos_verificados.desc&limit=45000`,
    { headers: { apikey: anon, Authorization: `Bearer ${anon}` } },
  );
  const perfiles = r.ok ? await r.json() : [];

  const urls = [
    `<url><loc>${sitio}/</loc><changefreq>daily</changefreq><priority>1.0</priority></url>`,
    ...OFICIOS.map((o) => `<url><loc>${sitio}/?oficio=${o}</loc><changefreq>daily</changefreq><priority>0.8</priority></url>`),
    ...perfiles.map((p) =>
      `<url><loc>${sitio}/m/${p.slug}</loc><lastmod>${String(p.miembro_desde).slice(0, 10)}</lastmod><changefreq>weekly</changefreq></url>`),
  ];

  res.setHeader("Content-Type", "application/xml; charset=utf-8");
  res.setHeader("Cache-Control", "public, s-maxage=3600, stale-while-revalidate=86400");
  res.status(200).send(`<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${urls.join("")}</urlset>`);
}
