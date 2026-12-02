import 'package:flutter/material.dart';

import '../data/jcv_api.dart';
import '../ui/tema.dart';
import 'dimension_contenido.dart';

/// Detalle de una dimensión con la fuente y la edad elegidas en Inicio.
class DimensionPage extends StatefulWidget {
  final JcvApi api;
  final String nombre;
  final String dimension;
  final String fuente;
  final String edadVisible;
  final int? grupoEdad;

  const DimensionPage({
    super.key,
    required this.api,
    required this.nombre,
    required this.dimension,
    required this.fuente,
    required this.edadVisible,
    this.grupoEdad,
  });

  @override
  State<DimensionPage> createState() => _DimensionPageState();
}

class _DimensionPageState extends State<DimensionPage> {
  late String _fuente = widget.fuente;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.nombre)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              Espacio.xl,
              Espacio.s,
              Espacio.xl,
              Espacio.xxl,
            ),
            children: [
              Text(
                'Todos los municipios · ${widget.edadVisible}',
                style: estilo(14, color: Marca.secundario),
              ),
              const SizedBox(height: Espacio.l),
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: Marca.azul,
                  selectedForegroundColor: Colors.white,
                  foregroundColor: Marca.azul,
                  side: const BorderSide(color: Marca.borde),
                  shape: RoundedRectangleBorder(borderRadius: bordeRedondo),
                  textStyle: estilo(14, peso: FontWeight.w600),
                  minimumSize: const Size(0, 44),
                ),
                segments: const [
                  ButtonSegment(value: 'AMG', label: Text('AMG')),
                  ButtonSegment(value: 'TEC', label: Text('Tec')),
                  ButtonSegment(value: 'COMPARAR', label: Text('Comparar')),
                ],
                selected: {_fuente},
                onSelectionChanged: (valor) =>
                    setState(() => _fuente = valor.single),
              ),
              const SizedBox(height: Espacio.xl),
              DimensionContenido(
                key: ValueKey(_fuente),
                api: widget.api,
                dimension: widget.dimension,
                fuente: _fuente,
                grupoEdad: widget.grupoEdad,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
