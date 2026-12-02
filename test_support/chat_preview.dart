import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:jalisco_como_vamos/data/ask_conversation.dart';
import 'package:jalisco_como_vamos/screens/preguntas_page.dart';
import 'ask_fixtures.dart';

/// Local renderer verification only. No authentication, Supabase init or network.
void main() {
  if (!kDebugMode) throw StateError('Preview is debug-only');
  HttpOverrides.global = _NoNetwork();
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChatPreview());
}

class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw StateError('Network disabled in the synthetic preview');
}

class ChatPreview extends StatefulWidget {
  const ChatPreview({super.key});
  @override
  State<ChatPreview> createState() => _ChatPreviewState();
}

class _ChatPreviewState extends State<ChatPreview> {
  late final AskConversation conversation;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    conversation = AskConversation(responseVersion: 2, invoke: (_, body) async {
      final question = (body['question'] as String).toLowerCase();
      // Deliberate deterministic delay for pending-state inspection, not streaming.
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (question.contains('error')) {
        if ((++_attempt).isOdd) throw const SocketException('Synthetic offline');
      }
      if (question.contains('cuota')) {
        throw const FunctionException(status: 429, details: {'code': 'RATE_LIMITED'});
      }
      if (question.contains('sesion')) throw const FunctionException(status: 401);
      if (question.contains('municipio') || question.contains('2025')) {
        return FunctionResponse(status: 200, data: {
          'answer': 'Ejemplo sintético: esa comparación no está disponible para el total AMG.',
          'response_version': 2, 'kind': 'unsupported', 'presentation': 'text',
          'citations': <String>[], 'retrieved_source_ids': <String>[],
          'sources': <Object>[], 'followups': ['¿Qué datos hay de salud?'],
          'observations': <String>[], 'recommendations': <String>[],
        });
      }
      final data = structuredFixture(presentation: question.contains('tabla') ? 'table' : 'bar');
      if (question.contains('recomendaciones')) {
        data['recommendations'] = ['Propuesta sintética de prueba. No describe una intervención validada.'];
      }
      if (question.contains('larga')) {
        data['answer'] = List.filled(10,
          'Párrafo sintético para revisar lectura y desplazamiento. No son resultados de la encuesta.').join('\n\n');
      }
      return FunctionResponse(status: 200, data: data);
    });
  }

  @override
  void dispose() {
    conversation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'JCV · Preview local',
    theme: ThemeData(
      useMaterial3: true, fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF003E79),
        primary: const Color(0xFF003E79), surface: Colors.white),
      scaffoldBackgroundColor: const Color(0xFFF4F6F9),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
        minimumSize: const Size(48, 48))),
    ),
    builder: (context, child) => Column(children: [
      SafeArea(bottom: false, child: Material(color: const Color(0xFF003E79),
        child: const SizedBox(width: double.infinity,
          child: Padding(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text('PREVIEW LOCAL · DATOS SINTÉTICOS',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 12, height: 1.3)))))),
      Expanded(child: child!),
    ]),
    home: PreguntasPage(controller: conversation, onSignIn: () {}),
  );
}
