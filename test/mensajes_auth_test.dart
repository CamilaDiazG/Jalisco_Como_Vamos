import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/auth/mensajes_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('credenciales inválidas dan un mensaje fijo', () {
    expect(
      mensajeAuth(
        const AuthApiException(
          'Invalid login credentials',
          statusCode: '400',
          code: 'invalid_credentials',
        ),
      ),
      'El correo o la contraseña no coinciden.',
    );
  });

  test('un correo ya registrado no se confirma al usuario', () {
    const error = AuthApiException(
      'A user with this email address has already been registered',
      statusCode: '422',
      code: 'email_exists',
    );
    final mensaje = mensajeAuth(error);
    expect(mensaje, mensajeAuthGenerico);
    expect(mensaje.toLowerCase(), isNot(contains('registr')));
  });

  test('ningún código conocido o desconocido devuelve el texto del servidor', () {
    const textoInterno = 'detalle interno del servidor 7f3a';
    for (final code in [
      'invalid_credentials',
      'email_not_confirmed',
      'email_exists',
      'user_already_exists',
      'same_password',
      'weak_password',
      'current_password_mismatch',
      'over_request_rate_limit',
      'session_expired',
      'unexpected_failure',
      'codigo_que_no_existe',
      null,
    ]) {
      final mensaje = mensajeAuth(AuthException(textoInterno, code: code));
      expect(mensaje, isNot(contains(textoInterno)), reason: '$code');
      expect(mensaje, isNotEmpty, reason: '$code');
    }
  });

  test('sin código, reconoce credenciales inválidas por el texto', () {
    expect(
      mensajeAuth(const AuthException('Invalid login credentials')),
      'El correo o la contraseña no coinciden.',
    );
    expect(
      mensajeAuth(const AuthException('Email not confirmed')),
      'La cuenta aún no está confirmada. Pide ayuda al equipo.',
    );
    expect(
      mensajeAuth(const AuthException('Database error saving new user')),
      mensajeAuthGenerico,
    );
  });

  test('una falla de red no parece una contraseña equivocada', () {
    expect(
      mensajeAuth(AuthRetryableFetchException(message: 'SocketException')),
      contains('No se pudo conectar'),
    );
    expect(
      mensajeAuth(AuthSessionMissingException()),
      contains('sesión expiró'),
    );
  });

  test('límite de intentos y sesión expirada tienen su propio mensaje', () {
    expect(
      mensajeAuth(const AuthException('x', code: 'over_email_send_rate_limit')),
      contains('Demasiados intentos'),
    );
    expect(
      mensajeAuth(const AuthException('x', code: 'session_not_found')),
      contains('sesión expiró'),
    );
  });
}
