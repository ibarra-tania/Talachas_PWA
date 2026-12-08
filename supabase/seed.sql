-- =============================================================================
-- Talachas · Semilla mínima (catálogos). Los datos masivos de prueba se generan
-- con Faker.js:  node supabase/seed/generar_datos_masivos.mjs > supabase/seed/masivo.sql
-- =============================================================================
insert into public.aviso_privacidad_versiones (version, titulo, contenido_md, finalidades, vigente_desde, publicado)
values (
  '2026.10',
  'Aviso de privacidad integral de Talachas',
  $md$
# Aviso de privacidad integral

**Responsable:** Equipo Talachas.
**Fundamento:** Ley Federal de Protección de Datos Personales en Posesión de los Particulares (DOF 20/03/2025).

## Datos que tratamos
- Identificación: nombre público, oficio, colonia y municipio.
- Contacto: número de celular (solo para iniciar sesión; nunca se publica).
- Evidencia: fotografías de trabajos con fecha, hora y ubicación.
- **Dato sensible potencial:** fotografías del interior de domicilios.

## Finalidades que NO requieren tu consentimiento
1. Crear y proteger tu cuenta.
2. Verificar que cada trabajo existió (antifraude).

## Finalidades que SÍ requieren tu consentimiento (puedes negarlas)
1. Publicar fotografías de tus trabajos en tu perfil.
2. Mostrar tu colonia en tu perfil.
3. Permitir que empresas te contacten.

## Tus derechos ARCO
Puedes acceder, rectificar, cancelar u oponerte desde la app (Perfil → Privacidad)
y eliminar tu cuenta de forma total en menos de 24 horas.
$md$,
  '[
    {"clave":"cuenta","descripcion":"Crear y proteger tu cuenta","requiere_consentimiento":false},
    {"clave":"antifraude","descripcion":"Verificar que el trabajo existió","requiere_consentimiento":false},
    {"clave":"publicar_fotos","descripcion":"Publicar fotos de tus trabajos","requiere_consentimiento":true},
    {"clave":"mostrar_colonia","descripcion":"Mostrar tu colonia","requiere_consentimiento":true},
    {"clave":"contacto_empresas","descripcion":"Recibir contacto de empresas","requiere_consentimiento":true}
  ]'::jsonb,
  '2026-10-19T00:00:00-06:00',
  true
)
on conflict (version) do nothing;
