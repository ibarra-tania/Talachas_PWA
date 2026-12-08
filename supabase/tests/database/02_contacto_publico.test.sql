-- =============================================================================
-- Talachas · pgTAP · Contacto sin cuenta (migración 0007)
-- El teléfono nunca sale por vistas; las cotizaciones solo las ve su maestro.
-- =============================================================================
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

insert into auth.users (id, aud, role, phone, raw_user_meta_data) values
  ('11111111-1111-4111-8111-111111111111', 'authenticated', 'authenticated', '525500000001', '{"rol":"trabajador","nombre":"Ana Maestra"}'),
  ('22222222-2222-4222-8222-222222222222', 'authenticated', 'authenticated', '525500000002', '{"rol":"trabajador","nombre":"Beto Maestro"}');
insert into public.aviso_privacidad_versiones (version, titulo, contenido_md, vigente_desde, publicado)
values ('2099.02', 'Aviso de prueba', '# Aviso', now() - interval '1 second', true);

-- Ana permite WhatsApp; Beto no.
set local role authenticated;
set local request.jwt.claims = '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}';
insert into public.consentimientos (aviso_version_id, publicar_fotos, mostrar_colonia, contacto_empresas, contacto_whatsapp, plataforma)
values (public.aviso_vigente_id(), true, true, false, true, 'android');
set local request.jwt.claims = '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}';
insert into public.consentimientos (aviso_version_id, publicar_fotos, mostrar_colonia, contacto_empresas, plataforma)
values (public.aviso_vigente_id(), true, true, false, 'android');
reset role;

-- Cotización para Ana (como lo hace la Edge Function con service_role).
insert into public.cotizaciones (trabajador_id, nombre_cliente, contacto_cliente, descripcion, aviso_version_id)
values ('11111111-1111-4111-8111-111111111111', 'Luis', '5512345678', 'Se gotea el tinaco del baño', public.aviso_vigente_id());

-- 1-2
select hasnt_column('public', 'perfil_publico_view', 'phone', 'La vista pública sigue sin teléfono');
select is(
  (select acepta_whatsapp from public.perfil_publico_view where slug = 'm-111111111111'),
  true, 'acepta_whatsapp refleja el permiso granular');

-- 3
select is(
  (select acepta_whatsapp from public.perfil_publico_view where slug = 'm-222222222222'),
  false, 'Sin permiso, no hay botón de WhatsApp');

-- 4: anon no puede leer cotizaciones
set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
select throws_ok($$select * from public.cotizaciones$$, '42501', null, 'anon no lee cotizaciones');
-- 5: anon no puede insertar cotizaciones directo (solo la Edge Function)
select throws_ok(
  $$insert into public.cotizaciones (trabajador_id, nombre_cliente, contacto_cliente, descripcion, aviso_version_id)
    values ('11111111-1111-4111-8111-111111111111', 'Spam', '5500000000', 'texto de spam aquí', public.aviso_vigente_id())$$,
  '42501', null, 'anon no inserta cotizaciones directo');
-- 6: anon no puede usar el limitador
select throws_ok(
  $$select public.registrar_solicitud_contacto('whatsapp', '11111111-1111-4111-8111-111111111111', repeat('a', 64), 99, 99)$$,
  '42501', null, 'El limitador solo lo ejecuta service_role');

-- 7-8: cada maestro ve solo sus cotizaciones
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}';
select is_empty($$select * from public.cotizaciones$$, 'Otro maestro no ve cotizaciones ajenas');
set local request.jwt.claims = '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}';
select isnt_empty($$select * from public.cotizaciones$$, 'El maestro ve sus cotizaciones');

-- 9: límite anti-extracción (como service_role): 2 por maestro por día
reset role;
select is(
  array[
    public.registrar_solicitud_contacto('whatsapp', '11111111-1111-4111-8111-111111111111', repeat('b', 64), 20, 2),
    public.registrar_solicitud_contacto('whatsapp', '11111111-1111-4111-8111-111111111111', repeat('b', 64), 20, 2),
    public.registrar_solicitud_contacto('whatsapp', '11111111-1111-4111-8111-111111111111', repeat('b', 64), 20, 2)
  ],
  array[true, true, false],
  'La tercera solicitud de la misma IP al mismo maestro se bloquea');

select * from finish();
rollback;
