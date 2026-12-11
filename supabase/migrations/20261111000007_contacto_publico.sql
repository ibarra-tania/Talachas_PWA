-- =============================================================================
-- Talachas · Migración 0006 · Contacto sin cuenta desde el directorio público
-- -----------------------------------------------------------------------------
-- Un visitante SIN registro puede:
--   1. Abrir WhatsApp con el maestro, solo si este dio el permiso granular
--      "contacto_whatsapp". El teléfono nunca está en una vista ni en una
--      respuesta JSON: la Edge Function contactar-whatsapp lo lee con
--      service_role y entrega únicamente el enlace wa.me al pulsar el botón.
--   2. Pedir una cotización con un formulario. Sus datos llegan solo al
--      maestro (RLS) y se purgan a los 90 días.
-- Ambos canales tienen límite por IP (hash con sal, nunca la IP en claro)
-- para impedir la extracción masiva de teléfonos.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Permiso granular nuevo (append-only: las filas viejas valen false)
-- -----------------------------------------------------------------------------
alter table public.consentimientos
  add column contacto_whatsapp boolean not null default false;
comment on column public.consentimientos.contacto_whatsapp is
  'Permiso granular: mostrar el botón "Contactar por WhatsApp". Al pulsarlo, el cliente verá el número del maestro en WhatsApp.';

-- La vista pública agrega dos columnas AL FINAL (requisito de CREATE OR REPLACE VIEW).
create or replace view public.perfil_publico_view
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
  p.created_at                                        as miembro_desde,
  coalesce(c.contacto_whatsapp, false)                as acepta_whatsapp,
  true                                                as acepta_cotizaciones
from public.perfiles p
join lateral (
  select x.mostrar_colonia, x.contacto_empresas, x.publicar_fotos, x.contacto_whatsapp
  from public.consentimientos x
  where x.usuario_id = p.id
  order by x.aceptado_at desc
  limit 1
) c on true
where p.rol = 'trabajador'
  and p.eliminacion_solicitada_at is null;

comment on column public.perfil_publico_view.acepta_whatsapp is 'Muestra el botón de WhatsApp. El número NO está en la vista.';

-- -----------------------------------------------------------------------------
-- 2. Solicitudes de cotización de visitantes
-- -----------------------------------------------------------------------------
create type public.estado_cotizacion as enum ('nueva', 'vista', 'respondida', 'descartada');

create table public.cotizaciones (
  id               uuid primary key default gen_random_uuid(),
  trabajador_id    uuid not null references public.perfiles (id) on delete cascade,
  nombre_cliente   text not null check (char_length(nombre_cliente) between 2 and 80),
  contacto_cliente text not null check (char_length(contacto_cliente) between 7 and 120),
  colonia          text check (char_length(colonia) <= 80),
  descripcion      text not null check (char_length(descripcion) between 10 and 1000),
  estado           public.estado_cotizacion not null default 'nueva',
  aviso_version_id uuid not null references public.aviso_privacidad_versiones (id),
  created_at       timestamptz not null default now()
);
comment on table  public.cotizaciones                  is 'Pedidos de cotización de visitantes sin cuenta. Solo los ve el maestro destinatario; se borran a los 90 días.';
comment on column public.cotizaciones.contacto_cliente is 'Teléfono o correo que el cliente decidió compartir con ESTE maestro.';
comment on column public.cotizaciones.aviso_version_id is 'Versión del aviso de privacidad que el cliente aceptó al enviar.';

create index cotizaciones_trabajador_idx on public.cotizaciones (trabajador_id, created_at desc);

alter table public.cotizaciones enable row level security;
revoke all on public.cotizaciones from anon, authenticated;
grant select on public.cotizaciones to authenticated;
grant update (estado) on public.cotizaciones to authenticated;

create policy "maestro_lee_sus_cotizaciones" on public.cotizaciones
  for select to authenticated using ((select auth.uid()) = trabajador_id);
create policy "maestro_actualiza_estado" on public.cotizaciones
  for update to authenticated
  using ((select auth.uid()) = trabajador_id) with check ((select auth.uid()) = trabajador_id);
-- Sin política de INSERT: solo la Edge Function (service_role) inserta.

-- -----------------------------------------------------------------------------
-- 3. Bitácora de límites anti-extracción (sin datos personales)
-- -----------------------------------------------------------------------------
create table public.solicitudes_contacto (
  id            bigint generated always as identity primary key,
  tipo          text not null check (tipo in ('whatsapp', 'cotizacion')),
  trabajador_id uuid not null references public.perfiles (id) on delete cascade,
  ip_hash       text not null check (ip_hash ~ '^[0-9a-f]{64}$'),
  created_at    timestamptz not null default now()
);
comment on table public.solicitudes_contacto is 'Conteo por IP con hash salado para limitar abuso. Sin acceso para anon/authenticated.';

create index solicitudes_contacto_ip_idx on public.solicitudes_contacto (ip_hash, tipo, created_at desc);
alter table public.solicitudes_contacto enable row level security; -- sin políticas: nadie salvo service_role
revoke all on public.solicitudes_contacto from anon, authenticated;

-- Registra una solicitud si no excede los límites; devuelve false si los excede.
create or replace function public.registrar_solicitud_contacto(
  p_tipo text,
  p_trabajador uuid,
  p_ip_hash text,
  p_limite_ip_hora int,
  p_limite_ip_maestro_dia int
)
returns boolean language plpgsql volatile security definer set search_path = '' as $$
begin
  if (select count(*) from public.solicitudes_contacto s
      where s.ip_hash = p_ip_hash and s.tipo = p_tipo and s.created_at > now() - interval '1 hour') >= p_limite_ip_hora
     or
     (select count(*) from public.solicitudes_contacto s
      where s.ip_hash = p_ip_hash and s.tipo = p_tipo and s.trabajador_id = p_trabajador
        and s.created_at > now() - interval '1 day') >= p_limite_ip_maestro_dia then
    return false;
  end if;
  insert into public.solicitudes_contacto (tipo, trabajador_id, ip_hash) values (p_tipo, p_trabajador, p_ip_hash);
  return true;
end $$;
comment on function public.registrar_solicitud_contacto(text, uuid, text, int, int) is
  'Límite anti-extracción por IP (hash) por hora y por maestro por día. Solo service_role.';

revoke all on function public.registrar_solicitud_contacto(text, uuid, text, int, int) from public, anon, authenticated;
grant execute on function public.registrar_solicitud_contacto(text, uuid, text, int, int) to service_role;

-- -----------------------------------------------------------------------------
-- 4. Retención mínima (LFPDPPP: no conservar más de lo necesario)
-- -----------------------------------------------------------------------------
do $$
begin
  perform cron.schedule('talachas-purgar-contacto', '41 3 * * *', $job$
    delete from public.cotizaciones where created_at < now() - interval '90 days';
    delete from public.solicitudes_contacto where created_at < now() - interval '7 days';
  $job$);
exception when others then
  raise notice 'pg_cron no disponible en este entorno: %', sqlerrm;
end $$;
