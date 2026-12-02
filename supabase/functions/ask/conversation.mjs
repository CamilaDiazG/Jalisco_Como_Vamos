import { ABSTENTION, retrieve, unsupportedScope } from './core.mjs';

const normalize = value => value.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
const object = value => value !== null && typeof value === 'object' && !Array.isArray(value);
const only = (value, keys) => Object.keys(value).every(key => keys.includes(key));
const nonempty = value => typeof value === 'string' && value.trim().length > 0;
const segmenter = new Intl.Segmenter('es', { granularity: 'grapheme' });
const length = value => [...segmenter.segment(value)].length;

export function validRequest(body) {
  if (!object(body) || !nonempty(body.question) || body.question.length > 2000 ||
      typeof body.case_id !== 'string' || !/^[A-Za-z0-9_-]{1,100}$/.test(body.case_id)) return false;
  if (!Object.hasOwn(body, 'response_version')) return only(body, ['question', 'case_id']);
  if (body.response_version !== 2 ||
      !only(body, ['question', 'case_id', 'response_version', 'context'])) return false;
  if (!Object.hasOwn(body, 'context')) return true;
  if (!object(body.context) || !only(body.context, ['turns']) ||
      !Array.isArray(body.context.turns) || body.context.turns.length > 3) return false;
  return body.context.turns.every(turn => object(turn) && only(turn, ['question', 'source_ids']) &&
    nonempty(turn.question) && length(turn.question) <= 500 && Array.isArray(turn.source_ids) &&
    turn.source_ids.length <= 8 && new Set(turn.source_ids).size === turn.source_ids.length &&
    turn.source_ids.every(id => nonempty(id) && id.length <= 600));
}

export function emptyResponse(kind, { answer = ABSTENTION, retrieved = [], followups = [] } = {}) {
  return { answer, citations: [], retrieved_source_ids: retrieved.map(s => s.id),
    response_version: 2, kind, presentation: 'text',
    sources: [], followups, observations: [], recommendations: [] };
}

export function socialResponse(question) {
  const q = normalize(question).replace(/[¿?¡!.,;:]/g, '').replace(/\s+/g, ' ').trim();
  let answer;
  let followups = [];
  if (/^(hola|buenos dias|buenas tardes|buenas noches|buenas|hey)( como estas| que tal)?$/.test(q) ||
      ['como estas', 'que tal'].includes(q)) {
    answer = 'Hola. Puedo ayudarte a explorar los resultados de la Encuesta de Juventudes 2026 (AMG y Comunidad Tec cuando haya datos disponibles). ¿Qué tema te interesa?';
    followups = ['¿Cómo está la felicidad?', '¿Qué datos hay de salud?'];
  } else if (/^(muchas |muchisimas |mil )?gracias( por tu ayuda| por la ayuda| de nuevo)?$/.test(q)) {
    answer = 'Con gusto. Si quieres, podemos explorar otro tema de la encuesta.';
  } else if (['adios', 'hasta luego', 'nos vemos', 'hasta pronto'].includes(q)) {
    answer = 'Hasta pronto. Aquí puedes volver a consultar los datos cuando lo necesites.';
  } else if (['que puedes hacer', 'que sabes hacer', 'en que me puedes ayudar',
      'como me puedes ayudar', 'que datos puedo consultar', 'que datos tienes',
      'cuales son tus capacidades', 'ayuda', 'quien eres', 'que eres'].includes(q)) {
    answer = 'Puedo consultar resultados de la Encuesta de Juventudes 2026 del total AMG (ponderado) y Comunidad Tec (muestra voluntaria sin ponderar cuando existan respuestas publicables), '
      + 'mostrar sus fuentes y presentar los datos disponibles en gráficas o tablas. '
      + 'No admite subgrupos ni comparaciones municipales o entre periodos.';
    followups = ['¿Cómo está la felicidad?', '¿Qué datos hay de salud?'];
  }
  return answer ? emptyResponse('conversation', { answer, followups }) : null;
}

const presentation = q => /\b(tabla|tablas|tabular)\b/.test(normalize(q)) ? 'table'
  : /\b(grafica|grafico|graficas|graficos|barras)\b/.test(normalize(q)) ? 'bar' : 'text';
const recommendation = q => /\b(recomienda|recomendacion|recomendaciones|propon|propuestas|acciones)\b/.test(normalize(q));
const interpretation = q => /\b(interpreta|interpretar|interpretacion|significa|explica|explicalo|explicame)\b/.test(normalize(q));
const followup = q => /^[¿¡\s]*y\s+/i.test(normalize(q)) || /\b(muestralo|muestramelo|presentalo|ponlo|hazlo|conviertelo|explicalo|interpretalo|eso|esto|esos|estos|anterior|anteriores)\b/.test(normalize(q)) ||
  /^(?:y\s+)?(?:una?\s+)?(?:tabla|grafica|grafico|barras|recomendaciones|que significa|como se interpreta|explicame|dame recomendaciones|haz una tabla|muestra una tabla|en una tabla)[?.!¿¡\s]*$/.test(normalize(q).replace(/^[¿¡]/, ''));
const expand = q => q.replace(/\bempleo\b/gi, 'empleo trabajo')
  .replace(/\bmovilidad\b/gi, 'movilidad transporte');

// Only explicitly referential requests inherit context. Client IDs are hints,
// never authority; each must match the recalculated retrieval of its question.
export function planConversation(body, corpus, catalog) {
  const turns = body.context?.turns ?? [];
  function resolve(question, previousIndex) {
    if (unsupportedScope(question, catalog)) return { unsupported: true };
    const own = retrieve(expand(question), corpus);
    if (!followup(question)) {
      return { question, retrieved: own };
    }
    if (previousIndex < 0) return { clarify: true };
    const turn = turns[previousIndex];
    const ancestor = resolve(turn.question, previousIndex - 1);
    if (ancestor.unsupported || ancestor.clarify) return ancestor;
    // Do not skip the immediate preceding unanswered/unsupported statistical turn.
    if (!turn.source_ids.length) return { clarify: true };
    const related = ancestor.retrieved.filter(s => turn.source_ids.includes(s.id));
    if (!related.length) return { clarify: true };
    const retrieved = [...new Map([...related, ...own].map(s => [s.id, s])).values()].slice(0, 8);
    return { question: ancestor.question + '\nSeguimiento del usuario: ' + question, retrieved };
  }
  const resolved = resolve(body.question, turns.length - 1);
  if (resolved.unsupported) return { response: emptyResponse('unsupported', {
    answer: 'Esta consulta admite únicamente el total AMG o Comunidad Tec de la Encuesta de Juventudes 2026. '
      + 'No puedo sustituir un municipio, subgrupo o periodo por ese total, ni establecer causas.',
    followups: ['¿Qué datos hay de salud?', '¿Cómo está la felicidad?'],
  }) };
  if (resolved.clarify) return { response: emptyResponse('clarification', {
    answer: '¿Qué resultado quieres consultar? Indica el tema o la pregunta de la encuesta.',
    followups: ['¿Qué datos hay de salud?', '¿Cómo está la felicidad?'],
  }) };
  if (!resolved.retrieved.length) return { response: emptyResponse('insufficient', {
    followups: ['¿Qué datos puedo consultar?'],
  }) };
  if (resolved.retrieved.some(s => !s.available)) {
    return { response: emptyResponse('insufficient', { retrieved: resolved.retrieved }) };
  }
  return {
    question: resolved.question,
    retrieved: resolved.retrieved,
    presentation: presentation(body.question),
    recommend: recommendation(body.question),
    interpret: interpretation(body.question),
  };
}

export function renderConversation(selection, plan) {
  if (!object(selection) || typeof selection.sufficient !== 'boolean' ||
      !Array.isArray(selection.citations) || selection.citations.length > 8 ||
      new Set(selection.citations).size !== selection.citations.length ||
      !only(selection, ['sufficient', 'citations']) ||
      selection.citations.some(id => !plan.retrieved.some(s => s.id === id && s.available))) {
    throw new Error('Invalid provider selection');
  }
  if (!selection.sufficient) {
    if (selection.citations.length) throw new Error('Inconsistent provider selection');
    return emptyResponse('insufficient', { retrieved: plan.retrieved });
  }
  if (!selection.citations.length) throw new Error('Empty provider selection');
  const selected = selection.citations.map(id => plan.retrieved.find(s => s.id === id));
  if (selected.some(s => !s?.evidence)) throw new Error('Missing validated evidence');
  const sources = selected.map(s => s.evidence);
  const observations = [];
  for (const source of sources) {
    const categories = source.data.type === 'indicator'
      ? [{ label: source.data.label, percentage: source.data.percentage }] : source.data.categories;
    if (source.data.type === 'indicator') {
      observations.push(`${source.title}: ${categories[0].label}, ${categories[0].percentage}%.`);
    } else {
      const max = Math.max(...categories.map(c => c.percentage));
      const highest = categories.filter(c => c.percentage === max);
      observations.push(highest.length === 1
        ? `En «${source.title}», «${highest[0].label}» tiene el porcentaje más alto de esta distribución: ${max}%.`
        : `En «${source.title}», ${highest.map(c => '«' + c.label + '»').join(' y ')} comparten el porcentaje más alto: ${max}%.`);
    }
  }
  const recommendations = plan.recommend ? sources.slice(0, 3).map(source =>
    `Para usar «${source.title}» al definir acciones, revisa su denominador y complementa el resultado con evidencia adicional de la comunidad antes de decidir una intervención. Este agregado no demuestra qué acción sería eficaz.`) : [];
  return {
    answer: plan.interpret
      ? 'Estos resultados describen las respuestas publicables de la encuesta. Los porcentajes no demuestran causas ni permiten comparar subgrupos.'
      : plan.recommend
        ? 'Estos resultados pueden orientar preguntas y prioridades de investigación. Las propuestas siguientes no son efectos causales demostrados.'
        : 'Estos son los resultados disponibles de la Encuesta de Juventudes 2026.',
    citations: selection.citations,
    retrieved_source_ids: plan.retrieved.map(s => s.id),
    response_version: 2, kind: 'statistical',
    presentation: plan.presentation === 'text' && sources.some(s => s.data.type === 'distribution') ? 'bar' : plan.presentation,
    sources,
    observations: [...new Set(observations)], recommendations: [...new Set(recommendations)],
    followups: [plan.presentation === 'table' ? 'Muéstralo en una gráfica' : 'Muéstralo en una tabla',
      '¿Cómo se interpreta?', 'Dame recomendaciones'],
  };
}
