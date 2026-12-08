-- =============================================================================
-- Talachas · Migración 0003 · Vistas públicas seguras y búsqueda
-- -----------------------------------------------------------------------------
-- "El perfil público se sirve desde una vista que solo expone columnas
-- autorizadas, nunca desde las tablas."
--
-- Las vistas se ejecutan con los privilegios de su dueño (comportamiento por
-- defecto, security_invoker = false) para que el rol anon pueda leerlas sin
-- tener ningún GRANT sobre las tablas base. Son seguras porque:
--   1. Nunca seleccionan latitud, longitud, precision_m ni teléfonos.
--   2. Filtran por consentimiento granular vigente y por eliminación solicitada.
--   3. security_barrier impide que predicados del usuario se evalúen antes que
--      los filtros de la vista (fugas por funciones con efectos laterales).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Perfil público del maestro
-- -----------------------------------------------------------------------------
create view public.perfil_publico_view
with (security_barrier = true) as
select
  p.id,
  p.slug,
  p.nombre_publico,
  p.oficio,
  case when c.mostrar_colonia then p.colonia end      as colonia,
  p.municipio,
  p.foto_path,
  p.bio,
  public.calcular_reputacion(p.id)                    as reputacion,
  (select count(*) from public.resenas r where r.trabajador_id = p.id)::int as num_resenas,
  public.trabajos_verificados(p.id)                   as trabajos_verificados,
  public.contar_avales(p.id)                          as num_avales,
  public.contar_avales(p.id) >= 3                     as insignia_avalado,
  public.trabajos_verificados(p.id) >= 1              as verificado,
  coalesce(c.contacto_empresas, false)                as acepta_contacto_empresas,
  p.created_at                                        as miembro_desde
from public.perfiles p
join lateral (
  select x.mostrar_colonia, x.contacto_empresas, x.publicar_fotos
  from public.consentimientos x
  where x.usuario_id = p.id
  order by x.aceptado_at desc
  limit 1
) c on true
where p.rol = 'trabajador'
  and p.eliminacion_solicitada_at is null;

comment on view public.perfil_publico_view is
  'Perfil público del trabajador. Omite teléfono (vive en auth.users), coordenadas y domicilio; la colonia solo aparece con consentimiento.';
comment on column public.perfil_publico_view.reputacion is 'Promedio bayesiano calculado por calcular_reputacion().';
comment on column public.perfil_publico_view.insignia_avalado is 'true al recibir el tercer aval (HU-08).';

-- -----------------------------------------------------------------------------
-- Trabajos verificados (sin coordenadas)
-- -----------------------------------------------------------------------------
create view public.trabajos_publicos_view
with (security_barrier = true) as
select
  t.id,
  v.slug,
  t.trabajador_id,
  t.titulo,
  t.descripcion,
  t.oficio,
  v.colonia,              -- ya filtrada por consentimiento en perfil_publico_view
  t.municipio,
  t.registrado_en,
  q.usado_en as verificado_en
from public.trabajos t
join public.perfil_publico_view v on v.id = t.trabajador_id
join public.confirmaciones_qr q   on q.trabajo_id = t.id and q.usado_en is not null
where t.estado = 'verificado';

comment on view public.trabajos_publicos_view is 'Trabajos con confirmación del cliente. Nunca expone latitud/longitud.';

-- -----------------------------------------------------------------------------
-- Fotos publicables (consentimiento + revisión antifraude)
-- -----------------------------------------------------------------------------
create view public.fotos_publicas_view
with (security_barrier = true) as
select
  f.id,
  f.trabajo_id,
  f.etapa,
  f.storage_path,
  f.sellada_en
from public.fotos_trabajo f
join public.trabajos_publicos_view t on t.id = f.trabajo_id
join lateral (
  select x.publicar_fotos
  from public.consentimientos x
  where x.usuario_id = f.trabajador_id
  order by x.aceptado_at desc
  limit 1
) c on c.publicar_fotos
where f.estado_revision = 'ok';

comment on view public.fotos_publicas_view is
  'Fotos visibles al público: trabajo verificado, foto no marcada y consentimiento publicar_fotos vigente. Revocar el permiso las oculta al instante (también en Storage).';

-- -----------------------------------------------------------------------------
-- Reseñas públicas (anónimas respecto al cliente)
-- -----------------------------------------------------------------------------
create view public.resenas_publicas_view
with (security_barrier = true) as
select
  r.id,
  r.trabajo_id,
  r.trabajador_id,
  v.slug,
  r.calificacion,
  r.comentario,
  'Cliente verificado'::text as autor,
  r.created_at
from public.resenas r
join public.perfil_publico_view v on v.id = r.trabajador_id;

comment on view public.resenas_publicas_view is 'Reseñas ligadas a un trabajo confirmado. El autor se muestra como "Cliente verificado".';

-- -----------------------------------------------------------------------------
-- Cola de moderación (solo administradores, sin datos personales)
-- -----------------------------------------------------------------------------
create view public.fotos_en_revision_view
with (security_barrier = true) as
select f.id, f.trabajo_id, f.etapa, f.storage_path, f.phash_hex, f.sellada_en
from public.fotos_trabajo f
where f.estado_revision = 'marcada'
  and public.es_admin();

comment on view public.fotos_en_revision_view is 'Fotos marcadas por hash perceptual. Sin coordenadas ni identidad del trabajador.';

-- -----------------------------------------------------------------------------
-- Búsqueda por oficio y colonia (HU-09, < 500 ms con 10 000 perfiles)
-- -----------------------------------------------------------------------------
create or replace function public.buscar_maestros(
  p_oficio  text default null,
  p_colonia text default null,
  p_limite  int  default 20,
  p_offset  int  default 0
)
returns setof public.perfil_publico_view
language sql stable set search_path = '' as $$
  select v.*
  from public.perfil_publico_view v
  where (p_oficio is null or v.oficio = p_oficio)
    and (p_colonia is null or v.colonia ilike '%' || p_colonia || '%')
  order by v.verificado desc, v.reputacion desc, v.trabajos_verificados desc
  limit least(greatest(p_limite, 1), 50)
  offset greatest(p_offset, 0)
$$;
comment on function public.buscar_maestros(text, text, int, int) is
  'Búsqueda paginada (máx. 50) sobre la vista pública; nunca devuelve domicilios ni coordenadas.';
