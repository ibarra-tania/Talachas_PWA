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
