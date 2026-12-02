import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/screens/dashboard_page.dart' show dimensiones;
import 'package:jalisco_como_vamos/screens/tarjeta_dimension.dart';

void main() {
  Future<int Function()> montar(WidgetTester tester, {String nombre = 'Salud'}) async {
    var toques = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 180,
            child: TarjetaDimension(nombre: nombre, alPulsar: () => toques++),
          ),
        ),
      ),
    ));
    await tester.pump();
    return () => toques;
  }

  double escala(WidgetTester tester) =>
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

  testWidgets('muestra su arte y se anuncia como botón con el nombre', (tester) async {
    final handle = tester.ensureSemantics();
    await montar(tester);
    expect(find.byType(Image), findsOneWidget);
    expect(find.bySemanticsLabel('Salud'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Salud')),
      matchesSemantics(label: 'Salud', isButton: true, hasTapAction: true,
        isFocusable: true, hasFocusAction: true, hasEnabledState: false),
    );
    handle.dispose();
  });

  testWidgets('un toque ejecuta la acción una sola vez', (tester) async {
    final toques = await montar(tester);
    await tester.tap(find.byType(TarjetaDimension));
    await tester.pumpAndSettle();
    expect(toques(), 1);
  });

  testWidgets('al pasar el cursor se eleva y al salir regresa', (tester) async {
    await montar(tester);
    expect(escala(tester), 1);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(TarjetaDimension)));
    await tester.pumpAndSettle();
    expect(escala(tester), 1.04);
    final deslizamiento = tester.widget<AnimatedSlide>(find.byType(AnimatedSlide));
    expect(deslizamiento.offset.dy, lessThan(0));
    await mouse.moveTo(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(escala(tester), 1);
  });

  testWidgets('presionada se hunde y suelta regresa', (tester) async {
    await montar(tester);
    final dedo = await tester.startGesture(tester.getCenter(find.byType(TarjetaDimension)));
    await tester.pumpAndSettle();
    expect(escala(tester), 0.97);
    await dedo.up();
    await tester.pumpAndSettle();
    expect(escala(tester), 1);
  });

  testWidgets('con teclado se enfoca, se eleva y Enter la activa', (tester) async {
    final toques = await montar(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(escala(tester), 1.04);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(toques(), 1);
  });

  testWidgets('con movimiento reducido no anima', (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 180,
            child: TarjetaDimension(nombre: 'Salud', alPulsar: () {}),
          ),
        ),
      ),
    ));
    final dedo = await tester.startGesture(tester.getCenter(find.byType(TarjetaDimension)));
    await tester.pump();
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).duration, Duration.zero);
    await dedo.up();
    await tester.pumpAndSettle();
  });

  testWidgets('un nombre sin arte no dibuja nada', (tester) async {
    await montar(tester, nombre: 'Inventada');
    expect(find.byType(Image), findsNothing);
  });

  test('las 8 dimensiones del inicio tienen arte', () {
    final nombres = dimensiones.map((d) => d.$1).toSet();
    expect(artesDimension.keys.toSet(), nombres);
    expect(nombres, hasLength(8));
  });
}
