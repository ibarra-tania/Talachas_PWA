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
