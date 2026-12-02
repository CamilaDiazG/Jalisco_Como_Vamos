import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/ask_conversation.dart';
import '../screens/dashboard_page.dart';
import '../screens/preguntas_page.dart';

/// Mantiene la navegación principal abierta para consultar y comparar datos
/// sin exigir inicio de sesión. Al cerrar sesión o cambiar de cuenta reinicia
/// el Navigator para no dejar rutas privadas detrás.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<AuthState> _authChanges;
  String? _usuarioActual;
  int _navegadorVersion = 0;

  @override
  void initState() {
    super.initState();
    _usuarioActual = Supabase.instance.client.auth.currentSession?.user.id;
    _authChanges = Supabase.instance.client.auth.onAuthStateChange;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: _authChanges,
      builder: (context, snapshot) {
        final session = snapshot.hasData
            ? snapshot.data!.session
            : Supabase.instance.client.auth.currentSession;

        // Si cambia la cuenta o se cierra sesión, reinicia el aviso de voz.
        // Si había una sesión activa y se cerró o cambió a otra persona, se
        // descarta el Navigator completo para no dejar rutas privadas abiertas.
        final nuevoUsuario = session?.user.id;
        if (nuevoUsuario != _usuarioActual) {
          final usuarioAnterior = _usuarioActual;
          _usuarioActual = nuevoUsuario;
          reiniciarAvisoVoz();
          if (usuarioAnterior != null) {
            _navegadorVersion++;
          }
        }

        return _NavegacionPrincipal(key: ValueKey(_navegadorVersion));
      },
    );
  }
}

class _NavegacionPrincipal extends StatefulWidget {
  const _NavegacionPrincipal({super.key});

  @override
  State<_NavegacionPrincipal> createState() => _NavegacionPrincipalState();
}

class _NavegacionPrincipalState extends State<_NavegacionPrincipal> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  // Enable only after the V2 endpoint has been deployed and verified separately.
  final _conversation = AskConversation(
    responseVersion: const bool.fromEnvironment('JCV_ASK_V2') ? 2 : 1,
  );

  @override
  void dispose() {
    _conversation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AskConversationScope(
    conversation: _conversation,
    child: NavigatorPopHandler<Object?>(
    onPopWithResult: (resultado) => _navigatorKey.currentState!.pop(resultado),
    child: Navigator(
      key: _navigatorKey,
      onGenerateRoute: (_) =>
          MaterialPageRoute<void>(builder: (_) => const DashboardPage()),
    ),
    ),
  );
}
