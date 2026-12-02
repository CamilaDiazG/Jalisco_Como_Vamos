-- Abre la consulta de agregados estadísticos (AMG y Tec, con supresión n >= 30)
-- a cualquier persona (roles anon y authenticated), sin requerir inicio de sesión.
-- Mantiene cerradas todas las tablas privadas (jcv_private.*) y mantiene el envío
-- de la encuesta Tec (jcv_tec_submit) restringido a cuentas institucionales @tec.mx
-- con correo verificado, edad 18-29 y un envío por cuenta/versión.
begin;

create or replace function public.jcv_catalogos()
returns jsonb
language plpgsql
stable security definer
set search_path = ''
as $$
begin
  return jsonb_build_object(
    'municipios', (select jsonb_agg(jsonb_build_object(
      'codigo', m.codigo, 'nombre', m.nombre) order by m.codigo)
      from jcv_private.municipios m),
    'grupos_edad', (select jsonb_agg(jsonb_build_object(
      'codigo', g.codigo, 'nombre', g.nombre, 'edad_min', g.edad_min, 'edad_max', g.edad_max)
      order by g.codigo) from jcv_private.grupos_edad g),
    'indicadores', jsonb_build_array('satisfaccion_vida', 'felicidad', 'salud_mental'),
    'fuentes', jsonb_build_array('AMG', 'TEC'),
    'fuentes_con_datos', (select coalesce(jsonb_agg(t.fuente order by t.fuente), '[]'::jsonb)
      from (select distinct r.fuente from jcv_private.respuestas_bienestar r) t),
    'minimo_respuestas_validas', 30
  );
end;
$$;

create or replace function public.jcv_resumen_bienestar(
  p_fuente text default 'AMG'::text,
  p_municipio integer default null::integer,
  p_grupo_edad integer default null::integer
)
returns table(
  indicador text,
  variable text,
  etiqueta_positiva text,
  porcentaje numeric,
  n_muestra integer,
  n_validas integer,
  porcentaje_sin_respuesta numeric,
  estado text,
  ponderado boolean,
  fuente text
)
language plpgsql
stable security definer
set search_path = ''
as $$
begin
  if p_fuente is null or p_fuente not in ('AMG', 'TEC') then
    raise exception 'Fuente inválida: usa AMG o TEC.' using errcode = '22023';
  end if;
  if p_municipio is not null and p_municipio not between 1 and 6 then
    raise exception 'Municipio inválido: usa 1 a 6 o null para todos.' using errcode = '22023';
  end if;
  if p_grupo_edad is not null and p_grupo_edad not between 1 and 3 then
    raise exception 'Grupo de edad inválido: usa 1 a 3 o null para todos.' using errcode = '22023';
  end if;
  return query
  with base as (
    select r.* from jcv_private.respuestas_bienestar r
    where r.fuente = p_fuente
      and (p_municipio is null or r.municipio = p_municipio)
      and (p_grupo_edad is null or r.grupo_edad = p_grupo_edad)
  ), calculos as (
    select m.orden, m.indicador, m.variable, m.etiqueta,
      count(b.registro)::integer as n,
      count(b.registro) filter (where v.respuesta between 1 and 5)::integer as n_validas,
      coalesce(sum(b.peso), 0) as peso_total,
      coalesce(sum(b.peso) filter (where v.respuesta in (4, 5)), 0) as peso_positivo,
      coalesce(sum(b.peso) filter (where v.respuesta is null or v.respuesta = 6), 0) as peso_sin_respuesta
    from (values
      (1, 'satisfaccion_vida', 'Q_6', 'Algo o muy satisfecha/o'),
      (2, 'felicidad', 'Q_8', 'Algo o muy feliz'),
      (3, 'salud_mental', 'Q_41', 'Buena o muy buena')
    ) as m(orden, indicador, variable, etiqueta)
    left join base b on true
    cross join lateral (values (case m.variable
      when 'Q_6' then b.satisfaccion_vida
      when 'Q_8' then b.felicidad
      when 'Q_41' then b.salud_mental end)) as v(respuesta)
    group by m.orden, m.indicador, m.variable, m.etiqueta
  )
  select c.indicador, c.variable, c.etiqueta,
    case when c.n_validas >= 30 then round(100 * c.peso_positivo / nullif(c.peso_total, 0), 2) end,
    c.n, c.n_validas,
    case when c.n_validas >= 30 then round(100 * c.peso_sin_respuesta / nullif(c.peso_total, 0), 2) end,
    case when c.n = 0 then 'sin_datos'
      when c.n_validas < 30 then 'muestra_insuficiente' else 'ok' end,
    p_fuente = 'AMG', p_fuente
  from calculos c order by c.orden;
end;
$$;

create or replace function public.jcv_dimensiones()
returns jsonb
language plpgsql
stable security definer
set search_path = ''
as $$
begin
  return (select jsonb_agg(jsonb_build_object(
    'id', d.id, 'nombre', d.nombre, 'descripcion', d.descripcion, 'estado', d.estado) order by d.orden)
    from jcv_private.dimensiones d);
end;
$$;

create or replace function public.jcv_distribucion(
  p_pregunta text,
  p_fuente text default 'AMG'::text,
  p_municipio integer default null::integer,
  p_grupo_edad integer default null::integer
)
returns jsonb
language plpgsql
stable security definer
set search_path = ''
as $$
declare
  v_pregunta jcv_private.preguntas_dimension%rowtype;
  v_n integer; v_validas integer; v_peso numeric; v_estado text; v_categorias jsonb;
begin
  if p_fuente is null or p_fuente not in ('AMG', 'TEC')
    or (p_municipio is not null and not exists (
      select 1 from jcv_private.municipios where codigo = p_municipio))
    or (p_grupo_edad is not null and not exists (
      select 1 from jcv_private.grupos_edad where codigo = p_grupo_edad)) then
    raise exception 'Fuente o filtros inválidos.' using errcode = '22023';
  end if;
  select * into v_pregunta from jcv_private.preguntas_dimension where variable = p_pregunta;
  if not found then
    raise exception 'Pregunta no disponible.' using errcode = '22023';
  end if;

  select count(*)::integer, count(*) filter (where not o.es_ausencia)::integer,
    coalesce(sum(r.peso), 0)
  into v_n, v_validas, v_peso
  from jcv_private.valores_dimension v
  join jcv_private.respuestas_bienestar r using (fuente, registro)
  join jcv_private.opciones_dimension o on o.variable = v.variable and o.codigo = coalesce(v.valor, 0)
  where v.variable = p_pregunta and r.fuente = p_fuente
    and (p_municipio is null or r.municipio = p_municipio)
    and (p_grupo_edad is null or r.grupo_edad = p_grupo_edad);

  v_estado := case when v_n = 0 then 'sin_datos'
    when v_validas < v_pregunta.minimo_validas then 'muestra_insuficiente' else 'ok' end;

  with base as (
    select coalesce(v.valor, 0) as codigo, sum(r.peso) as peso
    from jcv_private.valores_dimension v
    join jcv_private.respuestas_bienestar r using (fuente, registro)
    where v.variable = p_pregunta and r.fuente = p_fuente
      and (p_municipio is null or r.municipio = p_municipio)
      and (p_grupo_edad is null or r.grupo_edad = p_grupo_edad)
    group by coalesce(v.valor, 0)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'codigo', o.codigo, 'etiqueta', o.etiqueta, 'es_ausencia', o.es_ausencia,
      'porcentaje', case when v_estado = 'ok' then round(100 * coalesce(b.peso, 0) / nullif(v_peso, 0), 2) end
    ) order by o.codigo), '[]'::jsonb)
  into v_categorias from jcv_private.opciones_dimension o
  left join base b on b.codigo = o.codigo
  where o.variable = p_pregunta and (o.codigo <> 0 or coalesce(b.peso, 0) > 0);

  return jsonb_build_object(
    'variable', v_pregunta.variable, 'titulo', v_pregunta.titulo,
    'texto_original', v_pregunta.texto_original, 'estado', v_estado,
    'n_muestra', v_n, 'n_validas', v_validas, 'fuente', p_fuente, 'ponderado', p_fuente = 'AMG',
    'minimo_validas', v_pregunta.minimo_validas,
    'version_metodologia', v_pregunta.version_metodologia,
    'denominador', 'Todas las personas seleccionadas, incluyendo no respuesta.',
    'categorias', v_categorias);
end;
$$;

create or replace function public.jcv_dimension(
  p_dimension text default 'salud'::text,
  p_fuente text default 'AMG'::text,
  p_municipio integer default null::integer,
  p_grupo_edad integer default null::integer
)
returns jsonb
language plpgsql
stable security definer
set search_path = ''
as $$
declare v_preguntas jsonb; v_nombre text;
begin
  select nombre into v_nombre from jcv_private.dimensiones where id = p_dimension;
  if not found then
    raise exception 'Dimensión desconocida.' using errcode = '22023';
  end if;
  if p_dimension not in ('salud', 'educacion_trabajo', 'seguridad', 'tiempo_libre', 'hogar_familia', 'comunidad', 'transporte') then
    raise exception 'Esta dimensión usa otro endpoint o está pendiente.' using errcode = '22023';
  end if;
  select jsonb_agg(public.jcv_distribucion(p.variable, p_fuente, p_municipio, p_grupo_edad) order by p.orden)
  into v_preguntas from jcv_private.preguntas_dimension p where p.dimension = p_dimension;
  return jsonb_build_object('id', p_dimension, 'nombre', v_nombre, 'fuente', p_fuente,
    'preguntas', coalesce(v_preguntas, '[]'::jsonb));
end;
$$;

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
  where i.instrument_id = 'jcv_tec_bienestar_breve'
    and i.status = 'approved'
    and i.consent_version !~* 'borrador|draft'
    and pg_catalog.strpos(i.consent_text, '[') = 0
    and pg_catalog.strpos(i.privacy_notice, '[') = 0
  order by i.approved_at desc
  limit 1;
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

-- Cualquier persona con sesión iniciada puede consultar "Pregúntale a los datos"
-- (los agregados AMG ya son públicos; la sesión y jcv_ask_consumir protegen la cuota de IA).
create or replace function public.jcv_ask_authorized()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

revoke all on function public.jcv_catalogos() from public;
revoke all on function public.jcv_resumen_bienestar(text,integer,integer) from public;
revoke all on function public.jcv_dimensiones() from public;
revoke all on function public.jcv_distribucion(text,text,integer,integer) from public;
revoke all on function public.jcv_dimension(text,text,integer,integer) from public;
revoke all on function public.jcv_tec_active_instrument() from public;
revoke all on function public.jcv_tec_dimension(text,smallint) from public;
revoke all on function public.jcv_tec_resumen(smallint) from public;

grant execute on function public.jcv_catalogos() to anon, authenticated;
grant execute on function public.jcv_resumen_bienestar(text,integer,integer) to anon, authenticated;
grant execute on function public.jcv_dimensiones() to anon, authenticated;
grant execute on function public.jcv_distribucion(text,text,integer,integer) to anon, authenticated;
grant execute on function public.jcv_dimension(text,text,integer,integer) to anon, authenticated;
grant execute on function public.jcv_tec_active_instrument() to anon, authenticated;
grant execute on function public.jcv_tec_dimension(text,smallint) to anon, authenticated;
grant execute on function public.jcv_tec_resumen(smallint) to anon, authenticated;

-- El envío de la encuesta Tec, su recibo y el asistente IA siguen exigiendo sesión.
revoke all on function public.jcv_tec_my_receipt() from public, anon;
revoke all on function public.jcv_tec_submit(uuid,text,text,text,boolean,jsonb) from public, anon;
revoke all on function public.jcv_ask_authorized() from public, anon;
grant execute on function public.jcv_tec_my_receipt() to authenticated;
grant execute on function public.jcv_tec_submit(uuid,text,text,text,boolean,jsonb) to authenticated;
grant execute on function public.jcv_ask_authorized() to authenticated;

commit;
