import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/auth/login_page.dart';

// La validación ocurre antes de llamar a Supabase, así que no hace falta red.
Future<void> abrir(WidgetTester tester, {String? aviso}) async {
  await tester.pumpWidget(MaterialApp(home: LoginPage(aviso: aviso)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('campos vacíos muestran qué falta', (tester) async {
    await abrir(tester);
    await tester.ensureVisible(find.text('Entrar'));
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text('Escribe tu correo.'), findsOneWidget);
    expect(find.text('Escribe tu contraseña.'), findsOneWidget);
  });

  testWidgets('un correo sin @ se rechaza', (tester) async {
    await abrir(tester);
    await tester.enterText(find.byType(TextFormField).first, 'correo-sin-arroba');
    await tester.enterText(find.byType(TextFormField).last, 'una-contraseña');
    await tester.ensureVisible(find.text('Entrar'));
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(
      find.text('Revisa tu correo. Debe tener el formato nombre@correo.com.'),
      findsOneWidget,
    );
  });

  testWidgets('muestra el aviso que recibe del AuthGate', (tester) async {
    await abrir(tester, aviso: 'No se pudo recuperar la sesión.');
    expect(find.text('No se pudo recuperar la sesión.'), findsOneWidget);
  });
}
