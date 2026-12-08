-- =============================================================================
-- Talachas · Migración 0002 · Funciones de dominio, triggers y RPC
-- -----------------------------------------------------------------------------
-- Todas las funciones SECURITY DEFINER fijan search_path = '' y califican cada
-- objeto con su esquema para evitar secuestro de search_path.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Alta automática de perfil al registrarse
-- -----------------------------------------------------------------------------
create or replace function public.tg_crear_perfil()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_rol public.rol_usuario;
begin
  -- Solo se aceptan roles de autoservicio; empresa/administrador los asigna service_role.
  v_rol := case
    when new.raw_user_meta_data ->> 'rol' in ('trabajador', 'cliente')
      then (new.raw_user_meta_data ->> 'rol')::public.rol_usuario
    when new.phone is not null and new.phone <> '' then 'trabajador'::public.rol_usuario
    else 'cliente'::public.rol_usuario
  end;

  insert into public.perfiles (id, rol, nombre_publico, slug)
  values (
    new.id,
    v_rol,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'nombre'), ''), 'Maestro ' || upper(left(new.id::text, 4))),
    'm-' || left(replace(new.id::text, '-', ''), 12)
  );
  return new;
end $$;
comment on function public.tg_crear_perfil() is 'Crea el perfil 1:1 al insertar en auth.users. Nunca copia el teléfono.';

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.tg_crear_perfil();

-- -----------------------------------------------------------------------------
-- Helpers de autorización (usados por las políticas RLS)
-- -----------------------------------------------------------------------------
create or replace function public.rol_actual()
returns public.rol_usuario language sql stable security definer set search_path = '' as $$
  select p.rol from public.perfiles p where p.id = auth.uid()
$$;
comment on function public.rol_actual() is 'Rol de negocio del usuario autenticado; null para anon.';

create or replace function public.es_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(public.rol_actual() = 'administrador', false)
$$;

create or replace function public.mi_organizacion()
returns uuid language sql stable security definer set search_path = '' as $$
  select p.organizacion_id from public.perfiles p where p.id = auth.uid() and p.rol = 'empresa'
$$;
comment on function public.mi_organizacion() is 'Organización del usuario empresa autenticado (HU-11).';

-- -----------------------------------------------------------------------------
-- Aviso de privacidad y consentimiento
-- -----------------------------------------------------------------------------
create or replace function public.aviso_vigente_id()
returns uuid language sql stable security definer set search_path = '' as $$
  select a.id
  from public.aviso_privacidad_versiones a
  where a.publicado and a.vigente_desde <= now()
  order by a.vigente_desde desc
  limit 1
$$;
comment on function public.aviso_vigente_id() is 'Id de la versión publicada más reciente del aviso de privacidad.';

create or replace function public.tiene_consentimiento_vigente(p_usuario uuid default auth.uid())
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((
    select c.aviso_version_id = public.aviso_vigente_id()
    from public.consentimientos c
    where c.usuario_id = p_usuario
    order by c.aceptado_at desc
    limit 1
  ), false)
$$;
comment on function public.tiene_consentimiento_vigente(uuid) is
  'true si la última decisión del usuario corresponde a la versión vigente del aviso. Las políticas de inserción de trabajos y fotos la exigen (HU-02).';

create or replace function public.tg_consentimiento_sellar()
returns trigger language plpgsql as $$
begin
  new.aceptado_at := now();      -- hora del servidor, no del cliente
  new.usuario_id  := auth.uid(); -- nadie registra consentimientos ajenos
  return new;
end $$;

create trigger consentimientos_sellar before insert on public.consentimientos
  for each row execute function public.tg_consentimiento_sellar();

-- -----------------------------------------------------------------------------
-- Reputación y avales
-- -----------------------------------------------------------------------------
create or replace function public.trabajos_verificados(p_trabajador uuid)
returns integer language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.trabajos t
  where t.trabajador_id = p_trabajador and t.estado = 'verificado'
$$;

create or replace function public.contar_avales(p_trabajador uuid)
returns integer language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.avales a where a.avalado_id = p_trabajador
$$;
comment on function public.contar_avales(uuid) is 'Número de avales recibidos. Con 3 o más se otorga la insignia de maestro avalado.';

create or replace function public.calcular_reputacion(p_trabajador uuid)
returns numeric(3, 2) language sql stable security definer set search_path = '' as $$
  -- Promedio bayesiano: evita que 1 reseña de 5 estrellas supere a 40 reseñas de 4.8.
  -- R = (C * m + suma) / (C + n), con C = 5 reseñas de "prior" y m = 4.0.
  select round(((5 * 4.0) + coalesce(sum(r.calificacion), 0)) / (5 + count(r.id)), 2)::numeric(3, 2)
  from public.resenas r
  where r.trabajador_id = p_trabajador
$$;
comment on function public.calcular_reputacion(uuid) is
  'Reputación 1.00–5.00 con promedio bayesiano (C = 5, m = 4.0). Solo considera reseñas ligadas a trabajos confirmados.';

create or replace function public.puede_avalar(p_avalador uuid default auth.uid())
returns boolean language sql stable security definer set search_path = '' as $$
  select public.trabajos_verificados(p_avalador) >= 5
     and (select count(*) from public.avales a
          where a.avalador_id = p_avalador
            and a.created_at >= date_trunc('month', now())) < 3
$$;
comment on function public.puede_avalar(uuid) is 'Regla HU-08: >= 5 trabajos verificados y menos de 3 avales otorgados en el mes en curso.';

create or replace function public.tg_avales_validar()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if not public.puede_avalar(new.avalador_id) then
    raise exception 'AVAL_NO_PERMITIDO' using errcode = 'P0001',
      hint = 'Se requieren 5 trabajos verificados y máximo 3 avales por mes.';
  end if;
  if not exists (select 1 from public.perfiles p where p.id = new.avalado_id and p.rol = 'trabajador') then
    raise exception 'AVALADO_INVALIDO' using errcode = 'P0001';
  end if;
  return new;
end $$;

create trigger avales_validar before insert on public.avales
  for each row execute function public.tg_avales_validar();

-- -----------------------------------------------------------------------------
-- Sellos del servidor y antifraude en trabajos / fotos
-- -----------------------------------------------------------------------------
create or replace function public.tg_trabajos_sellar()
returns trigger language plpgsql as $$
begin
  new.registrado_en := now();
  new.estado        := 'pendiente_confirmacion';
  -- La captura offline se acepta hasta 30 días atrás y con 5 min de tolerancia de reloj.
  if new.capturado_en > now() + interval '5 minutes'
     or new.capturado_en < now() - interval '30 days' then
    raise exception 'HORA_CAPTURA_INVALIDA' using errcode = '22007';
  end if;
  return new;
end $$;

create trigger trabajos_sellar before insert on public.trabajos
  for each row execute function public.tg_trabajos_sellar();

create or replace function public.tg_fotos_sellar_y_detectar()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_dueno uuid;
begin
  new.sellada_en      := now();
  new.estado_revision := 'ok';

  select t.trabajador_id into v_dueno from public.trabajos t where t.id = new.trabajo_id;
  if v_dueno is distinct from new.trabajador_id then
    raise exception 'TRABAJO_AJENO' using errcode = '42501';
  end if;

  -- HU-10: distancia de Hamming <= 6 bits contra fotos de OTROS trabajos = posible reutilización.
  if exists (
    select 1 from public.fotos_trabajo f
    where f.trabajo_id <> new.trabajo_id
      and bit_count(('x' || f.phash_hex)::bit(64) # ('x' || new.phash_hex)::bit(64)) <= 6
  ) then
    new.estado_revision := 'marcada';
  end if;
  return new;
end $$;
comment on function public.tg_fotos_sellar_y_detectar() is
  'Sella la foto con hora del servidor, impide colgarla de trabajos ajenos y marca posibles fotos reutilizadas (dHash, Hamming <= 6).';

create trigger fotos_sellar before insert on public.fotos_trabajo
  for each row execute function public.tg_fotos_sellar_y_detectar();

create or replace function public.tg_resenas_completar()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.cliente_id := auth.uid();
  select t.trabajador_id into new.trabajador_id from public.trabajos t where t.id = new.trabajo_id;
  return new;
end $$;

create trigger resenas_completar before insert on public.resenas
  for each row execute function public.tg_resenas_completar();

-- -----------------------------------------------------------------------------
-- RPC · Generación del QR / OTP (lado trabajador)
-- -----------------------------------------------------------------------------
create or replace function public.generar_qr_confirmacion(p_trabajo_id uuid)
returns table (token text, otp text, expira_en timestamptz)
language plpgsql volatile security definer set search_path = '' as $$
declare
  v_token  text := encode(extensions.gen_random_bytes(16), 'hex');
  v_otp    text := lpad((abs(('x' || encode(extensions.gen_random_bytes(4), 'hex'))::bit(32)::int) % 1000000)::text, 6, '0');
  v_expira timestamptz := now() + interval '48 hours';
begin
  if not exists (
    select 1 from public.trabajos t
    where t.id = p_trabajo_id and t.trabajador_id = auth.uid() and t.estado = 'pendiente_confirmacion'
  ) then
    raise exception 'TRABAJO_NO_CONFIRMABLE' using errcode = '42501';
  end if;

  if exists (select 1 from public.confirmaciones_qr c where c.trabajo_id = p_trabajo_id and c.usado_en is not null) then
    raise exception 'YA_CONFIRMADO' using errcode = '23505';
  end if;

  -- Regenerar invalida el código anterior (rotación de token).
  insert into public.confirmaciones_qr (trabajo_id, trabajador_id, token_hash, otp_hash, expira_en)
  values (
    p_trabajo_id, auth.uid(),
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    encode(extensions.digest(p_trabajo_id::text || ':' || v_otp, 'sha256'), 'hex'),
    v_expira
  )
  on conflict (trabajo_id) do update
    set token_hash = excluded.token_hash,
        otp_hash   = excluded.otp_hash,
        expira_en  = excluded.expira_en,
        intentos   = 0;

  return query select v_token, v_otp, v_expira;
end $$;
comment on function public.generar_qr_confirmacion(uuid) is
  'Genera (o rota) un token de QR de 128 bits y un OTP de 6 dígitos con vigencia de 48 h. Solo se guardan sus hashes.';

-- -----------------------------------------------------------------------------
-- RPC · Confirmación del servicio (lado cliente)
-- Devuelve jsonb en lugar de lanzar excepciones para que el contador de
-- intentos fallidos se persista (un RAISE revertiría la transacción).
-- -----------------------------------------------------------------------------
create or replace function public.confirmar_servicio(
  p_token text default null,
  p_slug  text default null,
  p_otp   text default null
)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  v_uid  uuid := auth.uid();
  v_conf public.confirmaciones_qr%rowtype;
begin
  if v_uid is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception 'AUTH_REQUERIDA' using errcode = '28000';
  end if;

  if p_token is not null then
    if p_token !~ '^[0-9a-f]{32}$' then
      return jsonb_build_object('estado', 'invalido');
    end if;
    select * into v_conf from public.confirmaciones_qr c
    where c.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex')
    for update;
  elsif p_slug is not null and p_otp ~ '^\d{6}$' then
    select c.* into v_conf from public.confirmaciones_qr c
    join public.perfiles p on p.id = c.trabajador_id
    where p.slug = p_slug
      and c.otp_hash = encode(extensions.digest(c.trabajo_id::text || ':' || p_otp, 'sha256'), 'hex')
    for update of c;

    if not found then
      update public.confirmaciones_qr c set intentos = c.intentos + 1
      from public.perfiles p
      where p.id = c.trabajador_id and p.slug = p_slug and c.usado_en is null and c.expira_en > now();
      return jsonb_build_object('estado', 'invalido');
    end if;
  else
    return jsonb_build_object('estado', 'invalido');
  end if;

  if not found then
    return jsonb_build_object('estado', 'invalido');
  end if;
  if v_conf.usado_en is not null then
    -- Idempotencia: el mismo cliente que reintenta (Background Sync) recibe éxito.
    return jsonb_build_object(
      'estado', case when v_conf.cliente_id = v_uid then 'ya_confirmado' else 'usado' end,
      'trabajo_id', v_conf.trabajo_id);
  end if;
  if v_conf.trabajador_id = v_uid then
    return jsonb_build_object('estado', 'propio');
  end if;
  if v_conf.intentos >= 5 then
    return jsonb_build_object('estado', 'bloqueado');
  end if;
  if v_conf.expira_en <= now() then
    return jsonb_build_object('estado', 'expirado');
  end if;

  update public.confirmaciones_qr set usado_en = now(), cliente_id = v_uid where id = v_conf.id;
  update public.trabajos set estado = 'verificado' where id = v_conf.trabajo_id;

  return jsonb_build_object(
    'estado', 'confirmado',
    'trabajo_id', v_conf.trabajo_id,
    'trabajador_id', v_conf.trabajador_id,
    'confirmado_en', now());
end $$;
comment on function public.confirmar_servicio(text, text, text) is
  'Valida un QR (token) u OTP (slug + 6 dígitos): un solo uso, 48 h, no auto-confirmable, máximo 5 intentos de OTP. Pasa el trabajo a verificado.';

-- -----------------------------------------------------------------------------
-- Realtime Broadcast: el perfil público se entera en < 2 s (HU-05)
-- -----------------------------------------------------------------------------
create or replace function public.tg_confirmacion_broadcast()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_slug text;
begin
  if new.usado_en is not null and old.usado_en is null then
    select p.slug into v_slug from public.perfiles p where p.id = new.trabajador_id;
    begin
      perform realtime.send(
        jsonb_build_object('trabajo_id', new.trabajo_id, 'confirmado_en', new.usado_en),
        'trabajo_verificado',
        'perfil:' || v_slug,
        false);
    exception when others then
      raise warning 'Broadcast no disponible: %', sqlerrm; -- nunca bloquea la confirmación
    end;
  end if;
  return new;
end $$;

create trigger confirmaciones_broadcast after update on public.confirmaciones_qr
  for each row execute function public.tg_confirmacion_broadcast();

-- -----------------------------------------------------------------------------
-- Moderación y derechos ARCO
-- -----------------------------------------------------------------------------
create or replace function public.revisar_foto(p_foto uuid, p_estado public.estado_revision)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.es_admin() then
    raise exception 'SOLO_ADMIN' using errcode = '42501';
  end if;
  update public.fotos_trabajo set estado_revision = p_estado where id = p_foto;
end $$;
comment on function public.revisar_foto(uuid, public.estado_revision) is 'El administrador resuelve fotos marcadas sin acceder a datos personales.';

create or replace function public.solicitar_eliminacion_cuenta()
returns void language sql security definer set search_path = '' as $$
  update public.perfiles set eliminacion_solicitada_at = now() where id = auth.uid()
$$;
comment on function public.solicitar_eliminacion_cuenta() is
  'HU-12: oculta de inmediato el perfil de todas las vistas; la Edge Function eliminar-cuenta completa la purga.';
