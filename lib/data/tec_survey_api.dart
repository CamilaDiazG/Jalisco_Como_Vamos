import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TecOption {
  const TecOption(this.code, this.label);
  final int code;
  final String label;

  factory TecOption.fromJson(Map<String, dynamic> data) =>
      TecOption((data['code'] as num).toInt(), data['label'] as String);
}

class TecQuestion {
  const TecQuestion({
    required this.id,
    required this.dimension,
    required this.title,
    required this.type,
    required this.required,
    required this.options,
  });

  final String id;
  final String dimension;
  final String title;
  final String type;
  final bool required;
  final List<TecOption> options;

  factory TecQuestion.fromJson(Map<String, dynamic> data) => TecQuestion(
    id: data['id'] as String,
    dimension: data['dimension'] as String,
    title: data['title'] as String,
    type: data['type'] as String,
    required: data['required'] as bool,
    options: (data['options'] as List)
        .map(
          (item) => TecOption.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(growable: false),
  );
}

class TecInstrument {
  const TecInstrument({
    required this.id,
    required this.version,
    required this.introduction,
    required this.consentVersion,
    required this.consentText,
    required this.privacyNotice,
    required this.questions,
  });

  final String id;
  final String version;
  final String introduction;
  final String consentVersion;
  final String consentText;
  final String privacyNotice;
  final List<TecQuestion> questions;

  factory TecInstrument.fromJson(Map<String, dynamic> data) => TecInstrument(
    id: data['instrument_id'] as String,
    version: data['version'] as String,
    introduction: data['introduction'] as String,
    consentVersion: data['consent_version'] as String,
    consentText: data['consent_text'] as String,
    privacyNotice: data['privacy_notice'] as String,
    questions: (data['questions'] as List)
        .map(
          (item) =>
              TecQuestion.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(growable: false),
  );

  static Future<TecInstrument> draft() async {
    final contents = await rootBundle.loadString(
      'assets/survey/tec_draft.json',
    );
    return TecInstrument.fromJson(jsonDecode(contents) as Map<String, dynamic>);
  }
}

class TecSurveyApi {
  TecSurveyApi(this.client);
  final SupabaseClient client;

  Future<TecInstrument?> activeInstrument() async {
    if (client.auth.currentSession == null) return null;
    final data = await client.rpc('jcv_tec_active_instrument');
    return data == null
        ? null
        : TecInstrument.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<String?> myReceipt() async {
    if (client.auth.currentSession == null) return null;
    final data = await client.rpc('jcv_tec_my_receipt');
    return data?.toString();
  }

  Future<String> submit({
    required TecInstrument instrument,
    required String requestId,
    required Map<String, int> answers,
  }) async {
    if (client.auth.currentSession == null) {
      throw StateError('Inicia sesión para participar.');
    }
    final result = await client.rpc(
      'jcv_tec_submit',
      params: {
        'p_request_id': requestId,
        'p_instrument_id': instrument.id,
        'p_instrument_version': instrument.version,
        'p_consent_version': instrument.consentVersion,
        'p_consent_accepted': true,
        'p_answers': answers,
      },
    );
    if (result is! Map || result['receipt'] is! String) {
      throw const FormatException('Recibo de encuesta inválido.');
    }
    return result['receipt'] as String;
  }
}
