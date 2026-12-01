-- Aplicar DESPUÉS de 012_tec_private_structure.sql y 013_ask_reader.sql.
-- Este archivo prepara un BORRADOR: no habilita la recepción de respuestas.
begin;

do $$ begin
  if to_regclass('jcv_private.tec_instruments') is null or
     to_regclass('jcv_private.tec_submissions') is null then
    raise exception 'Primero aplica 012_tec_private_structure.sql';
  end if;
  if to_regprocedure('public.jcv_ask_authorized()') is null then
    raise exception 'Primero aplica 013_ask_reader.sql';
  end if;
end $$;

create unique index if not exists tec_one_submission_per_version
  on jcv_private.tec_submissions(user_id, instrument_id, instrument_version);

with draft as (
  select $tec_draft_json${"instrument_id":"jcv_tec_bienestar_breve","version":"1.0","status":"draft","introduction":"Encuesta breve de bienestar de la comunidad Tec (18 a 29 años). Toma aproximadamente 5 minutos. Los resultados se compararán de manera descriptiva con los agregados AMG 2026; la participación voluntaria no representa a toda la población del AMG.","eligibility":{"min_age":18,"max_age":29,"email_domains":["tec.mx"]},"consent_version":"BORRADOR-1","consent_text":"BORRADOR PARA REVISIÓN: Te invitamos a responder 14 preguntas sobre bienestar, educación, salud, seguridad, tiempo libre, hogar, comunidad y transporte. Participar es voluntario; puedes cerrar la encuesta antes de enviarla sin guardar respuestas. Para enviar se requiere una cuenta institucional verificada y tener entre 18 y 29 años. Se guardarán tus respuestas vinculadas técnicamente a tu cuenta en una base privada para impedir duplicados y gestionar tu retiro. Solo el equipo autorizado podrá acceder a respuestas individuales; los resultados de grupos con menos de 30 participantes no se publicarán. El informe comparará descriptivamente Tec con AMG, sin afirmar representatividad. Responsable: [RESPONSABLE]. Contacto para dudas/retiro: [CONTACTO]. Plazo de conservación y procedimiento de eliminación: [PLAZO Y PROCEDIMIENTO].","privacy_notice":"BORRADOR: Se tratarán el correo institucional verificado (mediante Auth), edad, identidad de género opcional y las respuestas de la encuesta para verificar elegibilidad, impedir duplicados y producir agregados estadísticos. No se recopilará ubicación precisa ni texto libre. Acceso restringido al equipo autorizado; no se publicarán respuestas individuales. Responsable y derechos de acceso, retiro y eliminación: [RESPONSABLE Y CONTACTO]. Plazo de conservación: [PLAZO].","questions":[{"id":"Q_72","dimension":"perfil","title":"¿Cuántos años cumplidos tienes?","source_text":"¿Cuántos años cumplidos tienes?","type":"integer","required":true,"options":[],"wording":"abbreviated"},{"id":"Q_71","dimension":"perfil","title":"¿Cómo describes tu identidad de género?","source_text":"¿Cómo describes tu identidad de género?","type":"single","required":false,"options":[{"code":1,"label":"Hombre"},{"code":2,"label":"Mujer"},{"code":3,"label":"Otra identidad"},{"code":4,"label":"Prefiero no responder"}],"wording":"adapted"},{"id":"Q_6","dimension":"bienestar_subjetivo","title":"En general, ¿qué tan satisfecha(o) estás con tu vida?","source_text":"En una escala del 1 al 5, donde 1 significa \"nada satisfecha(o)\" y 5 significa \"muy satisfecha(o)\", en general, ¿qué tan satisfecha(o) estás con tu vida?","type":"single","required":true,"options":[{"code":1,"label":"Nada satisfecha(o)"},{"code":2,"label":"Poco satisfecha(o)"},{"code":3,"label":"Ni satisfecha(o), ni insatisfecha(o)"},{"code":4,"label":"Algo satisfecha(o)"},{"code":5,"label":"Muy satisfecha(o)"},{"code":6,"label":"Prefiero no responder"}],"wording":"abbreviated"},{"id":"Q_8","dimension":"bienestar_subjetivo","title":"En general, ¿qué tan feliz eres?","source_text":"En una escala del 1 al 5, donde 1 significa \"nada feliz\" y 5 significa \"muy feliz\", en general, ¿qué tan feliz eres?","type":"single","required":true,"options":[{"code":1,"label":"Nada feliz"},{"code":2,"label":"Poco feliz"},{"code":3,"label":"Ni feliz, ni infeliz"},{"code":4,"label":"Algo feliz"},{"code":5,"label":"Muy feliz"},{"code":6,"label":"Prefiero no responder"}],"wording":"abbreviated"},{"id":"Q_17","dimension":"educacion_trabajo","title":"Para ti, ¿qué importancia tiene hoy la educación superior?","source_text":"Para ti, ¿qué importancia tiene hoy la educación superior?","type":"single","required":true,"options":[{"code":1,"label":"Ninguna importancia"},{"code":2,"label":"Poca importancia"},{"code":3,"label":"Algo de importancia"},{"code":4,"label":"Mucha importancia"},{"code":5,"label":"Total importancia"},{"code":6,"label":"Prefiero no responder"}],"wording":"abbreviated"},{"id":"T_Q_13_2","dimension":"educacion_trabajo","title":"¿Trabajas de tiempo completo de manera regular?","source_text":"De las siguientes actividades, ¿me podrías decir cuáles de ellas realizas diariamente o de manera regular? Trabajas de tiempo completo","type":"single","required":true,"options":[{"code":1,"label":"Sí"},{"code":2,"label":"No"}],"wording":"adapted"},{"id":"Q_36","dimension":"salud","title":"En general, ¿qué tan satisfecha(o) te sientes con tu salud?","source_text":"Ahora te voy a preguntar sobre tu salud. Por favor dime, en una escala del 1 al 5, donde 1 significa \"nada satisfecha(o)\" y 5 significa \"muy satisfecha(o)\", en general, ¿qué tan satisfecha(o) te sientes con tu salud?","type":"single","required":true,"options":[{"code":1,"label":"Nada satisfecha(o)"},{"code":2,"label":"Poco satisfecha(o)"},{"code":3,"label":"Ni satisfecha(o), ni insatisfecha(o)"},{"code":4,"label":"Algo satisfecha(o)"},{"code":5,"label":"Muy satisfecha(o)"},{"code":6,"label":"Prefiero no responder"}],"wording":"abbreviated"},{"id":"Q_41","dimension":"salud","title":"Considerando tu bienestar emocional, ¿cómo calificarías tu salud mental?","source_text":"La salud mental se refiere a tu bienestar emocional. Por ejemplo, incluye tu estado de ánimo en el día a día, si te sientes tranquila(o) y contenta(o), o si por el contrario experimentas constantemente ansiedad, tristeza, angustia, estrés.  Considerando es","type":"single","required":true,"options":[{"code":1,"label":"Muy mala"},{"code":2,"label":"Mala"},{"code":3,"label":"Ni buena, ni mala"},{"code":4,"label":"Buena"},{"code":5,"label":"Muy buena"},{"code":6,"label":"Prefiero no responder"}],"wording":"adapted"},{"id":"Q_45","dimension":"seguridad","title":"¿Tú y tu familia se sienten amenazados por los problemas de criminalidad y violencia en tu colonia?","source_text":"¿Tú y tu familia se sienten amenazados por los problemas de criminalidad y violencia en tu colonia?","type":"single","required":true,"options":[{"code":1,"label":"Sí"},{"code":2,"label":"No"},{"code":3,"label":"Prefiero no responder"}],"wording":"abbreviated"},{"id":"Q_20","dimension":"tiempo_libre","title":"En general, ¿qué tan satisfecha(o) estás con el uso del tiempo libre que tienes?","source_text":"En una escala del 1 al 5, donde 1 significa \"nada satisfecha(o)\" y 5 significa \"muy satisfecha(o)\", en general, ¿qué tan satisfecha(o) estás con el uso del tiempo libre que tienes?","type":"single","required":true,"options":[{"code":1,"label":"Nada satisfecha(o)"},{"code":2,"label":"Poco satisfecha(o)"},{"code":3,"label":"Ni satisfecha(o), ni insatisfecha(o)"},{"code":4,"label":"Algo satisfecha(o)"},{"code":5,"label":"Muy satisfecha(o)"},{"code":6,"label":"Prefiero no responder"}],"wording":"abbreviated"},{"id":"T_Q_23_4","dimension":"tiempo_libre","title":"En los últimos tres meses, ¿con qué frecuencia practicaste una actividad artística?","source_text":"Ahora te voy a leer una lista de actividades. Por favor dime con qué frecuencia las realizaste en los últimos tres meses Practicar una actividad artística","type":"single","required":true,"options":[{"code":1,"label":"Nunca"},{"code":2,"label":"Casi nunca"},{"code":3,"label":"A veces"},{"code":4,"label":"Con cierta frecuencia"},{"code":5,"label":"Con mucha frecuencia"}],"wording":"adapted"},{"id":"Q_31","dimension":"hogar_familia","title":"¿Cómo te sientes con tu vida familiar?","source_text":"En una escala del 1 al 5, donde 1 significa \"nada satisfecha(o)\" y 5 significa \"muy satisfecha(o)\", ¿cómo te sientes con tu vida familiar?","type":"single","required":true,"options":[{"code":1,"label":"Nada satisfecha(o)"},{"code":2,"label":"Poco satisfecha(o)"},{"code":3,"label":"Ni satisfecha(o), ni insatisfecha(o)"},{"code":4,"label":"Algo satisfecha(o)"},{"code":5,"label":"Muy satisfecha(o)"},{"code":6,"label":"Prefiero no responder"}],"wording":"abbreviated"},{"id":"T_Q_58_1","dimension":"comunidad","title":"¿Qué tan de acuerdo estás con «Me encuentro satisfecha(o) con el barrio en el que vivo»?","source_text":"¿Qué tan de acuerdo estás con las siguientes afirmaciones? Me encuentro satisfecha(o) con el barrio en el que vivo","type":"single","required":true,"options":[{"code":1,"label":"Muy en desacuerdo"},{"code":2,"label":"En desacuerdo"},{"code":3,"label":"Ni de acuerdo, ni en desacuerdo"},{"code":4,"label":"De acuerdo"},{"code":5,"label":"Muy de acuerdo"},{"code":6,"label":"Prefiero no responder"}],"wording":"adapted"},{"id":"Q_69","dimension":"transporte","title":"¿Qué medio de transporte usas principalmente para desplazarte a tu trabajo, escuela o actividades diarias?","source_text":"¿Qué medio de transporte usas principalmente para desplazarte a tu trabajo, oficina, escuela o actividades diarias?","type":"single","required":true,"options":[{"code":1,"label":"Camión/Macrobús"},{"code":2,"label":"Taxi/Uber"},{"code":3,"label":"Vehículo particular"},{"code":4,"label":"Motocicleta"},{"code":5,"label":"Bicicleta"},{"code":6,"label":"Tren ligero"},{"code":7,"label":"Caminando"},{"code":8,"label":"Mototaxi"},{"code":9,"label":"Patín o Scooter"},{"code":10,"label":"Otro medio"},{"code":11,"label":"No me desplazo"},{"code":12,"label":"Prefiero no responder"}],"wording":"adapted"}]}$tec_draft_json$::jsonb as document
)
insert into jcv_private.tec_instruments (
  instrument_id, version, status, introduction, eligibility, questionnaire,
  consent_version, consent_text, privacy_notice
)
select document->>'instrument_id', document->>'version', 'draft',
  document->>'introduction', document->'eligibility', document->'questions',
  document->>'consent_version', document->>'consent_text', document->>'privacy_notice'
from draft
on conflict (instrument_id, version) do update set
  introduction = excluded.introduction,
  eligibility = excluded.eligibility,
  questionnaire = excluded.questionnaire,
  consent_version = excluded.consent_version,
  consent_text = excluded.consent_text,
  privacy_notice = excluded.privacy_notice
where jcv_private.tec_instruments.status = 'draft';

create or replace function public.jcv_tec_active_instrument()
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select pg_catalog.jsonb_build_object(
    'instrument_id', i.instrument_id,
    'version', i.version,
    'introduction', i.introduction,
    'consent_version', i.consent_version,
    'consent_text', i.consent_text,
    'privacy_notice', i.privacy_notice,
    'questions', i.questionnaire
  )
  from jcv_private.tec_instruments i
  where auth.uid() is not null
    and i.instrument_id = 'jcv_tec_bienestar_breve'
    and i.status = 'approved'
    and i.consent_version !~* 'borrador|draft'
    and pg_catalog.strpos(i.consent_text, '[') = 0
    and pg_catalog.strpos(i.privacy_notice, '[') = 0
  order by i.approved_at desc
  limit 1;
$$;

create or replace function public.jcv_tec_my_receipt()
returns text
language sql stable security definer set search_path = ''
as $$
  select s.id::text
  from jcv_private.tec_submissions s
  join jcv_private.tec_instruments i
    on i.instrument_id = s.instrument_id
    and i.version = s.instrument_version
  where s.user_id = auth.uid()
    and s.instrument_id = 'jcv_tec_bienestar_breve'
    and i.status = 'approved'
  order by s.received_at desc limit 1;
$$;

create or replace function public.jcv_tec_submit(
  p_request_id uuid,
  p_instrument_id text,
  p_instrument_version text,
  p_consent_version text,
  p_consent_accepted boolean,
  p_answers jsonb
)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_email_domain text;
  v_instrument jcv_private.tec_instruments%rowtype;
  v_question jsonb;
  v_id text;
  v_age integer;
  v_key text;
begin
  if v_user is null then
    raise exception 'Sesión requerida' using errcode = '42501';
  end if;
  select pg_catalog.lower(pg_catalog.split_part(u.email, '@', 2))
    into v_email_domain
  from auth.users u
  where u.id = v_user and u.email_confirmed_at is not null;
  if v_email_domain is null then
    raise exception 'Correo institucional no verificado' using errcode = '42501';
  end if;
  select * into v_instrument from jcv_private.tec_instruments
  where instrument_id = p_instrument_id
    and version = p_instrument_version
    and status = 'approved'
    and consent_version !~* 'borrador|draft'
    and pg_catalog.strpos(consent_text, '[') = 0
    and pg_catalog.strpos(privacy_notice, '[') = 0;
  if not found then
    raise exception 'Instrumento aún no aprobado' using errcode = '22023';
  end if;
  if not exists (
    select 1 from pg_catalog.jsonb_array_elements_text(
      v_instrument.eligibility->'email_domains') as domain(value)
    where domain.value = v_email_domain
      or pg_catalog.right(v_email_domain, pg_catalog.length(domain.value) + 1)
        = '.' || domain.value
  ) then
    raise exception 'Correo no elegible' using errcode = '42501';
  end if;
  if p_consent_accepted is distinct from true
     or p_consent_version is distinct from v_instrument.consent_version then
    raise exception 'Consentimiento vigente requerido' using errcode = '22023';
  end if;
  if p_request_id is null or pg_catalog.jsonb_typeof(p_answers) <> 'object'
     or pg_catalog.length(p_answers::text) > 2000 then
    raise exception 'Respuestas inválidas' using errcode = '22023';
  end if;
  for v_key in select pg_catalog.jsonb_object_keys(p_answers) loop
    if not exists (
      select 1 from pg_catalog.jsonb_array_elements(v_instrument.questionnaire) q
      where q->>'id' = v_key
    ) then
      raise exception 'Pregunta desconocida' using errcode = '22023';
    end if;
  end loop;
  for v_question in select value from pg_catalog.jsonb_array_elements(
    v_instrument.questionnaire) as q(value)
  loop
    v_key := v_question->>'id';
    if (v_question->>'required')::boolean and not p_answers ? v_key then
      raise exception 'Falta una respuesta' using errcode = '22023';
    end if;
    if p_answers ? v_key then
      if pg_catalog.jsonb_typeof(p_answers->v_key) <> 'number'
         or (p_answers->>v_key) !~ '^[0-9]+$' then
        raise exception 'Código de respuesta inválido' using errcode = '22023';
      end if;
      if v_question->>'type' = 'integer' then
        if v_key <> 'Q_72' or (p_answers->>v_key)::integer not between 18 and 29 then
          raise exception 'Edad no elegible' using errcode = '22023';
        end if;
        v_age := (p_answers->>v_key)::integer;
      elsif not exists (
        select 1 from pg_catalog.jsonb_array_elements(v_question->'options') o
        where (o->>'code')::integer = (p_answers->>v_key)::integer
      ) then
        raise exception 'Opción no permitida' using errcode = '22023';
      end if;
    end if;
  end loop;
  if v_age is null then
    raise exception 'Edad requerida' using errcode = '22023';
  end if;
  -- Un mismo request_id puede reintentarse, pero nunca cambiar su contenido.
  select s.id::text into v_id from jcv_private.tec_submissions s
  where s.user_id = v_user and s.request_id = p_request_id;
  if found then
    if not exists (
      select 1 from jcv_private.tec_submissions s
      where s.user_id = v_user and s.request_id = p_request_id
        and s.instrument_id = p_instrument_id
        and s.instrument_version = p_instrument_version
        and s.consent_version = p_consent_version
        and s.answers = p_answers
    ) then
      raise exception 'Reintento con contenido diferente' using errcode = '23505';
    end if;
    return pg_catalog.jsonb_build_object('receipt', v_id);
  end if;
  insert into jcv_private.tec_submissions (
    user_id, request_id, instrument_id, instrument_version,
    consent_version, consent_accepted_at, answers
  ) values (
    v_user, p_request_id, p_instrument_id, p_instrument_version,
    p_consent_version, pg_catalog.now(), p_answers
  ) returning id::text into v_id;
  return pg_catalog.jsonb_build_object('receipt', v_id);
end;
$$;

create or replace function public.jcv_tec_dimension(
  p_dimension text, p_grupo_edad smallint default null
)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_instrument jcv_private.tec_instruments%rowtype;
  v_question jsonb;
  v_option jsonb;
  v_questions jsonb := '[]'::jsonb;
  v_categories jsonb;
  v_sample integer;
  v_valid integer;
  v_count integer;
  v_state text;
  v_id text;
begin
  if auth.uid() is null or not public.jcv_ask_authorized() then
    raise exception 'Lector autorizado requerido' using errcode = '42501';
  end if;
  if p_dimension not in ('bienestar_subjetivo','educacion_trabajo','salud',
    'seguridad','tiempo_libre','hogar_familia','comunidad','transporte')
    or (p_grupo_edad is not null and p_grupo_edad not in (1,2,3)) then
    raise exception 'Selección inválida' using errcode = '22023';
  end if;
  select * into v_instrument from jcv_private.tec_instruments
  where instrument_id = 'jcv_tec_bienestar_breve' and status = 'approved'
    and consent_version !~* 'borrador|draft'
    and pg_catalog.strpos(consent_text, '[') = 0
    and pg_catalog.strpos(privacy_notice, '[') = 0
  order by approved_at desc limit 1;
  if not found then
    return pg_catalog.jsonb_build_object('id',p_dimension,'nombre',p_dimension,
      'fuente','TEC','preguntas','[]'::jsonb);
  end if;
  select count(*)::integer into v_sample
  from jcv_private.tec_submissions s
  where s.instrument_id = v_instrument.instrument_id
    and s.instrument_version = v_instrument.version
    and (p_grupo_edad is null or
      (p_grupo_edad = 1 and (s.answers->>'Q_72')::integer between 18 and 19) or
      (p_grupo_edad = 2 and (s.answers->>'Q_72')::integer between 20 and 24) or
      (p_grupo_edad = 3 and (s.answers->>'Q_72')::integer between 25 and 29));
  for v_question in select value from pg_catalog.jsonb_array_elements(
    v_instrument.questionnaire) as q(value)
    where q.value->>'dimension' = p_dimension
  loop
    v_id := v_question->>'id';
    select count(*)::integer into v_valid from jcv_private.tec_submissions s
    where s.instrument_id = v_instrument.instrument_id
      and s.instrument_version = v_instrument.version
      and s.answers ? v_id
      and (p_grupo_edad is null or
        (p_grupo_edad = 1 and (s.answers->>'Q_72')::integer between 18 and 19) or
        (p_grupo_edad = 2 and (s.answers->>'Q_72')::integer between 20 and 24) or
        (p_grupo_edad = 3 and (s.answers->>'Q_72')::integer between 25 and 29));
    v_state := case when v_sample = 0 then 'sin_datos'
      when v_valid < 30 then 'muestra_insuficiente' else 'ok' end;
    v_categories := '[]'::jsonb;
    for v_option in select value from pg_catalog.jsonb_array_elements(
      v_question->'options') as o(value)
    loop
      select count(*)::integer into v_count from jcv_private.tec_submissions s
      where s.instrument_id = v_instrument.instrument_id
        and s.instrument_version = v_instrument.version
        and (s.answers->>v_id)::integer = (v_option->>'code')::integer
        and (p_grupo_edad is null or
          (p_grupo_edad = 1 and (s.answers->>'Q_72')::integer between 18 and 19) or
          (p_grupo_edad = 2 and (s.answers->>'Q_72')::integer between 20 and 24) or
          (p_grupo_edad = 3 and (s.answers->>'Q_72')::integer between 25 and 29));
      v_categories := v_categories || pg_catalog.jsonb_build_array(
        pg_catalog.jsonb_build_object('codigo',(v_option->>'code')::integer,
          'etiqueta',v_option->>'label',
          'es_ausencia',v_option->>'label' = 'Prefiero no responder',
          'porcentaje',case when v_state = 'ok'
            then pg_catalog.round(100.0 * v_count / v_valid, 2) else null end));
    end loop;
    v_questions := v_questions || pg_catalog.jsonb_build_array(
      pg_catalog.jsonb_build_object(
        'variable',v_id,'titulo',v_question->>'title',
        'texto_original',v_question->>'source_text','estado',v_state,
        'n_muestra',v_sample,'n_validas',v_valid,'minimo_validas',30,
        'fuente','TEC','ponderado',false,
        'version_metodologia',v_instrument.version,
        'denominador','Participantes Tec de esta versión con respuesta a la pregunta; incluye no respuesta explícita.',
        'categorias',v_categories));
  end loop;
  return pg_catalog.jsonb_build_object('id',p_dimension,'nombre',p_dimension,
    'fuente','TEC','preguntas',v_questions);
end;
$$;

create or replace function public.jcv_tec_resumen(p_grupo_edad smallint default null)
returns table(indicador text, variable text, etiqueta_positiva text,
  porcentaje numeric, n_muestra integer, n_validas integer,
  porcentaje_sin_respuesta numeric, estado text, ponderado boolean, fuente text)
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_inst jcv_private.tec_instruments%rowtype;
  v_code text;
  v_title text;
  v_indicator text;
  v_sample integer;
  v_valid integer;
  v_positive integer;
  v_no_answer integer;
begin
  if auth.uid() is null or not public.jcv_ask_authorized() then
    raise exception 'Lector autorizado requerido' using errcode = '42501';
  end if;
  if p_grupo_edad is not null and p_grupo_edad not in (1,2,3) then
    raise exception 'Grupo inválido' using errcode = '22023';
  end if;
  select * into v_inst from jcv_private.tec_instruments
  where instrument_id='jcv_tec_bienestar_breve' and status='approved'
    and consent_version !~* 'borrador|draft'
    and pg_catalog.strpos(consent_text, '[') = 0
    and pg_catalog.strpos(privacy_notice, '[') = 0
  order by approved_at desc limit 1;
  for v_indicator,v_code,v_title in
    select * from (values
    ('satisfaccion_vida','Q_6','Algo o muy satisfecha(o)'),
    ('felicidad','Q_8','Algo o muy feliz'),
    ('salud_mental','Q_41','Buena o muy buena')
    ) as indicators(indicator_id, question_code, positive_label)
  loop
    if v_inst.instrument_id is null then
      return query select v_indicator, v_code, v_title, null::numeric,
        0, 0, null::numeric, 'sin_datos'::text, false, 'TEC'::text;
    else
      select count(*)::integer,
        count(*) filter (where s.answers ? v_code)::integer,
        count(*) filter (where s.answers->>v_code in ('4','5'))::integer,
        count(*) filter (where s.answers->>v_code = '6')::integer
      into v_sample,v_valid,v_positive,v_no_answer
      from jcv_private.tec_submissions s
      where s.instrument_id=v_inst.instrument_id
        and s.instrument_version=v_inst.version
        and (p_grupo_edad is null or
          (p_grupo_edad=1 and (s.answers->>'Q_72')::integer between 18 and 19) or
          (p_grupo_edad=2 and (s.answers->>'Q_72')::integer between 20 and 24) or
          (p_grupo_edad=3 and (s.answers->>'Q_72')::integer between 25 and 29));
      return query select v_indicator,v_code,v_title,
        case when v_valid >= 30 then pg_catalog.round(100.0*v_positive/v_valid,2)
          else null::numeric end,
        v_sample,v_valid,
        case when v_valid >= 30 then pg_catalog.round(100.0*v_no_answer/v_valid,2)
          else null::numeric end,
        case when v_sample=0 then 'sin_datos'
          when v_valid<30 then 'muestra_insuficiente' else 'ok' end,
        false,'TEC'::text;
    end if;
  end loop;
end;
$$;

revoke all on function public.jcv_tec_active_instrument() from public, anon;
revoke all on function public.jcv_tec_my_receipt() from public, anon;
revoke all on function public.jcv_tec_submit(uuid,text,text,text,boolean,jsonb) from public, anon;
revoke all on function public.jcv_tec_dimension(text,smallint) from public, anon;
revoke all on function public.jcv_tec_resumen(smallint) from public, anon;
grant execute on function public.jcv_tec_active_instrument() to authenticated;
grant execute on function public.jcv_tec_my_receipt() to authenticated;
grant execute on function public.jcv_tec_submit(uuid,text,text,text,boolean,jsonb) to authenticated;
grant execute on function public.jcv_tec_dimension(text,smallint) to authenticated;
grant execute on function public.jcv_tec_resumen(smallint) to authenticated;

commit;
