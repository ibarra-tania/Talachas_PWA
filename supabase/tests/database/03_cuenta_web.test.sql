-- =============================================================================
-- Talachas · pgTAP · Cuenta web (migración 0008)
-- Direcciones con una sola predeterminada, contacto privado y rol de autoservicio.
-- =============================================================================
begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

insert into auth.users (id, aud, role, email, raw_user_meta_data) values
  ('11111111-1111-4111-8111-111111111111', 'authenticated', 'authenticated', 'ana@prueba.mx', '{"rol":"cliente","nombre":"Ana Cliente"}'),
  ('22222222-2222-4222-8222-222222222222', 'authenticated', 'authenticated', 'beto@prueba.mx', '{"rol":"trabajador","nombre":"Beto Maestro"}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);

insert into public.direcciones (etiqueta, calle, numero_exterior, colonia, codigo_postal, municipio)
values ('Casa', 'Av. Universidad', '1200', 'Xoco', '03330', 'Benito Juárez');
-- Pedir "predeterminada" al insertar no sirve: la decide el servidor.
insert into public.direcciones (etiqueta, calle, numero_exterior, colonia, codigo_postal, municipio, predeterminada)
values ('Obra', 'Pitágoras', '45', 'Narvarte', '03020', 'Benito Juárez', true);

select is((select predeterminada from public.direcciones where etiqueta = 'Casa'), true, 'la primera dirección nace predeterminada');
select is((select predeterminada from public.direcciones where etiqueta = 'Obra'), false, 'las siguientes no, aunque se pida');

select lives_ok($$ select public.marcar_direccion_predeterminada((select id from public.direcciones where etiqueta = 'Obra')) $$,
  'marcar_direccion_predeterminada cambia la principal');
select is((select count(*)::int from public.direcciones where predeterminada), 1, 'sigue habiendo una sola predeterminada');

select throws_ok($$ update public.direcciones set predeterminada = true $$, '42501', null,
  'no se edita predeterminada directo (solo con el RPC atómico)');

delete from public.direcciones where etiqueta = 'Obra';
select is((select predeterminada from public.direcciones where etiqueta = 'Casa'), true, 'al borrar la principal, otra toma su lugar');

insert into public.direcciones (etiqueta, calle, numero_exterior, colonia, codigo_postal, municipio)
select 'D' || g, 'Calle', '1', 'Centro', '06000', 'Cuauhtémoc' from generate_series(1, 9) g;
select throws_ok($$ insert into public.direcciones (etiqueta, calle, numero_exterior, colonia, codigo_postal, municipio)
                    values ('Once', 'Calle', '1', 'Centro', '06000', 'Cuauhtémoc') $$,
  'P0001', 'LIMITE_DIRECCIONES', 'tope de 10 direcciones por usuario');

select lives_ok($$ insert into public.contactos_privados (telefono_whatsapp) values ('+525512345678') $$, 'guarda su WhatsApp');
select throws_ok($$ insert into public.contactos_privados (usuario_id, telefono_whatsapp)
                    values ('22222222-2222-4222-8222-222222222222', '+525500000000') $$,
  '42501', null, 'no escribe el contacto de otro usuario');

select is(public.elegir_rol('trabajador'), 'trabajador'::public.rol_usuario, 'cliente → maestro por RPC');
select throws_ok($$ select public.elegir_rol('administrador') $$, '42501', 'ROL_NO_PERMITIDO', 'nadie se asigna administrador');

-- B no ve nada de A
select set_config('request.jwt.claims', '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
select is((select count(*)::int from public.direcciones) + (select count(*)::int from public.contactos_privados), 0,
  'otro usuario no ve direcciones ni teléfono ajenos');

select * from finish();
rollback;
