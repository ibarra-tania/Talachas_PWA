-- =============================================================================
-- Talachas · Migración 0008 · Cuenta web: contacto privado, direcciones y rol
-- -----------------------------------------------------------------------------
-- 1. contactos_privados: teléfono de WhatsApp que el usuario captura en la web
--    (las cuentas creadas con correo no tienen auth.users.phone). Solo lo lee
--    su dueño; la Edge Function contactar-whatsapp lo leerá con service_role.
-- 2. direcciones: domicilios guardados con el mismo modelo que usará la
--    ubicación híbrida (GPS + captura manual) de la fase 2.
-- 3. elegir_rol(): cambio de rol de autoservicio (trabajador ⇄ cliente).
-- 4. marcar_direccion_predeterminada(): cambio atómico de la predeterminada.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Contacto privado
-- -----------------------------------------------------------------------------
create table public.contactos_privados (
  usuario_id        uuid primary key default auth.uid() references public.perfiles (id) on delete cascade,
  -- E.164 completo (+52…); la UI lo normaliza antes de guardar.
  telefono_whatsapp text check (telefono_whatsapp ~ '^\+[1-9][0-9]{9,14}$'),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);
comment on table public.contactos_privados is
  'Datos de contacto que NUNCA se publican. El botón de WhatsApp del perfil público entrega solo el enlace wa.me.';

create trigger contactos_privados_updated_at before update on public.contactos_privados
  for each row execute function public.tg_set_updated_at();

alter table public.contactos_privados enable row level security;

create policy "contacto_dueno_lee" on public.contactos_privados
  for select to authenticated using ((select auth.uid()) = usuario_id);
create policy "contacto_dueno_crea" on public.contactos_privados
  for insert to authenticated with check ((select auth.uid()) = usuario_id);
create policy "contacto_dueno_edita" on public.contactos_privados
  for update to authenticated using ((select auth.uid()) = usuario_id) with check ((select auth.uid()) = usuario_id);

revoke all on public.contactos_privados from anon, authenticated;
grant select, insert, update on public.contactos_privados to authenticated;

-- -----------------------------------------------------------------------------
-- 2. Direcciones guardadas
-- -----------------------------------------------------------------------------
create table public.direcciones (
  id              uuid primary key default gen_random_uuid(),
  usuario_id      uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  etiqueta        text not null check (char_length(trim(etiqueta)) between 1 and 40),
  calle           text not null check (char_length(trim(calle)) between 2 and 120),
  numero_exterior text not null check (char_length(trim(numero_exterior)) between 1 and 20),
  numero_interior text check (char_length(numero_interior) <= 20),
  colonia         text not null check (char_length(trim(colonia)) between 2 and 80),
  codigo_postal   text not null check (codigo_postal ~ '^[0-9]{5}$'),
  municipio       text not null check (char_length(trim(municipio)) between 2 and 80),
  estado          text check (char_length(estado) <= 60),
  referencias     text check (char_length(referencias) <= 280),
  -- Coordenadas opcionales: las llena el modo GPS (fase 2). Van juntas o no van.
  latitud         double precision check (latitud between -90 and 90),
  longitud        double precision check (longitud between -180 and 180),
  precision_m     real check (precision_m >= 0),
  fuente          text not null default 'manual' check (fuente in ('manual', 'gps', 'gps_editada')),
  predeterminada  boolean not null default false,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint direcciones_coordenadas_completas check ((latitud is null) = (longitud is null))
);
comment on table public.direcciones is 'Domicilios guardados del usuario. Privados: nunca aparecen en vistas públicas.';

create index direcciones_usuario_idx on public.direcciones (usuario_id, created_at);
-- A lo más una predeterminada por usuario.
create unique index direcciones_una_predeterminada on public.direcciones (usuario_id) where predeterminada;

create trigger direcciones_updated_at before update on public.direcciones
  for each row execute function public.tg_set_updated_at();

-- Tope de 10 direcciones por usuario (evita abuso del almacenamiento).
create or replace function public.tg_limite_direcciones()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.direcciones d where d.usuario_id = new.usuario_id) >= 10 then
    raise exception 'LIMITE_DIRECCIONES' using errcode = 'P0001';
  end if;
  return new;
end $$;

create trigger direcciones_limite before insert on public.direcciones
  for each row execute function public.tg_limite_direcciones();

alter table public.direcciones enable row level security;

create policy "direccion_dueno_lee" on public.direcciones
  for select to authenticated using ((select auth.uid()) = usuario_id);
create policy "direccion_dueno_crea" on public.direcciones
  for insert to authenticated with check ((select auth.uid()) = usuario_id);
create policy "direccion_dueno_edita" on public.direcciones
  for update to authenticated using ((select auth.uid()) = usuario_id) with check ((select auth.uid()) = usuario_id);
create policy "direccion_dueno_borra" on public.direcciones
  for delete to authenticated using ((select auth.uid()) = usuario_id);

revoke all on public.direcciones from anon, authenticated;
grant select, insert, delete on public.direcciones to authenticated;
-- `usuario_id` y `predeterminada` no se editan directo: la predeterminada
-- cambia solo con marcar_direccion_predeterminada() para mantener una única.
grant update (etiqueta, calle, numero_exterior, numero_interior, colonia, codigo_postal, municipio,
              estado, referencias, latitud, longitud, precision_m, fuente)
  on public.direcciones to authenticated;

-- Cambio atómico: en una sola transacción se apagan todas y se enciende una.
create or replace function public.marcar_direccion_predeterminada(p_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'SIN_SESION' using errcode = '42501';
  end if;
  if not exists (select 1 from public.direcciones d where d.id = p_id and d.usuario_id = v_uid) then
    raise exception 'DIRECCION_NO_ENCONTRADA' using errcode = 'P0002';
  end if;
  update public.direcciones set predeterminada = false where usuario_id = v_uid and predeterminada;
  update public.direcciones set predeterminada = true where id = p_id and usuario_id = v_uid;
end $$;

revoke all on function public.marcar_direccion_predeterminada(uuid) from public, anon;
grant execute on function public.marcar_direccion_predeterminada(uuid) to authenticated;

-- La primera dirección de cada usuario nace predeterminada.
create or replace function public.tg_primera_direccion_predeterminada()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.direcciones d where d.usuario_id = new.usuario_id) then
    new.predeterminada := true;
  else
    new.predeterminada := false;
  end if;
  return new;
end $$;

create trigger direcciones_primera_predeterminada before insert on public.direcciones
  for each row execute function public.tg_primera_direccion_predeterminada();

-- Al borrar la predeterminada, la más reciente toma su lugar.
create or replace function public.tg_reasignar_predeterminada()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if old.predeterminada then
    update public.direcciones set predeterminada = true
    where id = (select d.id from public.direcciones d
                where d.usuario_id = old.usuario_id
                order by d.created_at desc limit 1);
  end if;
  return null;
end $$;

create trigger direcciones_reasignar after delete on public.direcciones
  for each row execute function public.tg_reasignar_predeterminada();

-- -----------------------------------------------------------------------------
-- 3. Rol de autoservicio
-- -----------------------------------------------------------------------------
-- El GRANT de UPDATE de perfiles excluye `rol` a propósito. Este RPC permite
-- solo trabajador ⇄ cliente; empresa y administrador los asigna service_role.
create or replace function public.elegir_rol(p_rol public.rol_usuario)
returns public.rol_usuario language plpgsql security definer set search_path = '' as $$
declare
  v_actual public.rol_usuario;
begin
  if auth.uid() is null then
    raise exception 'SIN_SESION' using errcode = '42501';
  end if;
  if p_rol not in ('trabajador', 'cliente') then
    raise exception 'ROL_NO_PERMITIDO' using errcode = '42501';
  end if;
  select p.rol into v_actual from public.perfiles p where p.id = auth.uid() for update;
  if v_actual not in ('trabajador', 'cliente') then
    raise exception 'ROL_NO_PERMITIDO' using errcode = '42501';
  end if;
  update public.perfiles set rol = p_rol where id = auth.uid();
  return p_rol;
end $$;

revoke all on function public.elegir_rol(public.rol_usuario) from public, anon;
grant execute on function public.elegir_rol(public.rol_usuario) to authenticated;
