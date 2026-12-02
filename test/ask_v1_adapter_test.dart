import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/data/ask_models.dart';
import 'package:jalisco_como_vamos/data/ask_v1_adapter.dart';

const _prefix =
    'Encuesta de juventudes 2026. AMG; todos los municipios y edades disponibles; '
    'porcentajes ponderados. ';

String _id(String dimension, String variable) =>
    'jcv:juventudes2026:v1:AMG:municipio%3Dall:edad%3Dall:$dimension:$variable';

// Texto exacto de la captura: indicador de bienestar.
final _felicidadId = _id('bienestar', 'Q_8');
final _felicidad =
    '${_prefix}felicidad. Algo o muy feliz: 88.24%. n válido=1205; n muestra=1207. [$_felicidadId]';

final _saludId = _id('salud', 'Q_21');
final _salud =
    '${_prefix}Acceso a servicios de salud. Sí: 71.5%. No: 25%. No responde: 3.5%. '
    'n válido=1180; n muestra=1207. Denominador: Total de la muestra. '
    'Metodología: v1. [$_saludId]';

void main() {
  test('la captura: indicador de bienestar se convierte en evidencia', () {
    final result = readLegacyAnswer(_felicidad, [_felicidadId], [_felicidadId]);
    expect(result.text, isEmpty);
    expect(result.sources, hasLength(1));
    final source = result.sources.single;
    expect(source.id, _felicidadId);
    expect(source.title, 'Felicidad');
    expect(source.dimension, 'bienestar');
    expect(source.variable, 'Q_8');
    expect(source.isIndicator, isTrue);
    expect(source.categories.single.etiqueta, 'Algo o muy feliz');
    expect(source.categories.single.porcentaje, 88.24);
    expect(source.nValid, 1205);
    expect(source.nSample, 1207);
    expect(source.minimum, isNull);
    expect(source.denominator, isNull);
  });

  test('distribución con varias categorías, denominador y metodología', () {
    final result = readLegacyAnswer(_salud, [_saludId], [_saludId]);
    final source = result.sources.single;
    expect(source.title, 'Acceso a servicios de salud');
    expect(source.isIndicator, isFalse);
    expect(source.categories.map((c) => c.etiqueta), ['Sí', 'No', 'No responde']);
    expect(source.categories.map((c) => c.porcentaje), [71.5, 25.0, 3.5]);
    expect(source.denominator, 'Total de la muestra');
    expect(source.methodologyVersion, 'v1');
  });

  test('dos fuentes citadas se muestran como dos evidencias', () {
    final result = readLegacyAnswer(
      '$_felicidad\n\n$_salud', [_felicidadId, _saludId], [_felicidadId, _saludId, 'otra'],
    );
    expect(result.sources.map((s) => s.id), [_felicidadId, _saludId]);
  });

  test('texto fuera de plantilla: sin gráfica y sin id ni prefijo', () {
    const raw = '${_prefix}Algo distinto sin porcentajes. [jcv:x]';
    final result = readLegacyAnswer(raw, ['jcv:x'], ['jcv:x']);
    expect(result.sources, isEmpty);
    expect(result.text, 'Algo distinto sin porcentajes.');
    expect(result.text, isNot(contains('[jcv')));
  });

  test('id de otro alcance (municipio) no se convierte en evidencia', () {
    final other = 'jcv:juventudes2026:v1:AMG:municipio%3Dzapopan:edad%3Dall:bienestar:Q_8';
    final text = _felicidad.replaceAll(_felicidadId, other);
    final result = readLegacyAnswer(text, [other], [other]);
    expect(result.sources, isEmpty);
    expect(result.text, isNot(contains('jcv:')));
  });

  test('id citado pero no recuperado se rechaza', () {
    final result = readLegacyAnswer(_felicidad, [_felicidadId], ['otro']);
    expect(result.sources, isEmpty);
  });

  test('si las citas no coinciden con los párrafos no se muestra gráfica', () {
    final result = readLegacyAnswer(_felicidad, [_felicidadId, _saludId], [_felicidadId, _saludId]);
    expect(result.sources, isEmpty);
  });

  test('porcentaje fuera de rango, muestra pequeña o sin metodología se rechazan', () {
    final over = _felicidad.replaceAll('88.24%', '188.24%');
    expect(readLegacyAnswer(over, [_felicidadId], [_felicidadId]).sources, isEmpty);
    final small = _felicidad.replaceAll('n válido=1205', 'n válido=12');
    expect(readLegacyAnswer(small, [_felicidadId], [_felicidadId]).sources, isEmpty);
    final inverted = _felicidad.replaceAll('n válido=1205', 'n válido=1300');
    expect(readLegacyAnswer(inverted, [_felicidadId], [_felicidadId]).sources, isEmpty);
    final noMethod = _salud.replaceAll(' Denominador: Total de la muestra. Metodología: v1.', '');
    expect(readLegacyAnswer(noMethod, [_saludId], [_saludId]).sources, isEmpty);
  });

  test('categorías que no son contiguas a la cola no se interpretan', () {
    final broken = _salud.replaceAll('No: 25%.', 'No: 25%. Nota aparte.');
    expect(readLegacyAnswer(broken, [_saludId], [_saludId]).sources, isEmpty);
  });

  test('la abstención no cambia', () {
    const abstention = 'No tengo datos suficientes en las fuentes disponibles para responder.';
    final result = readLegacyAnswer(abstention, const [], const ['x']);
    expect(result.text, abstention);
    expect(result.sources, isEmpty);
  });

  test('AskResponse.fromJson V1 entrega gráfica sin texto crudo', () {
    final response = AskResponse.fromJson({
      'answer': _felicidad,
      'citations': [_felicidadId],
      'retrieved_source_ids': [_felicidadId],
    });
    expect(response.version, 1);
    expect(response.kind, AskKind.statistical);
    expect(response.presentation, AskPresentation.bar);
    expect(response.answer, isEmpty);
    expect(response.sources.single.title, 'Felicidad');
    expect(response.citations, [_felicidadId]);
  });

  test('nombres legibles', () {
    expect(askDimensionLabel('hogar_familia'), 'Hogar y familia');
    expect(askDimensionLabel('desconocida'), 'desconocida');
    expect(askDisplayTitle('salud_mental'), 'Salud mental');
    expect(askDisplayTitle('acceso a internet'), 'Acceso a internet');
  });
}
