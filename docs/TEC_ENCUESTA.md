# Encuesta breve Tec · propuesta para revisión

Se prepararon **14 preguntas** a partir del libro de códigos de la Encuesta de Bienestar de Jóvenes AMG (julio–agosto 2026). Son dos de perfil (edad, identidad de género opcional) y 12 sobre bienestar subjetivo, educación y trabajo, salud, seguridad, tiempo libre, hogar, comunidad y transporte. Los códigos y opciones están en `assets/survey/tec_draft.json`, con los identificadores originales `Q_...` y `T_Q_...`.

El texto se abrevia para responderlo en el teléfono; algunas preguntas se adaptaron de entrevista oral a autollenado, especialmente salud mental, actividad artística, trabajo y comunidad. **La comparación es descriptiva**, no un estimador representativo ni una equivalencia metodológica exacta. AMG se pondera; Tec es una muestra voluntaria sin ponderar. La pregunta de edad limita Tec a 18–29 años; el corte Tec 15–19 contiene solo 18–19 años y no equivale al corte AMG 15–19.

## Antes de abrir la encuesta

1. Revisar con el socio formador **cada pregunta y opción** del JSON, sus periodos de referencia, población objetivo, uso estadístico y si se permite comparación con AMG.
2. Sustituir `[RESPONSABLE]`, `[CONTACTO]` y `[PLAZO Y PROCEDIMIENTO]` en consentimiento y aviso por información real y aprobada. Definir cómo solicitar retiro/borrado; revisar si se permiten preguntas sobre salud mental y seguridad. Guardar versión y aprobación documentada.
3. Confirmar que las cuentas elegibles usan el dominio `tec.mx` (o un subdominio). Si no, ajustar `eligibility.email_domains` **en el instrumento del servidor**, no quitar la comprobación.
4. Aplicar `012_tec_private_structure.sql`, `013_ask_reader.sql` y **después** `015_tec_survey.sql` en un ambiente de prueba. El SQL 015 instala solo `status='draft'`; la app muestra vista previa y deshabilita envío.
5. Tras aprobar el texto, actualizar la fila de `jcv_private.tec_instruments` con la versión final de consentimiento, aviso, persona que aprueba y fecha, y cambiar `status` a `approved`. La función solo habilita un instrumento aprobado sin marcas de borrador ni campos entre corchetes. No hacer este paso sin revisión real.
6. En Supabase Auth habilitar confirmación de correo y probar una cuenta Tec verificada, una no Tec y una sin verificar. El servidor valida el correo usando Auth. La app no guarda contraseña de prueba ni usa `service_role`.
7. Ejecutar `supabase/test_tec_survey.sql`; comprobar 14 preguntas y permisos `false, false, true, false`. Probar envío válido, duplicado, consentimiento rechazado, edad fuera de rango y código extra. Las RPC de resultados solo permiten lectores autorizados.

## Resultado en la app

`Participa` carga el instrumento aprobado desde `jcv_tec_active_instrument`; mientras no exista, muestra el borrador local sin opción de enviar. El envío validado por `jcv_tec_submit` devuelve un folio y guarda respuestas en `jcv_private`. La pantalla de resultados y las pestañas Tec/Comparar consultan `jcv_tec_resumen` y `jcv_tec_dimension`. Con menos de 30 respuestas válidas por pregunta/corte se muestra **muestra insuficiente**, sin porcentajes. Ninguna respuesta individual se presenta en Flutter.

La migración 015 debe revisarse en una base de prueba antes de ejecutarse en el proyecto principal. El repositorio no incluye los SQL originales de carga AMG, así que la comparación AMG requiere las RPC y los datos ya instalados.
