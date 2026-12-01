-- Lectura sin modificaciones. Aplicar 012, 013 y 015 antes de ejecutar.
select instrument_id, version, status,
  jsonb_array_length(questionnaire) as numero_preguntas,
  consent_version
from jcv_private.tec_instruments
where instrument_id = 'jcv_tec_bienestar_breve';

select
  has_table_privilege('anon','jcv_private.tec_submissions','select') as anon_no_lee,
  has_table_privilege('authenticated','jcv_private.tec_submissions','insert') as app_no_inserta_directo,
  has_function_privilege('authenticated',
    'public.jcv_tec_submit(uuid,text,text,text,boolean,jsonb)','execute') as app_usa_rpc,
  has_function_privilege('anon',
    'public.jcv_tec_submit(uuid,text,text,text,boolean,jsonb)','execute') as anon_no_usa_rpc;
-- Valores esperados: false, false, true, false.
