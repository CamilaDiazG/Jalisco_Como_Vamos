import 'ask_v1_adapter.dart';
import 'dimension_models.dart';

enum AskKind { conversation, statistical, clarification, unsupported, insufficient }
enum AskPresentation { text, bar, table }

/// Only validated, published aggregates may become evidence in a conversation.
class AskSource {
  const AskSource({
    required this.id, required this.title, required this.dimension,
    required this.variable, required this.categories, required this.isIndicator,
    required this.nValid, required this.nSample, this.minimum,
    this.denominator, this.methodologyVersion,
    this.population = 'AMG', this.weighted = true,
  });
  final String id;
  final String title;
  final String dimension;
  final String variable;
  final List<CategoriaDistribucion> categories;
  final bool isIndicator;
  final int nValid;
  final int nSample;
  /// Umbral de respuestas válidas. Es nulo cuando el servicio no lo informa (V1).
  final int? minimum;
  final String? denominator;
  final String? methodologyVersion;
  final String population;
  final bool weighted;

  factory AskSource.fromJson(Object? value) {
    final json = _object(value);
    final scope = _object(json['scope']);
    final method = _object(json['methodology']);
    final data = _object(json['data']);
    final id = _string(json['id']);
    final dimension = _string(json['dimension']);
    final variable = _string(json['variable']);
    final population = scope['population'];
    if (population is! String || (population != 'AMG' && population != 'TEC')) {
      throw const FormatException('Evidencia no publicable');
    }
    final expectedId = ['jcv', 'juventudes2026', 'v1', population,
      'municipio=all', 'edad=all', dimension, variable]
        .map(Uri.encodeComponent).join(':');
    final nValid = method['n_valid'];
    final nSample = method['n_sample'];
    final minimum = method['minimum_valid'];
    final weighted = method['weighted'];
    final expectedWeighted = population == 'AMG';
    if (id != expectedId || scope['survey'] != 'juventudes2026' ||
        scope['year'] != 2026 ||
        !scope.containsKey('municipality') || scope['municipality'] != null ||
        !scope.containsKey('age_group') || scope['age_group'] != null ||
        weighted is! bool || weighted != expectedWeighted ||
        nValid is! int || nSample is! int ||
        minimum is! int || minimum < 30 || nValid < minimum || nSample < nValid ||
        !const ['indicator', 'distribution'].contains(data['type'])) {
      throw const FormatException('Evidencia no publicable');
    }
    final indicator = data['type'] == 'indicator';
    final rows = indicator
        ? [{'label': data['label'], 'percentage': data['percentage']}]
        : data['categories'];
    if (rows is! List || rows.isEmpty) {
      throw const FormatException('Distribución vacía');
    }
    final categories = <CategoriaDistribucion>[];
    for (var i = 0; i < rows.length; i++) {
      final row = _object(rows[i]);
      final percentage = row['percentage'];
      if (percentage is! num || !percentage.isFinite ||
          percentage < 0 || percentage > 100) {
        throw const FormatException('Porcentaje inválido');
      }
      categories.add(CategoriaDistribucion(
        codigo: i, etiqueta: _string(row['label']),
        esAusencia: false, porcentaje: percentage.toDouble(),
      ));
    }
    final denominator = method['denominator'];
    final version = method['version'];
    if ((!indicator && (denominator == null || version == null)) ||
        (denominator != null && (denominator is! String || denominator.trim().isEmpty)) ||
        (version != null && (version is! String || version.trim().isEmpty))) {
      throw const FormatException('Metodología inválida');
    }
    return AskSource(
      id: id, title: _string(json['title']), dimension: dimension,
      variable: variable, categories: List.unmodifiable(categories),
      isIndicator: indicator, nValid: nValid, nSample: nSample, minimum: minimum,
      denominator: denominator as String?, methodologyVersion: version as String?,
      population: population, weighted: weighted,
    );
  }
}

class AskResponse {
  const AskResponse({
    required this.answer, required this.kind,
    this.version = 1, this.presentation = AskPresentation.text,
    this.citations = const [], this.retrievedSourceIds = const [],
    this.sources = const [], this.followups = const [],
    this.observations = const [], this.recommendations = const [],
  });
  final String answer;
  final int version;
  final AskKind kind;
  final AskPresentation presentation;
  final List<String> citations;
  final List<String> retrievedSourceIds;
  final List<AskSource> sources;
  final List<String> followups;
  final List<String> observations;
  final List<String> recommendations;

  factory AskResponse.fromJson(Object? value) {
    final json = _object(value);
    final answer = _string(json['answer']);
    final citations = _strings(json['citations'], maximum: 8);
    final retrieved = _strings(json['retrieved_source_ids'], maximum: 8);
    if (citations.any((id) => !retrieved.contains(id))) {
      throw const FormatException('Fuentes ajenas a la consulta');
    }
    if (!json.containsKey('response_version')) {
      // V1 llega como texto armado por el servidor; se reordena como evidencia
      // solo si coincide exactamente con su plantilla.
      final legacy = readLegacyAnswer(answer, citations, retrieved);
      return AskResponse(answer: legacy.text,
        kind: citations.isEmpty ? AskKind.insufficient : AskKind.statistical,
        presentation: legacy.sources.isEmpty ? AskPresentation.text : AskPresentation.bar,
        citations: citations, retrievedSourceIds: retrieved, sources: legacy.sources);
    }
    if (json['response_version'] != 2 ||
        !const ['conversation', 'statistical', 'clarification', 'unsupported', 'insufficient']
            .contains(json['kind']) ||
        !const ['text', 'bar', 'table'].contains(json['presentation']) ||
        json['sources'] is! List) {
      throw const FormatException('Versión o respuesta inválida');
    }
    final sources = (json['sources'] as List).map(AskSource.fromJson).toList();
    final ids = sources.map((s) => s.id).toList();
    final kind = AskKind.values.byName(json['kind'] as String);
    if (ids.toSet().length != ids.length || ids.length != citations.length ||
        ids.any((id) => !citations.contains(id)) ||
        (kind == AskKind.statistical && sources.isEmpty) ||
        (kind != AskKind.statistical && sources.isNotEmpty)) {
      throw const FormatException('Evidencia inconsistente');
    }
    final observations = _strings(json['observations'] ?? [], maximum: 8);
    final recommendations = _strings(json['recommendations'] ?? [], maximum: 3);
    if (kind != AskKind.statistical &&
        (observations.isNotEmpty || recommendations.isNotEmpty ||
         json['presentation'] != 'text')) {
      throw const FormatException('Análisis sin evidencia');
    }
    return AskResponse(
      answer: answer, version: 2, kind: kind,
      presentation: AskPresentation.values.byName(json['presentation'] as String),
      citations: citations, retrievedSourceIds: retrieved,
      sources: List.unmodifiable(sources),
      followups: _strings(json['followups'], maximum: 3),
      observations: observations, recommendations: recommendations,
    );
  }
}

Map<dynamic, dynamic> _object(Object? value) {
  if (value is! Map) throw const FormatException('Se esperaba un objeto');
  return value;
}

String _string(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('Texto inválido');
  }
  return value;
}

List<String> _strings(Object? value, {required int maximum}) {
  if (value is! List || value.length > maximum) {
    throw const FormatException('Lista inválida');
  }
  final result = value.map(_string).toList(growable: false);
  if (result.toSet().length != result.length) {
    throw const FormatException('Elementos duplicados');
  }
  return List.unmodifiable(result);
}
