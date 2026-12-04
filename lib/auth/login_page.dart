import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/componentes.dart';
import '../ui/tema.dart';
import 'aviso_privacidad.dart';
import 'mensajes_auth.dart';

const _mensajeConexion =
    'No se pudo conectar. Revisa tu conexión e intenta nuevamente.';

bool _correoValido(String correo) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(correo);

class LoginPage extends StatefulWidget {
  final String? aviso;
  const LoginPage({super.key, this.aviso});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _password = TextEditingController();
  bool _ocupado = false;
  bool _ocultarPassword = true;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_ocupado || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _ocupado = true;
      _error = null;
    });

    try {
      final respuesta = await Supabase.instance.client.auth.signInWithPassword(
        email: _correo.text.trim(),
        password: _password.text,
      );
      if (!mounted) return;
      if (respuesta.session == null) {
        setState(
          () => _error = 'No se abrió una sesión. Intenta entrar nuevamente.',
        );
      } else {
        _password.clear();
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      }
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _error = mensajeAuth(error));
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = _mensajeConexion);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _recuperar() => mostrarPanel<void>(
    context,
    titulo: 'Recuperar contraseña',
    contenido: (_) => _RecuperarContrasena(correoInicial: _correo.text.trim()),
  );

  Future<void> _abrirRegistro(_TipoCuenta tipoInicial) async {
    final entro = await mostrarPanel<bool>(
      context,
      titulo: tipoInicial == _TipoCuenta.tec
          ? 'Crear cuenta Tec'
          : 'Crear cuenta',
      contenido: (_) => _RegistroCuenta(tipoInicial: tipoInicial),
    );
    if (entro == true && mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
    }
  }

  Widget _avisoError() {
    final error = _error ?? widget.aviso;
    if (error == null) return const SizedBox.shrink();
    final esConexion = error == _mensajeConexion;
    return Padding(
      padding: const EdgeInsets.only(bottom: Espacio.l),
      child: AvisoEnLinea(
        titulo: esConexion ? 'No se pudo conectar' : error,
        mensaje: esConexion
            ? 'Revisa tu conexión a internet e inténtalo de nuevo.'
            : null,
        icono: esConexion ? Icons.cloud_off_outlined : Icons.error_outline,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final puedeVolver = Navigator.of(context).canPop();
    return Scaffold(
      appBar: puedeVolver ? AppBar(title: const Text('Iniciar sesión')) : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 468,
                  minHeight: constraints.maxHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Espacio.xl),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(height: puedeVolver ? Espacio.m : Espacio.xl),
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: LogoJcv(alto: 44),
                            ),
                            SizedBox(
                              height: puedeVolver
                                  ? Espacio.xl
                                  : Espacio.xxl + Espacio.s,
                            ),
                            Text(
                              'Inicia sesión',
                              style: estilo(32, peso: FontWeight.w800),
                            ),
                            const SizedBox(height: Espacio.s),
                            Text(
                              'No necesitas cuenta para ver ni comparar los datos. '
                              'Inicia sesión para responder la encuesta Tec, consultar con IA o donar.',
                              style: estilo(15, color: Marca.secundario),
                            ),
                            const SizedBox(height: Espacio.xl),
                            const EtiquetaCampo('Correo electrónico'),
                            TextFormField(
                              controller: _correo,
                              enabled: !_ocupado,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              autofillHints: const [AutofillHints.username],
                              style: estilo(16),
                              decoration: InputDecoration(
                                hintText: 'nombre@correo.com',
                                filled: true,
                                fillColor: _ocupado
                                    ? Marca.superficie
                                    : Colors.white,
                              ),
                              validator: (value) {
                                final correo = value?.trim() ?? '';
                                if (correo.isEmpty) return 'Escribe tu correo.';
                                if (!_correoValido(correo)) {
                                  return 'Revisa tu correo. Debe tener el formato nombre@correo.com.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: Espacio.l),
                            const EtiquetaCampo('Contraseña'),
                            TextFormField(
                              controller: _password,
                              enabled: !_ocupado,
                              obscureText: _ocultarPassword,
                              autocorrect: false,
                              enableSuggestions: false,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onFieldSubmitted: (_) => _entrar(),
                              style: estilo(16),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: _ocupado
                                    ? Marca.superficie
                                    : Colors.white,
                                suffixIcon: IconButton(
                                  tooltip: _ocultarPassword
                                      ? 'Mostrar contraseña'
                                      : 'Ocultar contraseña',
                                  onPressed: _ocupado
                                      ? null
                                      : () => setState(
                                          () => _ocultarPassword =
                                              !_ocultarPassword,
                                        ),
                                  icon: Icon(
                                    _ocultarPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (value) =>
                                  value == null || value.isEmpty
                                  ? 'Escribe tu contraseña.'
                                  : null,
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: _ocupado ? null : _recuperar,
                                child: const Text('¿Olvidaste tu contraseña?'),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: Espacio.xl),
                            _avisoError(),
                            FilledButton(
                              // Mientras entra conserva el azul con "Entrando…".
                              style: FilledButton.styleFrom(
                                disabledBackgroundColor: Marca.azul.withValues(
                                  alpha: 0.85,
                                ),
                                disabledForegroundColor: Colors.white,
                              ),
                              onPressed: _ocupado ? null : _entrar,
                              child: AnimatedSwitcher(
                                duration: Movimiento.corto,
                                child: _ocupado
                                    ? const Row(
                                        key: ValueKey('entrando'),
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          ),
                                          SizedBox(width: Espacio.m),
                                          Text('Entrando…'),
                                        ],
                                      )
                                    : const Text(
                                        'Entrar',
                                        key: ValueKey('entrar'),
                                      ),
                              ),
                            ),
                            const SizedBox(height: Espacio.m),
                            Text(
                              '¿Aún no tienes cuenta? Entra al instante, sin aprobación:',
                              textAlign: TextAlign.center,
                              style: estilo(13, color: Marca.secundario),
                            ),
                            const SizedBox(height: Espacio.xs),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: Espacio.s,
                              children: [
                                OutlinedButton(
                                  onPressed: _ocupado
                                      ? null
                                      : () => _abrirRegistro(
                                          _TipoCuenta.general,
                                        ),
                                  child: const Text('Crear cuenta'),
                                ),
                                TextButton(
                                  onPressed: _ocupado
                                      ? null
                                      : () => _abrirRegistro(_TipoCuenta.tec),
                                  child: const Text('Crear cuenta Tec'),
                                ),
                              ],
                            ),
                            Center(
                              child: TextButton(
                                onPressed: () =>
                                    mostrarAvisoPrivacidad(context),
                                child: Text(
                                  'Aviso de privacidad',
                                  style: estilo(13, color: Marca.secundario)
                                      .copyWith(
                                        decoration: TextDecoration.underline,
                                        decorationColor: Marca.secundario,
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(height: Espacio.l),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecuperarContrasena extends StatefulWidget {
  final String correoInicial;
  const _RecuperarContrasena({required this.correoInicial});

  @override
  State<_RecuperarContrasena> createState() => _RecuperarContrasenaState();
}

class _RecuperarContrasenaState extends State<_RecuperarContrasena> {
  final _form = GlobalKey<FormState>();
  late final _correo = TextEditingController(text: widget.correoInicial);
  bool _enviando = false;
  bool _enviado = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando || !_form.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        _correo.text.trim(),
      );
      if (mounted) setState(() => _enviado = true);
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = mensajeAuth(error));
    } catch (_) {
      if (mounted) setState(() => _error = _mensajeConexion);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_enviado) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AvisoEnLinea(
            tipo: TipoAviso.exito,
            titulo: 'Revisa tu correo',
            mensaje:
                'Si hay una cuenta con ese correo, te enviamos un enlace para '
                'crear una contraseña nueva. Revisa también el correo no deseado.',
          ),
          const SizedBox(height: Espacio.xl),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver a iniciar sesión'),
          ),
        ],
      );
    }
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Escribe el correo de tu cuenta y te enviaremos un enlace para crear una contraseña nueva.',
            style: estilo(15, color: Marca.secundario),
          ),
          const SizedBox(height: Espacio.l),
          const EtiquetaCampo('Correo electrónico'),
          TextFormField(
            controller: _correo,
            enabled: !_enviando,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            style: estilo(16),
            decoration: const InputDecoration(hintText: 'nombre@correo.com'),
            validator: (value) {
              final correo = value?.trim() ?? '';
              if (correo.isEmpty) return 'Escribe tu correo.';
              if (!_correoValido(correo)) {
                return 'Revisa tu correo. Debe tener el formato nombre@correo.com.';
              }
              return null;
            },
            onFieldSubmitted: (_) => _enviar(),
          ),
          if (_error != null) ...[
            const SizedBox(height: Espacio.l),
            AvisoEnLinea(titulo: _error!),
          ],
          const SizedBox(height: Espacio.xl),
          FilledButton(
            onPressed: _enviando ? null : _enviar,
            child: Text(_enviando ? 'Enviando…' : 'Enviar enlace'),
          ),
        ],
      ),
    );
  }
}

enum _TipoCuenta { general, tec }

class _RegistroCuenta extends StatefulWidget {
  final _TipoCuenta tipoInicial;
  const _RegistroCuenta({required this.tipoInicial});

  @override
  State<_RegistroCuenta> createState() => _RegistroCuentaState();
}

class _RegistroCuentaState extends State<_RegistroCuenta> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _password = TextEditingController();
  late _TipoCuenta _tipo = widget.tipoInicial;
  bool _ocupado = false;
  bool _ocultarPassword = true;
  bool _creada = false;
  String? _error;

  bool get _esTec => _tipo == _TipoCuenta.tec;

  @override
  void dispose() {
    _correo.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _crear() async {
    if (_ocupado || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      final respuesta = await Supabase.instance.client.auth.signUp(
        email: _correo.text.trim().toLowerCase(),
        password: _password.text,
      );
      _password.clear();
      if (!mounted) return;
      if (respuesta.session != null) {
        Navigator.pop(context, true);
      } else {
        setState(() => _creada = true);
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = mensajeAuth(error));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo registrar. Revisa tu conexión.');
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_creada) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AvisoEnLinea(
            tipo: TipoAviso.exito,
            titulo: 'Cuenta creada',
            mensaje:
                'Tu cuenta quedó lista. Ahora puedes iniciar sesión con tu '
                'correo y contraseña.',
          ),
          const SizedBox(height: Espacio.xl),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Entendido'),
          ),
        ],
      );
    }
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<_TipoCuenta>(
            segments: const [
              ButtonSegment(
                value: _TipoCuenta.general,
                label: Text('Correo personal'),
                icon: Icon(Icons.person_outline, size: 18),
              ),
              ButtonSegment(
                value: _TipoCuenta.tec,
                label: Text('Correo Tec'),
                icon: Icon(Icons.school_outlined, size: 18),
              ),
            ],
            selected: {_tipo},
            onSelectionChanged: _ocupado
                ? null
                : (selection) => setState(() {
                    _tipo = selection.first;
                    _error = null;
                  }),
          ),
          const SizedBox(height: Espacio.m),
          Text(
            _esTec
                ? 'Usa tu correo institucional @tec.mx para entrar al instante y poder responder la encuesta de bienestar Tec, consultar con IA o donar.'
                : 'Usa cualquier correo electrónico para entrar al instante, consultar con IA y registrar donativos (sin aprobación).',
            style: estilo(14, color: Marca.secundario),
          ),
          const SizedBox(height: Espacio.l),
          EtiquetaCampo(_esTec ? 'Correo Tec' : 'Correo electrónico'),
          TextFormField(
            controller: _correo,
            enabled: !_ocupado,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            style: estilo(16),
            decoration: InputDecoration(
              hintText: _esTec ? 'a01234567@tec.mx' : 'nombre@correo.com',
            ),
            validator: (value) {
              final correo = value?.trim().toLowerCase() ?? '';
              if (correo.isEmpty) return 'Escribe tu correo.';
              if (!_correoValido(correo)) {
                return _esTec
                    ? 'Revisa tu correo. Debe tener el formato nombre@tec.mx.'
                    : 'Revisa tu correo. Debe tener el formato nombre@correo.com.';
              }
              if (_esTec) {
                final dominio = correo.split('@').last;
                if (dominio != 'tec.mx' && !dominio.endsWith('.tec.mx')) {
                  return 'Usa tu correo institucional Tec.';
                }
              }
              return null;
            },
          ),
          const SizedBox(height: Espacio.l),
          const EtiquetaCampo('Contraseña nueva'),
          TextFormField(
            controller: _password,
            enabled: !_ocupado,
            obscureText: _ocultarPassword,
            autocorrect: false,
            enableSuggestions: false,
            style: estilo(16),
            decoration: InputDecoration(
              hintText: 'Mínimo 8 caracteres',
              suffixIcon: IconButton(
                tooltip: _ocultarPassword
                    ? 'Mostrar contraseña'
                    : 'Ocultar contraseña',
                onPressed: _ocupado
                    ? null
                    : () => setState(
                        () => _ocultarPassword = !_ocultarPassword,
                      ),
                icon: Icon(
                  _ocultarPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) => (value ?? '').length < 8
                ? 'Crea una contraseña de al menos 8 caracteres.'
                : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: Espacio.l),
            AvisoEnLinea(titulo: _error!),
          ],
          const SizedBox(height: Espacio.xl),
          FilledButton(
            onPressed: _ocupado ? null : _crear,
            child: Text(
              _ocupado
                  ? 'Creando…'
                  : (_esTec ? 'Crear cuenta Tec' : 'Crear cuenta'),
            ),
          ),
        ],
      ),
    );
  }
}
