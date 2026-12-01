import 'package:supabase_flutter/supabase_flutter.dart';

const mensajeAuthGenerico =
    'No se pudo completar la acción. Revisa los datos e intenta de nuevo.';

/// Traduce un error de Supabase Auth a un mensaje fijo en español.
///
/// Nunca devuelve `error.message`: el texto del servidor puede revelar si un
/// correo ya está registrado o detalles internos del servicio.
String mensajeAuth(AuthException error) {
  // Estos tipos no traen código; sin esto, una falla de red parecería
  // una contraseña equivocada.
  if (error is AuthRetryableFetchException) {
    return 'No se pudo conectar. Revisa tu conexión e intenta nuevamente.';
  }
  if (error is AuthSessionMissingException) {
    return 'Tu sesión expiró. Vuelve a iniciar sesión.';
  }
  switch (error.code) {
    case 'invalid_credentials':
      return 'El correo o la contraseña no coinciden.';
    case 'email_not_confirmed':
      return 'La cuenta aún no está confirmada. Pide ayuda al equipo.';
    case 'same_password':
      return 'La nueva contraseña debe ser distinta de la actual.';
    case 'weak_password':
      return 'La contraseña es muy débil. Usa una más larga y difícil de adivinar.';
    case 'current_password_mismatch':
    case 'current_password_required':
    case 'reauthentication_needed':
    case 'reauthentication_not_valid':
      return 'Confirma tu contraseña actual e intenta de nuevo.';
    case 'over_request_rate_limit':
    case 'over_email_send_rate_limit':
      return 'Demasiados intentos. Espera unos minutos e intenta de nuevo.';
    case 'session_expired':
    case 'session_not_found':
    case 'session_missing':
    case 'refresh_token_not_found':
      return 'Tu sesión expiró. Vuelve a iniciar sesión.';
    case null:
      // Servidores sin código de error: se reconoce el caso, pero no se
      // muestra el texto original.
      final texto = error.message.toLowerCase();
      if (texto.contains('invalid login credentials')) {
        return mensajeAuth(const AuthException('', code: 'invalid_credentials'));
      }
      if (texto.contains('email not confirmed')) {
        return mensajeAuth(const AuthException('', code: 'email_not_confirmed'));
      }
      return mensajeAuthGenerico;
    default:
      // email_exists y cualquier otro código caen aquí a propósito.
      return mensajeAuthGenerico;
  }
}
