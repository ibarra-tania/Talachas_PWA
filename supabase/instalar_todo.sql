-- =============================================================================
-- Talachas · Instalación completa para el SQL Editor de Supabase
-- Generado a partir de supabase/migrations/*.sql + supabase/seed.sql (en orden).
-- Ejecútalo UNA sola vez en un proyecto vacío. No lo edites: regenera desde las migraciones.
-- =============================================================================

-- >>>>>>>>>> 20261019000001_esquema.sql <<<<<<<<<<
-- =============================================================================
-- Talachas · Migración 0001 · Esquema relacional
-- -----------------------------------------------------------------------------
-- Modelo de datos del "Pasaporte digital de oficios".
-- Principios:
--   * Las llaves primarias de trabajos y fotos las genera el CLIENTE (UUID v4)
--     para que la sincronización offline sea idempotente (sin duplicados, HU-04).
--   * Los teléfonos NO se guardan en public: viven en auth.users (HU-01).
--   * Las coordenadas exactas solo existen en tablas privadas; el público
--     consume vistas que nunca las exponen (migración 0003).
--   * Las horas de evidencia se sellan con la hora del SERVIDOR (HU-03).
-- =============================================================================

create extension if not exists pgcrypto with schema extensions;
create extension if not exists pg_trgm  with schema extensions;

-- -----------------------------------------------------------------------------
-- Tipos enumerados
-- -----------------------------------------------------------------------------
create type public.rol_usuario     as enum ('trabajador', 'cliente', 'empresa', 'administrador');
create type public.estado_trabajo  as enum ('pendiente_confirmacion', 'verificado', 'en_revision');
create type public.etapa_foto      as enum ('antes', 'durante', 'despues');
create type public.estado_revision as enum ('ok', 'marcada', 'descartada');

comment on type public.rol_usuario     is 'Rol de negocio. "anon" (visitante) es un rol de PostgreSQL, no de esta tabla.';
comment on type public.estado_trabajo  is 'Ciclo de vida: se crea pendiente y solo la RPC confirmar_servicio lo pasa a verificado.';
comment on type public.etapa_foto      is 'Momento de la obra en que se tomó la foto (antes / durante / después).';
comment on type public.estado_revision is 'Resultado de la detección de fotos reutilizadas por hash perceptual (HU-10).';

-- -----------------------------------------------------------------------------
-- Organizaciones (clientes empresariales, HU-11)
-- -----------------------------------------------------------------------------
create table public.organizaciones (
  id         uuid primary key default gen_random_uuid(),
  nombre     text not null check (char_length(nombre) between 2 and 120),
  created_at timestamptz not null default now()
);
comment on table  public.organizaciones        is 'Condominios, inmobiliarias y constructoras con plan Empresa.';
comment on column public.organizaciones.nombre is 'Razón social o nombre comercial.';

-- -----------------------------------------------------------------------------
-- Perfiles
-- -----------------------------------------------------------------------------
create table public.perfiles (
  id                        uuid primary key references auth.users (id) on delete cascade,
  rol                       public.rol_usuario not null default 'trabajador',
  nombre_publico            text not null check (char_length(nombre_publico) between 2 and 80),
  slug                      text not null unique check (slug ~ '^[a-z0-9-]{3,60}$'),
  oficio                    text check (oficio in ('albanil', 'plomero', 'electricista', 'herrero',
                                                   'pintor', 'carpintero', 'yesero', 'soldador', 'otro')),
  colonia                   text check (char_length(colonia) <= 80),
  municipio                 text check (char_length(municipio) <= 80),
  foto_path                 text check (char_length(foto_path) <= 200),
  bio                       text check (char_length(bio) <= 500),
  organizacion_id           uuid references public.organizaciones (id) on delete set null,
  eliminacion_solicitada_at timestamptz,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now()
);
comment on table  public.perfiles                           is 'Perfil de negocio 1:1 con auth.users. Nunca contiene teléfono ni domicilio exacto.';
comment on column public.perfiles.rol                       is 'Solo modificable por service_role (no hay GRANT de UPDATE sobre esta columna).';
comment on column public.perfiles.slug                      is 'Identificador público para el enlace compartible por WhatsApp: /m/<slug> (HU-07).';
comment on column public.perfiles.oficio                    is 'Oficio principal del trabajador; base de la búsqueda por oficio (HU-09).';
comment on column public.perfiles.colonia                   is 'Colonia declarada. Solo se publica si el consentimiento "mostrar_colonia" está activo.';
comment on column public.perfiles.foto_path                 is 'Ruta en el bucket público "avatares".';
comment on column public.perfiles.organizacion_id           is 'Organización a la que pertenece un usuario con rol empresa.';
comment on column public.perfiles.eliminacion_solicitada_at is 'Marca de borrado (HU-12): el perfil desaparece de las vistas de inmediato y la Edge Function eliminar-cuenta purga todo en < 24 h.';

create index perfiles_oficio_idx  on public.perfiles (oficio) where rol = 'trabajador';
create index perfiles_colonia_trgm on public.perfiles using gin (colonia extensions.gin_trgm_ops);

-- -----------------------------------------------------------------------------
-- Aviso de privacidad dinámico (LFPDPPP 2025)
-- -----------------------------------------------------------------------------
create table public.aviso_privacidad_versiones (
  id            uuid primary key default gen_random_uuid(),
  version       text not null unique check (version ~ '^\d{4}\.\d{2}(\.\d+)?$'),
  titulo        text not null,
  contenido_md  text not null,
  finalidades   jsonb not null default '[]'::jsonb,
  vigente_desde timestamptz not null default now(),
  publicado     boolean not null default false,
  created_at    timestamptz not null default now()
);
comment on table  public.aviso_privacidad_versiones               is 'Historial versionado del aviso de privacidad integral. La versión vigente es la publicada más reciente.';
comment on column public.aviso_privacidad_versiones.version       is 'Formato AAAA.MM[.n]. Publicar una nueva obliga a todos a aceptarla de nuevo.';
comment on column public.aviso_privacidad_versiones.finalidades   is 'Arreglo JSON de finalidades {clave, descripcion, requiere_consentimiento}.';
comment on column public.aviso_privacidad_versiones.vigente_desde is 'Fecha a partir de la cual la versión es exigible.';

-- -----------------------------------------------------------------------------
-- Consentimientos granulares (append-only: cada cambio es una fila nueva)
-- -----------------------------------------------------------------------------
create table public.consentimientos (
  id                uuid primary key default gen_random_uuid(),
  usuario_id        uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  aviso_version_id  uuid not null references public.aviso_privacidad_versiones (id),
  publicar_fotos    boolean not null,
  mostrar_colonia   boolean not null,
  contacto_empresas boolean not null,
  plataforma        text not null check (plataforma in ('android', 'ios', 'web')),
  aceptado_at       timestamptz not null default now()
);
comment on table  public.consentimientos                   is 'Bitácora inmutable de aceptaciones y revocaciones. El consentimiento vigente es la fila más reciente del usuario.';
comment on column public.consentimientos.aviso_version_id  is 'Versión del aviso aceptada.';
comment on column public.consentimientos.publicar_fotos    is 'Permiso granular: mostrar fotos de trabajos en el perfil público. Revocarlo oculta las fotos de inmediato.';
comment on column public.consentimientos.mostrar_colonia   is 'Permiso granular: mostrar la colonia en el perfil público.';
comment on column public.consentimientos.contacto_empresas is 'Permiso granular: aparecer para clientes con rol empresa.';
comment on column public.consentimientos.aceptado_at       is 'Hora del servidor (forzada por trigger) en que se registró la decisión.';

create index consentimientos_usuario_idx on public.consentimientos (usuario_id, aceptado_at desc);

-- -----------------------------------------------------------------------------
-- Trabajos
-- -----------------------------------------------------------------------------
create table public.trabajos (
  id            uuid primary key,
  trabajador_id uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  titulo        text not null check (char_length(titulo) between 3 and 120),
  descripcion   text check (char_length(descripcion) <= 1000),
  oficio        text not null,
  colonia       text check (char_length(colonia) <= 80),
  municipio     text check (char_length(municipio) <= 80),
  latitud       double precision not null check (latitud between -90 and 90),
  longitud      double precision not null check (longitud between -180 and 180),
  precision_m   real not null check (precision_m >= 0),
  capturado_en  timestamptz not null,
  registrado_en timestamptz not null default now(),
  estado        public.estado_trabajo not null default 'pendiente_confirmacion',
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
comment on table  public.trabajos               is 'Trabajo realizado por un maestro. El id lo genera el dispositivo para que el reintento de sincronización sea idempotente.';
comment on column public.trabajos.id            is 'UUID v4 generado en el dispositivo (llave de idempotencia de la cola offline).';
comment on column public.trabajos.latitud       is 'PRIVADO. Coordenada exacta; solo la ve el trabajador dueño.';
comment on column public.trabajos.longitud      is 'PRIVADO. Coordenada exacta; solo la ve el trabajador dueño.';
comment on column public.trabajos.precision_m   is 'Radio de precisión del GPS en metros al momento de la captura.';
comment on column public.trabajos.capturado_en  is 'Hora del dispositivo al capturar (puede ser offline). Validada contra la hora del servidor.';
comment on column public.trabajos.registrado_en is 'Hora del servidor al llegar a la nube (forzada por trigger).';
comment on column public.trabajos.estado        is 'Solo la RPC confirmar_servicio lo cambia a verificado.';

create index trabajos_trabajador_idx on public.trabajos (trabajador_id, registrado_en desc);
create index trabajos_verificados_idx on public.trabajos (trabajador_id) where estado = 'verificado';

-- -----------------------------------------------------------------------------
-- Fotos de trabajo (evidencia sellada)
-- -----------------------------------------------------------------------------
create table public.fotos_trabajo (
  id              uuid primary key,
  trabajo_id      uuid not null references public.trabajos (id) on delete cascade,
  trabajador_id   uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  etapa           public.etapa_foto not null,
  storage_path    text not null unique,
  sha256          text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  phash_hex       text not null check (phash_hex ~ '^[0-9a-f]{16}$'),
  tamano_bytes    integer not null check (tamano_bytes between 1 and 512000),
  latitud         double precision not null check (latitud between -90 and 90),
  longitud        double precision not null check (longitud between -180 and 180),
  precision_m     real not null check (precision_m >= 0),
  capturada_en    timestamptz not null,
  sellada_en      timestamptz not null default now(),
  estado_revision public.estado_revision not null default 'ok',
  created_at      timestamptz not null default now()
);
comment on table  public.fotos_trabajo                 is 'Fotografías tomadas SOLO con la cámara de la app, comprimidas a < 500 KB y sin EXIF.';
comment on column public.fotos_trabajo.storage_path    is 'Ruta en el bucket privado "evidencias": <trabajador_id>/<trabajo_id>/<foto_id>.jpg.';
comment on column public.fotos_trabajo.sha256          is 'Huella criptográfica del archivo final (integridad).';
comment on column public.fotos_trabajo.phash_hex       is 'Hash perceptual dHash de 64 bits en hexadecimal para detectar fotos reutilizadas (HU-10).';
comment on column public.fotos_trabajo.tamano_bytes    is 'Tamaño final; el límite de 512000 bytes se valida aquí y en el bucket.';
comment on column public.fotos_trabajo.latitud         is 'PRIVADO. Coordenada exacta de la toma.';
comment on column public.fotos_trabajo.capturada_en    is 'Hora del dispositivo al disparar.';
comment on column public.fotos_trabajo.sellada_en      is 'Hora del servidor (sello oficial, HU-03).';
comment on column public.fotos_trabajo.estado_revision is 'marcada = casi idéntica a una foto de otro trabajo; no se publica hasta revisión.';

create index fotos_trabajo_trabajo_idx on public.fotos_trabajo (trabajo_id);

-- -----------------------------------------------------------------------------
-- Confirmaciones del cliente por QR / OTP (HU-05)
-- -----------------------------------------------------------------------------
create table public.confirmaciones_qr (
  id            uuid primary key default gen_random_uuid(),
  trabajo_id    uuid not null unique references public.trabajos (id) on delete cascade,
  trabajador_id uuid not null references public.perfiles (id) on delete cascade,
  token_hash    text not null unique check (token_hash ~ '^[0-9a-f]{64}$'),
  otp_hash      text not null check (otp_hash ~ '^[0-9a-f]{64}$'),
  expira_en     timestamptz not null default (now() + interval '48 hours'),
  usado_en      timestamptz,
  cliente_id    uuid references public.perfiles (id) on delete set null,
  intentos      smallint not null default 0 check (intentos >= 0),
  created_at    timestamptz not null default now()
);
comment on table  public.confirmaciones_qr            is 'Código QR / OTP de un solo uso que el cliente usa para confirmar el trabajo. Se guarda solo el hash.';
comment on column public.confirmaciones_qr.token_hash is 'SHA-256 del token del QR. El token en claro solo se entrega una vez al trabajador.';
comment on column public.confirmaciones_qr.otp_hash   is 'SHA-256 de "<trabajo_id>:<otp>" para la alternativa de 6 dígitos.';
comment on column public.confirmaciones_qr.expira_en  is 'Vigencia de 48 horas.';
comment on column public.confirmaciones_qr.usado_en   is 'No nulo = ya usado (un solo uso).';
comment on column public.confirmaciones_qr.cliente_id is 'Cliente autenticado que confirmó. Base de la política resena_con_confirmacion.';
comment on column public.confirmaciones_qr.intentos   is 'Intentos fallidos de OTP; a partir de 5 el código queda bloqueado.';

-- -----------------------------------------------------------------------------
-- Reseñas (una por trabajo, solo con confirmación previa, HU-06)
-- -----------------------------------------------------------------------------
create table public.resenas (
  id            uuid primary key default gen_random_uuid(),
  trabajo_id    uuid not null unique references public.trabajos (id) on delete cascade,
  cliente_id    uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  trabajador_id uuid not null references public.perfiles (id) on delete cascade,
  calificacion  smallint not null check (calificacion between 1 and 5),
  comentario    text check (char_length(comentario) <= 1000),
  created_at    timestamptz not null default now()
);
comment on table  public.resenas               is 'Reseña verificada. RLS (resena_con_confirmacion) exige una confirmación propia del mismo trabajo.';
comment on column public.resenas.trabajador_id is 'Copiado desde trabajos por trigger; el cliente no lo puede falsear.';

create index resenas_trabajador_idx on public.resenas (trabajador_id);

-- -----------------------------------------------------------------------------
-- Avales entre maestros (HU-08)
-- -----------------------------------------------------------------------------
create table public.avales (
  id          uuid primary key default gen_random_uuid(),
  avalador_id uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  avalado_id  uuid not null references public.perfiles (id) on delete cascade,
  oficio      text not null,
  mensaje     text check (char_length(mensaje) <= 280),
  created_at  timestamptz not null default now(),
  unique (avalador_id, avalado_id),
  check (avalador_id <> avalado_id)
);
comment on table  public.avales             is 'Aval de un maestro con >= 5 trabajos verificados hacia un aprendiz. Máximo 3 por mes; la insignia aparece al tercer aval recibido.';
comment on column public.avales.avalador_id is 'Maestro que avala (auth.uid()).';
comment on column public.avales.avalado_id  is 'Trabajador que recibe el aval.';

create index avales_avalado_idx on public.avales (avalado_id);

-- -----------------------------------------------------------------------------
-- Lista privada de proveedores por organización (HU-11)
-- -----------------------------------------------------------------------------
create table public.empresa_proveedores (
  organizacion_id uuid not null references public.organizaciones (id) on delete cascade,
  trabajador_id   uuid not null references public.perfiles (id) on delete cascade,
  nota            text check (char_length(nota) <= 500),
  created_at      timestamptz not null default now(),
  primary key (organizacion_id, trabajador_id)
);
comment on table public.empresa_proveedores is 'Proveedores guardados por una organización. RLS limita el acceso a sus miembros.';

-- -----------------------------------------------------------------------------
-- Suscripciones Web Push
-- -----------------------------------------------------------------------------
create table public.push_suscripciones (
  id         uuid primary key default gen_random_uuid(),
  usuario_id uuid not null default auth.uid() references public.perfiles (id) on delete cascade,
  endpoint   text not null unique,
  p256dh     text not null,
  auth       text not null,
  plataforma text not null default 'web' check (plataforma in ('web', 'android', 'ios')),
  created_at timestamptz not null default now()
);
comment on table public.push_suscripciones is 'Suscripciones Web Push (VAPID) por dispositivo. Usadas por la Edge Function confirmar-servicio.';

-- -----------------------------------------------------------------------------
-- updated_at automático
-- -----------------------------------------------------------------------------
create or replace function public.tg_set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

create trigger perfiles_updated_at before update on public.perfiles
  for each row execute function public.tg_set_updated_at();
create trigger trabajos_updated_at before update on public.trabajos
  for each row execute function public.tg_set_updated_at();


-- >>>>>>>>>> 20261019000002_funciones.sql <<<<<<<<<<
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


-- >>>>>>>>>> 20261019000003_vistas_publicas.sql <<<<<<<<<<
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


-- >>>>>>>>>> 20261019000004_rls.sql <<<<<<<<<<
-- =============================================================================
-- Talachas · Migración 0004 · Privilegios y Row Level Security
-- -----------------------------------------------------------------------------
-- Defensa en profundidad en tres capas:
--   1. GRANT por columna: lo que un rol ni siquiera puede escribir (rol,
--      estado, sellos del servidor) no depende de que una política esté bien.
--   2. RLS habilitado en TODAS las tablas, con políticas por rol de negocio.
--   3. Vistas públicas como única superficie para "anon" (migración 0003).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Privilegios base
-- -----------------------------------------------------------------------------
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all functions in schema public from anon, authenticated, public;

-- Lectura pública: solo vistas y aviso de privacidad.
grant select on public.perfil_publico_view, public.trabajos_publicos_view,
                public.fotos_publicas_view, public.resenas_publicas_view
  to anon, authenticated;
grant select on public.aviso_privacidad_versiones to anon, authenticated;
grant select on public.fotos_en_revision_view to authenticated;

-- Perfiles: el usuario edita datos de presentación, jamás rol ni organización.
grant select on public.perfiles to authenticated;
grant update (nombre_publico, oficio, colonia, municipio, foto_path, bio) on public.perfiles to authenticated;

-- Consentimientos: append-only.
grant select, insert on public.consentimientos to authenticated;

-- Trabajos: estado y sellos del servidor quedan fuera del alcance del cliente.
grant select on public.trabajos to authenticated;
grant insert (id, trabajador_id, titulo, descripcion, oficio, colonia, municipio,
              latitud, longitud, precision_m, capturado_en) on public.trabajos to authenticated;
grant update (titulo, descripcion) on public.trabajos to authenticated;
grant delete on public.trabajos to authenticated;

grant select, delete on public.fotos_trabajo to authenticated;
grant insert (id, trabajo_id, trabajador_id, etapa, storage_path, sha256, phash_hex,
              tamano_bytes, latitud, longitud, precision_m, capturada_en) on public.fotos_trabajo to authenticated;

-- Confirmaciones: lectura propia; escritura solo vía RPC SECURITY DEFINER.
grant select on public.confirmaciones_qr to authenticated;

grant select on public.resenas to authenticated;
grant insert (trabajo_id, calificacion, comentario) on public.resenas to authenticated;

grant select, insert, delete on public.avales to authenticated;
grant select on public.organizaciones to authenticated;
grant select, insert, update, delete on public.empresa_proveedores to authenticated;
grant select, insert, delete on public.push_suscripciones to authenticated;

-- RPC expuestas.
grant execute on function public.buscar_maestros(text, text, int, int)         to anon, authenticated;
grant execute on function public.generar_qr_confirmacion(uuid)                 to authenticated;
grant execute on function public.confirmar_servicio(text, text, text)          to authenticated;
grant execute on function public.solicitar_eliminacion_cuenta()                to authenticated;
grant execute on function public.revisar_foto(uuid, public.estado_revision)    to authenticated;
grant execute on function public.tiene_consentimiento_vigente(uuid)            to authenticated;
grant execute on function public.puede_avalar(uuid)                            to authenticated;
grant execute on function public.rol_actual(), public.es_admin(), public.mi_organizacion(),
                         public.aviso_vigente_id(), public.calcular_reputacion(uuid),
                         public.trabajos_verificados(uuid), public.contar_avales(uuid)
  to anon, authenticated;

-- -----------------------------------------------------------------------------
-- 2. RLS habilitado en todas las tablas
-- -----------------------------------------------------------------------------
alter table public.organizaciones             enable row level security;
alter table public.perfiles                   enable row level security;
alter table public.aviso_privacidad_versiones enable row level security;
alter table public.consentimientos            enable row level security;
alter table public.trabajos                   enable row level security;
alter table public.fotos_trabajo              enable row level security;
alter table public.confirmaciones_qr          enable row level security;
alter table public.resenas                    enable row level security;
alter table public.avales                     enable row level security;
alter table public.empresa_proveedores        enable row level security;
alter table public.push_suscripciones         enable row level security;

-- ---- perfiles ---------------------------------------------------------------
create policy "perfil_dueno_lee" on public.perfiles
  for select to authenticated using ((select auth.uid()) = id);
create policy "perfil_dueno_edita" on public.perfiles
  for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

-- ---- aviso de privacidad ----------------------------------------------------
create policy "aviso_publicado_legible" on public.aviso_privacidad_versiones
  for select to anon, authenticated using (publicado);

-- ---- consentimientos --------------------------------------------------------
create policy "consentimiento_dueno_lee" on public.consentimientos
  for select to authenticated using ((select auth.uid()) = usuario_id);
create policy "consentimiento_dueno_registra" on public.consentimientos
  for insert to authenticated
  with check ((select auth.uid()) = usuario_id
              and aviso_version_id = public.aviso_vigente_id());

-- ---- trabajos ---------------------------------------------------------------
create policy "dueno_lee_sus_trabajos" on public.trabajos
  for select to authenticated using ((select auth.uid()) = trabajador_id);
create policy "cliente_lee_trabajos_que_confirmo" on public.trabajos
  for select to authenticated using (
    exists (select 1 from public.confirmaciones_qr c
            where c.trabajo_id = trabajos.id and c.cliente_id = (select auth.uid())));
create policy "dueno_registra_trabajos" on public.trabajos
  for insert to authenticated
  with check ((select auth.uid()) = trabajador_id
              and public.rol_actual() = 'trabajador'
              and public.tiene_consentimiento_vigente());
create policy "dueno_edita_sus_trabajos" on public.trabajos
  for update to authenticated
  using ((select auth.uid()) = trabajador_id) with check ((select auth.uid()) = trabajador_id);
create policy "dueno_borra_trabajos_no_verificados" on public.trabajos
  for delete to authenticated using ((select auth.uid()) = trabajador_id and estado <> 'verificado');

-- ---- fotos_trabajo ----------------------------------------------------------
create policy "dueno_lee_sus_fotos" on public.fotos_trabajo
  for select to authenticated using ((select auth.uid()) = trabajador_id);
create policy "dueno_sube_fotos" on public.fotos_trabajo
  for insert to authenticated
  with check ((select auth.uid()) = trabajador_id
              and public.tiene_consentimiento_vigente()
              and storage_path like (select auth.uid())::text || '/' || trabajo_id::text || '/%');
create policy "dueno_borra_fotos" on public.fotos_trabajo
  for delete to authenticated using ((select auth.uid()) = trabajador_id);

-- ---- confirmaciones_qr ------------------------------------------------------
create policy "trabajador_lee_sus_confirmaciones" on public.confirmaciones_qr
  for select to authenticated using ((select auth.uid()) = trabajador_id);
create policy "cliente_lee_sus_confirmaciones" on public.confirmaciones_qr
  for select to authenticated using ((select auth.uid()) = cliente_id);

-- ---- resenas ----------------------------------------------------------------
create policy "resena_visible_a_involucrados" on public.resenas
  for select to authenticated
  using ((select auth.uid()) in (cliente_id, trabajador_id));
-- Regla de negocio central antifraude (HU-06).
create policy "resena_con_confirmacion" on public.resenas
  for insert to authenticated
  with check (
    cliente_id = (select auth.uid())
    and exists (
      select 1 from public.confirmaciones_qr c
      where c.trabajo_id = resenas.trabajo_id
        and c.cliente_id = (select auth.uid())
        and c.usado_en is not null
    )
  );

-- ---- avales -----------------------------------------------------------------
create policy "aval_visible_a_involucrados" on public.avales
  for select to authenticated using ((select auth.uid()) in (avalador_id, avalado_id));
create policy "maestro_otorga_aval" on public.avales
  for insert to authenticated
  with check ((select auth.uid()) = avalador_id and public.puede_avalar((select auth.uid())));
create policy "maestro_retira_aval" on public.avales
  for delete to authenticated using ((select auth.uid()) = avalador_id);

-- ---- organizaciones / proveedores (rol empresa) -----------------------------
create policy "miembro_lee_su_organizacion" on public.organizaciones
  for select to authenticated using (id = public.mi_organizacion());

create policy "empresa_gestiona_sus_proveedores" on public.empresa_proveedores
  for all to authenticated
  using (organizacion_id = public.mi_organizacion())
  with check (
    organizacion_id = public.mi_organizacion()
    and exists (select 1 from public.perfil_publico_view v
                where v.id = empresa_proveedores.trabajador_id and v.acepta_contacto_empresas)
  );

-- ---- push_suscripciones -----------------------------------------------------
create policy "push_dueno" on public.push_suscripciones
  for all to authenticated
  using ((select auth.uid()) = usuario_id) with check ((select auth.uid()) = usuario_id);


-- >>>>>>>>>> 20261019000005_storage_realtime.sql <<<<<<<<<<
-- =============================================================================
-- Talachas · Migración 0005 · Storage, Realtime y tareas programadas
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Buckets: límites de tamaño y tipo validados por el servidor
-- -----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('evidencias', 'evidencias', false, 512000, array['image/jpeg']),
  ('avatares',   'avatares',   true,  512000, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Evidencias (privado): <trabajador_id>/<trabajo_id>/<foto_id>.jpg
create policy "evidencias_dueno_sube" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'evidencias'
              and (storage.foldername(name))[1] = (select auth.uid())::text
              and public.tiene_consentimiento_vigente());

-- Necesaria para upload con upsert = true (reintentos idempotentes de la cola).
create policy "evidencias_dueno_reemplaza" on storage.objects
  for update to authenticated
  using (bucket_id = 'evidencias' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'evidencias' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "evidencias_dueno_lee" on storage.objects
  for select to authenticated
  using (bucket_id = 'evidencias' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "evidencias_dueno_borra" on storage.objects
  for delete to authenticated
  using (bucket_id = 'evidencias' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- Cualquiera puede FIRMAR (URL temporal) solo las fotos que la vista pública autoriza.
-- Si el trabajador revoca "publicar_fotos", la firma deja de emitirse al instante.
create policy "evidencias_publicas_firmables" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'evidencias'
         and exists (select 1 from public.fotos_publicas_view v where v.storage_path = storage.objects.name));

-- Avatares (público de solo lectura)
create policy "avatar_dueno_escribe" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatares' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "avatar_dueno_reemplaza" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatares' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "avatar_dueno_borra" on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatares' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- -----------------------------------------------------------------------------
-- Realtime: el trabajador ve en vivo cuando su cliente confirma (HU-05).
-- postgres_changes respeta RLS, así que cada trabajador solo recibe lo suyo.
-- -----------------------------------------------------------------------------
alter publication supabase_realtime add table public.confirmaciones_qr;

-- -----------------------------------------------------------------------------
-- Tareas programadas (pg_cron)
-- -----------------------------------------------------------------------------
do $$
begin
  create extension if not exists pg_cron;

  -- Limpieza de QR caducados y nunca usados.
  perform cron.schedule('talachas-limpiar-qr', '17 3 * * *', $job$
    delete from public.confirmaciones_qr
    where usado_en is null and expira_en < now() - interval '7 days'
  $job$);
exception when others then
  raise notice 'pg_cron no disponible en este entorno: %', sqlerrm;
end $$;


-- >>>>>>>>>> 20261019000006_consentimiento_reloj.sql <<<<<<<<<<
-- =============================================================================
-- Talachas · Migración 0006 · Sello de hora exacto en consentimientos
-- -----------------------------------------------------------------------------
-- now() devuelve la hora de INICIO de la transacción. Si un usuario acepta y
-- revoca dentro de la misma transacción, ambas filas quedan con el mismo
-- aceptado_at y "order by aceptado_at desc limit 1" puede devolver la decisión
-- anterior: la revocación se ignoraría y las fotos/colonia seguirían públicas.
-- clock_timestamp() avanza dentro de la transacción y desempata correctamente.
-- =============================================================================

create or replace function public.tg_consentimiento_sellar()
returns trigger language plpgsql as $$
begin
  new.aceptado_at := clock_timestamp(); -- hora real del servidor, no del cliente
  new.usuario_id  := auth.uid();        -- nadie registra consentimientos ajenos
  return new;
end $$;

alter table public.consentimientos alter column aceptado_at set default clock_timestamp();


-- >>>>>>>>>> 20261111000007_contacto_publico.sql <<<<<<<<<<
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


-- >>>>>>>>>> seed.sql <<<<<<<<<<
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

