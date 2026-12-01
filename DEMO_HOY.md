# Demo de hoy — 1 de diciembre de 2026

## Preparación en Windows / PowerShell

Abre la raíz del proyecto en Android Studio. En Device Manager inicia un AVD
Android con servicios de reconocimiento de voz si vas a probar dictado.
En la terminal PowerShell:

```powershell
Set-Location 'C:\Users\vinsm\OneDrive\Escritorio\jalisco_como_vamos'
flutter pub get
flutter analyze
flutter test
node --test evals/ask.test.mjs
flutter devices
flutter emulators
$jcvDevice = Read-Host 'ID Android mostrado por flutter devices'
$jcvStripePublic = Read-Host 'Clave publicable Stripe de prueba (pk_test_)'
if ($jcvStripePublic -notmatch '^pk_test_[A-Za-z0-9]+$') { throw 'Se requiere una clave publicable de prueba válida' }
flutter run -d $jcvDevice --dart-define=STRIPE_PUBLISHABLE_KEY=$jcvStripePublic
```

Para compilar un APK con la misma configuración:

```powershell
flutter build apk --debug --dart-define=STRIPE_PUBLISHABLE_KEY=$jcvStripePublic
```

En Run → Edit Configurations → Flutter → Additional run args usa
`--dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_REEMPLAZAR` con tu clave publicable
real de prueba. Detén y vuelve a ejecutar: hot reload no cambia los dart-defines.
El marcador no permite hacer pagos. No se encontró una clave Stripe de prueba
disponible en la configuración revisada.

## Supabase y Stripe: configuración que debe comprobar el equipo

El cliente apunta al proyecto `lyzmbhfozrtfqcvmgsln` en `lib/main.dart`, con una
clave publicable. No hay herramientas conectadas de administración Supabase o
Stripe en esta sesión. La presencia de código/migraciones no demuestra despliegue.

1. Supabase Auth: tener una cuenta de demo y autorizar su UUID en
   `jcv_private.lectores`. Verificar las RPC `jcv_catalogos`,
   `jcv_resumen_bienestar`, `jcv_dimension` y `jcv_ask_authorized`.
   Revisar `supabase/inspect_ask_backend.sql` y `supabase/test_ask_authorized.sql`.
   Aplicar `013_ask_reader.sql` solo si falta esa autorización; no reinstalar datos.
2. Para Apoya, revisar/aplicar `supabase/migrations/011_donations.sql` si no está
   instalada. Deben existir `donation_intents`, `donation_payment_events` y
   `apply_donation_payment_event`, con sus permisos y RLS.
3. En Stripe selecciona el entorno de prueba. La clave publicable del cliente y
   la secreta del servidor deben pertenecer a la misma cuenta/entorno de prueba.
   En Supabase → Edge Functions → Secrets configura `STRIPE_SECRET_KEY` con una
   clave secreta de prueba, y `GEMINI_API_KEY` para `ask`. Pega los secretos solo
   en ese panel; nunca en Flutter, Git, comandos grabados ni video.
4. Despliega las funciones desde una terminal autenticada:

```powershell
npx supabase login
$jcvProjectRef = 'lyzmbhfozrtfqcvmgsln'
npx supabase functions deploy ask --project-ref $jcvProjectRef
npx supabase functions deploy create-donation-intent --project-ref $jcvProjectRef
npx supabase functions deploy stripe-webhook --project-ref $jcvProjectRef
```

5. En Stripe configura un destino webhook de prueba:
   `https://lyzmbhfozrtfqcvmgsln.supabase.co/functions/v1/stripe-webhook`.
   Selecciona `payment_intent.succeeded`, `payment_intent.payment_failed`,
   `payment_intent.canceled`, `payment_intent.processing` y `charge.refunded`.
   Guarda su secreto de firma como `STRIPE_WEBHOOK_SECRET` en Supabase.
   El webhook verifica firma y rechaza eventos live. `create-donation-intent`
   exige sesión y secreto de prueba; el webhook no exige JWT de usuario.
6. `supabase/config.toml` conserva `verify_jwt=true` en creación de pagos y
   eliminación de cuenta. Si una sesión válida recibe 401 del gateway, revisar
   compatibilidad de las claves de firma del proyecto y logs antes de cambiar
   autenticación. No quitar controles para hacer funcionar la demo.

## Recorrido y resultado esperado

| Paso | Acción | Resultado esperado |
| --- | --- | --- |
| 1 | Login con lector autorizado | Inicio carga agregados AMG; no respuestas individuales. |
| 2 | Filtros: edad y cada una de las ocho dimensiones | Cambia el resultado tras Aplicar filtros; no hay filtro municipal en el dashboard. |
| 3 | Salud o Tiempo libre: deslizar y elegir barras/dona/puntos | Se leen todas las tarjetas; cambia la representación de la misma distribución. Bienestar usa tarjetas resumen. |
| 4 | Comparar AMG/Tec, también en una dimensión | Tec vacío se explica como ausencia de datos, sin inventar 0 %. Muestras insuficientes o porcentajes no publicables no muestran conteos. |
| 5 | Preguntar «¿Qué porcentaje reporta felicidad en AMG?» | Respuesta y fuentes citadas, o error explícito si el servicio falla; nunca presentar un error como éxito. |
| 6 | Preguntar «¿Cuál es el resultado de Tec en 2030?» | Abstención sin fuentes inventadas. |
| 7 | Micrófono: aceptar aviso/permiso, dictar, editar y enviar | El texto se puede corregir antes de enviar. Si falta reconocimiento en el emulador, usar texto y registrar dictado no verificado. |
| 8 | Apoya con configuración completa | Abrir PaymentSheet y completar UN pago de prueba de $20 MXN (Otro monto). No repetir si ya se envió. |
| 9 | Historial → Actualizar estado | «Confirmado» solo después del webhook; PaymentSheet cerrado no prueba confirmación. |
| 10 | Participa | Explica que faltan instrumento y consentimiento aprobados; captura y envío deshabilitados. |
| 11 | Perfil → Cerrar sesión → confirmar | Regresa al login; Atrás no recupera pantallas privadas. |

Para el único pago usa `4242 4242 4242 4242`, vencimiento futuro (por ejemplo
12/34) y CVC 123, según la [documentación oficial de Stripe](https://docs.stripe.com/testing).
No uses una tarjeta real. En Stripe
comprueba PaymentIntent de prueba exitoso y entrega webhook HTTP 200. En Supabase
comprueba que el mismo PaymentIntent está en `donation_intents` con
`status='succeeded'` y su evento en `donation_payment_events`. Si queda pendiente,
revisar la entrega/reintentar el webhook, no crear otro pago ni modificar el
estado manualmente. No grabes credenciales, sesiones ni secretos.

## Evidencia y límites de esta revisión

- `flutter pub get`: correcto, código 0; cinco paquetes tienen versiones más
  nuevas incompatibles con las restricciones actuales. No se actualizaron.
- `node --test evals/ask.test.mjs`: 20/20 correctas, código 0.
- `flutter analyze`: sin incidencias, código 0 (tras retirar una importación redundante).
- `flutter test`: 13/13 correctas; incluye cuatro regresiones de privacidad.
  Se corrigió un bloqueo en la limpieza del cliente simulado de la prueba nueva.
- Android: APK debug compilado en 32.2 s, instalado en `emulator-5554`
  (Android 17, API 37) y abierto correctamente. Comando ejecutado:
  `flutter run -d emulator-5554 --debug --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_DEMO_SIN_CONFIGURAR`.
  Esta clave es un marcador, no una clave válida para PaymentSheet.
- Con sesión previamente guardada se verificó lectura real AMG: satisfacción
  91.21 %, felicidad 88.24 %, salud mental 66.16 %. Comparar mostró Tec sin
  porcentajes ni conteos. Salud con edad 15–19 cargó siete distribuciones;
  se comprobó scroll, vista de puntos y navegación al perfil y regreso.
- Implementados en código: Auth, ocho dimensiones, gráficas, consulta `ask`,
  dictado editable, perfil, PaymentSheet de prueba, historial y webhook.
- No verificados de extremo a extremo en esta revisión: ingreso de credenciales
  en login, recorrido completo por las ocho dimensiones, Gemini autenticado,
  micrófono, cierre de sesión, pago y confirmación webhook.
  Se abrió Pregúntale a los datos, pero la automatización ADB del teclado no
  produjo un texto visible y posteriormente quedó esperando en `input text`.
  No se obtuvo una respuesta real de ask. Repetir manualmente en Android Studio;
  si persiste, probar el AVD API 36.1 disponible o un Android físico.
  Las respuestas, abstenciones y fuentes sí están cubiertas por pruebas locales.
- No se ejecutó ningún pago real ni de prueba; no hay credenciales de una cuenta
  de demo proporcionadas ni configuración Stripe disponible para completar ese
  recorrido. La sesión guardada solo permitió la lectura de agregados descrita.
- La corrección oculta conteos en la interfaz. No modifica las RPC: el backend
  puede seguir devolviéndolos. La política de supresión de servidor requiere
  revisión separada antes de publicar datos.
- Participa permanece pendiente. No se creó cuestionario ni consentimiento Tec.
- Los cambios locales previos y las eliminaciones externas de documentación
  quedan fuera del commit de esta revisión.
