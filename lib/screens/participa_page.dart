import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../data/tec_survey_api.dart';
import 'tec_results_page.dart';

class ParticipaPage extends StatefulWidget {
  const ParticipaPage({super.key});
  @override
  State<ParticipaPage> createState() => _ParticipaPageState();
}

class _SurveyState {
  const _SurveyState(this.instrument, this.published, this.receipt, this.error);
  final TecInstrument instrument;
  final bool published;
  final String? receipt;
  final String? error;
}

class _ParticipaPageState extends State<ParticipaPage> {
  static const _blue = Color(0xFF003E79);
  late final TecSurveyApi _api = TecSurveyApi(Supabase.instance.client);
  late Future<_SurveyState> _load = _loadInstrument();
  final _age = TextEditingController();
  final Map<String, int> _answers = {};
  String _requestId = const Uuid().v4();
  bool _consent = false;
  bool _sending = false;
  String? _receipt;
  String? _error;

  Future<_SurveyState> _loadInstrument() async {
    final draft = await TecInstrument.draft();
    try {
      final active = await _api.activeInstrument();
      if (active == null) return _SurveyState(draft, false, null, null);
      return _SurveyState(active, true, await _api.myReceipt(), null);
    } catch (_) {
      return _SurveyState(
        draft,
        false,
        null,
        'No se pudo comprobar la publicación. Solo se muestra el borrador; no se enviarán respuestas.',
      );
    }
  }

  @override
  void dispose() {
    _age.dispose();
    super.dispose();
  }

  void _reload() => setState(() {
    _answers.clear();
    _age.clear();
    _consent = false;
    _receipt = null;
    _requestId = const Uuid().v4();
    _error = null;
    _load = _loadInstrument();
  });

  Future<void> _submit(TecInstrument instrument) async {
    if (_sending) return;
    if (instrument.questions.any(
      (q) => q.required && !_answers.containsKey(q.id),
    )) {
      setState(() => _error = 'Responde las preguntas obligatorias.');
      return;
    }
    final age = _answers['Q_72'];
    if (age == null || age < 18 || age > 29) {
      setState(
        () => _error = 'Esta encuesta es para personas de 18 a 29 años.',
      );
      return;
    }
    if (!_consent) {
      setState(
        () => _error = 'Lee y acepta el consentimiento para participar.',
      );
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final receipt = await _api.submit(
        instrument: instrument,
        requestId: _requestId,
        answers: Map.of(_answers),
      );
      if (mounted) setState(() => _receipt = receipt);
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.code == '42501'
              ? 'Necesitas una cuenta institucional Tec con correo verificado.'
              : e.code == '23505'
              ? 'Ya existe una respuesta de tu cuenta para esta encuesta.'
              : 'No se pudo enviar. Revisa tus respuestas y vuelve a intentar.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo enviar. Revisa tu conexión; tus respuestas siguen aquí.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _question(TecQuestion question, int number) {
    if (question.type == 'integer') {
      return TextField(
        controller: _age,
        enabled: !_sending,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(2),
        ],
        decoration: const InputDecoration(
          labelText: 'Edad en años cumplidos (18–29)',
          border: OutlineInputBorder(),
        ),
        onChanged: (value) => setState(() {
          final parsed = int.tryParse(value);
          if (parsed == null) {
            _answers.remove(question.id);
          } else {
            _answers[question.id] = parsed;
          }
        }),
      );
    }
    return DropdownButtonFormField<int>(
      initialValue: _answers[question.id],
      isExpanded: true,
      decoration: InputDecoration(
        labelText:
            'Pregunta $number${question.required ? ' · obligatoria' : ' · opcional'}',
        border: const OutlineInputBorder(),
      ),
      hint: const Text('Elige una respuesta'),
      items: question.options
          .map(
            (option) => DropdownMenuItem(
              value: option.code,
              child: Text(option.label, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: _sending
          ? null
          : (value) => setState(() {
              if (value == null) {
                _answers.remove(question.id);
              } else {
                _answers[question.id] = value;
              }
            }),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F6F9),
    appBar: AppBar(title: const Text('Participa · Tec')),
    body: FutureBuilder<_SurveyState>(
      future: _load,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final state = snapshot.data!;
        final instrument = state.instrument;
        final receipt = _receipt ?? state.receipt;
        final answered = instrument.questions
            .where((q) => _answers.containsKey(q.id))
            .length;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Encuesta de bienestar',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: _blue,
              ),
            ),
            const SizedBox(height: 8),
            Text(instrument.introduction),
            const SizedBox(height: 16),
            if (!state.published)
              _notice(
                'Vista previa · no se reciben respuestas',
                'El instrumento y el aviso son borradores. El socio formador debe aprobarlos antes de abrir la encuesta.',
              ),
            if (state.error != null)
              _notice('Servicio no disponible', state.error!),
            if (receipt != null)
              _notice(
                '¡Gracias por participar!',
                'Tu envío se recibió. Folio: $receipt. No puedes enviar otra respuesta con esta cuenta.',
              ),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const TecResultsPage()),
              ),
              icon: const Icon(Icons.bar_chart),
              label: const Text('Ver resultados Tec y AMG'),
            ),
            const SizedBox(height: 20),
            Text(
              'Consentimiento · versión ${instrument.consentVersion}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: _blue,
              ),
            ),
            const SizedBox(height: 8),
            Text(instrument.consentText),
            ExpansionTile(
              title: const Text('Cómo se usarán mis datos'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(instrument.privacyNotice),
                ),
              ],
            ),
            if (state.published && receipt == null)
              CheckboxListTile(
                value: _consent,
                onChanged: _sending
                    ? null
                    : (value) => setState(() => _consent = value ?? false),
                title: const Text(
                  'Leí la información y acepto participar voluntariamente',
                ),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            const SizedBox(height: 12),
            Text(
              'Preguntas ($answered/${instrument.questions.length} respondidas)',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: _blue,
              ),
            ),
            for (var i = 0; i < instrument.questions.length; i++) ...[
              Card(
                elevation: 0,
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${i + 1}. ${instrument.questions[i].title}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _blue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _question(instrument.questions[i], i + 1),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFB00020)),
                ),
              ),
            FilledButton(
              onPressed: !state.published || receipt != null || _sending
                  ? null
                  : () => _submit(instrument),
              child: Text(
                _sending
                    ? 'Enviando…'
                    : state.published
                    ? 'Enviar respuestas'
                    : 'Envío pendiente de aprobación',
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: _reload,
              child: const Text('Actualizar estado'),
            ),
          ],
        );
      },
    ),
  );

  Widget _notice(String title, String body) => Card(
    color: const Color(0xFFFFF5D2),
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, color: _blue),
          ),
          const SizedBox(height: 6),
          Text(body),
        ],
      ),
    ),
  );
}
