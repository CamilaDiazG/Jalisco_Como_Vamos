# Jalisco Cómo Vamos · Aplicación móvil

Aplicación móvil para Android desarrollada en **Flutter y Dart** para consultar los resultados de la **Encuesta de Bienestar de Jóvenes del Área Metropolitana de Guadalajara (AMG 2026)**, participar en la **encuesta breve de la comunidad Tec**, realizar **consultas en lenguaje natural con IA y voz** y apoyar al observatorio mediante **donativos de prueba con Stripe**.

Toda la arquitectura sigue un principio de **privacidad por diseño**: las respuestas individuales viven en un esquema privado de PostgreSQL (`jcv_private`), cualquier persona puede explorar y comparar agregados estadísticos sin iniciar sesión, el envío de la encuesta Tec exige una cuenta institucional `@tec.mx` verificada y cualquier subgrupo con menos de **30 respuestas válidas** se suprime tanto en servidor como en el cliente.

> Guías complementarias del repositorio: [DEMO_HOY.md](DEMO_HOY.md) (recorrido operativo), [ASK.md](ASK.md) (arquitectura y contrato de IA) y [docs/TEC_ENCUESTA.md](docs/TEC_ENCUESTA.md) (diseño metodológico de la encuesta Tec).

---

## Estado actual del proyecto

| Funcionalidad | Estado | Descripción y alcance |
| --- | --- | --- |
| **Acceso abierto y cuenta Tec** | Implementado | Consulta y comparación abiertas sin inicio de sesión; login/registro institucional `@tec.mx` (`*.tec.mx`) verificado para enviar la encuesta Tec, consultar con IA o donar; recuperación de contraseña, aviso de privacidad y eliminación de cuenta (`delete-account`). |
| **Inicio (Bienestar subjetivo)** | Implementado | Indicadores reales AMG (satisfacción con la vida, felicidad, salud mental), filtros por fuente y grupo de edad, y comparación descriptiva AMG vs. Tec. |
| **Ocho dimensiones** | Implementado | *Bienestar subjetivo, Educación y trabajo, Salud, Seguridad, Tiempo libre, Hogar y familia, Comunidad y Transporte* con gráficas de barras/dona/puntos y ficha metodológica. |
| **Participa (Encuesta Tec)** | Implementado | Cuestionario de 14 preguntas (`jcv_tec_bienestar_breve`), consentimiento informado, barra de avance, folio único, validación en servidor (correo `@tec.mx` verificado y edad 18–29) y vista comparativa en `Resultados Tec y AMG`. |
| **Pregúntale a los datos (IA + voz)** | Implementado | Chat conectado a Edge Function `ask` (`gemini-3.5-flash-lite`), dictado por micrófono editable (`speech_to_text`), citas verificadas contra el backend, abstención segura y límite por usuario. |
| **Apoya (Donativos Stripe)** | Implementado | `PaymentSheet` en modo de prueba (`sk_test_` / `pk_test_`), Google Pay MXN, montos de \$20 a \$10,000 MXN, idempotencia por `attemptId`, historial y webhook de confirmación. |
| **Pruebas y verificación** | Implementado | **124 pruebas** en Flutter (`flutter test`), pruebas de backend IA (`node --test evals/ask.test.mjs evals/ask_v2.test.mjs`) y scripts SQL de verificación. |

---

## Tecnología, diseño y estructura

- **Cliente móvil:** Flutter / Dart (`sdk ^3.13.5`), Material 3, tipografía **Figtree** (`google_fonts`), almacenamiento seguro de sesión (`flutter_secure_storage`) y tráfico restringido exclusivamente a HTTPS (`HttpsOnlyOverrides`).
- **Identidad visual (`lib/ui/tema.dart`):**
  - Azul institucional `#003E79` (acento principal de UI y serie AMG)
  - Rojo `#ED1849` (serie Tec y alertas) y Amarillo `#FFC425` (avisos/acentos de datos)
  - Logo oficial en `assets/images/logo_jaliscocomovamos.png`
- **Navegación:** barra inferior con **Inicio**, **Comparar**, **Participa** y **Apoya**, más acceso directo a **Pregúntale a los datos**, detalle por **Dimensión**, **Resultados Tec y AMG** y **Cuenta**.
- **Backend:** Supabase (Auth, PostgreSQL con esquema privado `jcv_private`, RLS, funciones `SECURITY DEFINER` y Edge Functions en Deno/TypeScript).
- **Fuente AMG:** `DatosEncuestaBienestar de Jovenes - Jul-Ago 2026.zip` (**1,207 cuestionarios** ponderados con `FACTOR`). Los archivos originales con microdatos no se versionan en el repositorio.

```text
jalisco_como_vamos/
├── assets/
│   ├── images/logo_jaliscocomovamos.png
│   └── survey/tec_draft.json               # Instrumento breve Tec (14 preguntas)
├── docs/
│   ├── CONSENTIMIENTO_TEC_BORRADOR.md      # Propuesta de consentimiento y privacidad
│   ├── INSTALAR_ENCUESTA_TEC.md            # Guía de instalación de encuesta Tec
│   └── TEC_ENCUESTA.md                     # Alcance y reglas metodológicas Tec
├── evals/
│   └── ask.test.mjs                        # 22 pruebas unitarias/seguridad de `ask`
├── lib/
│   ├── main.dart                           # HTTPS estricto, Supabase Auth y tema
│   ├── auth/
│   │   ├── auth_gate.dart                  # Control de sesión y rutas privadas
│   │   ├── aviso_privacidad.dart           # Aviso resumido de privacidad en alta
│   │   ├── login_page.dart                 # Login, alta @tec.mx y recuperación
│   │   └── mensajes_auth.dart              # Mensajes seguros de autenticación
│   ├── data/
│   │   ├── dimension_models.dart           # Contratos y supresión fail-closed (n >= 30)
│   │   ├── donations_api.dart              # Cliente de donativos e historial
│   │   ├── https_only.dart                 # Bloqueo de peticiones no HTTPS
│   │   ├── jcv_api.dart                    # RPCs de catálogos, resumen y dimensiones
│   │   ├── jcv_models.dart                 # Modelos de indicadores y catálogos
│   │   ├── secure_session_storage.dart     # Persistencia cifrada de sesión
│   │   └── tec_survey_api.dart             # Instrumento activo, recibo y envío Tec
│   ├── screens/
│   │   ├── account_page.dart               # Perfil, cierre y eliminación de cuenta
│   │   ├── dashboard_page.dart             # Inicio, Comparar, filtros y navegación
│   │   ├── dimension_contenido.dart        # Tarjetas, gráficas y notas de lectura
│   │   ├── dimension_page.dart             # Vista individual de dimensión
│   │   ├── distribucion_chart.dart         # Gráficas de barras, dona y puntos
│   │   ├── donations_page.dart             # Flujo de donativos Stripe + historial
│   │   ├── participa_page.dart             # Formulario encuesta Tec y folio
│   │   ├── preguntas_page.dart             # Chat IA + dictado por voz editable
│   │   └── tec_results_page.dart           # Comparación descriptiva Tec vs. AMG
│   └── ui/
│       ├── componentes.dart                # Botones, avisos, esqueletos y tarjetas
│       └── tema.dart                       # Paleta, tipografía Figtree y espaciados
├── supabase/
│   ├── config.toml                         # Configuración de verify_jwt por función
│   ├── functions/
│   │   ├── ask/                            # Asistente IA (index.ts, handler.mjs, core.mjs)
│   │   ├── create-donation-intent/         # Creación idempotente de PaymentIntent
│   │   ├── delete-account/                 # Borrado de datos privados + Auth user
│   │   └── stripe-webhook/                 # Procesamiento firmado de eventos Stripe
│   ├── migrations/
│   │   ├── 011_donations.sql               # Tablas e idempotencia de donativos
│   │   ├── 012_tec_private_structure.sql   # Esquema jcv_private y tablas Tec
│   │   ├── 013_ask_reader.sql              # Autorización de lectores (jcv_ask_authorized)
│   │   ├── 014_delete_account.sql          # Limpieza de datos privados y FK donativos
│   │   ├── 015_ask_rate_limit.sql          # Cuota por usuario para IA (10/min, 100/día)
│   │   ├── 015_tec_survey.sql              # Instrumento Tec, envío y RPCs agregadas
│   │   └── 016_public_aggregates.sql       # Consulta abierta de agregados AMG y Tec (anon/authenticated)
│   ├── inspect_ask_backend.sql
│   ├── test_ask_authorized.sql
│   ├── test_ask_rate_limit.sql
│   └── test_tec_survey.sql
├── test/                                   # 124 pruebas unitarias y de widgets en Flutter
├── ASK.md
├── DEMO_HOY.md
├── pubspec.yaml
└── README.md
```

---

## Ejecutar la app en Android Studio

### Requisitos previos
- **Flutter SDK** compatible con Dart `^3.13.5`.
- **Android Studio** con un emulador Android (**API 36 / `Medium_Phone_API_36.1` recomendado**; evita imágenes preview API 37 si presentan pantalla negra al iniciar `WindowManagerShell`).
- **Node.js** (solo si vas a ejecutar las pruebas locales de `ask` o la CLI de Supabase).

### Pasos para correr en local

1. Abre la raíz del proyecto en Android Studio o en PowerShell:

   ```powershell
   flutter doctor
   flutter pub get
   flutter analyze --no-pub
   ```

2. Verifica tu dispositivo/emulador disponible:

   ```powershell
   flutter devices
   ```

3. Ejecuta la aplicación:

   ```powershell
   flutter run
   ```

   *(Opcional)* Si deseas inyectar la clave pública de prueba de Stripe en compilación en lugar de leerla desde la Edge Function `create-donation-intent`:

   ```powershell
   flutter run --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_TU_CLAVE
   ```

4. Para generar un APK de depuración:

   ```powershell
   flutter build apk --debug --no-pub
   ```

> **Nota de seguridad:** [lib/main.dart](lib/main.dart) inicializa Supabase únicamente con la URL del proyecto y la clave publicable (`sb_publishable_...`), con `detectSessionInUri: false` para impedir secuestro de sesión vía deep links. **Nunca** agregues `service_role`, `GEMINI_API_KEY` ni llaves `sk_test_` en el código Flutter.

---

## Configurar el backend en Supabase

### 1. Migraciones SQL

Sobre la base base de JCV (catálogos, AMG y tabla `jcv_private.lectores` con columna `usuario_id uuid`), aplica en **Supabase → SQL Editor** las migraciones de este repositorio en orden:

| Orden | Archivo | Propósito |
| --- | --- | --- |
| 1 | `011_donations.sql` | Tablas `donation_intents`, `donation_payment_events` y RPC `apply_donation_payment_event`. |
| 2 | `012_tec_private_structure.sql` | Esquema `jcv_private` y tablas `tec_instruments` y `tec_submissions` con RLS. |
| 3 | `013_ask_reader.sql` | Función `jcv_ask_authorized()` ligada a `jcv_private.lectores`. |
| 4 | `014_delete_account.sql` | `ON DELETE SET NULL` en donativos y RPC `jcv_delete_account_data(uuid)`. |
| 5 | `015_ask_rate_limit.sql` | Tabla `jcv_private.ask_uso` y RPC `jcv_ask_consumir()`. |
| 6 | `015_tec_survey.sql` | Instrumento Tec, `jcv_tec_active_instrument`, `jcv_tec_my_receipt`, `jcv_tec_submit`, `jcv_tec_dimension` y `jcv_tec_resumen`. |
| 7 | `016_public_aggregates.sql` | Abre la lectura de agregados AMG/Tec y el instrumento activo a `anon` y `authenticated` (manteniendo `n >= 30` y restringiendo `jcv_tec_submit` a `@tec.mx` verificados). |

> **Importante sobre la encuesta Tec:** `015_tec_survey.sql` inserta inicialmente el instrumento en `status = 'draft'`. Para que la app habilite el botón **"Enviar respuestas"** en **Participa**, la fila correspondiente en `jcv_private.tec_instruments` debe tener `status = 'approved'`, `approved_by`, `approved_at` y textos finales sin la palabra `"borrador"` ni marcadores entre corchetes `[...]`.

### 2. Secretos en Supabase Edge Functions

Configura los siguientes secretos en **Supabase → Edge Functions → Secrets** (o con `npx supabase secrets set`):

| Secreto | Requerido por | Descripción |
| --- | --- | --- |
| `GEMINI_API_KEY` | `ask` | Clave de Google AI Studio para `gemini-3.5-flash-lite`. |
| `STRIPE_SECRET_KEY` *(o `STRIPE_PRIVATE_KEY`)* | `create-donation-intent`, `stripe-webhook` | Clave secreta de prueba de Stripe (`sk_test_...`). |
| `STRIPE_PUBLISHABLE_KEY` | `create-donation-intent` | Clave pública de prueba (`pk_test_...`) entregada a sesiones autenticadas si no se pasa `--dart-define`. |
| `STRIPE_WEBHOOK_SECRET` | `stripe-webhook` | Secreto de firma (`whsec_...`) del endpoint webhook de Stripe en modo prueba. |

### 3. Despliegue de Edge Functions

Todas las funciones validan la autenticación internamente (`withSupabase` / `auth.getUser`) para ser compatibles con llaves `sb_publishable_` y JWT asimétricos (`verify_jwt = false` en [supabase/config.toml](supabase/config.toml)):

```powershell
npx supabase login
$projectRef = 'lyzmbhfozrtfqcvmgsln'

npx supabase functions deploy ask --no-verify-jwt --remote=$projectRef
npx supabase functions deploy create-donation-intent --no-verify-jwt --remote=$projectRef
npx supabase functions deploy stripe-webhook --no-verify-jwt --remote=$projectRef
npx supabase functions deploy delete-account --no-verify-jwt --remote=$projectRef
```

---

## Cómo funcionan los módulos clave

### Lectura estadística y privacidad (`n >= 30`)
- **AMG:** porcentajes ponderados mediante el factor de expansión `FACTOR` de los 1,207 cuestionarios de 2026. El denominador conserva categorías de no respuesta y "No aplica" cuando corresponde.
- **Tec:** participación voluntaria sin ponderar (18–29 años, correo `@tec.mx` / `*.tec.mx` verificado en Supabase Auth). En comparaciones con el corte 15–19, Tec incluye únicamente edades de 18–19 años.
- **Regla de supresión (`fail-closed`):** cualquier indicador o pregunta con `< 30` respuestas válidas devuelve `estado = 'muestra_insuficiente'` y oculta porcentajes y conteos (`n_muestra`, `n_validas`) tanto en la UI como en el contexto enviado al modelo de IA.

### Encuesta Tec (`Participa`)
- `jcv_tec_submit` verifica en servidor: sesión activa, dominio institucional verificado, edad `Q_72` entre 18 y 29, consentimiento vigente, ausencia de campos extra e idempotencia por `request_id`.
- Permite **1 envío por usuario y versión** del instrumento (`tec_one_submission_per_version`) y devuelve únicamente el folio (`receipt`).
- Las respuestas individuales se almacenan exclusivamente en **`jcv_private.tec_submissions`** (no accesibles directamente desde `anon` ni `authenticated`).

### Pregúntale a los datos (`ask`)
- **Entrada:** `{"question": "...", "case_id": "<uuid>"}` (límite de 500 caracteres en la UI y 2,000 en backend).
- **Salida:** `{"answer": "...", "citations": [...], "retrieved_source_ids": [...]}`.
- El recuperador léxico determinista selecciona hasta 8 fuentes validadas del total AMG 2026; el modelo `gemini-3.5-flash-lite` solo elige IDs de fuente bajo JSON Schema estricto y el backend ensambla la respuesta con cifras literales de Supabase.
- Si no hay evidencia o la fuente está suprimida, responde con abstención explícita (`citations: []`).
- **Cuotas y errores:** `jcv_ask_consumir` limita a **10 consultas/minuto** y **100/día** por lector (`429`). Los fallos de cuota de Gemini devuelven `429 AI_QUOTA_EXCEEDED` y los fallos de servicio `502`/`503` sin disfrazarse de abstención.

### Donativos con Stripe (`Apoya`)
- Acepta exclusivamente modo de prueba (`sk_test_` / `pk_test_`) y montos enteros entre **\$20 y \$10,000 MXN**.
- La app crea el intento vía `create-donation-intent` con un `attemptId` UUID v4 idempotente y abre `Stripe.instance.presentPaymentSheet()` (tarjeta y Google Pay en `MXN`).
- En Stripe Dashboard (modo prueba) configura el webhook hacia:
  `https://lyzmbhfozrtfqcvmgsln.supabase.co/functions/v1/stripe-webhook`
  con los eventos `payment_intent.succeeded`, `payment_intent.payment_failed`, `payment_intent.canceled`, `payment_intent.processing` y `charge.refunded`.
- Si una persona elimina su cuenta, `jcv_delete_account_data` borra sus respuestas Tec y permisos de lector, mientras `donation_intents.user_id` pasa a `NULL` para conservar registro contable sin vínculo personal.

---

## Pruebas automatizadas y verificación

Ejecuta toda la batería de pruebas locales desde la raíz del proyecto:

```powershell
# Análisis estático de Dart/Flutter
flutter analyze --no-pub

# 124 pruebas unitarias y de widgets (privacidad, donativos, auth, instrumento Tec, ask UI)
flutter test --no-pub

# Pruebas de lógica, seguridad y anti-alucinación de la Edge Function `ask`
node --test evals/ask.test.mjs evals/ask_v2.test.mjs
```

Y en **Supabase → SQL Editor**, puedes ejecutar los scripts de comprobación en frío (sin alterar datos):
- [supabase/test_tec_survey.sql](supabase/test_tec_survey.sql) — verifica las 14 preguntas y privilegios de `jcv_tec_submit`.
- [supabase/test_ask_authorized.sql](supabase/test_ask_authorized.sql) — valida el permiso `jcv_ask_authorized`.
- [supabase/test_ask_rate_limit.sql](supabase/test_ask_rate_limit.sql) — valida la tabla y RPC de cuota de IA.

---

## Uso y publicación

Proyecto desarrollado con fines académicos en colaboración con **Jalisco Cómo Vamos**. Antes de distribuir compilaciones públicas o abrir la recolección masiva de datos, confirma con el socio formador los textos legales definitivos, los criterios de publicación para subgrupos y el cambio del entorno de Stripe si se habilitan cobros reales. No subas al repositorio el ZIP original de microdatos AMG, archivos `.env` ni claves secretas.
