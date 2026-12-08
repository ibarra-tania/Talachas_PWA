#!/usr/bin/env node
/**
 * Datos masivos realistas (es-MX) con Faker.js — nunca datos escritos a mano.
 * Por defecto: 10 000 trabajadores, 50 000 trabajos, 120 000 fotos (sección 9).
 *
 *   npm i -D @faker-js/faker@9
 *   node supabase/seed/generar_datos_masivos.mjs > supabase/seed/masivo.sql
 *   psql "$SUPABASE_DB_URL" -f supabase/seed/masivo.sql
 *
 * Variables: TRABAJADORES, TRABAJOS_POR, SEMILLA. Solo para entornos locales/CI.
 */
import { fakerES_MX as faker } from "@faker-js/faker";
import { randomUUID, createHash } from "node:crypto";

const N = Number(process.env.TRABAJADORES ?? 10_000);
const TRABAJOS_POR = Number(process.env.TRABAJOS_POR ?? 5);
faker.seed(Number(process.env.SEMILLA ?? 2026));

const OFICIOS = ["albanil", "plomero", "electricista", "herrero", "pintor", "carpintero", "yesero", "soldador"];
const TITULOS = {
  albanil: ["Aplanado de muro", "Barda de block", "Firme de concreto"],
  plomero: ["Cambio de tinaco", "Reparación de fuga", "Instalación de calentador"],
  electricista: ["Cambio de centro de carga", "Cableado de recámara", "Instalación de luminarias"],
  herrero: ["Protección de ventana", "Portón corredizo", "Barandal de escalera"],
  pintor: ["Pintura de fachada", "Impermeabilización", "Pintura de interiores"],
  carpintero: ["Closet a la medida", "Puerta de tambor", "Cocina integral"],
  yesero: ["Plafón de tablaroca", "Cornisa decorativa", "Muro de tablaroca"],
  soldador: ["Estructura metálica", "Reparación de reja", "Escalera marina"],
};
const COLONIAS = Array.from({ length: 120 }, () => faker.location.street().replace(/^(Calle|Avenida|Privada)\s+/i, ""));
const q = (s) => (s == null ? "null" : `'${String(s).replace(/'/g, "''")}'`);
const hex = (n) => createHash("sha256").update(randomUUID()).digest("hex").slice(0, n);

const out = (s) => process.stdout.write(s + "\n");
out("-- Generado por generar_datos_masivos.mjs. NO editar a mano.");
out("begin;");
out("alter table public.consentimientos disable trigger consentimientos_sellar;");
out("alter table public.trabajos disable trigger trabajos_sellar;");
out("alter table public.fotos_trabajo disable trigger fotos_sellar;");

const aviso = "(select id from public.aviso_privacidad_versiones where publicado order by vigente_desde desc limit 1)";
let totalTrabajos = 0, totalFotos = 0;

for (let i = 0; i < N; i++) {
  const uid = randomUUID();
  const oficio = faker.helpers.arrayElement(OFICIOS);
  const nombre = `${faker.person.firstName()} ${faker.person.lastName()}`;
  const colonia = faker.helpers.arrayElement(COLONIAS);
  const tel = `52${faker.string.numeric(10)}`;
  out(`insert into auth.users (id, aud, role, phone, raw_user_meta_data) values ('${uid}','authenticated','authenticated','${tel}','${JSON.stringify({ rol: "trabajador", nombre }).replace(/'/g, "''")}');`);
  out(`update public.perfiles set oficio='${oficio}', colonia=${q(colonia)}, municipio='Pachuca de Soto', bio=${q(faker.lorem.sentence())} where id='${uid}';`);
  out(`insert into public.consentimientos (usuario_id, aviso_version_id, publicar_fotos, mostrar_colonia, contacto_empresas, plataforma) values ('${uid}', ${aviso}, ${faker.datatype.boolean(0.9)}, ${faker.datatype.boolean(0.8)}, ${faker.datatype.boolean(0.4)}, 'android');`);

  for (let j = 0; j < TRABAJOS_POR; j++) {
    const tid = randomUUID();
    const lat = 20.1 + faker.number.float({ min: -0.05, max: 0.05 });
    const lng = -98.73 + faker.number.float({ min: -0.05, max: 0.05 });
    const fecha = faker.date.recent({ days: 25 }).toISOString();
    const verificado = faker.datatype.boolean(0.6);
    out(`insert into public.trabajos (id, trabajador_id, titulo, oficio, colonia, municipio, latitud, longitud, precision_m, capturado_en, registrado_en, estado) values ('${tid}','${uid}',${q(faker.helpers.arrayElement(TITULOS[oficio]))},'${oficio}',${q(colonia)},'Pachuca de Soto',${lat},${lng},${faker.number.int({ min: 3, max: 40 })},'${fecha}','${fecha}','${verificado ? "verificado" : "pendiente_confirmacion"}');`);
    if (verificado) {
      // Toda verificación tiene su confirmación (la vista pública la exige).
      out(`insert into public.confirmaciones_qr (trabajo_id, trabajador_id, token_hash, otp_hash, expira_en, usado_en) values ('${tid}','${uid}','${hex(64)}','${hex(64)}','${fecha}'::timestamptz + interval '48 hours','${fecha}');`);
    }
    totalTrabajos++;
    const nFotos = faker.helpers.weightedArrayElement([{ weight: 2, value: 2 }, { weight: 5, value: 3 }]);
    for (let k = 0; k < nFotos; k++) {
      const fid = randomUUID();
      out(`insert into public.fotos_trabajo (id, trabajo_id, trabajador_id, etapa, storage_path, sha256, phash_hex, tamano_bytes, latitud, longitud, precision_m, capturada_en) values ('${fid}','${tid}','${uid}','${["antes", "durante", "despues"][k % 3]}','${uid}/${tid}/${fid}.jpg','${hex(64)}','${hex(16)}',${faker.number.int({ min: 180_000, max: 490_000 })},${lat},${lng},10,'${fecha}');`);
      totalFotos++;
    }
  }
}

out("alter table public.consentimientos enable trigger consentimientos_sellar;");
out("alter table public.trabajos enable trigger trabajos_sellar;");
out("alter table public.fotos_trabajo enable trigger fotos_sellar;");
out("commit;");
out(`-- ${N} trabajadores · ${totalTrabajos} trabajos · ${totalFotos} fotos`);
