import 'package:flutter/material.dart';

import '../ui/tema.dart';

/// Arte de cada dimensión. Son imágenes de 720 × 504 con su propia sombra y
/// márgenes transparentes; el nombre va dentro del arte.
const artesDimension = {
  'Bienestar subjetivo': 'assets/images/dimension_bienestar.png',
  'Educación y trabajo': 'assets/images/dimension_educacion_trabajo.png',
  'Salud': 'assets/images/dimension_salud.png',
  'Seguridad': 'assets/images/dimension_seguridad.png',
  'Tiempo libre': 'assets/images/dimension_tiempo_libre.png',
  'Hogar y familia': 'assets/images/dimension_hogar_familia.png',
  'Comunidad': 'assets/images/dimension_comunidad.png',
  'Transporte': 'assets/images/dimension_transporte.png',
};

/// Tarjeta de una dimensión con su arte. Al pasar el cursor, al enfocarla con
/// teclado o al presionarla reacciona con una elevación suave.
class TarjetaDimension extends StatefulWidget {
  final String nombre;
  final VoidCallback alPulsar;
  const TarjetaDimension({
    super.key,
    required this.nombre,
    required this.alPulsar,
  });

  @override
  State<TarjetaDimension> createState() => _TarjetaDimensionState();
}

class _TarjetaDimensionState extends State<TarjetaDimension> {
  // Medidas del arte (px). El rectángulo visible es más chico que la imagen.
  static const _anchoImagen = 720.0;
  static const _altoImagen = 504.0;
  static const _anchoVisible = 629.0;
  static const _altoVisible = 395.0;
  // Centro vertical del rectángulo visible; no coincide con el de la imagen.
  static const _centroVisibleY = 233.0;

  bool _hover = false;
  bool _foco = false;
  bool _presionada = false;

  void _presionar(bool valor) {
    if (_presionada != valor) setState(() => _presionada = valor);
  }

  @override
  Widget build(BuildContext context) {
    final arte = artesDimension[widget.nombre];
    if (arte == null) return const SizedBox.shrink();
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    final duracion = sinAnimacion ? Duration.zero : Movimiento.corto;
    final elevada = _hover || _foco;

    return Semantics(
      button: true,
      label: widget.nombre,
      child: FocusableActionDetector(
        // El foco y la activación con teclado van aquí. El hover va en el
        // MouseRegion: este detector lo oculta mientras Flutter cree que la
        // última interacción fue táctil.
        onShowFocusHighlight: (valor) => setState(() => _foco = valor),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.alPulsar();
              return null;
            },
          ),
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.alPulsar,
            onTapDown: (_) => _presionar(true),
            onTapUp: (_) => _presionar(false),
            onTapCancel: () => _presionar(false),
            child: ExcludeSemantics(
              child: LayoutBuilder(
                builder: (context, restricciones) {
                  // La imagen se agranda para que el borde visible llene la celda.
                  final escala = restricciones.maxWidth / _anchoVisible;
                  final ancho = _anchoImagen * escala;
                  final alto = _altoImagen * escala;
                  final altoCelda = _altoVisible * escala;
                  final ajusteY = (_altoImagen / 2 - _centroVisibleY) * escala;
                  return AnimatedSlide(
                    offset: Offset(0, elevada ? -0.03 : 0),
                    duration: duracion,
                    curve: Movimiento.entrada,
                    child: AnimatedScale(
                      scale: _presionada ? 0.97 : (elevada ? 1.04 : 1),
                      duration: duracion,
                      curve: Movimiento.entrada,
                      child: SizedBox(
                        height: altoCelda,
                        child: OverflowBox(
                          minWidth: ancho,
                          maxWidth: ancho,
                          minHeight: alto,
                          maxHeight: alto,
                          child: Transform.translate(
                            offset: Offset(0, ajusteY),
                            child: Image.asset(
                              arte,
                              width: ancho,
                              height: alto,
                              fit: BoxFit.fill,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
