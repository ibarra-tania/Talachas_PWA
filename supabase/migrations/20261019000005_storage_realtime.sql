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
