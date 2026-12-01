import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/screens/account_page.dart';

// Abre el panel real y guarda lo que devuelve al cerrarse.
Future<List<bool?>> abrirDialogo(WidgetTester tester) async {
  final resultados = <bool?>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => resultados.add(
            await showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const DeleteAccountDialog(),
            ),
          ),
          child: const Text('abrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return resultados;
}

FilledButton botonEliminar(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Eliminar'));

void main() {
  testWidgets('Eliminar queda deshabilitado hasta escribir ELIMINAR exacto', (
    tester,
  ) async {
    await abrirDialogo(tester);
    expect(botonEliminar(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'eliminar');
    await tester.pump();
    expect(botonEliminar(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'ELIMINAR');
    await tester.pump();
    expect(botonEliminar(tester).onPressed, isNotNull);
  });

  testWidgets('Cancelar devuelve false aunque ya se haya escrito ELIMINAR', (
    tester,
  ) async {
    final resultados = await abrirDialogo(tester);
    await tester.enterText(find.byType(TextField), 'ELIMINAR');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(resultados, [false]);
  });

  testWidgets('Eliminar devuelve true solo tras confirmar', (tester) async {
    final resultados = await abrirDialogo(tester);
    await tester.enterText(find.byType(TextField), 'ELIMINAR');
    await tester.pump();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(resultados, [true]);
  });

  testWidgets('el aviso no promete que Stripe olvide los datos del pago', (
    tester,
  ) async {
    await abrirDialogo(tester);
    expect(find.textContaining('Stripe'), findsOneWidget);
    expect(find.textContaining('sin estar ligados a ti'), findsNothing);
  });
}
