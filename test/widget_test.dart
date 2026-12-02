import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jalisco_como_vamos/data/ask_conversation.dart';
import 'package:jalisco_como_vamos/screens/preguntas_page.dart';

import '../test_support/ask_fixtures.dart';

void main() {
  Future<void> send(WidgetTester tester, [String question = '¿Cómo está la salud?']) async {
    await tester.enterText(find.byKey(const Key('ask-input')), question);
    await tester.pump();
    await tester.tap(find.byKey(const Key('ask-send')));
    await tester.pump();
  }

  FunctionResponse legacy([String answer = 'Resultado de salud']) => FunctionResponse(status: 200,
    data: {'answer': answer, 'citations': ['fuente-1'],
      'retrieved_source_ids': ['fuente-1', 'fuente-no-citada']});

  testWidgets('contrato V1, bloqueo, respuesta y fuente seleccionable', (tester) async {
    final pending = Completer<FunctionResponse>();
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (name, body) {
      calls++;
      expect(name, 'ask');
      expect(body.keys.toSet(), {'question', 'case_id'});
      expect(body['question'], '¿Cómo está la salud?');
      expect(body['case_id'], matches(RegExp(r'^[A-Za-z0-9_-]{1,100}$')));
      return pending.future;
    })));
    expect(find.byKey(const Key('ask-mic')), findsOneWidget);
    await send(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<IconButton>(find.byKey(const Key('ask-send'))).onPressed, isNull);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    pending.complete(legacy());
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Resultado de salud'), findsOneWidget);
    expect(find.text('Consultar fuente'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    await tester.tap(find.text('Consultar fuente'));
    await tester.pumpAndSettle();
    expect(find.text('fuente-1'), findsOneWidget);
    expect(find.text('fuente-no-citada'), findsNothing);
  });

  testWidgets('saludo natural sin red ni fuentes vacías', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (_, _) async {
      calls++;
      return legacy();
    })));
    await send(tester, 'Hola');
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.textContaining('Hola. Puedo ayudarte'), findsOneWidget);
    expect(find.text('Fuentes citadas'), findsNothing);
    expect(find.textContaining('Sin fuentes'), findsNothing);
  });

  testWidgets('abstención no inventa ni muestra fuentes vacías', (tester) async {
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (_, _) async =>
      FunctionResponse(status: 200, data: {
        'answer': 'No tengo datos suficientes.', 'citations': <String>[], 'retrieved_source_ids': <String>[],
      }))));
    await send(tester);
    await tester.pumpAndSettle();
    expect(find.text('No tengo datos suficientes.'), findsOneWidget);
    expect(find.textContaining('Consultar fuente'), findsNothing);
    expect(find.textContaining('Sin fuentes citadas'), findsNothing);
  });

  for (final status in [401, 403, 429, 502, 503]) {
    testWidgets('error$status conserva la pregunta y ofrece acción adecuada', (tester) async {
      await tester.pumpWidget(MaterialApp(home: PreguntasPage(
        invoke: (_, _) async => throw FunctionException(status: status),
        onSignIn: () {},
      )));
      await send(tester);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, contains('salud'));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Reintentar'), status == 401 || status == 403 ? findsNothing : findsOneWidget);
      if (status == 401) expect(find.text('Volver a iniciar sesión'), findsOneWidget);
      if (status == 403) expect(find.textContaining('no tiene acceso autorizado'), findsOneWidget);
    });
  }

  testWidgets('timeout libera pantalla y conserva pregunta', (tester) async {
    final pending = Completer<FunctionResponse>();
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(
      invoke: (_, _) => pending.future, limiteEspera: const Duration(seconds: 5))));
    await send(tester);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.textContaining('La consulta tardó demasiado'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, contains('salud'));
  });

  testWidgets('límite por persona es distinto de cuota Gemini', (tester) async {
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (_, _) async =>
      throw const FunctionException(status: 429, details: {'code': 'RATE_LIMITED'}))));
    await send(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Llegaste al límite de preguntas'), findsOneWidget);
    expect(find.textContaining('La cuota de IA'), findsNothing);
  });

  testWidgets('el aviso de privacidad vive en su panel, sin texto fijo bajo el campo', (tester) async {
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (_, _) async => legacy())));
    expect(find.textContaining('puede usarlo para mejorar sus productos'), findsNothing);
    expect(find.text('Privacidad de la consulta'), findsOneWidget);
    await tester.tap(find.text('Privacidad de la consulta'));
    await tester.pumpAndSettle();
    expect(find.textContaining('puede usarlo para mejorar sus productos'), findsOneWidget);
    expect(find.textContaining('No incluyas datos personales'), findsOneWidget);
    expect(find.textContaining('se conserva solo en memoria'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ask-input')), findsOneWidget);
  });

  for (final data in [
    {'respuesta': 'contrato anterior'},
    {'answer': 'Dato', 'citations': ['inventada'], 'retrieved_source_ids': <String>[]},
  ]) {
    testWidgets('rechaza respuesta inválida $data', (tester) async {
      await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (_, _) async =>
        FunctionResponse(status: 200, data: data))));
      await send(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('respuesta inválida'), findsOneWidget);
      expect(find.textContaining('Consultar fuente'), findsNothing);
    });
  }

  testWidgets('segundo error y retry mantienen primer turno sin duplicar', (tester) async {
    var calls = 0;
    final chat = AskConversation(invoke: (_, _) async {
      calls++;
      if (calls == 2) throw const FunctionException(status: 502);
      return legacy('Resultado $calls');
    });
    addTearDown(chat.dispose);
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(controller: chat)));
    await send(tester, 'felicidad');
    await tester.pumpAndSettle();
    await send(tester, 'salud');
    await tester.pumpAndSettle();
    expect(chat.turns.first.response!.answer, 'Resultado 1');
    await tester.ensureVisible(find.text('Reintentar'));
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(chat.turns, hasLength(2));
    expect(chat.turns.last.response!.answer, 'Resultado 3');
    expect(chat.turns.first.response!.answer, 'Resultado 1');
  });

  testWidgets('gráfica y tabla consumen la misma evidencia y abren metodología', (tester) async {
    tester.view.physicalSize = const Size(412, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final chat = AskConversation(responseVersion: 2, invoke: (_, _) async =>
      FunctionResponse(status: 200, data: structuredFixture()));
    addTearDown(chat.dispose);
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(controller: chat)));
    await send(tester);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gráfica'));
    expect(find.text('60.00%'), findsOneWidget);
    await tester.tap(find.text('Tabla'));
    await tester.pumpAndSettle();
    expect(find.text('60.00 %'), findsOneWidget);
    expect(find.text('Categoría sintética A'), findsOneWidget);
    await tester.ensureVisible(find.text('Fuente y metodología'));
    await tester.tap(find.text('Fuente y metodología'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Respuestas válidas: 100'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('60.00 %'), findsOneWidget);
  });

  testWidgets('nueva conversación descarta solicitud anterior', (tester) async {
    final pending = Completer<FunctionResponse>();
    final chat = AskConversation(invoke: (_, _) => pending.future);
    addTearDown(chat.dispose);
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(controller: chat)));
    await send(tester);
    await tester.tap(find.byKey(const Key('ask-new')));
    await tester.pump();
    pending.complete(legacy('Respuesta anterior'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ask-welcome')), findsOneWidget);
    expect(find.text('Respuesta anterior'), findsNothing);
    expect(chat.turns, isEmpty);
  });

  testWidgets('scope conserva conversación al salir y regresar', (tester) async {
    final chat = AskConversation(invoke: (_, _) async => legacy());
    addTearDown(chat.dispose);
    await tester.pumpWidget(MaterialApp(home: AskConversationScope(
      conversation: chat, child: Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (context) => Scaffold(body: TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => const PreguntasPage())),
          child: const Text('Abrir chat'))))),
    )));
    await tester.tap(find.text('Abrir chat'));
    await tester.pumpAndSettle();
    await send(tester, 'Hola');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Borrador conservado');
    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir chat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hola. Puedo ayudarte'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Borrador conservado');
  });

  for (final width in [360.0, 390.0, 412.0]) {
    testWidgets('teclado y texto200% sin overflow a $width', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
          child: child!),
        home: PreguntasPage(invoke: (_, _) async => legacy()),
      ));
      await tester.enterText(find.byType(TextField), 'Texto largo de prueba. ' * 20);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getBottomRight(find.byKey(const Key('ask-send'))).dy, lessThanOrEqualTo(544));
    });
  }

  testWidgets('con teclado la privacidad precede el envío y cancelar conserva borrador', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (_, _) async {
      calls++;
      return legacy();
    })));
    await send(tester);
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.textContaining('puede usarlo para mejorar sus productos'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, contains('salud'));
    await tester.tap(find.byKey(const Key('ask-send')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Enviar pregunta'));
    await tester.tap(find.widgetWithText(FilledButton, 'Enviar pregunta'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Resultado de salud'), findsOneWidget);
  });

  testWidgets('500 caracteres y sugerencias conservan edición antes de envío', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (_, _) async {
      calls++;
      return legacy();
    })));
    // El logo grande empuja las sugerencias; la bienvenida se desplaza.
    await tester.ensureVisible(find.text('¿Qué datos hay de salud?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('¿Qué datos hay de salud?'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '¿Qué datos hay de salud?');
    await tester.enterText(find.byType(TextField), 'x' * 501);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text.length, 500);
    expect(find.text('500/500'), findsOneWidget);
  });

  testWidgets('el micrófono se puede ocultar donde no hay reconocimiento de voz', (tester) async {
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(
      voiceEnabled: false, invoke: (_, _) async => legacy())));
    expect(find.byKey(const Key('ask-mic')), findsNothing);
  });

  testWidgets('V1 con el texto del servicio: gráfica y muestra, sin texto crudo ni id', (tester) async {
    const id = 'jcv:juventudes2026:v1:AMG:municipio%3Dall:edad%3Dall:bienestar:Q_8';
    const raw = 'Encuesta de juventudes 2026. AMG; todos los municipios y edades disponibles; '
        'porcentajes ponderados. felicidad. Algo o muy feliz: 88.24%. '
        'n válido=1205; n muestra=1207. [$id]';
    await tester.pumpWidget(MaterialApp(home: PreguntasPage(invoke: (_, _) async =>
        FunctionResponse(status: 200, data: {
          'answer': raw, 'citations': [id], 'retrieved_source_ids': [id],
        }))));
    await send(tester, '¿Cómo está la felicidad?');
    await tester.pumpAndSettle();
    expect(find.text('Felicidad'), findsOneWidget);
    expect(find.text('Algo o muy feliz'), findsOneWidget);
    expect(find.text('88.24%'), findsOneWidget);
    expect(find.text('1205 respuestas válidas de 1207 cuestionarios'), findsOneWidget);
    expect(find.text('Fuente y metodología'), findsOneWidget);
    expect(find.textContaining('[jcv'), findsNothing);
    expect(find.textContaining('n válido='), findsNothing);
    expect(find.textContaining('Encuesta de juventudes 2026. AMG;'), findsNothing);
    // El identificador técnico solo aparece dentro de la hoja de fuentes.
    expect(find.textContaining('municipio%3Dall'), findsNothing);
    await tester.ensureVisible(find.text('Fuente y metodología'));
    await tester.tap(find.text('Fuente y metodología'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Respuestas válidas: 1205'), findsOneWidget);
    expect(find.text('Bienestar subjetivo'), findsOneWidget);
    expect(find.textContaining('Umbral mínimo'), findsNothing);
  });
}
