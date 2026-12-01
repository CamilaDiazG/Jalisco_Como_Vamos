import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/data/jcv_api.dart';
import 'package:jalisco_como_vamos/screens/dimension_contenido.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dimension_models_test.dart' show categoria, dimension, pregunta;

// Responde por fuente sin red ni sesión.
class FakeJcvApi implements JcvApi {
  FakeJcvApi(this.respuestas);
  final Map<String, Object> respuestas;

  @override
  SupabaseClient get client => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> catalogos() => throw UnimplementedError();

  @override
  Future<List<IndicadorJcv>> resumen({
    String fuente = 'AMG',
    int? municipio,
    int? grupoEdad,
  }) => throw UnimplementedError();

  @override
  Future<DimensionDetalle> dimension({
    String dimension = 'salud',
    String fuente = 'AMG',
    int? municipio,
    int? grupoEdad,
  }) async {
    final r = respuestas[fuente]!;
    if (r is Exception) throw r;
    return r as DimensionDetalle;
  }
}

final amgSuprimida = DimensionDetalle.fromJson(
  dimension([
    pregunta(
      estado: 'muestra_insuficiente',
      nMuestra: 23,
      nValidas: 23,
      categorias: [categoria(null)],
    ),
  ]),
);

final amgPublicable = DimensionDetalle.fromJson(dimension([pregunta()]));

final tecSinDatos = DimensionDetalle.fromJson(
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

Future<void> mostrar(
  WidgetTester tester,
  Map<String, Object> respuestas, {
  String fuente = 'AMG',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: DimensionContenido(
            api: FakeJcvApi(respuestas),
            dimension: 'salud',
            fuente: fuente,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('una muestra insuficiente no muestra ningún porcentaje', (
    tester,
  ) async {
    await mostrar(tester, {'AMG': amgSuprimida});
    expect(
      find.text(
        'Muestra insuficiente: no se publican porcentajes con menos de 30 respuestas válidas.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('Tec sin datos se dice así, nunca como 0 %', (tester) async {
    await mostrar(tester, {'TEC': tecSinDatos}, fuente: 'TEC');
    expect(find.text('Todavía no hay datos Tec de Salud'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('comparar muestra AMG con cifras y Tec vacío con su aviso', (
    tester,
  ) async {
    await mostrar(tester, {
      'AMG': amgPublicable,
      'TEC': tecSinDatos,
    }, fuente: 'COMPARAR');
    expect(find.text('Salud · AMG'), findsOneWidget);
    expect(find.text('Salud · Tec'), findsOneWidget);
    expect(find.text('60.50%'), findsOneWidget);
    expect(find.text('Todavía no hay datos Tec de Salud'), findsOneWidget);
    expect(find.textContaining('No equivale a una muestra representativa'), findsOneWidget);
  });

  testWidgets('sin permiso de lector muestra el aviso y permite reintentar', (
    tester,
  ) async {
    await mostrar(tester, {
      'AMG': const PostgrestException(message: 'denied', code: '42501'),
    });
    expect(find.text('Tu cuenta aún no tiene acceso'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });
}
