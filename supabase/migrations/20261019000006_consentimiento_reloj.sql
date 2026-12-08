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
