-- Límite de uso de "Pregúntale a los datos" por usuario.
-- Aditivo: no cambia lectores, las RPC existentes ni los permisos del dashboard.
-- Ejecutar ANTES de desplegar la versión de `ask` que llama a jcv_ask_consumir;
-- sin esta función, `ask` responde 503 (falla cerrado).
begin;

create table if not exists jcv_private.ask_uso (
  id bigint generated always as identity primary key,
  usuario_id uuid not null references auth.users (id) on delete cascade,
  creado timestamptz not null default now()
);
create index if not exists ask_uso_usuario_creado
  on jcv_private.ask_uso (usuario_id, creado desc);
alter table jcv_private.ask_uso enable row level security;
revoke all on table jcv_private.ask_uso from public, anon, authenticated;

-- Devuelve true y registra el uso si la persona no ha llegado al límite.
-- Ajustar los límites aquí; el baseline de evaluación (279 intentos) necesita
-- subir por_dia temporalmente o repartirse en varios días.
create or replace function public.jcv_ask_consumir()
returns boolean
language plpgsql volatile security definer
set search_path = ''
as $$
declare
  usuario uuid := auth.uid();
  por_minuto constant integer := 10;
  por_dia constant integer := 100;
begin
  if usuario is null then
    return false;
  end if;
  -- Serializa consultas simultáneas de la misma persona para que no se salten el conteo.
  perform pg_advisory_xact_lock(hashtextextended('jcv_ask_uso:' || usuario::text, 0));
  delete from jcv_private.ask_uso
    where usuario_id = usuario and creado < now() - interval '1 day';
  if (select count(*) from jcv_private.ask_uso
        where usuario_id = usuario and creado > now() - interval '1 minute') >= por_minuto
     or (select count(*) from jcv_private.ask_uso where usuario_id = usuario) >= por_dia then
    return false;
  end if;
  insert into jcv_private.ask_uso (usuario_id) values (usuario);
  return true;
end;
$$;
revoke all on function public.jcv_ask_consumir() from public, anon;
grant execute on function public.jcv_ask_consumir() to authenticated;
commit;
