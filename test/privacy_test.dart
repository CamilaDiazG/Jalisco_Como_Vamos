import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/screens/dashboard_page.dart';
import 'package:jalisco_como_vamos/data/jcv_api.dart';
import 'package:jalisco_como_vamos/screens/dimension_contenido.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Api implements JcvApi {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<DimensionDetalle> dimension({String dimension = 'salud',
    String fuente = 'AMG', int? municipio, int? grupoEdad}) async => DimensionDetalle(
    id: dimension, nombre: 'Salud', fuente: fuente, preguntas: [
      PreguntaDistribucion(variable: 'salud', titulo: 'Pregunta suprimida',
        textoOriginal: '', estado: 'muestra_insuficiente', nMuestra: 123,
        nValidas: 17, minimoValidas: 30, fuente: fuente, ponderado: true,
        versionMetodologia: '1', denominador: 'Total', categorias: []),
    ],
  );
}

class _ApiTecFaltante implements JcvApi {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<DimensionDetalle> dimension({String dimension = 'educacion_trabajo',
    String fuente = 'AMG', int? municipio, int? grupoEdad}) async {
    if (fuente == 'TEC') {
      throw const PostgrestException(message: 'Not found', code: 'PGRST202');
    }
    return DimensionDetalle(
      id: dimension,
      nombre: 'Educación y trabajo',
      fuente: 'AMG',
      preguntas: const [
        PreguntaDistribucion(
          variable: 'Q_17',
          titulo: 'Importancia de la educación superior',
          textoOriginal: '',
          estado: 'ok',
          nMuestra: 500,
          nValidas: 500,
          minimoValidas: 30,
          fuente: 'AMG',
          ponderado: true,
          versionMetodologia: '1',
          denominador: 'Total',
          categorias: [
            CategoriaDistribucion(
              codigo: 5,
              etiqueta: 'Total importancia',
              esAusencia: false,
              porcentaje: 60,
            ),
          ],
        ),
      ],
    );
  }
}

Indicadores resumen(String estado, double? valor) => Indicadores([
  for (final id in ['satisfaccion_vida', 'felicidad', 'salud_mental'])
    IndicadorJcv(indicador: id, variable: id, etiquetaPositiva: 'Positiva',
      porcentaje: valor, nMuestra: 123, nValidas: 17,
      porcentajeSinRespuesta: null, estado: estado, ponderado: true, fuente: 'AMG'),
]);

void main() {
  testWidgets('distribución suprimida no revela conteos ni en metodología', (tester) async {
    final api = _Api();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: DimensionContenido(api: api, dimension: 'salud', fuente: 'AMG'),
    ))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Muestra insuficiente'), findsOneWidget);
    expect(find.textContaining('123 cuestionarios'), findsNothing);
    expect(find.textContaining('17 respuestas válidas'), findsNothing);
    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.pumpAndSettle();
    expect(find.textContaining('123'), findsNothing);
    expect(find.textContaining('17 respuestas'), findsNothing);
  });
  for (final estado in ['muestra_insuficiente', 'ok']) {
    testWidgets('oculta conteos con porcentaje no publicable: $estado', (tester) async {
      final datos = resumen(estado, null);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
        child: Column(children: [
          NotaDatos(indicadores: datos),
          const TarjetaIndicador(titulo: 'Felicidad', valor: null,
            descripcion: 'Resultado', nValidas: 17, acento: Colors.blue),
          ComparacionContenido(resumen: ResumenEncuesta(amg: datos, tec: datos)),
        ]),
      ))));
      expect(find.textContaining('123 cuestionarios'), findsNothing);
      expect(find.textContaining('17 respuestas válidas'), findsNothing);
      expect(find.textContaining('conteo no publicable'), findsOneWidget);
    });
  }
  testWidgets('conserva conteo de resultados publicables', (tester) async {
    await tester.pumpWidget(MaterialApp(home: NotaDatos(indicadores: resumen('ok', 50))));
    expect(find.textContaining('123 cuestionarios'), findsOneWidget);
  });
  testWidgets('COMPARAR conserva AMG aunque falte RPC Tec y formatea nombre', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: DimensionContenido(
        api: _ApiTecFaltante(),
        dimension: 'educacion_trabajo',
        fuente: 'COMPARAR',
      ),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Educación y trabajo · AMG'), findsOneWidget);
    expect(find.text('Educación y trabajo · Tec'), findsOneWidget);
    expect(find.text('Todavía no hay datos Tec de Educación y trabajo'), findsOneWidget);
  });
}
