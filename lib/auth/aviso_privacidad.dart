import 'package:flutter/material.dart';

import '../ui/componentes.dart';
import '../ui/tema.dart';

const _secciones = [
  (
    'Tu cuenta',
    'Guardamos tu correo para iniciar sesión. La sesión se guarda cifrada en tu teléfono.',
  ),
  (
    'Resultados',
    'La app solo muestra resultados agregados de la encuesta, nunca respuestas individuales.',
  ),
  (
    'Preguntas por texto o voz',
    'Tu voz la convierte en texto el servicio de voz de tu teléfono. Al enviar una '
        'pregunta, el texto llega a nuestro servidor y a Gemini, de Google. En el nivel '
        'gratuito, Google puede usar ese texto, así que no incluyas datos personales.',
  ),
  (
    'Donativos',
    'El pago se realiza con Stripe; la app no guarda datos de tu tarjeta. Stripe '
        'conserva sus registros del pago y, si pediste recibo, tu correo.',
  ),
  (
    'Encuesta Tec',
    'Si participas, guardamos tus respuestas con tu consentimiento y solo se publican de forma agregada.',
  ),
  (
    'Tus decisiones',
    'Puedes retirar el permiso del micrófono y eliminar tu cuenta desde Tu cuenta.',
  ),
];

Future<void> mostrarAvisoPrivacidad(BuildContext context) {
  return mostrarPanel<void>(
    context,
    titulo: 'Aviso de privacidad',
    contenido: (panelContext) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (titulo, texto) in _secciones) ...[
          Text(titulo, style: estilo(15, peso: FontWeight.w700)),
          const SizedBox(height: Espacio.xs),
          Text(texto, style: estilo(14, color: Marca.secundario)),
          const SizedBox(height: Espacio.l),
        ],
        const SizedBox(height: Espacio.s),
        FilledButton(
          onPressed: () => Navigator.pop(panelContext),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}
