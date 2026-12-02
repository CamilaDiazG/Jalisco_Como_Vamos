import 'dart:async';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../auth/login_page.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';

// Una instancia por aplicación; los callbacks se redirigen a la pantalla activa.
class _Voz {
  static final speech = SpeechToText();
  static VoidCallback? actualizar;
  static ValueChanged<String>? error;
  // Se pide una vez por sesión de la app, antes del permiso del sistema.
  static bool avisoAceptado = false;
  static Future<bool> iniciar() => speech.initialize(
    onStatus: (_) => actualizar?.call(),
    onError: (_) =>
        error?.call('No se pudo reconocer la frase. Puedes escribirla.'),
  );
}

void reiniciarAvisoVoz() => _Voz.avisoAceptado = false;

class PreguntasPage extends StatefulWidget {
  const PreguntasPage({
    super.key,
    this.invoke,
    this.limiteEspera = const Duration(seconds: 60),
  });
  final Future<FunctionResponse> Function(String, Map<String, dynamic>)? invoke;
  // Si la red se queda colgada, la pantalla no debe quedar "Consultando…" para siempre.
  final Duration limiteEspera;
  @override
  State<PreguntasPage> createState() => _PreguntasPageState();
}

class _PreguntasPageState extends State<PreguntasPage>
    with WidgetsBindingObserver {
  final _texto = TextEditingController();
  bool _enviando = false;
  bool _iniciando = false;
  String? _respuesta;
  List<String> _fuentes = [];
  String? _error;
  String? _preguntaEnviada;

  bool get _requiereSesion =>
      widget.invoke == null &&
      Supabase.instance.client.auth.currentSession == null;

  Future<void> _abrirLogin() async {
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute<bool>(builder: (_) => const LoginPage()));
    if (mounted) {
      setState(() => _error = null);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _Voz.actualizar = () {
      if (mounted) setState(() {});
    };
    _Voz.error = (mensaje) {
      if (mounted) setState(() => _error = mensaje);
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _Voz.speech.cancel();
  }

  Future<bool> _aceptarAvisoVoz() async {
    if (_Voz.avisoAceptado) return true;
    final acepto = await mostrarPanel<bool>(
      context,
      titulo: 'Antes de usar el micrófono',
      cerrable: false,
      contenido: (panelContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Tu voz la recibe y la convierte en texto el servicio de voz de tu teléfono '
            '(normalmente Google), que puede procesarla en sus servidores.\n\n'
            'Jalisco Cómo Vamos no recibe ni guarda tu audio. Si pulsas "Enviar pregunta", '
            'el texto llega a nuestro servidor y a Gemini, de Google, para buscar la respuesta. '
            'En el nivel gratuito de Gemini, Google puede usar ese texto para mejorar sus productos. '
            'No incluyas datos personales.',
            style: estilo(15, color: Marca.secundario),
          ),
          const SizedBox(height: Espacio.xl),
          FilledButton(
            onPressed: () => Navigator.pop(panelContext, true),
            child: const Text('Aceptar y usar micrófono'),
          ),
          const SizedBox(height: Espacio.s),
          TextButton(
            onPressed: () => Navigator.pop(panelContext, false),
            child: const Text('Prefiero escribir'),
          ),
        ],
      ),
    );
    _Voz.avisoAceptado = acepto == true;
    return _Voz.avisoAceptado;
  }

  Future<void> _escuchar() async {
    if (_Voz.speech.isListening) {
      await _Voz.speech.stop();
      return;
    }
    if (!await _aceptarAvisoVoz() || !mounted) return;
    setState(() {
      _iniciando = true;
      _error = null;
    });
    try {
      final disponible = await _Voz.iniciar();
      if (!mounted) return;
      if (!disponible) {
        setState(
          () => _error = 'Micrófono o reconocimiento no disponible. Revisa los permisos o escribe tu pregunta.',
        );
        return;
      }
      final idiomas = await _Voz.speech.locales();
      if (!mounted) return;
      final espanol = idiomas
          .where((l) => l.localeId.startsWith('es'))
          .toList();
      if (espanol.isEmpty) {
        setState(
          () => _error =
              'Instala reconocimiento en español o escribe tu pregunta.',
        );
        return;
      }
      await _Voz.speech.listen(
        listenOptions: SpeechListenOptions(
          cancelOnError: true,
          listenMode: ListenMode.confirmation,
          localeId: espanol.first.localeId,
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 3),
        ),
        onResult: (r) {
          if (!mounted) return;
          final frase = r.recognizedWords;
          _texto.value = TextEditingValue(
            text: frase,
            selection: TextSelection.collapsed(offset: frase.length),
          );
          setState(() {});
        },
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo iniciar el micrófono. Puedes escribir la pregunta.',
        );
      }
    } finally {
      if (mounted) setState(() => _iniciando = false);
    }
  }

  Future<void> _enviar() async {
    if (_enviando || _iniciando || _Voz.speech.isListening) return;
    if (_requiereSesion) {
      await _abrirLogin();
      return;
    }
    final pregunta = _texto.text.trim();
    if (pregunta.isEmpty || pregunta.length > 500) {
      setState(() => _error = 'Escribe una pregunta de 1 a 500 caracteres.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _enviando = true;
      _error = null;
      _respuesta = null;
      _fuentes = [];
      _preguntaEnviada = pregunta;
    });
    try {
      final body = <String, dynamic>{
        'question': pregunta,
        'case_id': const Uuid().v4(),
      };
      final Future<FunctionResponse> llamada;
      if (widget.invoke != null) {
        llamada = widget.invoke!('ask', body);
      } else {
        final client = Supabase.instance.client;
        if (client.auth.currentSession == null) {
          throw FunctionException(status: 401);
        }
        llamada = client.functions.invoke('ask', body: body);
      }
      final result = await llamada.timeout(widget.limiteEspera);
      if (result.status != 200) throw FunctionException(status: result.status);
      final data = result.data;
      if (data is! Map ||
          data['answer'] is! String ||
          (data['answer'] as String).trim().isEmpty ||
          data['citations'] is! List ||
          data['retrieved_source_ids'] is! List) {
        throw const FormatException('Respuesta inválida');
      }
      final citations = data['citations'] as List;
      final retrieved = data['retrieved_source_ids'] as List;
      if (retrieved.any((id) => id is! String || id.trim().isEmpty) ||
          citations.any(
            (id) =>
                id is! String || id.trim().isEmpty || !retrieved.contains(id),
          )) {
        throw const FormatException('Fuentes inválidas');
      }
      if (mounted) {
        setState(() {
          _respuesta = data['answer'] as String;
          _fuentes = citations.cast<String>();
        });
      }
    } on FunctionException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.status == 401
              ? 'Tu sesión expiró. Vuelve a iniciar sesión.'
              : e.status == 403
              ? 'Tu cuenta no tiene acceso autorizado a los agregados.'
              : e.status == 429 &&
                    e.details is Map &&
                    (e.details as Map)['code'] == 'RATE_LIMITED'
              ? 'Llegaste al límite de preguntas por ahora. Tu pregunta se conserva; intenta más tarde.'
              : e.status == 429
              ? 'La cuota de IA está agotada temporalmente. Tu pregunta se conserva; intenta más tarde.'
              : 'No se pudo consultar. Reintenta; si persiste, falta configurar el servicio.',
        );
      }
    } on TimeoutException catch (_) {
      if (mounted) {
        setState(
          () => _error = 'La consulta tardó demasiado. Tu pregunta se conserva; intenta de nuevo.',
        );
      }
    } on FormatException catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'El servicio devolvió una respuesta inválida. Intenta de nuevo.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo consultar. Revisa tu sesión y conexión.',
        );
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _Voz.actualizar = null;
    _Voz.error = null;
    _Voz.speech.cancel();
    _texto.dispose();
    super.dispose();
  }

  // Comprobadas contra el servicio: estas preguntas sí encuentran fuentes.
  static const _sugerencias = [
    '¿Cómo está la satisfacción con la vida?',
    '¿Cómo está la felicidad?',
    '¿Cómo perciben su salud?',
  ];

  void _usarSugerencia(String texto) {
    _texto.value = TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
    _enviar();
  }

  String _tituloError(String error) {
    if (error.startsWith('Tu sesión')) return 'Sesión expirada';
    if (error.startsWith('Tu cuenta')) return 'Cuenta sin acceso';
    if (error.startsWith('Llegaste') || error.startsWith('La cuota')) {
      return 'Límite alcanzado';
    }
    if (error.contains('micrófono') ||
        error.contains('reconocer') ||
        error.contains('Instala')) {
      return 'Micrófono no disponible';
    }
    if (error.startsWith('Escribe')) return 'Revisa tu pregunta';
    return 'No se pudo consultar';
  }

  Widget _vacio() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '¿Qué quieres saber de las juventudes del AMG?',
        style: estilo(24, peso: FontWeight.w800),
      ),
      const SizedBox(height: Espacio.s),
      Text(
        'Pregunta por bienestar, salud, educación y trabajo, seguridad, tiempo '
        'libre, hogar, comunidad o transporte. Respondo con el total AMG 2026; '
        'no admito Tec ni filtros por municipio, edad u otros subgrupos.',
        style: estilo(15, color: Marca.secundario),
      ),
      if (_requiereSesion) ...[
        const SizedBox(height: Espacio.l),
        const AvisoEnLinea(
          tipo: TipoAviso.info,
          titulo: 'Inicia sesión para consultar con IA',
          mensaje:
              'Ver y comparar los datos es libre. Para hacer preguntas con IA, inicia sesión con tu cuenta.',
        ),
        const SizedBox(height: Espacio.m),
        FilledButton.icon(
          onPressed: _abrirLogin,
          icon: const Icon(Icons.login),
          label: const Text('Iniciar sesión'),
        ),
      ],
      const SizedBox(height: Espacio.xl),
      Text('Prueba con', style: estilo(14, peso: FontWeight.w700)),
      const SizedBox(height: Espacio.s),
      for (final (i, sugerencia) in _sugerencias.indexed)
        Aparecer(
          orden: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: Espacio.s),
            child: ActionChip(
              avatar: const Icon(Icons.north_east, size: 18, color: Marca.azul),
              label: Text(sugerencia),
              onPressed: _enviando ? null : () => _usarSugerencia(sugerencia),
            ),
          ),
        ),
    ],
  );

  Widget _burbujaPregunta(String pregunta) => Align(
    alignment: Alignment.centerRight,
    child: Aparecer(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.symmetric(
          horizontal: Espacio.l,
          vertical: Espacio.m,
        ),
        decoration: BoxDecoration(
          color: Marca.azul,
          borderRadius: bordeRedondo,
        ),
        child: Text(pregunta, style: estilo(15, color: Colors.white)),
      ),
    ),
  );

  Widget _cargando() => Semantics(
    label: 'Consultando los datos',
    child: Container(
      padding: const EdgeInsets.all(Espacio.l),
      decoration: BoxDecoration(
        color: Marca.superficie,
        borderRadius: bordeRedondo,
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Esqueleto(ancho: 200, alto: 14),
          SizedBox(height: Espacio.s),
          Esqueleto(alto: 12),
          SizedBox(height: Espacio.s),
          Esqueleto(ancho: 140, alto: 12),
        ],
      ),
    ),
  );

  Widget _respuestaVista(String respuesta) {
    final partes = _partesRespuesta(respuesta);
    final abstencion = _fuentes.isEmpty;
    return Aparecer(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(Espacio.l),
        decoration: BoxDecoration(
          color: abstencion ? Marca.amarilloClaro : Marca.superficie,
          borderRadius: bordeRedondo,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (abstencion) ...[
              Text(
                'No hay datos suficientes para responder esto',
                style: estilo(15, peso: FontWeight.w700),
              ),
              const SizedBox(height: Espacio.xs),
            ] else ...[
              Text(
                'Total AMG 2026 · porcentajes ponderados',
                style: estilo(
                  12,
                  peso: FontWeight.w600,
                  color: Marca.secundario,
                ),
              ),
              const SizedBox(height: Espacio.s),
            ],
            for (final (i, parte) in partes.indexed) ...[
              if (i > 0) const SizedBox(height: Espacio.m),
              _ParrafoRespuesta(texto: parte),
            ],
            const SizedBox(height: Espacio.l),
            Text('Fuentes citadas', style: estilo(14, peso: FontWeight.w700)),
            const SizedBox(height: Espacio.s),
            if (_fuentes.isEmpty)
              Text(
                'Sin fuentes citadas para esta respuesta.',
                style: estilo(14, color: Marca.secundario),
              ),
            for (final (i, fuente) in _fuentes.indexed)
              _FuenteCitada(numero: i + 1, id: fuente, respuesta: respuesta),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final escuchando = _Voz.speech.isListening;
    final pregunta = _preguntaEnviada;
    return Scaffold(
      appBar: AppBar(title: const Text('Pregúntale a los datos')),
      body: Column(
        children: [
          if (_enviando)
            const LinearProgressIndicator(
              minHeight: 2,
              semanticsLabel: 'Consultando los datos',
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(Espacio.xl),
              children: [
                if (pregunta == null)
                  _vacio()
                else ...[
                  _burbujaPregunta(pregunta),
                  const SizedBox(height: Espacio.l),
                  if (_enviando) _cargando(),
                  if (_respuesta != null) _respuestaVista(_respuesta!),
                ],
                if (_error != null) ...[
                  const SizedBox(height: Espacio.l),
                  AvisoEnLinea(
                    titulo: _tituloError(_error!),
                    mensaje: _error,
                    icono: Icons.error_outline,
                  ),
                ],
              ],
            ),
          ),
          _Compositor(
            texto: _texto,
            enviando: _enviando,
            iniciando: _iniciando,
            escuchando: escuchando,
            alEscuchar: _escuchar,
            alEnviar: _enviar,
          ),
        ],
      ),
    );
  }
}

const _prefijoContexto =
    'Encuesta de juventudes 2026. AMG; todos los municipios y edades disponibles; porcentajes ponderados. ';

/// La respuesta llega como párrafos "extracto [id]". Se muestra sin el
/// contexto repetido ni los identificadores, que van en "Fuentes citadas".
List<String> _partesRespuesta(String respuesta) => respuesta
    .split('\n\n')
    .map(
      (p) => p
          .replaceFirst(RegExp(r'\s*\[[^\]]+\]\s*$'), '')
          .replaceFirst(_prefijoContexto, '')
          .trim(),
    )
    .where((p) => p.isNotEmpty)
    .toList();

const _titulosBienestar = {
  'satisfaccion_vida': 'Satisfacción con la vida',
  'felicidad': 'Felicidad',
  'salud_mental': 'Salud mental',
};

/// Un extracto como "Título. Etiqueta: 12.5%. ... n válido=1; n muestra=2."
/// se muestra con el título, una barra por porcentaje y el tamaño de muestra.
class _ParrafoRespuesta extends StatelessWidget {
  final String texto;
  const _ParrafoRespuesta({required this.texto});

  @override
  Widget build(BuildContext context) {
    final corte = texto.indexOf('. ');
    if (corte < 0) return SelectableText(texto, style: estilo(15));
    final titulo = texto.substring(0, corte);
    var resto = texto.substring(corte + 2);
    final datos = RegExp(r'([^.:]+?): (\d+(?:\.\d+)?)%\.\s*')
        .allMatches(resto)
        .map((m) => (m.group(1)!.trim(), double.parse(m.group(2)!)))
        .toList();
    resto = resto
        .replaceAll(RegExp(r'([^.:]+?): (\d+(?:\.\d+)?)%\.\s*'), '')
        .replaceAllMapped(
          RegExp(r'n válido=(\d+); n muestra=(\d+)\.'),
          (m) => '${m[1]} respuestas válidas de ${m[2]} cuestionarios.',
        )
        .replaceAll('..', '.')
        .trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _titulosBienestar[titulo] ?? titulo,
          style: estilo(16, peso: FontWeight.w700),
        ),
        const SizedBox(height: Espacio.s),
        for (final (etiqueta, valor) in datos)
          Padding(
            padding: const EdgeInsets.only(bottom: Espacio.s),
            child: Semantics(
              label: '$etiqueta: $valor por ciento',
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(etiqueta, style: estilo(14))),
                        Text(
                          '${valor.toStringAsFixed(2)}%',
                          style: estilo(14, peso: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: Espacio.xs),
                    BarraAnimada(valor: valor, color: Marca.azul, alto: 6),
                  ],
                ),
              ),
            ),
          ),
        if (resto.isNotEmpty)
          Text(resto, style: estilo(13, color: Marca.secundario)),
      ],
    );
  }
}

const _nombresDimension = {
  'bienestar': 'Bienestar subjetivo',
  'educacion_trabajo': 'Educación y trabajo',
  'salud': 'Salud',
  'seguridad': 'Seguridad',
  'tiempo_libre': 'Tiempo libre',
  'hogar_familia': 'Hogar y familia',
  'comunidad': 'Comunidad',
  'transporte': 'Transporte',
};

class _FuenteCitada extends StatefulWidget {
  final int numero;
  final String id;
  final String respuesta;

  const _FuenteCitada({
    required this.numero,
    required this.id,
    required this.respuesta,
  });

  @override
  State<_FuenteCitada> createState() => _FuenteCitadaState();
}

class _FuenteCitadaState extends State<_FuenteCitada> {
  bool _abierta = false;

  String get _nombre {
    final partes = widget.id.split(':').map(Uri.decodeComponent).toList();
    if (partes.length < 8 || partes.first != 'jcv') return widget.id;
    final dimension = _nombresDimension[partes[6]] ?? partes[6];
    final parrafo = widget.respuesta
        .split('\n\n')
        .firstWhere((p) => p.contains('[${widget.id}]'), orElse: () => '');
    final titulo = RegExp(r'ponderados\. (.+?)\. ')
        .firstMatch(parrafo)
        ?.group(1);
    return titulo == null
        ? dimension
        : '$dimension · ${_titulosBienestar[titulo] ?? titulo}';
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Espacio.s),
    child: Material(
      color: Colors.white,
      borderRadius: bordeRedondo,
      child: InkWell(
        borderRadius: bordeRedondo,
        onTap: () => setState(() => _abierta = !_abierta),
        child: Padding(
          padding: const EdgeInsets.all(Espacio.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: Marca.azulClaro,
                    child: Text(
                      '${widget.numero}',
                      style: estilo(
                        12,
                        peso: FontWeight.w700,
                        color: Marca.azul,
                      ),
                    ),
                  ),
                  const SizedBox(width: Espacio.m),
                  Expanded(
                    child: Text(
                      _nombre,
                      style: estilo(14, peso: FontWeight.w600),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _abierta ? 0.5 : 0,
                    duration: Movimiento.corto,
                    child: const Icon(
                      Icons.expand_more,
                      color: Marca.secundario,
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: Movimiento.corto,
                curve: Movimiento.entrada,
                alignment: Alignment.topLeft,
                child: _abierta
                    ? Padding(
                        padding: const EdgeInsets.only(top: Espacio.s),
                        child: SelectableText(
                          'Identificador de la fuente: ${widget.id}',
                          style: estilo(12, color: Marca.secundario),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Compositor extends StatelessWidget {
  final TextEditingController texto;
  final bool enviando;
  final bool iniciando;
  final bool escuchando;
  final VoidCallback alEscuchar;
  final VoidCallback alEnviar;

  const _Compositor({
    required this.texto,
    required this.enviando,
    required this.iniciando,
    required this.escuchando,
    required this.alEscuchar,
    required this.alEnviar,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 6,
    shadowColor: Marca.tinta.withValues(alpha: 0.25),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Espacio.l,
          Espacio.m,
          Espacio.l,
          Espacio.m,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Al enviar, el texto llega a nuestro servidor y a Gemini, de Google, '
              'que en su nivel gratuito puede usarlo para mejorar sus productos. '
              'No incluyas datos personales.',
              style: estilo(12, color: Marca.secundario),
            ),
            const SizedBox(height: Espacio.s),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: texto,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    enabled: !enviando && !escuchando,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => alEnviar(),
                    style: estilo(16),
                    decoration: InputDecoration(
                      hintText: escuchando
                          ? 'Escuchando…'
                          : 'Escribe tu pregunta',
                      counterText: '',
                      fillColor: Marca.superficie,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: bordeRedondo,
                        borderSide: BorderSide.none,
                      ),
                      disabledBorder: OutlineInputBorder(
                        borderRadius: bordeRedondo,
                        borderSide: BorderSide.none,
                      ),
                      suffixIcon: IconButton(
                        onPressed: enviando || iniciando ? null : alEscuchar,
                        tooltip: escuchando
                            ? 'Detener escucha'
                            : 'Escuchar una frase',
                        color: escuchando ? Marca.rojo : Marca.azul,
                        icon: Icon(escuchando ? Icons.stop : Icons.mic),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: Espacio.s),
                SizedBox(
                  width: 52,
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(52, 52),
                    ),
                    onPressed: enviando || iniciando || escuchando
                        ? null
                        : alEnviar,
                    child: Tooltip(
                      message: 'Enviar pregunta',
                      child: enviando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.arrow_upward),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
