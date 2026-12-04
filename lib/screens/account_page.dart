import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/aviso_privacidad.dart';
import '../auth/login_page.dart';
import '../auth/mensajes_auth.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';
import 'preguntas_page.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _email = TextEditingController();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _busy = false;
  String? _message;
  String? _error;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void dispose() {
    _email.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _perform(Future<void> Function() action, String message) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await action();
      if (mounted) setState(() => _message = message);
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = mensajeAuth(error));
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo completar la acción. Intenta de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeEmail() async {
    final newEmail = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(newEmail)) {
      setState(() => _error = 'Escribe un correo válido.');
      return;
    }
    if (newEmail == _client.auth.currentUser?.email) {
      setState(() => _error = 'Ese ya es tu correo actual.');
      return;
    }
    await _perform(() async {
      await _client.auth.updateUser(UserAttributes(email: newEmail));
      if (!mounted) return;
      _email.clear();
    }, 'Revisa tu correo actual y el nuevo para confirmar el cambio.');
  }

  Future<void> _changePassword() async {
    final current = _currentPassword.text;
    final next = _newPassword.text;
    if (current.isEmpty || next.length < 12 || next != _confirmPassword.text) {
      setState(
        () => _error = 'Escribe tu contraseña actual y una nueva de al menos 12 caracteres; confirma que coincidan.',
      );
      return;
    }
    await _perform(() async {
      await _client.auth.updateUser(
        UserAttributes(currentPassword: current, password: next),
      );
      if (!mounted) return;
      _currentPassword.clear();
      _newPassword.clear();
      _confirmPassword.clear();
    }, 'Contraseña actualizada.');
  }

  Future<void> _signOut() async {
    if (_busy) return;
    final confirmed = await mostrarPanel<bool>(
      context,
      titulo: 'Cerrar sesión',
      contenido: (panelContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '¿Quieres salir de tu cuenta en este dispositivo?',
            style: estilo(15, color: Marca.secundario),
          ),
          const SizedBox(height: Espacio.xl),
          FilledButton(
            onPressed: () => Navigator.pop(panelContext, true),
            child: const Text('Salir'),
          ),
          const SizedBox(height: Espacio.s),
          TextButton(
            onPressed: () => Navigator.pop(panelContext, false),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _perform(
      () => _client.auth.signOut(scope: SignOutScope.local),
      'Sesión cerrada.',
    );
  }

  Future<void> _withdrawMicrophone() async {
    reiniciarAvisoVoz();
    await _perform(
      () =>
          const MethodChannel('jcv/settings')
              .invokeMethod<void>('openAppSettings'),
      'En Permisos, desactiva el micrófono. La app volverá a mostrar el aviso antes de usarlo.',
    );
  }

  Future<void> _deleteAccount() async {
    if (_busy) return;
    final confirmed = await mostrarPanel<bool>(
      context,
      titulo: 'Eliminar mi cuenta',
      contenido: (_) => const DeleteAccountDialog(),
    );
    if (!mounted || confirmed != true) return;
    await _perform(() async {
      await _client.functions.invoke('delete-account');
      await _client.auth.signOut(scope: SignOutScope.local);
    }, 'Cuenta eliminada.');
  }

  Widget _seccion(String titulo) => Padding(
    padding: const EdgeInsets.only(top: Espacio.xxl, bottom: Espacio.s),
    child: Text(
      titulo.toUpperCase(),
      style: estilo(
        12,
        peso: FontWeight.w700,
        color: Marca.secundario,
      ).copyWith(letterSpacing: 1),
    ),
  );

  Widget _campo(
    TextEditingController controller,
    String etiqueta, {
    bool oculto = false,
    TextInputType? teclado,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: Espacio.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EtiquetaCampo(etiqueta),
        TextField(
          controller: controller,
          enabled: !_busy,
          obscureText: oculto,
          enableSuggestions: !oculto,
          autocorrect: false,
          keyboardType: teclado,
          style: estilo(16),
        ),
      ],
    ),
  );

  Widget _desplegable({
    required IconData icono,
    required String titulo,
    required List<Widget> contenido,
  }) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(
      tilePadding: EdgeInsets.zero,
      leading: Icon(icono, color: Marca.azul),
      title: Text(titulo, style: estilo(16, peso: FontWeight.w600)),
      iconColor: Marca.azul,
      collapsedIconColor: Marca.secundario,
      childrenPadding: const EdgeInsets.only(bottom: Espacio.l),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: contenido,
    ),
  );

  Widget _fila({
    required IconData icono,
    required String titulo,
    String? detalle,
    Color color = Marca.tinta,
    required VoidCallback? alPulsar,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    minTileHeight: 56,
    leading: Icon(icono, color: color == Marca.tinta ? Marca.azul : color),
    title: Text(
      titulo,
      style: estilo(16, peso: FontWeight.w600, color: color),
    ),
    subtitle: detalle == null
        ? null
        : Text(detalle, style: estilo(13, color: Marca.secundario)),
    trailing: const Icon(Icons.chevron_right, color: Marca.secundario),
    onTap: alPulsar,
  );

  Future<void> _abrirLogin() async {
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute<bool>(builder: (_) => const LoginPage()));
    if (mounted) {
      setState(() {
        _error = null;
        _message = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _client.auth.currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cuenta')),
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
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      backgroundColor: Marca.azulClaro,
                      child: Icon(
                        Icons.person_outline,
                        size: 28,
                        color: Marca.azul,
                      ),
                    ),
                    const SizedBox(width: Espacio.l),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Consulta abierta',
                            style: estilo(18, peso: FontWeight.w800),
                          ),
                          const SizedBox(height: Espacio.xs),
                          Text(
                            'Puedes ver y comparar todos los datos sin iniciar sesión.',
                            style: estilo(14, color: Marca.secundario),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Espacio.xl),
                const AvisoEnLinea(
                  tipo: TipoAviso.info,
                  titulo: 'Crea una cuenta o inicia sesión',
                  mensaje:
                      'Puedes crear una cuenta con cualquier correo para '
                      'consultar con IA y registrar donativos, o usar un '
                      'correo @tec.mx para responder la encuesta Tec. '
                      'Entras al instante, sin aprobación.',
                ),
                const SizedBox(height: Espacio.l),
                FilledButton(
                  onPressed: _busy ? null : _abrirLogin,
                  child: const Text('Iniciar sesión o crear cuenta'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: Espacio.l),
                  AvisoEnLinea(titulo: _error!, icono: Icons.error_outline),
                ],
                if (_message != null) ...[
                  const SizedBox(height: Espacio.l),
                  AvisoEnLinea(tipo: TipoAviso.exito, titulo: _message!),
                ],
                _seccion('Tus datos y permisos'),
                _fila(
                  icono: Icons.mic_off_outlined,
                  titulo: 'Retirar permiso del micrófono',
                  detalle: 'Abre los ajustes de Android',
                  alPulsar: _busy ? null : _withdrawMicrophone,
                ),
                _fila(
                  icono: Icons.privacy_tip_outlined,
                  titulo: 'Aviso de privacidad',
                  alPulsar: () => mostrarAvisoPrivacidad(context),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final correo = user.email ?? 'Sin correo disponible';
    final verificado = user.emailConfirmedAt != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Tu cuenta')),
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
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Marca.azulClaro,
                    child: Text(
                      correo.isEmpty ? '?' : correo[0].toUpperCase(),
                      style: estilo(
                        22,
                        peso: FontWeight.w800,
                        color: Marca.azul,
                      ),
                    ),
                  ),
                  const SizedBox(width: Espacio.l),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          verificado
                              ? 'Correo verificado'
                              : 'Correo pendiente de verificación',
                          style: estilo(13, color: Marca.secundario),
                        ),
                        SelectableText(
                          correo,
                          style: estilo(16, peso: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: Espacio.l),
                AvisoEnLinea(titulo: _error!, icono: Icons.error_outline),
              ],
              if (_message != null) ...[
                const SizedBox(height: Espacio.l),
                AvisoEnLinea(tipo: TipoAviso.exito, titulo: _message!),
              ],
              if (_busy) ...[
                const SizedBox(height: Espacio.l),
                const LinearProgressIndicator(minHeight: 2),
              ],
              _seccion('Acceso'),
              _desplegable(
                icono: Icons.alternate_email,
                titulo: 'Cambiar correo',
                contenido: [
                  _campo(
                    _email,
                    'Correo nuevo',
                    teclado: TextInputType.emailAddress,
                  ),
                  FilledButton(
                    onPressed: _busy ? null : _changeEmail,
                    child: const Text('Enviar confirmación'),
                  ),
                ],
              ),
              _desplegable(
                icono: Icons.lock_outline,
                titulo: 'Cambiar contraseña',
                contenido: [
                  _campo(_currentPassword, 'Contraseña actual', oculto: true),
                  _campo(
                    _newPassword,
                    'Contraseña nueva (mínimo 12 caracteres)',
                    oculto: true,
                  ),
                  _campo(
                    _confirmPassword,
                    'Repite la contraseña nueva',
                    oculto: true,
                  ),
                  FilledButton(
                    onPressed: _busy ? null : _changePassword,
                    child: const Text('Actualizar contraseña'),
                  ),
                ],
              ),
              _seccion('Tus datos y permisos'),
              _fila(
                icono: Icons.mic_off_outlined,
                titulo: 'Retirar permiso del micrófono',
                detalle: 'Abre los ajustes de Android',
                alPulsar: _busy ? null : _withdrawMicrophone,
              ),
              _fila(
                icono: Icons.privacy_tip_outlined,
                titulo: 'Aviso de privacidad',
                alPulsar: () => mostrarAvisoPrivacidad(context),
              ),
              _fila(
                icono: Icons.logout,
                titulo: 'Cerrar sesión',
                alPulsar: _busy ? null : _signOut,
              ),
              _seccion('Zona de peligro'),
              _fila(
                icono: Icons.delete_outline,
                titulo: 'Eliminar mi cuenta',
                detalle: 'Se borra para siempre',
                color: Marca.error,
                alPulsar: _busy ? null : _deleteAccount,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confirmación de borrado: devuelve true solo si la persona escribe ELIMINAR.
@visibleForTesting
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Se borran tu cuenta, tus accesos y tus respuestas. No se puede deshacer. '
        'Tus donativos quedan registrados sin tu cuenta. Stripe, que procesa los '
        'pagos, conserva sus propios registros del pago y, si pediste recibo, tu correo.',
        style: estilo(15, color: Marca.secundario),
      ),
      const SizedBox(height: Espacio.l),
      const EtiquetaCampo('Escribe ELIMINAR para confirmar'),
      TextField(
        controller: _confirmation,
        autocorrect: false,
        style: estilo(16),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: 'ELIMINAR'),
      ),
      const SizedBox(height: Espacio.xl),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: Marca.error),
        onPressed: _confirmation.text == 'ELIMINAR'
            ? () => Navigator.pop(context, true)
            : null,
        child: const Text('Eliminar'),
      ),
      const SizedBox(height: Espacio.s),
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
    ],
  );
}
