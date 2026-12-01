-- Ejecutar en SQL Editor como administrador DESPUÉS de aplicar 015.
-- No expone UUID de lectores. Todos los cambios se revierten al final.
begin;
select
  to_regprocedure('public.jcv_ask_consumir()')::text as firma,
  has_function_privilege('anon', 'public.jcv_ask_consumir()', 'EXECUTE') as anon_debe_ser_false,
  has_function_privilege('authenticated', 'public.jcv_ask_consumir()', 'EXECUTE') as authenticated_debe_ser_true,
  has_table_privilege('authenticated', 'jcv_private.ask_uso', 'SELECT') as tabla_debe_ser_false;

-- Simular a un usuario existente sin mostrar su identidad.
do $$
declare usuario uuid;
begin
  select id into usuario from auth.users limit 1;
  if usuario is null then raise exception 'Se necesita un usuario existente para esta prueba'; end if;
  delete from jcv_private.ask_uso where usuario_id = usuario;
  perform set_config('request.jwt.claim.sub', usuario::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', usuario, 'role', 'authenticated')::text, true);
end $$;
set local role authenticated;
-- Las primeras 10 del minuto pasan; la 11 se rechaza.
select count(*) filter (where permitido) as permitidas_debe_ser_10,
       count(*) filter (where not permitido) as rechazadas_debe_ser_1
from (select public.jcv_ask_consumir() as permitido from generate_series(1, 11)) intentos;
reset role;

do $$
begin
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '{}', true);
end $$;
set local role authenticated;
select public.jcv_ask_consumir() as sin_identidad_debe_ser_false;
reset role;
rollback;
