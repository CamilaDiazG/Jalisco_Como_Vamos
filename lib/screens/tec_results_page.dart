import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/jcv_api.dart';
import '../data/tec_survey_api.dart';
import 'distribucion_chart.dart';

class _DimensionComparison {
  const _DimensionComparison(this.tec, this.amg, this.selectedCodes,
      {this.tecUnavailable = false});
  final DimensionDetalle tec;
  final DimensionDetalle amg;
  final Set<String> selectedCodes;
  final bool tecUnavailable;
}

class _SummaryComparison {
  const _SummaryComparison(this.tec, this.amg, this.tecUnavailable);
  final List<IndicadorJcv> tec;
  final List<IndicadorJcv> amg;
  final bool tecUnavailable;
}

class TecResultsPage extends StatefulWidget {
  const TecResultsPage({super.key});
  @override
  State<TecResultsPage> createState() => _TecResultsPageState();
}

class _TecResultsPageState extends State<TecResultsPage> {
  static const _blue = Color(0xFF003E79);
  static const _topics = <String, String>{
    'Bienestar subjetivo': 'bienestar_subjetivo',
    'Educación y trabajo': 'educacion_trabajo',
    'Salud': 'salud',
    'Seguridad': 'seguridad',
    'Tiempo libre': 'tiempo_libre',
    'Hogar y familia': 'hogar_familia',
    'Comunidad': 'comunidad',
    'Transporte': 'transporte',
  };
  late final _api = JcvApi(Supabase.instance.client);
  String _topic = 'Bienestar subjetivo';
  VistaDistribucion _view = VistaDistribucion.barras;
  late Future<Object> _load = _query();

  bool _missingTecRpc(PostgrestException error) =>
      error.code == 'PGRST202' || error.code == '42883' || error.code == '42501';

  Future<Object> _query() async {
    if (_topic == 'Bienestar subjetivo') {
      final amg = await _api.resumen(fuente: 'AMG');
      List<IndicadorJcv> tec;
      var tecUnavailable = false;
      try {
        tec = await _api.resumen(fuente: 'TEC');
      } on PostgrestException catch (error) {
        if (!_missingTecRpc(error)) rethrow;
        tec = [];
        tecUnavailable = true;
      }
      return _SummaryComparison(tec, amg, tecUnavailable);
    }
    final dimension = _topics[_topic]!;
    final amg = await _api.dimension(dimension: dimension, fuente: 'AMG');
    DimensionDetalle tec;
    var tecUnavailable = false;
    try {
      tec = await _api.dimension(dimension: dimension, fuente: 'TEC');
    } on PostgrestException catch (error) {
      if (!_missingTecRpc(error)) rethrow;
      tecUnavailable = true;
      tec = DimensionDetalle(
        id: dimension,
        nombre: dimension,
        fuente: 'TEC',
        preguntas: const [],
      );
    }
    final draft = await TecInstrument.draft();
    final codes = draft.questions
        .where((question) => question.dimension == dimension)
        .map((question) => question.id)
        .toSet();
    return _DimensionComparison(tec, amg, codes, tecUnavailable: tecUnavailable);
  }

  void _change(String value) => setState(() {
    _topic = value;
    _load = _query();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Resultados Tec y AMG')),
    backgroundColor: const Color(0xFFF4F6F9),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Comparación descriptiva',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: _blue,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Tec: participantes voluntarios, porcentajes sin ponderar. '
          'AMG: encuesta 2026 ponderada. No son muestras equivalentes; '
          'algunas preguntas se abreviaron o adaptaron para la app.',
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _topic,
          decoration: const InputDecoration(
            labelText: 'Dimensión',
            border: OutlineInputBorder(),
          ),
          items: _topics.keys
              .map((name) => DropdownMenuItem(value: name, child: Text(name)))
              .toList(),
          onChanged: (value) {
            if (value != null) _change(value);
          },
        ),
        if (_topic != 'Bienestar subjetivo')
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              spacing: 8,
              children: VistaDistribucion.values
                  .map(
                    (view) => ChoiceChip(
                      label: Text(view.name),
                      selected: _view == view,
                      onSelected: (_) => setState(() => _view = view),
                    ),
                  )
                  .toList(),
            ),
          ),
        const SizedBox(height: 16),
        FutureBuilder<Object>(
          future: _load,
          builder: (context, snapshot) {
            if (!snapshot.hasData && !snapshot.hasError) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _card(
                'Resultados no disponibles',
                'Necesitas acceso de lector y las funciones Tec instaladas. '
                    'Revisa la conexión y vuelve a intentarlo.',
              );
            }
            final data = snapshot.data!;
            if (data is _SummaryComparison) return _summary(data);
            return _dimensions(data as _DimensionComparison);
          },
        ),
        TextButton.icon(
          onPressed: () => setState(() => _load = _query()),
          icon: const Icon(Icons.refresh),
          label: const Text('Actualizar'),
        ),
      ],
    ),
  );

  Widget _summary(_SummaryComparison data) {
    const labels = <String, String>{
      'satisfaccion_vida': 'Satisfacción con la vida',
      'felicidad': 'Felicidad',
      'salud_mental': 'Salud mental',
    };
    return Column(
      children: labels.entries.map((entry) {
        final tec = data.tec
            .where((row) => row.indicador == entry.key)
            .firstOrNull;
        final amg = data.amg
            .where((row) => row.indicador == entry.key)
            .firstOrNull;
        String percent(IndicadorJcv? row) => row?.tieneDato == true
            ? '${row!.porcentaje!.toStringAsFixed(2)}%'
            : '—';
        return _card(
          entry.value,
          '${data.tecUnavailable ? 'Tec no disponible: no se pudo consultar el servicio. ' : ''}'
          'Tec: ${percent(tec)} · AMG: ${percent(amg)}\n'
          '${tec?.estado == 'muestra_insuficiente' ? 'Tec: muestra insuficiente. ' : ''}'
          'Se muestran porcentajes de respuestas positivas cuando hay muestra suficiente.',
        );
      }).toList(),
    );
  }

  Widget _dimensions(_DimensionComparison data) {
    final tec = data.tec;
    final amg = data.amg;
    if (tec.preguntas.isEmpty) {
      final reference = amg.preguntas
          .where((question) => data.selectedCodes.contains(question.variable))
          .toList();
      return Column(
        children: [
          _card(
            data.tecUnavailable ? 'Tec no disponible' : 'Tec todavía sin resultados',
            data.tecUnavailable
                ? 'No se pudo consultar la función Tec o la cuenta no tiene permiso. Los datos AMG se muestran por separado.'
                : 'Aún no se publican resultados de la encuesta Tec. '
                'Puedes explorar abajo las preguntas equivalentes de AMG.',
          ),
          for (final question in reference)
            Card(
              elevation: 0,
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      question.titulo,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _blue,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _distribution('AMG · encuesta ponderada', question),
                  ],
                ),
              ),
            ),
          if (reference.isEmpty)
            _card(
              'Preguntas AMG no disponibles',
              'No hay agregados AMG publicados de las preguntas seleccionadas.',
            ),
        ],
      );
    }
    return Column(
      children: tec.preguntas.map((question) {
        final comparable = amg.preguntas
            .where((p) => p.variable == question.variable)
            .firstOrNull;
        return Card(
          elevation: 0,
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  question.titulo,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _blue,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 10),
                _distribution('Tec · participantes voluntarios', question),
                const Divider(height: 24),
                if (comparable == null)
                  const Text(
                    'Esta variable no está disponible en los agregados AMG publicados.',
                  )
                else
                  _distribution('AMG · encuesta ponderada', comparable),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _distribution(String label, PreguntaDistribucion question) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      if (!question.publicable)
        Text(
          question.estado == 'muestra_insuficiente'
              ? 'Muestra insuficiente: no se publican porcentajes.'
              : 'Sin datos disponibles.',
        )
      else ...[
        Text(
          '${question.nMuestra} cuestionarios · ${question.nValidas} respuestas válidas',
        ),
        DistribucionChart(categorias: question.categorias, vista: _view),
      ],
    ],
  );

  Widget _card(String title, String description) => Card(
    elevation: 0,
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: _blue, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(description),
        ],
      ),
    ),
  );
}
