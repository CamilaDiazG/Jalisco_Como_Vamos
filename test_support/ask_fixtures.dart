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

const _legacyContext =
    'Encuesta de juventudes 2026. AMG; todos los municipios y edades disponibles; '
    'porcentajes ponderados. ';
const legacyIndicatorId =
    'jcv:juventudes2026:v1:AMG:municipio%3Dall:edad%3Dall:bienestar:fixture_indicador';

/// Respuesta V1 con la plantilla real del servicio y cifras sintéticas.
/// [kind]: 'indicador', 'distribucion' (con denominador y metodología) o
/// 'fuera_de_plantilla' (debe caer en texto limpio, sin gráfica).
Map<String, dynamic> legacyFixture({String kind = 'indicador'}) {
  switch (kind) {
    case 'distribucion':
      return {
        'answer': '${_legacyContext}Categorías sintéticas de prueba. '
            'Categoría sintética A: 55.5%. Categoría sintética B: 30%. '
            'Categoría sintética C: 14.5%. n válido=100; n muestra=120. '
            'Denominador: Denominador sintético. Metodología: fixture-no-estadistica-real. '
            '[$fixtureSourceId]',
        'citations': [fixtureSourceId],
        'retrieved_source_ids': [fixtureSourceId, 'otra-fuente'],
      };
    case 'fuera_de_plantilla':
      return {
        'answer': '${_legacyContext}Texto sintético que no sigue la plantilla. [$fixtureSourceId]',
        'citations': [fixtureSourceId],
        'retrieved_source_ids': [fixtureSourceId],
      };
    default:
      return {
        'answer': '${_legacyContext}indicador sintético. Etiqueta sintética positiva: 60%. '
            'n válido=100; n muestra=120. [$legacyIndicatorId]',
        'citations': [legacyIndicatorId],
        'retrieved_source_ids': [legacyIndicatorId],
      };
  }
}

Map<String, dynamic> copyFixture(Map<String, dynamic> value) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);
