import 'package:flutter/material.dart';

import '../data/ask_models.dart';
import 'distribucion_chart.dart';

class AskEvidence extends StatefulWidget {
  const AskEvidence({super.key, required this.response});
  final AskResponse response;
  @override
  State<AskEvidence> createState() => _AskEvidenceState();
}

class _AskEvidenceState extends State<AskEvidence> {
  late bool _table = widget.response.presentation == AskPresentation.table;

  @override
  Widget build(BuildContext context) {
    final response = widget.response;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final source in response.sources) ...[
        const SizedBox(height: 24),
        Semantics(header: true, child: Text(source.title,
            style: const TextStyle(fontSize: 18, height: 1.35, fontWeight: FontWeight.w600))),
        const SizedBox(height: 8),
        const Text('Juventudes 2026 · Total AMG · Porcentajes ponderados',
            style: TextStyle(fontSize: 14, height: 1.45, color: Color(0xFF596B80))),
        const SizedBox(height: 12),
        Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('Gráfica'), selected: !_table,
              onSelected: (_) => setState(() => _table = false)),
          ChoiceChip(label: const Text('Tabla'), selected: _table,
              onSelected: (_) => setState(() => _table = true)),
        ])),
        if (_table)
          _EvidenceTable(source: source)
        else
          DistribucionChart(categorias: source.categories,
              vista: VistaDistribucion.barras,
              color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: TextButton(
          onPressed: () => showAskSources(context, response, initialSource: source),
          child: const Text('Fuente y metodología'),
        )),
      ],
      if (response.observations.isNotEmpty) ...[
        const SizedBox(height: 20),
        const _SectionTitle('Lo que muestran los datos'),
        for (final observation in response.observations)
          Padding(padding: const EdgeInsets.only(top: 8),
              child: SelectableText(observation, style: const TextStyle(height: 1.5))),
      ],
      if (response.recommendations.isNotEmpty) ...[
        const SizedBox(height: 20),
        const _SectionTitle('Propuestas para considerar'),
        const SizedBox(height: 8),
        const Text('Son recomendaciones, no efectos causales demostrados.',
            style: TextStyle(fontSize: 14, height: 1.45, color: Color(0xFF596B80))),
        for (final recommendation in response.recommendations)
          Padding(padding: const EdgeInsets.only(top: 8),
              child: SelectableText(recommendation, style: const TextStyle(height: 1.5))),
      ],
      if (response.citations.isNotEmpty && response.sources.isEmpty) ...[
        const SizedBox(height: 12),
        Align(alignment: Alignment.centerLeft, child: TextButton(
          onPressed: () => showAskSources(context, response),
          child: Text(response.citations.length == 1
              ? 'Consultar fuente' : 'Consultar ${response.citations.length} fuentes'),
        )),
      ],
    ]);
  }
}

class _EvidenceTable extends StatelessWidget {
  const _EvidenceTable({required this.source});
  final AskSource source;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Table(
      columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: const TableBorder(horizontalInside: BorderSide(color: Color(0xFFDBE3EC))),
      children: [
        const TableRow(decoration: BoxDecoration(color: Color(0xFFE8EFF7)), children: [
          Padding(padding: EdgeInsets.all(12), child: Text('Categoría', style: TextStyle(fontWeight: FontWeight.w600))),
          Padding(padding: EdgeInsets.all(12), child: Text('Porcentaje', style: TextStyle(fontWeight: FontWeight.w600))),
        ]),
        for (final category in source.categories)
          TableRow(children: [
            Padding(padding: const EdgeInsets.all(12), child: SelectableText(category.etiqueta)),
            Padding(padding: const EdgeInsets.all(12), child: SelectableText('${category.porcentaje!.toStringAsFixed(2)} %')),
          ]),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(header: true, child: Text(text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.4)));
}

Future<void> showAskSources(BuildContext context, AskResponse response, {AskSource? initialSource}) {
  final sources = initialSource == null ? response.sources : [initialSource];
  return showModalBottomSheet<void>(
    context: context, useRootNavigator: false, isScrollControlled: true,
    useSafeArea: true, showDragHandle: true, backgroundColor: Colors.white,
    builder: (context) => FractionallySizedBox(heightFactor: .85, child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(24, 0, 12, 8),
        child: Row(children: [
          const Expanded(child: _SectionTitle('Fuente y metodología')),
          IconButton(tooltip: 'Cerrar fuentes', onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close)),
        ])),
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 32), children: [
        const Text('Encuesta de Juventudes 2026', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
        const SizedBox(height: 12),
        const Text('Total AMG · Sin desagregación municipal o por edad. No incluye Tec ni comparaciones entre periodos.',
            style: TextStyle(height: 1.5)),
        for (final source in sources) ...[
          const Divider(height: 32),
          _SectionTitle(source.title),
          const SizedBox(height: 12),
          Text('Respuestas válidas: ${source.nValid}\nMuestra: ${source.nSample}\n'
              'Porcentajes ponderados\nUmbral mínimo: ${source.minimum} respuestas válidas',
              style: const TextStyle(height: 1.6)),
          const SizedBox(height: 12),
          Text('Denominador: ${source.denominator ?? 'No disponible en esta respuesta'}',
              style: const TextStyle(height: 1.5)),
          const SizedBox(height: 8),
          Text('Versión metodológica: ${source.methodologyVersion ?? 'No disponible en esta respuesta'}',
              style: const TextStyle(height: 1.5)),
          const SizedBox(height: 16),
          const Text('Identificador de la fuente', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SelectableText(source.id, style: const TextStyle(fontSize: 14, height: 1.5)),
        ],
        if (sources.isEmpty) ...[
          const SizedBox(height: 20),
          const Text('El servicio proporcionó estas referencias. Esta respuesta no incluye metadatos detallados.',
              style: TextStyle(height: 1.5)),
          for (final id in response.citations)
            Padding(padding: const EdgeInsets.only(top: 16), child: SelectableText(id,
                style: const TextStyle(fontSize: 14, height: 1.5))),
        ],
        const Divider(height: 32),
        const _SectionTitle('Cómo leer estos resultados'),
        const SizedBox(height: 8),
        const Text('Los porcentajes describen las respuestas publicables de la encuesta. '
            'No demuestran causas ni representan comparaciones entre subgrupos. '
            'Las categorías se muestran sin sumar ni renormalizar sus porcentajes.',
            style: TextStyle(height: 1.5)),
      ])),
    ])),
  );
}
