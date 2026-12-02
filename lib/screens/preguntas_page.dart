import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/login_page.dart';
import '../data/ask_conversation.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';
import 'ask_evidence.dart';

class _Voz {
  static final speech = SpeechToText();
  static bool avisoAceptado = false;
  // speech_to_text conserva los callbacks de su primer initialize(): se redirigen
  // a la pantalla activa para que un chat reabierto siga recibiendo los eventos.
  static VoidCallback? alCambiarEstado;
  static VoidCallback? alFallar;
  static Future<bool> iniciar() => speech.initialize(
    onStatus: (_) => alCambiarEstado?.call(),
    onError: (_) => alFallar?.call(),
  );
}
void reiniciarAvisoVoz() => _Voz.avisoAceptado = false;

class PreguntasPage extends StatefulWidget {
  const PreguntasPage({
    super.key, this.invoke, this.controller,
    this.limiteEspera = const Duration(seconds: 60),
    this.voiceEnabled = true, this.onSignIn,
  }) : assert(controller == null || invoke == null);
  final AskInvoke? invoke;
  final AskConversation? controller;
  final Duration limiteEspera;
  /// Muestra el dictado. Se puede ocultar donde no haya reconocimiento de voz.
  final bool voiceEnabled;
  final VoidCallback? onSignIn;

  @override
  State<PreguntasPage> createState() => _PreguntasPageState();
}

class _PreguntasPageState extends State<PreguntasPage> with WidgetsBindingObserver {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  AskConversation? _conversation;
  bool _ownsConversation = false;
  bool _unread = false;
  bool _listening = false;
  bool _startingVoice = false;
  bool _compact = false;
  bool _veryCompact = false;
  bool _privacyRead = false;
  bool _confirmingPrivacy = false;
  String? _voiceError;
  String _contentRevision = '';
  AskConversation get chat => _conversation!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_scrollChanged);
    _focus.addListener(_focusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach();
  }

  @override
  void didUpdateWidget(covariant PreguntasPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller || oldWidget.invoke != widget.invoke) {
      _attach(force: true);
    }
  }

  void _attach({bool force = false}) {
    final external = widget.controller ??
        (widget.invoke == null ? AskConversationScope.maybeOf(context) : null);
    if (!force && _conversation != null &&
        (external == _conversation || external == null && _ownsConversation)) {
      return;
    }
    _conversation?.removeListener(_changed);
    if (_ownsConversation) _conversation?.dispose();
    _ownsConversation = external == null;
    _conversation = external ?? AskConversation(invoke: widget.invoke, timeout: widget.limiteEspera);
    _conversation!.addListener(_changed);
    _text.text = chat.draft;
    _contentRevision = '';
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  void _scrollChanged() {
    if (_unread && _scroll.hasClients && _scroll.position.extentAfter < 100) {
      setState(() => _unread = false);
    }
  }

  void _changed() {
    if (!mounted) return;
    final nearEnd = !_scroll.hasClients || _scroll.position.extentAfter < 120;
    final turns = chat.turns;
    final revision = turns.isEmpty ? '' : '${turns.length}:${turns.last.id}:${turns.last.status}';
    final changedContent = revision != _contentRevision;
    _contentRevision = revision;
    if (_text.text != chat.draft) {
      _text.value = TextEditingValue(text: chat.draft,
          selection: TextSelection.collapsed(offset: chat.draft.length));
    }
    setState(() {
      if (turns.isEmpty) {
        _unread = false;
      } else if (changedContent && !nearEnd) {
        _unread = true;
      }
    });
    if (changedContent && nearEnd) _toEnd();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(end);
      } else {
        unawaited(_scroll.animateTo(end, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
      }
    });
  }

  String get _privacy => chat.responseVersion == 2
      ? 'Al enviar, tu pregunta y hasta tres mensajes de contexto llegan a nuestro servidor y a Gemini, de Google. '
        'En su nivel gratuito, Google puede usarlos para mejorar sus productos. No incluyas datos personales.'
      : 'Al enviar, tu pregunta llega a nuestro servidor y a Gemini, de Google, '
        'que en su nivel gratuito puede usarlo para mejorar sus productos. No incluyas datos personales.';

  TextStyle get _body => estilo(15, color: Marca.secundario).copyWith(height: 1.5);

  Future<bool?> _showPrivacy({bool beforeSend = false}) => mostrarPanel<bool>(
    context,
    titulo: 'Privacidad de la consulta',
    contenido: (panel) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(_privacy, style: _body),
      const SizedBox(height: Espacio.l),
      Text('La conversación se conserva solo en memoria durante esta sesión. '
          'Al iniciar una nueva conversación o cerrar sesión se descarta.', style: _body),
      if (widget.voiceEnabled) ...[
        const SizedBox(height: Espacio.l),
        Text('La voz la procesa el servicio de reconocimiento del teléfono, '
            'que puede utilizar sus servidores. Jalisco Cómo Vamos no guarda tu audio. '
            'La transcripción se puede revisar antes de enviarla.', style: _body),
      ],
      const SizedBox(height: Espacio.xl),
      FilledButton(onPressed: () => Navigator.pop(panel, true),
          child: Text(beforeSend ? 'Enviar pregunta' : 'Entendido')),
    ]),
  );

  Future<void> _send([String? question]) async {
    if (chat.busy || _listening || _startingVoice || _confirmingPrivacy) return;
    if (question != null) chat.setDraft(question);
    if (_compact && !_privacyRead &&
        conversationalReply(chat.draft, structured: chat.responseVersion == 2) == null &&
        chat.draft.trim().isNotEmpty) {
      _confirmingPrivacy = true;
      final bool? accepted;
      try {
        accepted = await _showPrivacy(beforeSend: true);
      } finally {
        _confirmingPrivacy = false;
      }
      if (!mounted || accepted != true) return;
      _privacyRead = true;
    }
    await chat.send();
  }

  Future<void> _showScope() => mostrarAviso(context, 'Qué datos puedes consultar',
      'Encuesta de Juventudes 2026 · AMG y Comunidad Tec\n\n'
      'AMG muestra el total metropolitano ponderado (sin filtros por municipio, edad u otros subgrupos). '
      'Comunidad Tec muestra resultados de la muestra voluntaria sin ponderar cuando existan respuestas disponibles.\n\n'
      'No permite comparaciones entre periodos, correlaciones o conclusiones causales. '
      'Si un resultado no está disponible o su muestra no es publicable, lo indicaremos.');

  Future<void> _voice() async {
    if (!widget.voiceEnabled || chat.busy || _startingVoice) return;
    if (_listening) {
      await _Voz.speech.stop();
      return;
    }
    if (!_Voz.avisoAceptado) {
      final accepted = await mostrarPanel<bool>(
        context,
        titulo: 'Antes de usar el micrófono',
        cerrable: false,
        contenido: (panel) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('El servicio de voz de tu teléfono puede procesar tu audio en sus servidores. '
              'Jalisco Cómo Vamos no recibe ni guarda tu audio.\n\n'
              'La transcripción se puede editar. Solo al pulsar enviar llegará a nuestro servidor y a Gemini. '
              'En el nivel gratuito, Google puede usar ese texto para mejorar sus productos. '
              'No incluyas datos personales.', style: _body),
          const SizedBox(height: Espacio.xl),
          FilledButton(onPressed: () => Navigator.pop(panel, true),
              child: const Text('Aceptar y usar micrófono')),
          const SizedBox(height: Espacio.s),
          TextButton(onPressed: () => Navigator.pop(panel, false),
              child: const Text('Prefiero escribir')),
        ]),
      );
      if (!mounted || accepted != true) return;
      _Voz.avisoAceptado = true;
    }
    setState(() { _startingVoice = true; _voiceError = null; });
    final before = chat.draft;
    try {
      _Voz.alCambiarEstado = _onVoiceStatus;
      _Voz.alFallar = _onVoiceError;
      final available = await _Voz.iniciar();
      if (!mounted) return;
      if (!available) {
        setState(() => _voiceError = 'Reconocimiento no disponible. Puedes escribir o revisar los permisos.');
        return;
      }
      final locales = await _Voz.speech.locales();
      if (!mounted) return;
      final spanish = locales.where((l) => l.localeId.toLowerCase().startsWith('es')).toList();
      if (spanish.isEmpty) {
        setState(() => _voiceError = 'No hay reconocimiento en español disponible.');
        return;
      }
      final locale = spanish.firstWhere(
        (l) => l.localeId.toLowerCase().replaceAll('-', '_') == 'es_mx',
        orElse: () => spanish.first);
      await _Voz.speech.listen(
        listenOptions: SpeechListenOptions(cancelOnError: true,
          listenMode: ListenMode.confirmation, localeId: locale.localeId,
          listenFor: const Duration(seconds: 20), pauseFor: const Duration(seconds: 3)),
        onResult: (result) {
          if (!mounted || !_listening) return;
          final joined = [before.trim(), result.recognizedWords.trim()].where((s) => s.isNotEmpty).join(' ');
          chat.setDraft(joined.characters.take(500).toString());
        },
      );
      if (mounted) setState(() => _listening = _Voz.speech.isListening);
    } catch (_) {
      if (mounted) setState(() => _voiceError = 'No se pudo iniciar el micrófono. Puedes escribir tu pregunta.');
    } finally {
      if (mounted) setState(() => _startingVoice = false);
    }
  }

  void _onVoiceStatus() {
    if (mounted) setState(() => _listening = _Voz.speech.isListening);
  }

  void _onVoiceError() {
    if (!mounted) return;
    setState(() {
      _listening = false;
      _voiceError = 'No se pudo reconocer la frase. Puedes escribirla o revisar los permisos.';
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.voiceEnabled && state != AppLifecycleState.resumed) {
      unawaited(_Voz.speech.cancel());
      if (mounted) setState(() => _listening = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _conversation?.removeListener(_changed);
    if (_ownsConversation) _conversation?.dispose();
    if (widget.voiceEnabled) unawaited(_Voz.speech.cancel());
    // Solo se sueltan los callbacks propios: otra pantalla pudo registrar los suyos.
    if (_Voz.alCambiarEstado == _onVoiceStatus) _Voz.alCambiarEstado = null;
    if (_Voz.alFallar == _onVoiceError) _Voz.alFallar = null;
    _text.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _requiereSesion {
    if (widget.invoke != null || widget.controller != null) return false;
    try {
      return Supabase.instance.client.auth.currentSession == null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _signIn() async {
    if (widget.onSignIn != null) {
      widget.onSignIn!();
    } else if (widget.invoke == null && widget.controller == null) {
      await Navigator.of(
        context,
      ).push<bool>(MaterialPageRoute<bool>(builder: (_) => const LoginPage()));
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    // Se lee aquí, fuera del Scaffold: con resizeToAvoidBottomInset el Scaffold
    // consume el inset del teclado y dentro de su body siempre llegaría en 0.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: Colors.white, resizeToAvoidBottomInset: true,
      body: SafeArea(bottom: false, child: LayoutBuilder(builder: (context, bounds) {
        final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final readableHeight = bounds.maxHeight / textScale;
        _compact = keyboardOpen || readableHeight < 440;
        _veryCompact = readableHeight < 300;
        return Column(children: [
          if (!_veryCompact) ...[
          Padding(padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
            child: Row(children: [
              IconButton(tooltip: 'Volver', onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back)),
              Expanded(child: Text('Pregúntale a los datos',
                  style: estilo(18, peso: FontWeight.w700))),
              TextButton(key: const Key('ask-new'),
                onPressed: chat.turns.isEmpty && chat.draft.isEmpty ? null : () {
                  if (widget.voiceEnabled) unawaited(_Voz.speech.cancel());
                  setState(() { _listening = false; _voiceError = null; });
                  chat.newConversation();
                }, child: const Text('Nueva')),
            ])),
          const Divider(height: 1, color: Marca.borde),
          ],
          Expanded(child: chat.turns.isEmpty ? _welcome(primary) : Stack(children: [
            ListView.builder(
              key: const Key('ask-history'), controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              itemCount: chat.turns.length,
              itemBuilder: (context, index) => _turn(chat.turns[index]),
            ),
            if (_unread) Positioned(bottom: 8, right: 24, child: FilledButton.tonalIcon(
              onPressed: () { setState(() => _unread = false); _toEnd(); },
              icon: const Icon(Icons.arrow_downward, size: 18),
              label: const Text('Último mensaje'),
            )),
          ])),
          _composer(primary),
        ]);
      })),
    );
  }

  Widget _welcome(Color primary) => LayoutBuilder(builder: (context, bounds) =>
    SingleChildScrollView(
      key: const Key('ask-welcome'),
      child: ConstrainedBox(constraints: BoxConstraints(minHeight: bounds.maxHeight),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
            // Logo grande y centrado: ocupa casi todo el ancho disponible.
            Center(child: FractionallySizedBox(widthFactor: 0.92,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
                child: Image.asset('assets/images/logo_jaliscocomovamos.png',
                  fit: BoxFit.contain,
                  semanticLabel: 'Jalisco Cómo Vamos, observatorio ciudadano')))),
            const SizedBox(height: 24),
            Text('Juventudes 2026 · AMG y Comunidad Tec', style: estilo(14, color: primary).copyWith(height: 1.5)),
            const SizedBox(height: 28),
            Semantics(header: true, child: Text('Entiende tu entorno.\nPregunta a los datos.',
              style: estilo(28, peso: FontWeight.w800, color: primary).copyWith(height: 1.2))),
            if (_requiereSesion) ...[
              const SizedBox(height: 20),
              const AvisoEnLinea(
                tipo: TipoAviso.info,
                titulo: 'Inicia sesión para consultar con IA',
                mensaje:
                    'Ver y comparar los datos es libre. Para hacer preguntas con IA, inicia sesión con tu cuenta.',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _signIn,
                icon: const Icon(Icons.login),
                label: const Text('Iniciar sesión'),
              ),
            ],
            const SizedBox(height: 28),
            _suggestion('¿Cómo está la felicidad?'),
            const Divider(height: 1, color: Marca.borde),
            _suggestion('¿Qué datos hay de salud?'),
            const Divider(height: 1, color: Marca.borde),
            Align(alignment: Alignment.centerLeft, child: TextButton(
              onPressed: _showScope, child: const Text('Conocer las limitaciones'))),
          ])),
      ),
    ),
  );

  Widget _suggestion(String text) => InkWell(
    onTap: chat.busy ? null : () { chat.setDraft(text); _focus.requestFocus(); },
    child: Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(text,
        style: const TextStyle(fontSize: 16, height: 1.5))),
  );

  Widget _turn(ChatTurn turn) {
    final response = turn.response;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 180);
    return Padding(key: ValueKey(turn.id), padding: const EdgeInsets.only(bottom: 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(alignment: Alignment.centerRight, child: FractionallySizedBox(widthFactor: .85,
          child: Align(alignment: Alignment.centerRight, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: Marca.azulClaro, borderRadius: bordeRedondo),
            child: SelectableText(turn.question, style: const TextStyle(fontSize: 16, height: 1.5)),
          )),
        )),
        const SizedBox(height: 24),
        AnimatedSwitcher(duration: duration, child: switch (turn.status) {
          TurnStatus.pending => Align(alignment: Alignment.centerLeft,
            child: Semantics(liveRegion: true, child: const Row(children: [
              SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 12), Expanded(child: Text('Consultando…', style: TextStyle(fontSize: 14))),
            ]))),
          TurnStatus.failed => _failure(turn),
          TurnStatus.complete => Column(
            key: ValueKey('answer-${turn.id}'), crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Una respuesta V1 reconocida llega solo como evidencia, sin texto crudo.
              if (response!.answer.trim().isNotEmpty)
                SelectableText(response.answer, style: const TextStyle(fontSize: 16, height: 1.5)),
              AskEvidence(response: response),
              if (response.followups.isNotEmpty) ...[
                const SizedBox(height: 16),
                for (final question in response.followups)
                  Align(alignment: Alignment.centerLeft, child: TextButton(
                    onPressed: chat.busy ? null : () {
                      chat.setDraft(question);
                      _focus.requestFocus();
                    }, child: Text(question, style: const TextStyle(height: 1.4)),
                  )),
              ],
            ],
          ),
        }),
      ]),
    );
  }

  Widget _failure(ChatTurn turn) {
    final failure = turn.failure!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AvisoEnLinea(
        titulo: failure.action == AskFailureAction.signIn
            ? 'Tu sesión terminó'
            : 'No se pudo completar la consulta',
        mensaje: failure.message,
        icono: Icons.error_outline,
      ),
      const SizedBox(height: Espacio.s),
      if (failure.action == AskFailureAction.retry && turn.id == chat.turns.last.id)
        TextButton(onPressed: chat.busy ? null : () => chat.retry(turn.id), child: const Text('Reintentar')),
      if (failure.action == AskFailureAction.signIn)
        TextButton(onPressed: _signIn, child: const Text('Volver a iniciar sesión')),
    ]);
  }

  Widget _composer(Color primary) => SafeArea(top: false,
    child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_voiceError != null) ...[
          AvisoEnLinea(titulo: 'No se pudo usar el micrófono', mensaje: _voiceError,
              icono: Icons.mic_off_outlined),
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () async {
            try { await const MethodChannel('jcv/settings').invokeMethod<void>('openAppSettings'); }
            catch (_) { if (mounted) setState(() => _voiceError = 'Abre los permisos desde los ajustes de Android.'); }
          }, child: const Text('Revisar permisos'))),
        ],
        if (_listening) const Text('Escuchando… Revisa la transcripción antes de enviar.',
            style: TextStyle(fontSize: 14, height: 1.4)),
        Container(
          decoration: BoxDecoration(
            color: Marca.superficie, borderRadius: bordeRedondo,
            border: Border.all(color: _focus.hasFocus ? Marca.azul : Marca.bordeCampo)),
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: TextField(
              key: const Key('ask-input'), controller: _text, focusNode: _focus,
              minLines: 1, maxLines: _veryCompact ? 1 : _compact ? 2 : 5, maxLength: 500,
              enabled: !chat.busy && !_listening && !_startingVoice,
              textCapitalization: TextCapitalization.sentences,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              onChanged: chat.setDraft,
              style: const TextStyle(fontSize: 16, height: 1.5),
              decoration: const InputDecoration(
                // El tema global rellena de blanco los campos; aquí el fondo es el del contenedor.
                filled: false,
                hintText: 'Escribe tu pregunta', border: InputBorder.none,
                enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 10),
                counterText: '',
              ),
            )),
            if (widget.voiceEnabled)
              IconButton(key: const Key('ask-mic'),
                tooltip: _listening ? 'Detener escucha' : 'Dictar una frase',
                onPressed: chat.busy || _startingVoice ? null : _voice,
                icon: Icon(_listening ? Icons.stop : Icons.mic)),
            SizedBox.square(dimension: 48, child: IconButton.filled(
              key: const Key('ask-send'), tooltip: 'Enviar pregunta',
              onPressed: chat.busy || _listening || _startingVoice ||
                  chat.draft.trim().isEmpty || chat.draft.characters.length > 500 ||
                  chat.draft.length > 2000 ? null : () => _send(),
              icon: const Icon(Icons.arrow_upward, size: 22),
            )),
          ]),
        ),
        if (chat.draft.characters.length >= 400 || chat.validation != null)
          Align(alignment: Alignment.centerRight, child: Text(chat.validation ?? '${chat.draft.characters.length}/500',
              style: const TextStyle(fontSize: 14, height: 1.4))),
        Align(alignment: Alignment.centerLeft, child: TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () async {
            final read = await _showPrivacy();
            if (mounted && read == true) _privacyRead = true;
          }, child: const Text('Privacidad de la consulta', style: TextStyle(fontSize: 14)))),
      ]),
    ),
  );
}
