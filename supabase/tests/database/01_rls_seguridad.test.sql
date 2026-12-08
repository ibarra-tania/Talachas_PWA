-- =============================================================================
-- Talachas · Pruebas de seguridad con pgTAP ("usuario malintencionado")
-- Ejecutar con:  supabase test db
-- Cada prueba intenta leer, modificar o borrar datos ajenos; todas deben fallar.
-- =============================================================================
begin;
create extension if not exists pgtap with schema extensions;
select plan(24);

-- -----------------------------------------------------------------------------
-- Datos de prueba (como postgres)
-- A = maestra, B = trabajador intruso, C = cliente
-- -----------------------------------------------------------------------------
insert into auth.users (id, aud, role, phone, email, raw_user_meta_data) values
  ('11111111-1111-4111-8111-111111111111', 'authenticated', 'authenticated', '5215500000001', null, '{"rol":"trabajador","nombre":"Ana Maestra"}'),
  ('22222222-2222-4222-8222-222222222222', 'authenticated', 'authenticated', '5215500000002', null, '{"rol":"trabajador","nombre":"Beto Intruso"}'),
  ('33333333-3333-4333-8333-333333333333', 'authenticated', 'authenticated', null, 'carla@example.test', '{"rol":"cliente","nombre":"Carla Cliente"}');

insert into public.aviso_privacidad_versiones (version, titulo, contenido_md, vigente_desde, publicado)
values ('2099.01', 'Aviso de prueba', '# Aviso', now() - interval '1 second', true);

create temp table qr (trabajo uuid primary key, token text, otp text);
grant all on qr to authenticated;

-- 1 -----------------------------------------------------------------------------
select is(
  (select count(*) from pg_tables where schemaname = 'public' and not rowsecurity),
  0::bigint,
  'RLS está habilitado en todas las tablas de public');

-- 2-3 ---------------------------------------------------------------------------
select hasnt_column('public', 'perfil_publico_view', 'latitud', 'La vista pública no expone coordenadas');
select hasnt_column('public', 'perfil_publico_view', 'phone',   'La vista pública no expone teléfonos');

-- -----------------------------------------------------------------------------
-- Usuario B sin consentimiento no puede registrar trabajos (HU-02)
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}';

-- 4
select throws_ok(
  $$insert into public.trabajos (id, titulo, oficio, latitud, longitud, precision_m, capturado_en)
    values ('bbbbbbbb-0000-4000-8000-000000000001', 'Trabajo sin aviso', 'plomero', 19.4, -99.1, 10, now())$$,
  '42501', null,
  'Sin consentimiento vigente no se puede registrar un trabajo');

-- -----------------------------------------------------------------------------
-- A acepta el aviso y registra un trabajo con foto
-- -----------------------------------------------------------------------------
set local request.jwt.claims = '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}';

insert into public.consentimientos (aviso_version_id, publicar_fotos, mostrar_colonia, contacto_empresas, plataforma)
values (public.aviso_vigente_id(), true, true, false, 'android');
update public.perfiles set colonia = 'Centro', oficio = 'plomero'
where id = '11111111-1111-4111-8111-111111111111';

-- 5
select lives_ok(
  $$insert into public.trabajos (id, titulo, oficio, colonia, latitud, longitud, precision_m, capturado_en)
    values ('aaaaaaaa-0000-4000-8000-000000000001', 'Cambio de tinaco', 'plomero', 'Centro', 19.43, -99.13, 8, now())$$,
  'La dueña con consentimiento registra su trabajo');

-- 6: idempotencia de la cola offline (mismo id → sin duplicado ni error)
select lives_ok(
  $$insert into public.trabajos (id, titulo, oficio, latitud, longitud, precision_m, capturado_en)
    values ('aaaaaaaa-0000-4000-8000-000000000001', 'Cambio de tinaco', 'plomero', 19.43, -99.13, 8, now())
    on conflict (id) do nothing$$,
  'Reintentar la sincronización no duplica el trabajo');

insert into public.fotos_trabajo (id, trabajo_id, etapa, storage_path, sha256, phash_hex, tamano_bytes,
                                  latitud, longitud, precision_m, capturada_en)
values ('aaaaaaaa-1111-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000001', 'despues',
        '11111111-1111-4111-8111-111111111111/aaaaaaaa-0000-4000-8000-000000000001/f1.jpg',
        repeat('a', 64), '0f0f0f0f0f0f0f0f', 350000, 19.43, -99.13, 8, now());

-- 7
select throws_ok(
  $$update public.trabajos set estado = 'verificado' where id = 'aaaaaaaa-0000-4000-8000-000000000001'$$,
  '42501', null,
  'Nadie puede autoverificar un trabajo (estado sin GRANT de UPDATE)');

insert into qr select 'aaaaaaaa-0000-4000-8000-000000000001', token, otp
from public.generar_qr_confirmacion('aaaaaaaa-0000-4000-8000-000000000001');

-- 8
select is(
  public.confirmar_servicio(p_token => (select token from qr limit 1)) ->> 'estado',
  'propio',
  'El trabajador no puede confirmar su propio trabajo');

-- -----------------------------------------------------------------------------
-- B intenta leer, modificar y borrar los datos de A
-- -----------------------------------------------------------------------------
set local request.jwt.claims = '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}';

-- 9
select is_empty(
  $$select * from public.trabajos where id = 'aaaaaaaa-0000-4000-8000-000000000001'$$,
  'Un usuario ajeno recibe 0 filas de trabajos');
-- 10
select is_empty(
  $$select * from public.fotos_trabajo$$,
  'Un usuario ajeno recibe 0 filas de fotos (y por tanto 0 coordenadas)');
-- 11
-- (PostgreSQL no admite UPDATE/DELETE dentro de un WITH anidado; is_empty los
--  ejecuta con EXECUTE y verifica que RLS no devolvió ninguna fila afectada.)
select is_empty(
  $$update public.trabajos set titulo = 'hackeado'
    where id = 'aaaaaaaa-0000-4000-8000-000000000001' returning 1$$,
  'Un usuario ajeno no puede modificar trabajos');
-- 12
select is_empty(
  $$delete from public.trabajos where id = 'aaaaaaaa-0000-4000-8000-000000000001' returning 1$$,
  'Un usuario ajeno no puede borrar trabajos');
-- 13
select is_empty($$select * from public.confirmaciones_qr$$, 'Un usuario ajeno no ve tokens de confirmación');
-- 14
select is_empty(
  $$select * from public.perfiles where id = '11111111-1111-4111-8111-111111111111'$$,
  'La tabla perfiles solo es legible por su dueño');

-- -----------------------------------------------------------------------------
-- C (cliente) y la regla resena_con_confirmacion
-- -----------------------------------------------------------------------------
set local request.jwt.claims = '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}';

-- 15
select throws_ok(
  $$insert into public.resenas (trabajo_id, calificacion, comentario)
    values ('aaaaaaaa-0000-4000-8000-000000000001', 5, 'Excelente')$$,
  '42501', null,
  'resena_con_confirmacion: sin confirmación no hay reseña');

-- 16
select is(
  public.confirmar_servicio(p_token => (select token from qr limit 1)) ->> 'estado',
  'confirmado',
  'El cliente confirma con el QR vigente');
-- 17
select is(
  public.confirmar_servicio(p_token => (select token from qr limit 1)) ->> 'estado',
  'ya_confirmado',
  'Reintento del mismo cliente es idempotente (Background Sync)');
-- 18
select lives_ok(
  $$insert into public.resenas (trabajo_id, calificacion, comentario)
    values ('aaaaaaaa-0000-4000-8000-000000000001', 5, 'Excelente')$$,
  'Con confirmación propia la reseña se registra');

-- 19: B intenta reutilizar el QR ya usado
set local request.jwt.claims = '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}';
select is(
  public.confirmar_servicio(p_token => (select token from qr limit 1)) ->> 'estado',
  'usado',
  'El QR es de un solo uso');

-- -----------------------------------------------------------------------------
-- Visitante anónimo
-- -----------------------------------------------------------------------------
set local role anon;
set local request.jwt.claims = '{"role":"anon"}';

-- 20
select throws_ok($$select latitud from public.trabajos$$, '42501', null, 'anon no tiene acceso a la tabla trabajos');
-- 21
select isnt_empty(
  $$select * from public.fotos_publicas_view where trabajo_id = 'aaaaaaaa-0000-4000-8000-000000000001'$$,
  'La foto de un trabajo verificado con consentimiento es pública');

-- Revocación del permiso publicar_fotos
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}';
insert into public.consentimientos (aviso_version_id, publicar_fotos, mostrar_colonia, contacto_empresas, plataforma)
values (public.aviso_vigente_id(), false, false, false, 'android');

set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
-- 22
select is_empty(
  $$select * from public.fotos_publicas_view$$,
  'Al revocar el consentimiento las fotos dejan de ser públicas');
-- 23
select is(
  (select colonia from public.perfil_publico_view where slug = 'm-111111111111'),
  null,
  'Sin permiso mostrar_colonia la colonia no se publica');

-- -----------------------------------------------------------------------------
-- Avales (HU-08)
-- -----------------------------------------------------------------------------
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}';
-- 24
select throws_ok(
  $$insert into public.avales (avalado_id, oficio) values ('22222222-2222-4222-8222-222222222222', 'plomero')$$,
  'P0001', 'AVAL_NO_PERMITIDO',
  'Con menos de 5 trabajos verificados no se puede avalar');

reset role;
select * from finish();
rollback;
