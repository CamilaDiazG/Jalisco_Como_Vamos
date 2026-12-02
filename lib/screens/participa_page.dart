import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../data/tec_survey_api.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';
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
        style: estilo(16),
        decoration: const InputDecoration(
          hintText: 'Edad en años cumplidos (18–29)',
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
        helperText: question.required ? 'Obligatoria' : 'Opcional',
      ),
      hint: Text(
        'Elige una respuesta',
        style: estilo(15, color: Marca.secundario),
      ),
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

  Widget _proximamente(TecInstrument instrument) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Espacio.m,
          vertical: Espacio.xs,
        ),
        decoration: BoxDecoration(
          color: Marca.amarilloClaro,
          borderRadius: bordeRedondo,
        ),
        child: Text(
          'PRÓXIMAMENTE',
          style: estilo(12, peso: FontWeight.w800).copyWith(letterSpacing: 1),
        ),
      ),
      const SizedBox(height: Espacio.m),
      Text(
        'La encuesta Tec está por abrir',
        style: estilo(28, peso: FontWeight.w800),
      ),
      const SizedBox(height: Espacio.xl),
      for (final (icono, titulo, texto) in [
        (
          Icons.help_outline,
          'Qué es',
          'Una encuesta breve sobre tu bienestar para estudiantes del Tec de 18 a 29 años.',
        ),
        (
          Icons.insights_outlined,
          'Para qué sirve',
          'Tus respuestas se suman de forma agregada para comparar a la comunidad Tec con las juventudes del AMG.',
        ),
        (
          Icons.event_outlined,
          'Cuándo',
          'Se abrirá cuando el socio formador apruebe el cuestionario y el aviso de privacidad. Vuelve a revisar esta pantalla.',
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: Espacio.l),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Marca.azulClaro,
                  borderRadius: bordeRedondo,
                ),
                child: Icon(icono, color: Marca.azul, size: 20),
              ),
              const SizedBox(width: Espacio.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: estilo(15, peso: FontWeight.w700)),
                    const SizedBox(height: Espacio.xs),
                    Text(texto, style: estilo(14, color: Marca.secundario)),
                  ],
                ),
              ),
            ],
          ),
        ),
      Text(
        'Así funcionará: aceptas el consentimiento, respondes ${instrument.questions.length} '
        'preguntas con una barra de avance y recibes un folio al terminar.',
        style: estilo(14, color: Marca.secundario),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Participa')),
    body: FutureBuilder<_SurveyState>(
      future: _load,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(Espacio.xl),
            child: EsqueletoLista(),
          );
        }
        final state = snapshot.data!;
        final instrument = state.instrument;
        final receipt = _receipt ?? state.receipt;
        final total = instrument.questions.length;
        final answered = instrument.questions
            .where((q) => _answers.containsKey(q.id))
            .length;
        return Column(
          children: [
            Expanded(
              child: Center(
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
                      if (!state.published)
                        _proximamente(instrument)
                      else ...[
                        Text(
                          'Encuesta de bienestar Tec',
                          style: estilo(28, peso: FontWeight.w800),
                        ),
                        const SizedBox(height: Espacio.s),
                        Text(
                          instrument.introduction,
                          style: estilo(15, color: Marca.secundario),
                        ),
                      ],
                      const SizedBox(height: Espacio.l),
                      if (state.error != null)
                        _notice('Servicio no disponible', state.error!),
                      if (receipt != null)
                        _notice(
                          '¡Gracias por participar!',
                          'Tu envío se recibió. Folio: $receipt. No puedes enviar otra respuesta con esta cuenta.',
                          tipo: TipoAviso.exito,
                        ),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const TecResultsPage(),
                          ),
                        ),
                        icon: const Icon(Icons.bar_chart),
                        label: const Text('Ver resultados Tec y AMG'),
                      ),
                      const SizedBox(height: Espacio.xxl),
                      if (!state.published)
                        _notice(
                          'Vista previa · no se reciben respuestas',
                          'El instrumento y el aviso son borradores. El socio formador debe aprobarlos antes de abrir la encuesta.',
                          tipo: TipoAviso.info,
                        ),
                      Text(
                        'Consentimiento · versión ${instrument.consentVersion}',
                        style: estilo(18, peso: FontWeight.w800),
                      ),
                      const SizedBox(height: Espacio.s),
                      Text(instrument.consentText, style: estilo(15)),
                      Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          iconColor: Marca.azul,
                          collapsedIconColor: Marca.azul,
                          title: Text(
                            'Cómo se usarán mis datos',
                            style: estilo(
                              15,
                              peso: FontWeight.w700,
                              color: Marca.azul,
                            ),
                          ),
                          expandedAlignment: Alignment.centerLeft,
                          childrenPadding: const EdgeInsets.only(
                            bottom: Espacio.l,
                          ),
                          children: [
                            Text(
                              instrument.privacyNotice,
                              style: estilo(14, color: Marca.secundario),
                            ),
                          ],
                        ),
                      ),
                      if (state.published && receipt == null)
                        CheckboxListTile(
                          value: _consent,
                          onChanged: _sending
                              ? null
                              : (value) =>
                                    setState(() => _consent = value ?? false),
                          title: Text(
                            'Leí la información y acepto participar voluntariamente',
                            style: estilo(15, peso: FontWeight.w600),
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                        ),
                      const SizedBox(height: Espacio.xl),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              state.published
                                  ? 'Preguntas'
                                  : 'Borrador de preguntas',
                              style: estilo(18, peso: FontWeight.w800),
                            ),
                          ),
                          Text(
                            '$answered de $total',
                            style: estilo(
                              14,
                              peso: FontWeight.w700,
                              color: Marca.secundario,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Espacio.s),
                      BarraAnimada(
                        valor: total == 0 ? 0 : answered * 100 / total,
                        color: Marca.azul,
                        alto: 6,
                      ),
                      const SizedBox(height: Espacio.l),
                      for (var i = 0; i < total; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Espacio.xl),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '${i + 1}. ${instrument.questions[i].title}',
                                style: estilo(15, peso: FontWeight.w700),
                              ),
                              const SizedBox(height: Espacio.s),
                              _question(instrument.questions[i], i + 1),
                            ],
                          ),
                        ),
                      if (_error != null) _notice('No se pudo enviar', _error!),
                      Center(
                        child: TextButton(
                          onPressed: _reload,
                          child: const Text('Actualizar estado'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Material(
              color: Colors.white,
              elevation: 6,
              shadowColor: Marca.tinta.withValues(alpha: 0.25),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(Espacio.l),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: !state.published || receipt != null || _sending
                          ? null
                          : () => _submit(instrument),
                      child: Text(
                        _sending
                            ? 'Enviando…'
                            : receipt != null
                            ? 'Respuesta enviada'
                            : state.published
                            ? 'Enviar respuestas'
                            : 'Envío pendiente de aprobación',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _notice(
    String title,
    String body, {
    TipoAviso tipo = TipoAviso.error,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: Espacio.l),
    child: AvisoEnLinea(tipo: tipo, titulo: title, mensaje: body),
  );
}
