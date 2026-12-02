import { loadCorpus, retrieve, renderSelection, selectSources, unsupportedScope, QuotaExceededError } from './core.mjs';
import { validRequest, socialResponse, planConversation, renderConversation } from './conversation.mjs';

const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json', 'Cache-Control': 'no-store',
};
const reply = (status, body) => new Response(JSON.stringify(body), { status, headers });

export function createHandler({ createClient, env, select = selectSources, log = record => console.error(JSON.stringify(record)) }) {
  return async req => {
    if (req.method === 'OPTIONS') return reply(200, null);
    if (req.method !== 'POST') return reply(405, { error: 'Método no permitido' });
    let stage = 'client_init';
    let geminiCalled = false;
    let google = { http_status: null, error_code: null, error_status: null };
    try {
      const authorization = req.headers.get('Authorization');
      if (!/^Bearer \S+$/i.test(authorization ?? '')) return reply(401, { error: 'Sesión requerida' });
      const client = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), {
        global: { headers: { Authorization: authorization }, fetch: (url, options) => fetch(url, { ...options, signal: AbortSignal.timeout(15000) }) },
        auth: { persistSession: false, autoRefreshToken: false },
      });
      stage = 'authentication';
      const { data, error } = await client.auth.getUser(authorization.slice(7));
      if (error || !data?.user) return reply(401, { error: 'Sesión inválida' });
      stage = 'reader_authorization';
      const permission = await client.rpc('jcv_ask_authorized');
      if (permission.error) return reply(503, { error: 'No se pudo verificar autorización' });
      if (permission.data !== true) return reply(403, { error: 'Lector no autorizado' });
      // Validate the bounded request before consuming the reader's usage quota.
      stage = 'request_body';
      let raw = '';
      let bytes = 0;
      const reader = req.body?.getReader();
      const decoder = new TextDecoder();
      if (reader) {
        while (true) {
          const { done, value } = await reader.read();
          if (done) break;
          bytes += value.byteLength;
          if (bytes > 8192) { await reader.cancel(); return reply(413, { error: 'Solicitud demasiado larga' }); }
          raw += decoder.decode(value, { stream: true });
        }
        raw += decoder.decode();
      }
      let body;
      try { body = JSON.parse(raw); } catch { return reply(400, { error: 'JSON inválido' }); }
      if (!validRequest(body)) return reply(400, { error: 'Solicitud inválida' });
      const v2 = body.response_version === 2;
      if (v2) {
        const social = socialResponse(body.question);
        if (social) return reply(200, social);
      }
      stage = 'rate_limit';
      const usage = await client.rpc('jcv_ask_consumir');
      if (usage.error) return reply(503, { error: 'No se pudo verificar el límite de uso' });
      if (usage.data !== true) {
        return reply(429, { code: 'RATE_LIMITED', error: 'Llegaste al límite de preguntas. Intenta más tarde.' });
      }
      // Preserve any extra restrictions imposed by the existing backend.
      stage = 'catalog';
      const catalog = await client.rpc('jcv_catalogos');
      if (catalog.error) return reply(catalog.error.code === '42501' ? 403 : 503, { error: 'Catálogo no disponible' });
      stage = 'aggregate_load_and_validation';
      const corpus = await loadCorpus(async (name, params) => {
        const result = await client.rpc(name, params);
        if (result.error) throw new Error('Aggregate unavailable');
        return result.data;
      });
      stage = 'retrieval';
      let retrieved;
      let question = body.question;
      let plan;
      if (v2) {
        plan = planConversation(body, corpus, catalog.data);
        if (plan.response) return reply(200, plan.response);
        retrieved = plan.retrieved;
        question = plan.question;
      } else {
        retrieved = retrieve(body.question, corpus);
        if (!retrieved.length || retrieved.some(s => !s.available) || unsupportedScope(body.question, catalog.data)) {
          return reply(200, renderSelection(null, retrieved));
        }
      }
      stage = 'provider_configuration';
      const apiKey = env('GEMINI_API_KEY');
      if (!apiKey) return reply(503, { error: 'Proveedor de IA sin configurar' });
      stage = 'gemini_request_and_response';
      geminiCalled = true;
      const selection = await select(question, retrieved, apiKey, undefined,
        metadata => { google = metadata; }, { strict: v2 });
      stage = 'render_selection';
      return reply(200, v2 ? renderConversation(selection, plan) : renderSelection(selection, retrieved));
    } catch (error) {
      // Controlled diagnostics only; never log provider bodies, user content or credentials.
      try {
        log({ event: 'ask_failure', stage,
          status: error instanceof QuotaExceededError ? 429 : 502,
          gemini_called: geminiCalled, google_http_status: google.http_status,
          google_error_code: google.error_code, google_error_status: google.error_status });
      } catch { /* Logging must never change the HTTP response. */ }
      if (error instanceof QuotaExceededError) {
        return reply(429, { code: 'AI_QUOTA_EXCEEDED', error: 'La cuota de IA está agotada temporalmente. Intenta más tarde.' });
      }
      return reply(502, { error: 'No se pudo completar la consulta' });
    }
  };
}
