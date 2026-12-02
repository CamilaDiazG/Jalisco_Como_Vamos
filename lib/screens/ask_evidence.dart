import 'package:flutter/material.dart';

import '../data/ask_models.dart';
import '../data/ask_v1_adapter.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';
import 'distribucion_chart.dart';

class AskEvidence extends StatefulWidget {
  const AskEvidence({super.key, required this.response});
  final AskResponse response;
  @override
  State<AskEvidence> createState() => _AskEvidenceState();
}

class _AskEvidenceState extends State<AskEvidence> {
  late bool _table = widget.response.presentation == AskPresentation.table;

  Widget _mode(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    showCheckmark: false,
    selectedColor: Marca.azulClaro,
    backgroundColor: Colors.white,
    side: BorderSide(color: selected ? Marca.azul : Marca.borde),
    // Explícito: el tema global fija azul sobre azul al seleccionar.
    labelStyle: estilo(14, peso: FontWeight.w600, color: Marca.azul),
  );

  @override
  Widget build(BuildContext context) {
    final response = widget.response;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final source in response.sources) ...[
        const SizedBox(height: Espacio.xl),
        Semantics(
          header: true,
          child: Text(source.title, style: estilo(18, peso: FontWeight.w700)),
        ),
        const SizedBox(height: Espacio.xs),
        Text(
          source.population == 'TEC'
              ? 'Juventudes 2026 · Comunidad Tec · Sin ponderar'
              : 'Juventudes 2026 · Total AMG · Porcentajes ponderados',
          style: estilo(13, color: Marca.secundario),
        ),
        const SizedBox(height: Espacio.m),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(spacing: Espacio.s, children: [
            _mode('Gráfica', !_table, () => setState(() => _table = false)),
            _mode('Tabla', _table, () => setState(() => _table = true)),
          ]),
        ),
        if (_table)
          _EvidenceTable(source: source)
        else
          DistribucionChart(
            categorias: source.categories,
            vista: VistaDistribucion.barras,
            color: Marca.azul,
          ),
        const SizedBox(height: Espacio.m),
        Text(
          '${source.nValid} respuestas válidas de ${source.nSample} cuestionarios',
          style: estilo(13, color: Marca.secundario),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => showAskSources(context, response, initialSource: source),
            child: const Text('Fuente y metodología'),
          ),
        ),
      ],
      if (response.observations.isNotEmpty) ...[
        const SizedBox(height: Espacio.l),
        const _SectionTitle('Lo que muestran los datos'),
        for (final observation in response.observations)
          Padding(
            padding: const EdgeInsets.only(top: Espacio.s),
            child: SelectableText(observation, style: estilo(15).copyWith(height: 1.5)),
          ),
      ],
      if (response.recommendations.isNotEmpty) ...[
        const SizedBox(height: Espacio.l),
        const _SectionTitle('Propuestas para considerar'),
        const SizedBox(height: Espacio.s),
        Text(
          'Son recomendaciones, no efectos causales demostrados.',
          style: estilo(13, color: Marca.secundario),
        ),
        for (final recommendation in response.recommendations)
          Padding(
            padding: const EdgeInsets.only(top: Espacio.s),
            child: SelectableText(recommendation, style: estilo(15).copyWith(height: 1.5)),
          ),
      ],
      if (response.citations.isNotEmpty && response.sources.isEmpty) ...[
        const SizedBox(height: Espacio.m),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => showAskSources(context, response),
            child: Text(response.citations.length == 1
                ? 'Consultar fuente'
                : 'Consultar ${response.citations.length} fuentes'),
          ),
        ),
      ],
    ]);
  }
}

class _EvidenceTable extends StatelessWidget {
  const _EvidenceTable({required this.source});
  final AskSource source;

  Widget _cell(Widget child) =>
      Padding(padding: const EdgeInsets.all(Espacio.m), child: child);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Espacio.m),
    child: Table(
      columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: const TableBorder(horizontalInside: BorderSide(color: Marca.borde)),
      children: [
        TableRow(
          decoration: const BoxDecoration(color: Marca.azulClaro),
          children: [
            _cell(Text('Categoría', style: estilo(14, peso: FontWeight.w700))),
            _cell(Text('Porcentaje', style: estilo(14, peso: FontWeight.w700))),
          ],
        ),
        for (final category in source.categories)
          TableRow(children: [
            _cell(SelectableText(category.etiqueta, style: estilo(14))),
            _cell(SelectableText(
              '${category.porcentaje!.toStringAsFixed(2)} %',
              style: estilo(14, peso: FontWeight.w600),
            )),
          ]),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: estilo(17, peso: FontWeight.w700)),
  );
}

Future<void> showAskSources(
  BuildContext context,
  AskResponse response, {
  AskSource? initialSource,
}) {
  final sources = initialSource == null ? response.sources : [initialSource];
  return mostrarPanel<void>(
    context,
    titulo: 'Fuente y metodología',
    contenido: (panel) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Encuesta de Juventudes 2026', style: estilo(16, peso: FontWeight.w700)),
        const SizedBox(height: Espacio.s),
        Text(
          sources.isNotEmpty && sources.every((s) => s.population == 'TEC')
              ? 'Comunidad Tec · Muestra voluntaria sin ponderar. '
                'No incluye comparaciones entre periodos.'
              : sources.any((s) => s.population == 'TEC')
                  ? 'Total AMG (ponderado) y Comunidad Tec (sin ponderar). '
                    'Sin desagregación municipal ni comparaciones entre periodos.'
                  : 'Total AMG · Sin desagregación municipal o por edad. '
                    'No incluye comparaciones entre periodos.',
          style: estilo(14, color: Marca.secundario).copyWith(height: 1.5),
        ),
        for (final source in sources) ...[
          const Divider(height: Espacio.xxl),
          Text(source.title, style: estilo(16, peso: FontWeight.w700)),
          const SizedBox(height: Espacio.xs),
          Text(
            askDimensionLabel(source.dimension),
            style: estilo(13, color: Marca.secundario),
          ),
          const SizedBox(height: Espacio.m),
          Text(
            'Respuestas válidas: ${source.nValid}\nMuestra: ${source.nSample}\n'
            '${source.weighted ? 'Porcentajes ponderados' : 'Porcentajes sin ponderar'}'
            '${source.minimum == null ? '' : '\nUmbral mínimo: ${source.minimum} respuestas válidas'}',
            style: estilo(14).copyWith(height: 1.6),
          ),
          const SizedBox(height: Espacio.m),
          Text(
            'Denominador: ${source.denominator ?? 'No disponible en esta respuesta'}',
            style: estilo(14).copyWith(height: 1.5),
          ),
          const SizedBox(height: Espacio.s),
          Text(
            'Versión metodológica: ${source.methodologyVersion ?? 'No disponible en esta respuesta'}',
            style: estilo(14).copyWith(height: 1.5),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: Espacio.m),
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(
              'Identificador técnico',
              style: estilo(14, peso: FontWeight.w600, color: Marca.secundario),
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(source.id, style: estilo(12, color: Marca.secundario)),
            ],
          ),
        ],
        if (sources.isEmpty) ...[
          const SizedBox(height: Espacio.l),
          Text(
            'El servicio proporcionó estas referencias. '
            'Esta respuesta no incluye metadatos detallados.',
            style: estilo(14).copyWith(height: 1.5),
          ),
          for (final id in response.citations)
            Padding(
              padding: const EdgeInsets.only(top: Espacio.m),
              child: SelectableText(id, style: estilo(13, color: Marca.secundario)),
            ),
        ],
        const Divider(height: Espacio.xxl),
        const _SectionTitle('Cómo leer estos resultados'),
        const SizedBox(height: Espacio.s),
        Text(
          'Los porcentajes describen las respuestas publicables de la encuesta. '
          'No demuestran causas ni representan comparaciones entre subgrupos. '
          'Las categorías se muestran sin sumar ni renormalizar sus porcentajes.',
          style: estilo(14).copyWith(height: 1.5),
        ),
      ],
    ),
  );
}
