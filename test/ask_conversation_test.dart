import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jalisco_como_vamos/data/ask_conversation.dart';
import 'package:jalisco_como_vamos/data/ask_models.dart';

import '../test_support/ask_fixtures.dart';

FunctionResponse legacy({String answer = 'Resultado controlado'}) => FunctionResponse(status: 200,
  data: {'answer': answer, 'citations': ['source'], 'retrieved_source_ids': ['source']});

void main() {
  for (final question in ['Hola', 'Hola !', '¿Qué puedes hacer ?', '¡Buenos días!', 'Hola, ¿cómo estás?', 'Gracias',
      'Muchas gracias por tu ayuda', 'Adiós', '¿Qué puedes hacer?', '¿Quién eres?']) {
    test('social sin consultas ni citas: $question', () async {
      var calls = 0;
      final chat = AskConversation(invoke: (_, _) async { calls++; return legacy(); });
      addTearDown(chat.dispose);
      await chat.send(question);
      expect(calls, 0);
      expect(chat.turns.single.response!.kind, AskKind.conversation);
      expect(chat.turns.single.response!.citations, isEmpty);
      expect(chat.draft, isEmpty);
    });
  }

  for (final question in ['Hola, ¿cómo está la salud?', 'Gracias, dame felicidad',
      '¿Qué puedes hacer con la salud?']) {
    test('mensajes mixtos consultan: $question', () async {
      var calls = 0;
      final chat = AskConversation(invoke: (_, body) async {
        calls++;
        expect(body.keys.toSet(), {'question', 'case_id'});
        expect(body['question'], question);
        return legacy();
      });
      addTearDown(chat.dispose);
      await chat.send(question);
      expect(calls, 1);
    });
  }

  test('vacíos y más de500 no envían;500 sí', () async {
    var calls = 0;
    final chat = AskConversation(invoke: (_, _) async { calls++; return legacy(); });
    addTearDown(chat.dispose);
    await chat.send('   ');
    await chat.send('x' * 501);
    expect(chat.turns, isEmpty);
    expect(calls, 0);
    await chat.send('x' * 500);
    expect(calls, 1);
  });

  test('una sola petición activa y éxito limpia borrador', () async {
    final pending = Completer<FunctionResponse>();
    var calls = 0;
    final chat = AskConversation(invoke: (_, _) { calls++; return pending.future; });
    addTearDown(chat.dispose);
    chat.setDraft('salud');
    final first = chat.send();
    await chat.send('felicidad');
    expect(calls, 1);
    expect(chat.turns, hasLength(1));
    expect(chat.busy, isTrue);
    pending.complete(legacy());
    await first;
    expect(chat.busy, isFalse);
    expect(chat.draft, isEmpty);
  });

  test('error conserva respuesta anterior y retry reemplaza mismo turno', () async {
    var calls = 0;
    final chat = AskConversation(invoke: (_, _) async {
      calls++;
      if (calls == 2) throw const FunctionException(status: 502);
      return legacy(answer: 'Resultado $calls');
    });
    addTearDown(chat.dispose);
    await chat.send('felicidad');
    await chat.send('salud');
    final failedId = chat.turns.last.id;
    expect(chat.turns.first.response!.answer, 'Resultado 1');
    expect(chat.draft, 'salud');
    expect(chat.turns.last.status, TurnStatus.failed);
    await chat.retry(failedId);
    expect(chat.turns, hasLength(2));
    expect(chat.turns.last.id, failedId);
    expect(chat.turns.last.response!.answer, 'Resultado 3');
  });

  test('reintentar conserva un borrador diferente', () async {
    var calls = 0;
    final chat = AskConversation(invoke: (_, _) async {
      if (++calls == 1) throw const FunctionException(status: 502);
      return legacy();
    });
    addTearDown(chat.dispose);
    await chat.send('salud');
    chat.setDraft('seguridad');
    await chat.retry(chat.turns.single.id);
    expect(chat.turns.single.question, 'salud');
    expect(chat.turns.single.status, TurnStatus.complete);
    expect(chat.draft, 'seguridad');
  });

  test('V2 conserva el antecedente fallido para no perder restricciones', () async {
    var calls = 0;
    final chat = AskConversation(responseVersion: 2, invoke: (_, body) async {
      if (++calls == 1) throw const FunctionException(status: 502);
      final turns = (body['context'] as Map)['turns'] as List;
      expect(turns, [{'question': 'salud mujeres', 'source_ids': <String>[]}]);
      return FunctionResponse(status: 200, data: structuredFixture());
    });
    addTearDown(chat.dispose);
    await chat.send('salud mujeres');
    await chat.send('Muéstralo en una tabla');
    expect(calls, 2);
  });

  test('no modifica un turno fallido anterior al continuar la conversación', () async {
    var calls = 0;
    final chat = AskConversation(invoke: (_, _) async {
      calls++;
      if (calls == 1) throw const FunctionException(status: 502);
      return legacy();
    });
    addTearDown(chat.dispose);
    await chat.send('salud');
    final old = chat.turns.single.id;
    await chat.send('felicidad');
    await chat.retry(old);
    expect(calls, 2);
    expect(chat.turns.first.status, TurnStatus.failed);
  });

  test('nueva conversación ignora A tardía y mantiene B pendiente', () async {
    final a = Completer<FunctionResponse>();
    final b = Completer<FunctionResponse>();
    var calls = 0;
    final chat = AskConversation(invoke: (_, _) => ++calls == 1 ? a.future : b.future);
    addTearDown(chat.dispose);
    final requestA = chat.send('salud');
    chat.newConversation();
    final requestB = chat.send('felicidad');
    a.complete(legacy(answer: 'antigua'));
    await requestA;
    expect(chat.busy, isTrue);
    expect(chat.turns.single.question, 'felicidad');
    expect(chat.turns.single.status, TurnStatus.pending);
    b.complete(legacy(answer: 'nueva'));
    await requestB;
    expect(chat.turns.single.response!.answer, 'nueva');
    expect(chat.busy, isFalse);
  });

  test('dispose invalida solicitudes y borra memoria sin notificar tarde', () async {
    final pending = Completer<FunctionResponse>();
    final chat = AskConversation(invoke: (_, _) => pending.future);
    var notifications = 0;
    chat.addListener(() => notifications++);
    final request = chat.send('salud');
    chat.dispose();
    final count = notifications;
    pending.complete(legacy());
    await request;
    expect(notifications, count);
    expect(chat.turns, isEmpty);
    expect(chat.draft, isEmpty);
  });

  test('timeout conserva error aunque llegue respuesta después', () async {
    final pending = Completer<FunctionResponse>();
    final chat = AskConversation(invoke: (_, _) => pending.future,
      timeout: const Duration(milliseconds: 5));
    addTearDown(chat.dispose);
    await chat.send('salud');
    expect(chat.turns.single.status, TurnStatus.failed);
    expect(chat.draft, 'salud');
    pending.complete(legacy());
    await Future<void>.delayed(Duration.zero);
    expect(chat.turns.single.status, TurnStatus.failed);
  });

  test('V2 envía como máximo tres turnos y nunca prosa ni cifras', () async {
    final bodies = <Map<String, dynamic>>[];
    final chat = AskConversation(responseVersion: 2, invoke: (_, body) async {
      bodies.add(body);
      return FunctionResponse(status: 200, data: structuredFixture());
    });
    addTearDown(chat.dispose);
    await chat.send('Hola');
    for (var i = 0; i < 5; i++) { await chat.send('salud $i'); }
    final turns = ((bodies.last['context'] as Map)['turns'] as List).cast<Map>();
    expect(turns, hasLength(3));
    expect(turns.first['question'], 'salud 1');
    expect(turns.every((t) => t.keys.toSet().difference({'question', 'source_ids'}).isEmpty), isTrue);
    expect(utf8.encode(jsonEncode(bodies.last)).length, lessThanOrEqualTo(8192));
    expect(jsonEncode(bodies.last), isNot(contains('Resultado controlado')));
    expect(jsonEncode(bodies.last), isNot(contains('percentage')));
  });

  test('V1 jamás envía contexto aunque exista historial', () async {
    final chat = AskConversation(invoke: (_, body) async {
      expect(body.keys.toSet(), {'question', 'case_id'});
      return legacy();
    });
    addTearDown(chat.dispose);
    await chat.send('salud');
    await chat.send('felicidad');
  });

  for (final status in [401, 403, 429, 502, 503]) {
    test('error$status conserva borrador y tiene acción adecuada', () async {
      final chat = AskConversation(invoke: (_, _) async =>
        throw FunctionException(status: status, details: {'code': 'RATE_LIMITED'}));
      addTearDown(chat.dispose);
      await chat.send('salud');
      expect(chat.draft, 'salud');
      expect(chat.turns.single.failure!.action,
        status == 401 ? AskFailureAction.signIn : status == 403 ? AskFailureAction.none : AskFailureAction.retry);
      expect(chat.busy, isFalse);
    });
  }

  test('contrato malformado nunca se publica', () async {
    final chat = AskConversation(invoke: (_, _) async => FunctionResponse(status: 200,
      data: {'answer': '99%', 'citations': ['inventada'], 'retrieved_source_ids': []}));
    addTearDown(chat.dispose);
    await chat.send('salud');
    expect(chat.turns.single.response, isNull);
    expect(chat.turns.single.status, TurnStatus.failed);
  });

  test('contrato V2 válido preserva exactamente categorías y conteos', () {
    final response = AskResponse.fromJson(structuredFixture());
    expect(response.sources.single.categories.map((c) => c.porcentaje), [60, 40]);
    expect(response.sources.single.nValid, 100);
    expect(response.sources.single.denominator, 'Denominador sintético');
  });

  for (final mutation in <void Function(Map<String, dynamic>)>[
    (j) => j['citations'] = ['inventada'],
    (j) => (j['sources'] as List).first['methodology']['n_valid'] = 29,
    (j) => (j['sources'] as List).first['data']['categories'][0]['percentage'] = 101,
    (j) => (j['sources'] as List).first['scope']['population'] = 'TEC',
    (j) => (j['sources'] as List).first['scope']['municipality'] = 'Zapopan',
    (j) => (j['sources'] as List).first['scope'].remove('municipality'),
    (j) => (j['sources'] as List).first['methodology']['weighted'] = false,
    (j) => j['kind'] = 'insufficient',
    (j) => j['response_version'] = 3,
    (j) => (j['sources'] as List).add((j['sources'] as List).first),
  ]) {
    test('fuentes inconsistentes fallan cerrado', () {
      final json = structuredFixture();
      mutation(json);
      expect(() => AskResponse.fromJson(json), throwsFormatException);
    });
  }
}
