import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/data/dimension_models.dart';

Map<String, dynamic> categoria(double? porcentaje, {int codigo = 1}) => {
  'codigo': codigo,
  'etiqueta': 'Opción $codigo',
  'es_ausencia': false,
  'porcentaje': porcentaje,
};

Map<String, dynamic> pregunta({
  String estado = 'ok',
  int nMuestra = 1207,
  int nValidas = 1200,
  int minimo = 30,
  String fuente = 'AMG',
  bool ponderado = true,
  List<Map<String, dynamic>>? categorias,
}) => {
  'variable': 'P10',
  'titulo': 'Salud general',
  'texto_original': '¿Cómo calificas tu salud?',
  'estado': estado,
  'n_muestra': nMuestra,
  'n_validas': nValidas,
  'minimo_validas': minimo,
  'fuente': fuente,
  'ponderado': ponderado,
  'version_metodologia': 'v1',
  'denominador': 'Base: total de cuestionarios.',
  'categorias':
      categorias ?? [categoria(60.5), categoria(39.5, codigo: 2)],
};

Map<String, dynamic> dimension(
  List<Map<String, dynamic>> preguntas, {
  String fuente = 'AMG',
}) => {'id': 'salud', 'nombre': 'Salud', 'fuente': fuente, 'preguntas': preguntas};

final inconsistente = throwsA(isA<FormatException>());

void main() {
  test('una distribución válida se puede publicar', () {
    final p = PreguntaDistribucion.fromJson(pregunta());
    expect(p.publicable, isTrue);
    expect(p.categorias.map((c) => c.porcentaje), [60.5, 39.5]);
  });

  test('muestra insuficiente sin porcentajes se acepta, pero no se publica', () {
    final p = PreguntaDistribucion.fromJson(
      pregunta(
        estado: 'muestra_insuficiente',
        nMuestra: 23,
        nValidas: 23,
        categorias: [categoria(null)],
      ),
    );
    expect(p.publicable, isFalse);
  });

  test('falla cerrado si una muestra insuficiente trae porcentajes', () {
    expect(
      () => PreguntaDistribucion.fromJson(
        pregunta(estado: 'muestra_insuficiente', nMuestra: 23, nValidas: 23),
      ),
      inconsistente,
    );
  });

  test('falla cerrado si "ok" tiene menos válidas que el mínimo', () {
    expect(
      () => PreguntaDistribucion.fromJson(pregunta(nMuestra: 29, nValidas: 29)),
      inconsistente,
    );
  });

  test('falla cerrado si el mínimo publicado baja de 30', () {
    expect(() => PreguntaDistribucion.fromJson(pregunta(minimo: 10)), inconsistente);
  });

  test('falla cerrado ante conteos imposibles o porcentajes nulos en "ok"', () {
    expect(
      () => PreguntaDistribucion.fromJson(pregunta(nMuestra: 10, nValidas: 40)),
      inconsistente,
    );
    expect(
      () => PreguntaDistribucion.fromJson(pregunta(estado: 'sin_datos')),
      inconsistente,
    );
    expect(
      () => PreguntaDistribucion.fromJson(
        pregunta(categorias: [categoria(60), categoria(null, codigo: 2)]),
      ),
      inconsistente,
    );
  });

  test('rechaza porcentajes fuera de 0–100', () {
    expect(() => CategoriaDistribucion.fromJson(categoria(100.1)), inconsistente);
    expect(() => CategoriaDistribucion.fromJson(categoria(-1)), inconsistente);
  });

  test('la fuente de la dimensión y de sus preguntas debe coincidir', () {
    expect(
      () => DimensionDetalle.fromJson(dimension([pregunta()], fuente: 'XYZ')),
      inconsistente,
    );
    expect(
      () => DimensionDetalle.fromJson(dimension([pregunta()], fuente: 'TEC')),
      inconsistente,
    );
    expect(
      () => DimensionDetalle.fromJson(dimension([pregunta(ponderado: false)])),
      inconsistente,
    );
    final tec = DimensionDetalle.fromJson(
      dimension([
        pregunta(
          estado: 'sin_datos',
          nMuestra: 0,
          nValidas: 0,
          fuente: 'TEC',
          ponderado: false,
          categorias: [categoria(null)],
        ),
      ], fuente: 'TEC'),
    );
    expect(tec.preguntas.single.publicable, isFalse);
  });
}
