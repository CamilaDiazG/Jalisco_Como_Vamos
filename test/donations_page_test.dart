import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/data/donations_api.dart';
import 'package:jalisco_como_vamos/screens/donations_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Cuenta las llamadas a create-donation-intent sin red.
class FakeDonationsApi implements DonationsApi {
  FakeDonationsApi({this.remoteKey});

  final String? remoteKey;
  int intentos = 0;

  @override
  SupabaseClient get client => throw UnimplementedError();

  @override
  Future<String?> publishableKey() async => remoteKey;

  @override
  Future<String> createIntent({
    required String attemptId,
    required int amountMxn,
    required bool sendReceipt,
  }) async {
    intentos++;
    return 'secreto';
  }

  @override
  Future<String?> status(String attemptId) async => null;

  @override
  Future<List<DonationRecord>> history() async => const [];
}

Future<FakeDonationsApi> abrir(
  WidgetTester tester, {
  String stripeKey = 'pk_test_x',
  String? remoteKey,
}) async {
  // Pantalla alta: el ListView no construye lo que queda fuera de vista.
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeDonationsApi(remoteKey: remoteKey);
  await tester.pumpWidget(
    MaterialApp(home: DonationsPage(api: api, stripeKey: stripeKey)),
  );
  await tester.pumpAndSettle();
  return api;
}

Future<void> donar(WidgetTester tester, String monto) async {
  await tester.enterText(find.byType(TextField), monto);
  await tester.tap(find.text('Continuar al pago'));
  await tester.pump();
}

void main() {
  for (final monto in ['19', '10001', '0']) {
    testWidgets('un monto de \$$monto no llega a la API', (tester) async {
      final api = await abrir(tester);
      await donar(tester, monto);
      expect(find.text(r'Elige un monto entre $20 y $10,000 MXN.'), findsOneWidget);
      expect(api.intentos, 0);
    });
  }

  testWidgets('sin clave pk_test_ no se intenta cobrar', (tester) async {
    final api = await abrir(tester, stripeKey: 'pk_live_x');
    expect(
      find.textContaining('no se realizará ningún cobro'),
      findsOneWidget,
    );
    await donar(tester, '200');
    expect(find.text('Donativos de prueba no configurados todavía.'), findsOneWidget);
    expect(api.intentos, 0);
  });

  testWidgets('carga clave pk_test_ remota cuando falta dart-define', (tester) async {
    await abrir(tester, stripeKey: '', remoteKey: 'pk_test_from_backend');
    expect(find.textContaining('no se realizará ningún cobro'), findsNothing);
  });

  testWidgets('historial vacío se explica', (tester) async {
    await abrir(tester);
    expect(find.text('Todavía no hay donativos en esta cuenta.'), findsOneWidget);
  });
}
