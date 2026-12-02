import 'package:flutter/material.dart';

import 'tema.dart';

/// Abre un panel inferior en lugar de una página nueva o un AlertDialog.
Future<T?> mostrarPanel<T>(
  BuildContext context, {
  required String titulo,
  required WidgetBuilder contenido,
  bool cerrable = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: cerrable,
    enableDrag: cerrable,
    sheetAnimationStyle: const AnimationStyle(
      duration: Movimiento.medio,
      reverseDuration: Movimiento.corto,
    ),
    builder: (panelContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(panelContext).bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Espacio.xl,
          0,
          Espacio.xl,
          Espacio.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(titulo, style: estilo(20, peso: FontWeight.w800)),
                ),
                if (cerrable)
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(panelContext),
                  ),
              ],
            ),
            const SizedBox(height: Espacio.m),
            Builder(builder: contenido),
          ],
        ),
      ),
    ),
  );
}

/// Aviso informativo en panel inferior, reemplaza a los AlertDialog.
Future<void> mostrarAviso(BuildContext context, String titulo, String mensaje) {
  return mostrarPanel<void>(
    context,
    titulo: titulo,
    contenido: (panelContext) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(mensaje, style: estilo(15, color: Marca.secundario)),
        const SizedBox(height: Espacio.xl),
        FilledButton(
          onPressed: () => Navigator.pop(panelContext),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}

/// Etiqueta encima de un campo de texto.
class EtiquetaCampo extends StatelessWidget {
  final String texto;
  const EtiquetaCampo(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Espacio.s),
    child: Text(texto, style: estilo(14, peso: FontWeight.w600)),
  );
}

enum TipoAviso { error, info, exito }

/// Recuadro de estado dentro de la pantalla (error de conexión, avisos).
class AvisoEnLinea extends StatelessWidget {
  final String titulo;
  final String? mensaje;
  final TipoAviso tipo;
  final IconData? icono;

  const AvisoEnLinea({
    super.key,
    required this.titulo,
    this.mensaje,
    this.tipo = TipoAviso.error,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    final (fondo, color, iconoBase) = switch (tipo) {
      TipoAviso.error => (
        Marca.errorClaro,
        Marca.error,
        Icons.cloud_off_outlined,
      ),
      TipoAviso.info => (Marca.azulClaro, Marca.azul, Icons.info_outline),
      TipoAviso.exito => (
        Marca.azulClaro,
        Marca.azul,
        Icons.check_circle_outline,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: AnimatedSize(
        duration: Movimiento.corto,
        curve: Movimiento.entrada,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(Espacio.l),
          decoration: BoxDecoration(color: fondo, borderRadius: bordeRedondo),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono ?? iconoBase, color: color, size: 22),
              const SizedBox(width: Espacio.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: estilo(14, peso: FontWeight.w700, color: color),
                    ),
                    if (mensaje != null) ...[
                      const SizedBox(height: Espacio.xs),
                      Text(mensaje!, style: estilo(14, color: Marca.tinta)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bloque gris que late suavemente mientras carga el contenido real.
class Esqueleto extends StatefulWidget {
  final double? ancho;
  final double alto;
  final double? radioEsquina;

  const Esqueleto({super.key, this.ancho, this.alto = 16, this.radioEsquina});

  @override
  State<Esqueleto> createState() => _EsqueletoState();
}

class _EsqueletoState extends State<Esqueleto>
    with SingleTickerProviderStateMixin {
  late final AnimationController _control = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FadeTransition(
      opacity: Tween(
        begin: 0.45,
        end: 1.0,
      ).animate(CurvedAnimation(parent: _control, curve: Curves.easeInOut)),
      child: Container(
        width: widget.ancho,
        height: widget.alto,
        decoration: BoxDecoration(
          color: Marca.borde,
          borderRadius: BorderRadius.circular(widget.radioEsquina ?? radio / 2),
        ),
      ),
    ),
  );
}

/// Grupo de líneas de esqueleto, anunciado como "Cargando".
class EsqueletoLista extends StatelessWidget {
  final int lineas;
  const EsqueletoLista({super.key, this.lineas = 4});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Cargando',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lineas; i++) ...[
          Esqueleto(ancho: i.isEven ? 220 : 160, alto: 14),
          const SizedBox(height: Espacio.s),
          const Esqueleto(alto: 12),
          const SizedBox(height: Espacio.xl),
        ],
      ],
    ),
  );
}

/// Porcentaje que cuenta hacia arriba al aparecer. Sin dato muestra "—".
class PorcentajeAnimado extends StatelessWidget {
  final double? valor;
  final TextStyle estiloTexto;
  final int decimales;

  const PorcentajeAnimado({
    super.key,
    required this.valor,
    required this.estiloTexto,
    this.decimales = 1,
  });

  @override
  Widget build(BuildContext context) {
    final v = valor;
    if (v == null) return Text('—', style: estiloTexto);
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text('${v.toStringAsFixed(decimales)}%', style: estiloTexto);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: v),
      duration: Movimiento.largo,
      curve: Movimiento.entrada,
      builder: (_, actual, _) => Text(
        '${actual.toStringAsFixed(decimales)}%',
        style: estiloTexto,
        semanticsLabel: '${v.toStringAsFixed(decimales)} por ciento',
      ),
    );
  }
}

/// Barra horizontal que crece hasta su valor. Sin dato queda vacía.
class BarraAnimada extends StatelessWidget {
  final double? valor;
  final Color color;
  final double alto;

  const BarraAnimada({
    super.key,
    required this.valor,
    required this.color,
    this.alto = 10,
  });

  @override
  Widget build(BuildContext context) {
    final destino = ((valor ?? 0) / 100).clamp(0.0, 1.0);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(alto / 2),
        child: Container(
          height: alto,
          color: Marca.superficie,
          alignment: Alignment.centerLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: destino),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : Movimiento.largo,
            curve: Movimiento.entrada,
            builder: (_, factor, _) => FractionallySizedBox(
              widthFactor: factor,
              heightFactor: 1,
              child: ColoredBox(color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Aparece deslizándose apenas hacia arriba; para listas al cargar.
class Aparecer extends StatelessWidget {
  final Widget child;
  final int orden;
  const Aparecer({super.key, required this.child, this.orden = 0});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final retraso = (orden * 40).clamp(0, 200);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Movimiento.medio + Duration(milliseconds: retraso),
      curve: Interval(
        retraso / (Movimiento.medio.inMilliseconds + retraso),
        1,
        curve: Movimiento.entrada,
      ),
      builder: (_, t, hijo) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - t)),
          child: hijo,
        ),
      ),
      child: child,
    );
  }
}

/// Estado vacío o de error a pantalla completa, con una sola acción.
class EstadoPantalla extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String mensaje;
  final String? accion;
  final VoidCallback? alPulsar;

  const EstadoPantalla({
    super.key,
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.accion,
    this.alPulsar,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Espacio.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Marca.azulClaro,
            borderRadius: bordeRedondo,
          ),
          child: Icon(icono, color: Marca.azul),
        ),
        const SizedBox(height: Espacio.l),
        Text(titulo, style: estilo(18, peso: FontWeight.w700)),
        const SizedBox(height: Espacio.s),
        Text(mensaje, style: estilo(15, color: Marca.secundario)),
        if (accion != null && alPulsar != null) ...[
          const SizedBox(height: Espacio.l),
          OutlinedButton(onPressed: alPulsar, child: Text(accion!)),
        ],
      ],
    ),
  );
}

/// Logo de la marca en el tamaño usado en encabezados.
class LogoJcv extends StatelessWidget {
  final double alto;
  const LogoJcv({super.key, this.alto = 36});

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/logo_jaliscocomovamos.png',
    height: alto,
    fit: BoxFit.contain,
    alignment: Alignment.centerLeft,
    semanticLabel: 'Jalisco Cómo Vamos, observatorio ciudadano',
  );
}
