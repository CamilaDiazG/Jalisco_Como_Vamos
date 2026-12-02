import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'ask_models.dart';

typedef AskInvoke = Future<FunctionResponse> Function(String, Map<String, dynamic>);
enum TurnStatus { pending, complete, failed }
enum AskFailureAction { retry, signIn, none }

class AskFailure {
  const AskFailure(this.message, {this.action = AskFailureAction.retry});
  final String message;
  final AskFailureAction action;
}

class ChatTurn {
  const ChatTurn({
    required this.id, required this.question, required this.status,
    this.response, this.failure,
  });
  final String id;
  final String question;
  final TurnStatus status;
  final AskResponse? response;
  final AskFailure? failure;
}

/// In-memory, owned by the authenticated session. No transcript is persisted.
class AskConversation extends ChangeNotifier {
  AskConversation({
    AskInvoke? invoke,
    this.responseVersion = 1,
    this.timeout = const Duration(seconds: 60),
  }) : assert(responseVersion == 1 || responseVersion == 2),
       _invoke = invoke ?? _remote;

  final AskInvoke _invoke;
  final int responseVersion;
  final Duration timeout;
  final List<ChatTurn> _turns = [];
  List<ChatTurn> get turns => List.unmodifiable(_turns);
  String _draft = '';
  String get draft => _draft;
  bool _busy = false;
  bool get busy => _busy;
  bool _disposed = false;
  int _generation = 0;
  String? _validation;
  String? get validation => _validation;

  static Future<FunctionResponse> _remote(String name, Map<String, dynamic> body) {
    final client = Supabase.instance.client;
    if (client.auth.currentSession == null) {
      throw const FunctionException(status: 401);
    }
    return client.functions.invoke(name, body: body);
  }

  void setDraft(String value) {
    if (_disposed || value == _draft) return;
    _draft = value;
    _validation = null;
    notifyListeners();
  }

  void newConversation() {
    if (_disposed) return;
    _generation++;
    _turns.clear();
    _draft = '';
    _busy = false;
    _validation = null;
    notifyListeners();
  }

  Future<void> send([String? question]) async {
    if (_disposed || _busy) return;
    final text = (question ?? _draft).trim();
    if (text.isEmpty || text.characters.length > 500 || text.length > 2000) {
      _validation = 'Escribe una pregunta de 1 a 500 caracteres.';
      notifyListeners();
      return;
    }
    _draft = text;
    final turn = ChatTurn(id: const Uuid().v4(), question: text, status: TurnStatus.pending);
    _turns.add(turn);
    await _run(turn);
  }

  Future<void> retry(String id) async {
    if (_disposed || _busy) return;
    final index = _turns.indexWhere((turn) => turn.id == id);
    if (index < 0 || index != _turns.length - 1 ||
        _turns[index].status != TurnStatus.failed ||
        _turns[index].failure?.action != AskFailureAction.retry) {
      return;
    }
    final turn = _turns[index];
    await _run(turn);
  }

  Map<String, dynamic> _body(ChatTurn turn) {
    final body = <String, dynamic>{
      'question': turn.question, 'case_id': const Uuid().v4(),
    };
    if (responseVersion == 1) return body;
    body['response_version'] = 2;
    final preceding = _turns.takeWhile((t) => t.id != turn.id)
        .where((t) => t.status != TurnStatus.pending &&
            t.response?.kind != AskKind.conversation).toList();
    final recent = preceding.skip(preceding.length > 3 ? preceding.length - 3 : 0)
        .map((t) => <String, dynamic>{
          'question': t.question, 'source_ids': t.response?.citations ?? <String>[],
        }).toList();
    if (recent.isNotEmpty) body['context'] = {'turns': recent};
    while (utf8.encode(jsonEncode(body)).length > 8192 && recent.isNotEmpty) {
      recent.removeAt(0);
      if (recent.isEmpty) body.remove('context');
    }
    return body;
  }

  Future<void> _run(ChatTurn turn) async {
    final generation = _generation;
    bool active() => !_disposed && generation == _generation;
    _busy = true;
    _validation = null;
    _replace(ChatTurn(id: turn.id, question: turn.question, status: TurnStatus.pending));
    notifyListeners();
    try {
      final local = conversationalReply(turn.question, structured: responseVersion == 2);
      final AskResponse response;
      if (local != null) {
        response = local;
      } else {
        final result = await _invoke('ask', _body(turn)).timeout(timeout);
        if (result.status != 200) {
          throw FunctionException(status: result.status, details: result.data);
        }
        response = AskResponse.fromJson(result.data);
        if (responseVersion == 2 && response.version != 2) {
          throw const FormatException('El servicio no admite esta versión');
        }
      }
      if (!active()) return;
      _replace(ChatTurn(id: turn.id, question: turn.question,
          status: TurnStatus.complete, response: response));
      if (_draft.trim() == turn.question) _draft = '';
    } catch (error) {
      if (!active()) return;
      _replace(ChatTurn(id: turn.id, question: turn.question,
          status: TurnStatus.failed, failure: _failure(error)));
    } finally {
      if (active()) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  void _replace(ChatTurn turn) {
    final index = _turns.indexWhere((t) => t.id == turn.id);
    if (index >= 0) _turns[index] = turn;
  }

  static AskFailure _failure(Object error) {
    if (error is FunctionException) {
      if (error.status == 401) {
        return const AskFailure('Tu sesión expiró. Vuelve a iniciar sesión.',
            action: AskFailureAction.signIn);
      }
      if (error.status == 403) {
        return const AskFailure('Tu cuenta no tiene acceso autorizado a los agregados.',
            action: AskFailureAction.none);
      }
      if (error.status == 429) {
        return AskFailure(error.details is Map && error.details['code'] == 'RATE_LIMITED'
            ? 'Llegaste al límite de preguntas por ahora. Tu pregunta se conserva; intenta más tarde.'
            : 'La cuota de IA está agotada temporalmente. Tu pregunta se conserva; intenta más tarde.');
      }
      if (error.status == 503) {
        return const AskFailure('El servicio no está disponible por ahora. Tu pregunta se conserva.');
      }
      return const AskFailure('No se pudo completar la respuesta. Tu pregunta se conserva; puedes reintentar.');
    }
    if (error is TimeoutException) {
      return const AskFailure('La consulta tardó demasiado. Tu pregunta se conserva; intenta de nuevo.');
    }
    if (error is FormatException) {
      return const AskFailure('El servicio devolvió una respuesta inválida. Intenta de nuevo.');
    }
    return const AskFailure('No se pudo conectar. Revisa tu conexión e intenta de nuevo.');
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _turns.clear();
    _draft = '';
    super.dispose();
  }
}

/// Exact whole-message matches avoid swallowing a greeting followed by a question.
AskResponse? conversationalReply(String question, {required bool structured}) {
  var text = question.toLowerCase().trim();
  for (final entry in const {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'}.entries) {
    text = text.replaceAll(entry.key, entry.value);
  }
  text = text.replaceAll(RegExp(r'[¿?¡!.,;:]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  String? answer;
  List<String> followups = const [];
  if (RegExp(r'^(hola|buenos dias|buenas tardes|buenas noches|buenas|hey)( como estas| que tal)?$').hasMatch(text) ||
      const ['como estas', 'que tal'].contains(text)) {
    answer = 'Hola. Puedo ayudarte a explorar los resultados de la Encuesta de Juventudes 2026 (AMG y Comunidad Tec cuando haya datos disponibles). ¿Qué tema te interesa?';
    followups = const ['¿Cómo está la felicidad?', '¿Qué datos hay de salud?'];
  } else if (RegExp(r'^(muchas |muchisimas |mil )?gracias( por tu ayuda| por la ayuda| de nuevo)?$').hasMatch(text) ||
      const ['te agradezco', 'muy amable'].contains(text)) {
    answer = 'Con gusto. Si quieres, podemos explorar otro tema de la encuesta.';
  } else if (const ['adios', 'hasta luego', 'nos vemos', 'hasta pronto'].contains(text)) {
    answer = 'Hasta pronto. Aquí puedes volver a consultar los datos cuando lo necesites.';
  } else if (const [
    'que puedes hacer', 'que sabes hacer', 'en que me puedes ayudar',
    'como me puedes ayudar', 'que datos puedo consultar', 'que datos tienes',
    'cuales son tus capacidades', 'ayuda',
  ].contains(text)) {
    answer = 'Puedo consultar resultados de bienestar, felicidad, salud, educación, trabajo, seguridad, tiempo libre, hogar, comunidad y transporte de la Encuesta de Juventudes 2026.\n\n'
        'Incluye el total AMG ponderado y la Comunidad Tec (muestra voluntaria sin ponderar cuando existan respuestas publicables). No admite comparaciones por municipio, edad, subgrupos o periodos.'
        '${structured ? '\n\nTambién puedo mostrar los resultados disponibles en tablas o gráficas y explicar su metodología.' : ''}';
    followups = const ['¿Cómo está la felicidad?', '¿Qué datos hay de salud?'];
  } else if (const ['quien eres', 'que eres'].contains(text)) {
    answer = 'Soy el asistente de consulta de Jalisco Cómo Vamos. Te ayudo a explorar los resultados disponibles y sus límites.';
  }
  return answer == null ? null : AskResponse(
      answer: answer, kind: AskKind.conversation, followups: followups);
}

class AskConversationScope extends InheritedNotifier<AskConversation> {
  const AskConversationScope({
    super.key, required AskConversation conversation, required super.child,
  }) : super(notifier: conversation);

  static AskConversation? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AskConversationScope>()?.notifier;
}
