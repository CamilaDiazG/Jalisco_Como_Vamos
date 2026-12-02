import 'dimension_models.dart';
import 'ask_models.dart';

/// Nombres legibles de las dimensiones de la encuesta.
const _dimensionLabels = {
  'bienestar': 'Bienestar subjetivo',
  'bienestar_subjetivo': 'Bienestar subjetivo',
  'educacion_trabajo': 'Educación y trabajo',
  'salud': 'Salud',
  'seguridad': 'Seguridad',
  'tiempo_libre': 'Tiempo libre',
  'hogar_familia': 'Hogar y familia',
  'comunidad': 'Comunidad',
  'transporte': 'Transporte',
};

/// Los indicadores de bienestar llegan con su identificador interno.
const _indicatorTitles = {
  'satisfaccion_vida': 'Satisfacción con la vida',
  'felicidad': 'Felicidad',
  'salud_mental': 'Salud mental',
};

String askDimensionLabel(String dimension) =>
    _dimensionLabels[dimension] ?? dimension;

/// Título para mostrar: nombre legible del indicador o primera letra en mayúscula.
String askDisplayTitle(String title) {
  final clean = title.trim();
  final known = _indicatorTitles[clean];
  if (known != null) return known;
  if (clean.isEmpty) return clean;
  return clean[0].toUpperCase() + clean.substring(1);
}

/// Lo que se puede mostrar de una respuesta V1.
///
/// Con [sources] no vacío, el texto crudo ya está representado como evidencia
/// estructurada y [text] queda vacío. Si el texto no coincide exactamente con la
/// plantilla del servicio, [sources] queda vacío y [text] es el texto limpio.
class LegacyAnswer {
  const LegacyAnswer({required this.text, this.sources = const []});
  final String text;
  final List<AskSource> sources;
}

const _contextAmg =
    'Encuesta de juventudes 2026. AMG; todos los municipios y edades disponibles; '
    'porcentajes ponderados. ';
const _contextTec =
    'Encuesta de juventudes 2026. TEC; muestra voluntaria; '
    'porcentajes sin ponderar. ';
final _idTail = RegExp(r'\s*\[(jcv:[^\]\s]+)\]\s*$');
final _paragraph = RegExp(
  r'^(.+?) n válido=(\d+); n muestra=(\d+)\.'
  r'(?: Denominador: (.+)\. Metodología: (.+)\.)?$',
);
final _fact = RegExp(r'([^.:]+?): (\d+(?:\.\d+)?)%\.(?: |$)');

/// Reordena la respuesta V1 sin inventar nada: solo se construye evidencia si
/// cada párrafo cumple la plantilla del servicio, su id es una agregación AMG
/// o TEC publicada y pertenece a las fuentes citadas y recuperadas.
LegacyAnswer readLegacyAnswer(
  String answer,
  List<String> citations,
  List<String> retrieved,
) {
  final paragraphs = answer
      .split('\n\n')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final cleaned = paragraphs
      .map((p) => p
          .replaceFirst(_idTail, '')
          .replaceFirst(_contextAmg, '')
          .replaceFirst(_contextTec, '')
          .trim())
      .where((p) => p.isNotEmpty)
      .join('\n\n');
  final fallback = LegacyAnswer(text: cleaned.isEmpty ? answer : cleaned);
  if (citations.isEmpty || paragraphs.isEmpty) return fallback;

  final sources = <AskSource>[];
  for (final paragraph in paragraphs) {
    final source = _readParagraph(paragraph, citations, retrieved);
    if (source == null) return fallback;
    sources.add(source);
  }
  final ids = sources.map((s) => s.id).toList();
  if (ids.toSet().length != ids.length ||
      ids.length != citations.length ||
      citations.any((id) => !ids.contains(id))) {
    return fallback;
  }
  return LegacyAnswer(text: '', sources: List.unmodifiable(sources));
}

AskSource? _readParagraph(
  String paragraph,
  List<String> citations,
  List<String> retrieved,
) {
  final idMatch = _idTail.firstMatch(paragraph);
  if (idMatch == null) return null;
  final id = idMatch.group(1)!;
  if (!citations.contains(id) || !retrieved.contains(id)) return null;
  final ref = _readId(id);
  if (ref == null) return null;
  final prefix = ref.population == 'TEC' ? _contextTec : _contextAmg;
  if (!paragraph.startsWith(prefix)) return null;

  final body = paragraph.substring(prefix.length, idMatch.start).trim();
  final match = _paragraph.firstMatch(body);
  if (match == null) return null;
  final nValid = int.parse(match.group(2)!);
  final nSample = int.parse(match.group(3)!);
  final denominator = match.group(4)?.trim();
  final version = match.group(5)?.trim();
  final indicator = ref.dimension == 'bienestar';
  if (nValid < 30 || nSample < nValid) return null;
  if (!indicator &&
      (denominator == null || denominator.isEmpty ||
       version == null || version.isEmpty)) {
    return null;
  }

  // "Título. Etiqueta: 12.5%. Otra: 3%." La cola debe ser solo hechos contiguos.
  final head = match.group(1)!;
  final facts = _fact.allMatches(head).toList();
  if (facts.isEmpty) return null;
  var cursor = facts.first.start;
  for (final fact in facts) {
    if (fact.start != cursor) return null;
    cursor = fact.end;
  }
  if (cursor != head.length) return null;
  final title = head.substring(0, facts.first.start).trim().replaceFirst(RegExp(r'\.$'), '').trim();
  if (title.isEmpty || (indicator && facts.length != 1)) return null;

  final categories = <CategoriaDistribucion>[];
  for (var i = 0; i < facts.length; i++) {
    final label = facts[i].group(1)!.trim();
    final value = double.parse(facts[i].group(2)!);
    if (label.isEmpty || !value.isFinite || value < 0 || value > 100) return null;
    categories.add(CategoriaDistribucion(
      codigo: i, etiqueta: label, esAusencia: false, porcentaje: value,
    ));
  }
  return AskSource(
    id: id, title: askDisplayTitle(title), dimension: ref.dimension,
    variable: ref.variable, categories: List.unmodifiable(categories),
    isIndicator: indicator, nValid: nValid, nSample: nSample,
    // El servicio V1 no informa el umbral: no se inventa.
    minimum: null, denominator: denominator, methodologyVersion: version,
    population: ref.population, weighted: ref.population == 'AMG',
  );
}

({String population, String dimension, String variable})? _readId(String id) {
  final parts = id.split(':');
  if (parts.length != 8) return null;
  final decoded = <String>[];
  for (final part in parts) {
    try {
      decoded.add(Uri.decodeComponent(part));
    } on FormatException {
      return null;
    }
  }
  if (decoded[0] != 'jcv' ||
      decoded[1] != 'juventudes2026' ||
      decoded[2] != 'v1' ||
      (decoded[3] != 'AMG' && decoded[3] != 'TEC') ||
      decoded[4] != 'municipio=all' ||
      decoded[5] != 'edad=all') {
    return null;
  }
  final population = decoded[3];
  final dimension = decoded[6];
  final variable = decoded[7];
  if (!_dimensionLabels.containsKey(dimension) || variable.isEmpty) return null;
  final canonical = [
    'jcv', 'juventudes2026', 'v1', population, 'municipio=all', 'edad=all',
    dimension, variable,
  ].map(Uri.encodeComponent).join(':');
  return canonical == id
      ? (population: population, dimension: dimension, variable: variable)
      : null;
}
