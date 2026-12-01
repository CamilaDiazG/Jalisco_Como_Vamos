import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colores de la marca. El azul es el único acento de interfaz;
/// rojo y amarillo se reservan para datos y alertas.
abstract class Marca {
  static const azul = Color(0xFF003E79);
  static const rojo = Color(0xFFED1849);
  static const amarillo = Color(0xFFFFC425);
  static const lima = Color(0xFFD5E04D);
  static const naranja = Color(0xFFF8981D);

  static const tinta = Color(0xFF0F1B2D);
  static const secundario = Color(0xFF52627A);
  static const fondo = Colors.white;
  static const superficie = Color(0xFFF5F7FA);
  static const borde = Color(0xFFDCE3EC);
  static const bordeCampo = Color(0xFFB9C4D2);
  static const azulClaro = Color(0xFFE8EFF7);
  static const amarilloClaro = Color(0xFFFFF5D2);
  static const error = Color(0xFFB3123E);
  static const errorClaro = Color(0xFFFDECEF);

  /// Escala Likert de 5 niveles, del desacuerdo al acuerdo, y "No responde".
  static const likert = [
    Color(0xFFC8D6E8),
    Color(0xFF94B0D1),
    Color(0xFF5F87B7),
    Color(0xFF2E5F98),
    Color(0xFF003E79),
  ];
  static const noResponde = Color(0xFFD9DDE3);

  /// AMG y Tec en comparaciones.
  static const serieAmg = azul;
  static const serieTec = rojo;
}

/// Espaciado en múltiplos de 4.
abstract class Espacio {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

/// Un solo radio de esquina para toda la app.
const radio = 12.0;
final bordeRedondo = BorderRadius.circular(radio);

/// Movimiento: 200 a 400 ms con curvas del sistema.
abstract class Movimiento {
  static const corto = Duration(milliseconds: 200);
  static const medio = Duration(milliseconds: 300);
  static const largo = Duration(milliseconds: 400);
  static const entrada = Curves.easeOutCubic;
  static const salida = Curves.easeInCubic;
}

TextStyle estilo(
  double size, {
  FontWeight peso = FontWeight.w400,
  Color color = Marca.tinta,
}) {
  return GoogleFonts.figtree(
    fontSize: size,
    fontWeight: peso,
    color: color,
    height: 1.35,
  );
}

/// Números grandes de indicadores, con cifras de ancho fijo para que no
/// salten mientras cuentan.
TextStyle estiloNumero(double size, {Color color = Marca.tinta}) {
  return GoogleFonts.figtree(
    fontSize: size,
    fontWeight: FontWeight.w800,
    color: color,
    height: 1.05,
    letterSpacing: -0.5,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

ThemeData temaJcv() {
  final esquema = ColorScheme.fromSeed(
    seedColor: Marca.azul,
    primary: Marca.azul,
    onPrimary: Colors.white,
    secondary: Marca.azul,
    error: Marca.error,
    surface: Colors.white,
    onSurface: Marca.tinta,
    onSurfaceVariant: Marca.secundario,
    outline: Marca.bordeCampo,
    outlineVariant: Marca.borde,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Marca.superficie,
    surfaceContainer: Marca.superficie,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    scaffoldBackgroundColor: Marca.fondo,
  );
  final forma = RoundedRectangleBorder(borderRadius: bordeRedondo);
  final transicion = PageTransitionsTheme(
    builders: {
      for (final plataforma in TargetPlatform.values)
        plataforma: const FadeForwardsPageTransitionsBuilder(),
    },
  );

  return base.copyWith(
    textTheme: GoogleFonts.figtreeTextTheme(base.textTheme).apply(
      bodyColor: Marca.tinta,
      displayColor: Marca.tinta,
    ),
    pageTransitionsTheme: transicion,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Marca.tinta,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: false,
      titleTextStyle: estilo(18, peso: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Marca.azul,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Marca.azul.withValues(alpha: 0.85),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        textStyle: estilo(16, peso: FontWeight.w700),
        shape: forma,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Marca.azul,
        side: const BorderSide(color: Marca.borde),
        minimumSize: const Size(0, 48),
        textStyle: estilo(15, peso: FontWeight.w600),
        shape: forma,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Marca.azul,
        minimumSize: const Size(48, 48),
        textStyle: estilo(14, peso: FontWeight.w600),
        shape: forma,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: estilo(15, color: Marca.secundario),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: bordeRedondo,
        borderSide: const BorderSide(color: Marca.bordeCampo),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: bordeRedondo,
        borderSide: const BorderSide(color: Marca.bordeCampo),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: bordeRedondo,
        borderSide: const BorderSide(color: Marca.azul, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: bordeRedondo,
        borderSide: const BorderSide(color: Marca.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: bordeRedondo,
        borderSide: const BorderSide(color: Marca.error, width: 2),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: bordeRedondo,
        borderSide: BorderSide.none,
      ),
      errorStyle: estilo(13, color: Marca.error),
      errorMaxLines: 3,
    ),
    chipTheme: ChipThemeData(
      shape: forma,
      side: const BorderSide(color: Marca.borde),
      labelStyle: estilo(14, peso: FontWeight.w600, color: Marca.azul),
      selectedColor: Marca.azul,
      backgroundColor: Colors.white,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Marca.borde,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(radio * 2)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Marca.azulClaro,
      elevation: 0,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (estados) => estilo(
          12,
          peso: estados.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: estados.contains(WidgetState.selected)
              ? Marca.azul
              : Marca.secundario,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (estados) => IconThemeData(
          color: estados.contains(WidgetState.selected)
              ? Marca.azul
              : Marca.secundario,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Marca.tinta,
      contentTextStyle: estilo(14, color: Colors.white),
      shape: forma,
    ),
    dividerTheme: const DividerThemeData(color: Marca.borde, space: 1),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Marca.azul,
      linearTrackColor: Marca.azulClaro,
    ),
  );
}
