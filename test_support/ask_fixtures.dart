import 'dart:convert';

/// Synthetic fixtures for local tests/preview only. Never import from lib/.
const fixtureSourceId = 'jcv:juventudes2026:v1:AMG:municipio%3Dall:edad%3Dall:salud:fixture_salud';

Map<String, dynamic> structuredFixture({String presentation = 'bar'}) => {
  'response_version': 2,
  'answer': 'Ejemplo sintético para verificar la interfaz. No son resultados de la encuesta.',
  'kind': 'statistical', 'presentation': presentation,
  'citations': [fixtureSourceId], 'retrieved_source_ids': [fixtureSourceId],
  'sources': [{
    'id': fixtureSourceId, 'title': 'Distribución sintética de prueba',
    'dimension': 'salud', 'variable': 'fixture_salud',
    'scope': {'survey': 'juventudes2026', 'population': 'AMG', 'year': 2026,
      'municipality': null, 'age_group': null},
    'data': {'type': 'distribution', 'categories': [
      {'label': 'Categoría sintética A', 'percentage': 60.0},
      {'label': 'Categoría sintética B', 'percentage': 40.0},
    ]},
    'methodology': {'n_valid': 100, 'n_sample': 120, 'minimum_valid': 30,
      'weighted': true, 'denominator': 'Denominador sintético',
      'version': 'fixture-no-estadistica-real'},
  }],
  'observations': ['En este ejemplo sintético, la categoría A representa 60%.'],
  'recommendations': <String>[],
  'followups': ['Muéstralo en una tabla', '¿Cómo se interpreta?', 'Dame recomendaciones'],
};

Map<String, dynamic> copyFixture(Map<String, dynamic> value) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);
