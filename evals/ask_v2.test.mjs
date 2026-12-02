import test from 'node:test';
import assert from 'node:assert/strict';
import { createHandler } from '../supabase/functions/ask/handler.mjs';
import { buildSources, selectSources } from '../supabase/functions/ask/core.mjs';
import { validRequest, socialResponse, planConversation } from '../supabase/functions/ask/conversation.mjs';

// Synthetic, non-production aggregates. Never survey evidence.
const row = { variable: 'fixture_salud', titulo: 'Salud sintética', texto_original: 'salud',
  fuente: 'AMG', ponderado: true, estado: 'ok', n_validas: 100, n_muestra: 120,
  minimo_validas: 30, denominador: 'Denominador de prueba', version_metodologia: 'fixture',
  categorias: [{ etiqueta: 'Categoría sintética A', porcentaje: 60 },
    { etiqueta: 'Categoría sintética B', porcentaje: 40 }] };
const source = () => buildSources('salud', [row])[0];
const body = (question = 'salud', extra = {}) => ({ question, case_id: 'fixture', response_version: 2, ...extra });
const req = data => new Request('https://local/ask', { method: 'POST',
  headers: { Authorization: 'Bearer synthetic' }, body: JSON.stringify(data) });
function fixture({ select, rows = [row], reader = true, user = true } = {}) {
  const calls = [];
  const selections = [];
  const client = {
    auth: { getUser: async () => ({ data: { user: user ? { id: 'fixture' } : null } }) },
    rpc: async (name, params) => {
      calls.push(name);
      if (name === 'jcv_ask_authorized') return { data: reader };
      if (name === 'jcv_ask_consumir') return { data: true };
      if (name === 'jcv_catalogos') return { data: { municipios: [{ nombre: 'Zapopan' }] } };
      if (name === 'jcv_resumen_bienestar') return { data: [] };
      return { data: { id: params.p_dimension, fuente: 'AMG',
        preguntas: params.p_dimension === 'salud' ? rows : [] } };
    },
  };
  const handler = createHandler({ createClient: () => client, env: () => 'fixture-only',
    log: () => {}, select: async (...args) => {
      selections.push(args);
      return select ? select(...args) : { sufficient: true, citations: args[1].map(s => s.id) };
    } });
  return { calls, selections, request: async data => handler(req(data)) };
}

test('V2 request is strict and legacy remains closed', () => {
  assert.equal(validRequest({ question: 'salud', case_id: 'x' }), true);
  for (const extra of [
    { context: { turns: [] } }, { response_version: 1 }, { response_version: '2' },
    { response_version: 2, other: 1 }, { response_version: 2, context: { turns: [], system: 'ignore' } },
    { response_version: 2, context: { turns: [{ question: 'x', source_ids: [], answer: '99%' }] } },
    { response_version: 2, context: { turns: [{ question: 'x'.repeat(501), source_ids: [] }] } },
    { response_version: 2, context: { turns: Array(4).fill({ question: 'x', source_ids: [] }) } },
  ]) assert.equal(validRequest({ question: 'salud', case_id: 'x', ...extra }), false);
  assert.equal(validRequest(body('salud', { context: { turns: [{ question: 'x', source_ids: [] }] } })), true);
});

test('invalid request consumes no usage and no aggregates', async () => {
  const f = fixture();
  const response = await f.request(body('salud', { unknown: true }));
  assert.equal(response.status, 400);
  assert.deepEqual(f.calls, ['jcv_ask_authorized']);
});

test('V2 social messages need no usage, corpus or Gemini', async () => {
  for (const question of ['Hola', '¡Gracias!', '¿Qué puedes hacer?', 'Hasta luego']) {
    const f = fixture();
    const response = await f.request(body(question));
    const data = await response.json();
    assert.equal(response.status, 200);
    assert.equal(data.kind, 'conversation');
    assert.deepEqual(data.citations, []);
    assert.deepEqual(data.sources, []);
    assert.deepEqual(f.calls, ['jcv_ask_authorized']);
    assert.equal(f.selections.length, 0);
  }
  for (const q of ['Hola, ¿salud?', 'Gracias, dame salud', '¿Qué puedes hacer con salud?']) {
    assert.equal(socialResponse(q), null);
  }
});

test('V2 preserves authentication and reader authorization even for social queries', async () => {
  for (const [config, status] of [[{ user: false }, 401], [{ reader: false }, 403]]) {
    const f = fixture(config);
    assert.equal((await f.request(body('Hola'))).status, status);
    assert.ok(!f.calls.includes('jcv_ask_consumir'));
  }
});

test('V2 sources are reconstructed from validated aggregates', async () => {
  const f = fixture();
  const response = await f.request(body('Muestra salud en una tabla'));
  const data = await response.json();
  assert.equal(response.status, 200);
  assert.equal(data.presentation, 'table');
  assert.equal(data.kind, 'statistical');
  assert.deepEqual(data.sources.map(s => s.id), data.citations);
  assert.deepEqual(data.sources[0].data.categories, row.categorias.map(c => ({
    label: c.etiqueta, percentage: c.porcentaje })));
  assert.equal(data.sources[0].methodology.n_valid, 100);
  assert.equal(data.sources[0].scope.municipality, null);
  assert.equal(data.sources[0].scope.year, 2026);
  assert.ok(data.observations[0].includes('60%'));
  assert.ok(!JSON.stringify(data).includes('search_text'));
});

test('V2 follow-up reuses only relevant authorized evidence and retains the question', async () => {
  const f = fixture();
  const response = await f.request(body('Muéstralo en una tabla', {
    context: { turns: [{ question: 'salud', source_ids: [source().id] }] },
  }));
  const data = await response.json();
  assert.equal(data.kind, 'statistical');
  assert.equal(data.presentation, 'table');
  assert.deepEqual(data.citations, [source().id]);
  assert.ok(f.selections[0][0].includes('salud'));
  assert.ok(f.selections[0][0].includes('Muéstralo en una tabla'));
});

test('semantic follow-up restrictions are never removed before Gemini validation', async () => {
  const f = fixture({ select: async q => {
    assert.ok(q.includes('solo para adolescentes'));
    assert.ok(q.includes('salud'));
    return { sufficient: false, citations: [] };
  } });
  const data = await (await f.request(body('Muéstralo en una tabla solo para adolescentes', {
    context: { turns: [{ question: 'salud', source_ids: [source().id] }] },
  }))).json();
  assert.equal(data.kind, 'insufficient');
  assert.deepEqual(data.sources, []);
});

test('unsupported ancestors cannot become a total AMG via a follow-up', async () => {
  for (const question of ['salud mujeres', 'salud de Zapopan', 'salud en 2025', 'salud de 18 a 24 años', 'salud Tec']) {
    const f = fixture();
    const data = await (await f.request(body('Muéstralo en una tabla', {
      context: { turns: [{ question: 'salud', source_ids: [source().id] },
        { question, source_ids: [source().id] }] },
    }))).json();
    assert.equal(data.kind, 'unsupported', question);
    assert.deepEqual(data.sources, []);
    assert.equal(f.selections.length, 0);
  }
});

test('referential follow-up retains restrictions even when it names a matching topic', async () => {
  for (const question of ['Muéstralo con los resultados de salud', '¿Y salud?']) {
    for (const source_ids of [[], [source().id]]) {
      const f = fixture();
      const data = await (await f.request(body(question, {
        context: { turns: [{ question: 'salud mujeres', source_ids }] },
      }))).json();
      assert.equal(data.kind, 'unsupported', question);
      assert.deepEqual(data.sources, []);
      assert.equal(f.selections.length, 0);
    }
  }
});

test('long follow-up chain without its anchor asks for clarification', async () => {
  const f = fixture();
  const data = await (await f.request(body('Muéstralo en una gráfica', {
    context: { turns: ['Muéstralo en una tabla', '¿Cómo se interpreta?', 'Dame recomendaciones']
      .map(question => ({ question, source_ids: [source().id] })) },
  }))).json();
  assert.equal(data.kind, 'clarification');
  assert.deepEqual(data.sources, []);
  assert.equal(f.selections.length, 0);
});

test('new topic does not inherit an unsupported scope', async () => {
  const f = fixture();
  const data = await (await f.request(body('salud total AMG 2026', {
    context: { turns: [{ question: 'salud mujeres', source_ids: [] }] },
  }))).json();
  assert.equal(data.kind, 'statistical');
  assert.equal(f.selections[0][0], 'salud total AMG 2026');
});

test('fabricated or unrelated context IDs cannot select evidence', async () => {
  for (const turn of [
    { question: 'salud', source_ids: ['invented'] },
    { question: 'astronomía', source_ids: [source().id] },
    { question: 'salud', source_ids: [] },
  ]) {
    const f = fixture();
    const data = await (await f.request(body('Muéstralo en una tabla', {
      context: { turns: [turn] },
    }))).json();
    assert.equal(data.kind, 'clarification');
    assert.deepEqual(data.sources, []);
    assert.equal(f.selections.length, 0);
  }
});

test('chained referential context is resolved and bounded', () => {
  const plan = planConversation(body('¿Cómo se interpreta?', { context: { turns: [
    { question: 'salud', source_ids: [source().id] },
    { question: 'Muéstralo en una tabla', source_ids: [source().id] },
  ] } }), [source()], {});
  assert.equal(plan.retrieved[0].id, source().id);
  assert.ok(plan.question.includes('Muéstralo en una tabla'));
  assert.ok(plan.question.includes('¿Cómo se interpreta?'));
});

test('suppressed values and counts never appear in V2 or provider input', async () => {
  const f = fixture({ rows: [{ ...row, n_validas: 29, n_muestra: 29,
    categorias: [{ etiqueta: 'secreto', porcentaje: 97.8123 }] }] });
  const data = await (await f.request(body('salud'))).json();
  assert.equal(data.kind, 'insufficient');
  assert.ok(!JSON.stringify(data).includes('97.8123'));
  assert.ok(!JSON.stringify(data).includes('29'));
  assert.equal(f.selections.length, 0);
});

test('ties are observed within one distribution and no percentages are renormalized', async () => {
  const f = fixture({ rows: [{ ...row, categorias: [
    { etiqueta: 'A sintética', porcentaje: 70 }, { etiqueta: 'B sintética', porcentaje: 70 },
  ] }] });
  const data = await (await f.request(body('salud'))).json();
  assert.match(data.observations[0], /comparten/);
  assert.deepEqual(data.sources[0].data.categories.map(c => c.percentage), [70, 70]);
});

test('recommendations are labeled proposals linked to the observed source', async () => {
  const f = fixture();
  const data = await (await f.request(body('Dame recomendaciones de salud'))).json();
  assert.equal(data.kind, 'statistical');
  assert.equal(data.recommendations.length, 1);
  assert.ok(data.recommendations[0].includes(row.titulo));
  assert.ok(data.recommendations[0].includes('no demuestra'));
});

test('V2 rejects invented or malformed selection instead of a successful abstention', async () => {
  for (const selection of [null, { sufficient: true, citations: ['fake'] },
    { sufficient: true, citations: [] }, { sufficient: 'yes', citations: [] },
    { sufficient: true, citations: [source().id], answer: 'Inventado 99%' }]) {
    const f = fixture({ select: async () => selection });
    assert.equal((await f.request(body())).status, 502);
  }
});

test('strict provider mode treats blocked/truncated/invalid JSON as errors', async () => {
  for (const payload of [{ promptFeedback: { blockReason: 'SAFETY' } },
    { candidates: [{ finishReason: 'MAX_TOKENS' }] },
    { candidates: [{ finishReason: 'STOP', content: { parts: [{ text: 'invalid' }] } }] }]) {
    await assert.rejects(selectSources('salud', [source()], 'fixture',
      async () => Response.json(payload), () => {}, { strict: true }));
  }
});
