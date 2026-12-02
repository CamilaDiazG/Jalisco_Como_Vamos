import 'package:flutter/material.dart';

import '../data/dimension_models.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';

/// Se conserva el tipo de vista; la interfaz usa barras.
enum VistaDistribucion { barras }

class DistribucionChart extends StatelessWidget {
  final List<CategoriaDistribucion> categorias;
  final VistaDistribucion vista;

  /// Un solo color para todas las barras (por ejemplo, la evidencia de la IA).
  /// Sin valor se usa la escala secuencial de las distribuciones.
  final Color? color;
  const DistribucionChart({
    super.key,
    required this.categorias,
    this.vista = VistaDistribucion.barras,
    this.color,
  });

  /// Escala secuencial para las respuestas y un neutro para "No responde".
  Color _color(int index) {
    final categoria = categorias[index];
    if (categoria.esAusencia) return Marca.noResponde;
    if (color != null) return color!;
    final respuestas = categorias.where((c) => !c.esAusencia).length;
    final posicion = categorias.take(index).where((c) => !c.esAusencia).length;
    if (respuestas <= 1) return Marca.likert.last;
    final escala = (posicion * (Marca.likert.length - 1) / (respuestas - 1))
        .round();
    return Marca.likert[escala];
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < categorias.length; i++)
        Padding(
          padding: const EdgeInsets.only(top: Espacio.m),
          child: Semantics(
            label:
                '${categorias[i].etiqueta}: ${categorias[i].porcentaje!.toStringAsFixed(2)} por ciento',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(categorias[i].etiqueta, style: estilo(14)),
                      ),
                      const SizedBox(width: Espacio.s),
                      Text(
                        '${categorias[i].porcentaje!.toStringAsFixed(2)}%',
                        style: estilo(14, peso: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: Espacio.xs),
                  BarraAnimada(
                    valor: categorias[i].porcentaje,
                    color: _color(i),
                    alto: 8,
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
