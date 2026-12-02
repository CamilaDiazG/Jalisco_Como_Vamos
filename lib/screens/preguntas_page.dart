import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/ask_conversation.dart';
import 'ask_evidence.dart';

class _Voz {
  static final speech = SpeechToText();
  static bool avisoAceptado = false;
}
void reiniciarAvisoVoz() => _Voz.avisoAceptado = false;

class PreguntasPage extends StatefulWidget {
  const PreguntasPage({
    super.key, this.invoke, this.controller,
    this.limiteEspera = const Duration(seconds: 60),
    this.voiceVerified = false, this.onSignIn,
  }) : assert(controller == null || invoke == null);
  final AskInvoke? invoke;
  final AskConversation? controller;
  final Duration limiteEspera;
  /// Opt-in only after recognition has been verified on the target environment.
  final bool voiceVerified;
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

  Future<bool?> _showPrivacy({bool beforeSend = false}) => showModalBottomSheet<bool>(
    context: context, useRootNavigator: false, isScrollControlled: true,
    useSafeArea: true, showDragHandle: true, backgroundColor: Colors.white,
    builder: (context) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Expanded(child: Text('Privacidad de la consulta',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
          IconButton(tooltip: 'Cerrar privacidad', onPressed: () => Navigator.pop(context, false),
              icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 16),
        Text(_privacy, style: const TextStyle(fontSize: 16, height: 1.5)),
        const SizedBox(height: 16),
        const Text('La conversación se conserva solo en memoria durante esta sesión. '
            'Al iniciar una nueva conversación o cerrar sesión se descarta.',
            style: TextStyle(fontSize: 16, height: 1.5)),
        if (widget.voiceVerified) ...[
          const SizedBox(height: 16),
          const Text('La voz la procesa el servicio de reconocimiento del teléfono, '
              'que puede utilizar sus servidores. Jalisco Cómo Vamos no guarda tu audio. '
              'La transcripción se puede revisar antes de enviarla.',
              style: TextStyle(fontSize: 16, height: 1.5)),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: () => Navigator.pop(context, true),
            child: Text(beforeSend ? 'Enviar pregunta' : 'Entendido')),
      ])),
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

  Future<void> _showScope() => showModalBottomSheet<void>(
    context: context, useRootNavigator: false, isScrollControlled: true,
    useSafeArea: true, showDragHandle: true,
    builder: (context) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Text('Qué datos puedes consultar',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        const Text('Encuesta de Juventudes 2026 · Total AMG\n\n'
            'Esta consulta no incluye Tec ni filtros por municipio, edad u otros subgrupos. '
            'Tampoco permite comparaciones entre periodos, correlaciones o conclusiones causales.\n\n'
            'Si un resultado no está disponible o su muestra no es publicable, lo indicaremos.',
            style: TextStyle(fontSize: 16, height: 1.5)),
        const SizedBox(height: 20),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Listo')),
      ])),
  );

  Future<void> _voice() async {
    if (!widget.voiceVerified || chat.busy || _startingVoice) return;
    if (_listening) {
      await _Voz.speech.stop();
      return;
    }
    if (!_Voz.avisoAceptado) {
      final accepted = await showDialog<bool>(
        context: context, useRootNavigator: false,
        builder: (context) => AlertDialog(
          title: const Text('Aviso de privacidad del micrófono'),
          content: const SingleChildScrollView(child: Text(
            'El servicio de voz de tu teléfono puede procesar tu audio en sus servidores. '
            'Jalisco Cómo Vamos no recibe ni guarda tu audio.\n\n'
            'La transcripción se puede editar. Solo al pulsar enviar llegará a nuestro servidor y a Gemini. '
            'En el nivel gratuito, Google puede usar ese texto para mejorar sus productos. No incluyas datos personales.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Prefiero escribir')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Usar micrófono')),
          ],
        ),
      );
      if (!mounted || accepted != true) return;
      _Voz.avisoAceptado = true;
    }
    setState(() { _startingVoice = true; _voiceError = null; });
    final before = chat.draft;
    try {
      final available = await _Voz.speech.initialize(
        onStatus: (_) {
          if (mounted) {
            setState(() => _listening = _Voz.speech.isListening);
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() {
              _listening = false;
              _voiceError = 'No se pudo reconocer la frase. Puedes escribirla o revisar los permisos.';
            });
          }
        },
      );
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.voiceVerified && state != AppLifecycleState.resumed) {
      unawaited(_Voz.speech.cancel());
      if (mounted) setState(() => _listening = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _conversation?.removeListener(_changed);
    if (_ownsConversation) _conversation?.dispose();
    if (widget.voiceVerified) unawaited(_Voz.speech.cancel());
    _text.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (widget.onSignIn != null) {
      widget.onSignIn!();
    } else if (widget.invoke == null && widget.controller == null) {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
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
              const Expanded(child: Text('Pregúntale a los datos',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.25))),
              TextButton(key: const Key('ask-new'),
                onPressed: chat.turns.isEmpty && chat.draft.isEmpty ? null : () {
                  if (widget.voiceVerified) unawaited(_Voz.speech.cancel());
                  setState(() { _listening = false; _voiceError = null; });
                  chat.newConversation();
                }, child: const Text('Nueva')),
            ])),
          const Divider(height: 1, color: Color(0xFFDBE3EC)),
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
            Align(alignment: Alignment.centerLeft, child: Image.asset(
              'assets/images/logo_jaliscocomovamos.png', width: 164, height: 58,
              fit: BoxFit.contain, alignment: Alignment.centerLeft, semanticLabel: 'Jalisco Cómo Vamos')),
            const SizedBox(height: 18),
            Text('Juventudes 2026 · Total AMG',
                style: TextStyle(fontSize: 14, height: 1.5, color: primary)),
            const SizedBox(height: 28),
            Semantics(header: true, child: Text('Entiende tu entorno.\nPregunta a los datos.',
              style: TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w600, color: primary))),
            const SizedBox(height: 28),
            _suggestion('¿Cómo está la felicidad?'),
            const Divider(height: 1, color: Color(0xFFDBE3EC)),
            _suggestion('¿Qué datos hay de salud?'),
            const Divider(height: 1, color: Color(0xFFDBE3EC)),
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
            decoration: BoxDecoration(color: const Color(0xFFE8EFF7), borderRadius: BorderRadius.circular(16)),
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
              SelectableText(response!.answer, style: const TextStyle(fontSize: 16, height: 1.5)),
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

  Widget _failure(ChatTurn turn) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Semantics(liveRegion: true, child: Text(turn.failure!.message,
        style: const TextStyle(fontSize: 16, height: 1.5))),
    const SizedBox(height: 8),
    if (turn.failure!.action == AskFailureAction.retry && turn.id == chat.turns.last.id)
      TextButton(onPressed: chat.busy ? null : () => chat.retry(turn.id), child: const Text('Reintentar')),
    if (turn.failure!.action == AskFailureAction.signIn)
      TextButton(onPressed: _signIn, child: const Text('Volver a iniciar sesión')),
  ]);

  Widget _composer(Color primary) => SafeArea(top: false,
    child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_voiceError != null) ...[
          Text(_voiceError!, style: const TextStyle(fontSize: 14, height: 1.4)),
          TextButton(onPressed: () async {
            try { await const MethodChannel('jcv/settings').invokeMethod<void>('openAppSettings'); }
            catch (_) { if (mounted) setState(() => _voiceError = 'Abre los permisos desde los ajustes de Android.'); }
          }, child: const Text('Revisar permisos')),
        ],
        if (_listening) const Text('Escuchando… Revisa la transcripción antes de enviar.',
            style: TextStyle(fontSize: 14, height: 1.4)),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF4F6F9), borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _focus.hasFocus ? primary : const Color(0xFF738296))),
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
                hintText: 'Escribe tu pregunta', border: InputBorder.none,
                enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 10),
                counterText: '',
              ),
            )),
            if (widget.voiceVerified)
              IconButton(tooltip: _listening ? 'Detener escucha' : 'Dictar una frase',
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
        if (!_compact)
          Padding(padding: const EdgeInsets.only(top: 8, left: 8, right: 8),
            child: Text(_privacy, style: const TextStyle(fontSize: 14, height: 1.35, color: Color(0xFF596B80)))),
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
