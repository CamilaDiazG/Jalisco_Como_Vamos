# JCV — progreso de la experiencia IA

Última actualización: 2026-12-01. Estado: implementación autorizada, en curso.

## Objetivo y decisiones aprobadas

- Dirección C (Institutional Intelligence) con la sencillez de A. Roboto y tokens institucionales; dashboard conservado.
- Composer inferior, conversación de sesión, saludo local, fuentes pertinentes, gráficos y tablas solo desde agregados validados.
- Gemini se conserva. V1 remoto compatible; V2 opt-in preparada y probada localmente, sin activación/despliegue remoto.
- Alcance IA: Juventudes 2026, total AMG; no Tec, municipios, edades, subgrupos, historia ni causalidad.
- Un integrador (raíz) controla escrituras; agentes realizan revisiones independientes de solo lectura.
- Sin migraciones remotas, cambios de permisos, credenciales ni publicación. No ejecutar ask remoto: consume cuota y registra uso.

## Completado

- Auditoría del repositorio, contratos, UI, permisos y fuentes.
- Lectura íntegra de 00_LEEME, 01_PROMPT_MAESTRO y 05_REFERENCIAS_VISUALES; inspección de las dos capturas IA y las 36 referencias JPG.
- Tres propuestas visuales presentadas y C con sencillez de A aprobada por el usuario.
- Causa del saludo: búsqueda léxica estadística previa a Gemini; falta ruta conversacional.
- No existe AGENTS.md en el repositorio.
- Estado de Git inicial registrado y conservado; rama jcv/premium-ai creada.
- Modelos y controller conversacional implementados: 37 pruebas nuevas aprobadas (antes del ajuste adicional para conservar preguntas fallidas en contexto).
- V2 local implementada conservando V1; 38 pruebas backend aprobadas (22 existentes + 16 nuevas).
- Revisión de contexto: la pregunta de seguimiento completa llega a validación semántica; nunca se elimina una restricción al heredar antecedentes.
- Interfaz C+A, composer, fuentes/metodología y gráfica/tabla escritos, pendientes de pruebas visuales.
- Preview aislada configurada con package .preview, callback jcvstripepreview, sin Supabase inicializado y con red Dart bloqueada.

## En ejecución

- Primera ejecución completa tras ajustes UI: 94 pruebas Flutter aprobadas, incluidas teclado abierto y texto200% a 360/390/412 dp.
- Compilación preview Android y revisión visual en curso. Revisión detectó pérdida de borrador al reintentar y pérdida de restricciones en seguimientos que repiten el tema; correcciones y regresiones en curso.
- Revisión independiente backend/Flutter sin escrituras de subagentes.

## Pendiente

1. Completar pruebas widget y corregir hallazgos de revisión.
2. Validar composer/teclado/escala200% y fuentes en preview sintética aislada.
3. Documentar contrato V2 y comando reproducible de preview; conservar V1 como default remoto.
4. Ejecutar pruebas Flutter/backend, analyze y verificar visualmente en emulador mediante entorno de prueba identificado.
5. Evaluar micrófono; mantener oculto hasta verificación real.
6. Actualizar este archivo después de cada fase y cerrar con instrucciones de recuperación.

## Archivos modificados por esta tarea

- PROGRESS.md (nuevo).
- lib/data/ask_models.dart, ask_conversation.dart (nuevos).
- lib/screens/preguntas_page.dart, ask_evidence.dart (nuevo), distribucion_chart.dart.
- lib/auth/auth_gate.dart (controller de sesión).
- supabase/functions/ask/core.mjs, handler.mjs, conversation.mjs (nuevo).
- evals/ask_v2.test.mjs, test/ask_conversation_test.dart (nuevos).
- test_support/ask_fixtures.dart, chat_preview.dart (nuevos; datos sintéticos exclusivamente).
- android/app/build.gradle.kts y AndroidManifest.xml: preview debug optativa, package y callback separados; valores normales conservados.

## Cambios preexistentes — no sobrescribir ni revertir

- pubspec.lock.
- linux/flutter/generated_plugin_registrant.cc, generated_plugin_registrant.h, generated_plugins.cmake.
- macos/Flutter/GeneratedPluginRegistrant.swift.
- windows/flutter/generated_plugin_registrant.cc, generated_plugin_registrant.h, generated_plugins.cmake.
- Astra_Max_JCV/ y devtools_options.yaml estaban sin seguimiento.

## Pruebas y límites de verificación

Línea base anterior a implementación:
- flutter test --no-pub: 48 aprobadas.
- node --test evals/ask.test.mjs: 22 aprobadas.
- node jcvevals/evals/test_oracles.js: 5 comprobaciones aprobadas.
- flutter analyze --no-pub: 17 info por deprecación de material.dart, sin errores ni warnings; exit 1.
- Flutter 3.50.1 stable / Dart 3.14.0.
- Emulador Medium Phone API 37.0, 1080 × 2400, visible en login. No se verificó una sesión lectora ni Gemini remoto.
- La conexión Supabase disponible no incluye el proyecto JCV. No hay cifras remotas verificadas.
- 02_Sistema_de_diseno.pdf NO inspeccionado: visor devuelve Could not get document y no hay conversor local detectado. Usar tokens del código; no afirmar lectura del PDF.

## Propuestas visuales de referencia

Previsualizaciones conceptuales, no capturas de ejecución ni cifras reales:
- A: C:/Users/sebas/.codex/generated_images/01a233b7-a57c-7730-84f7-08deb183560e/exec-a849a764-982b-43bf-b1e9-e1f6a4b6e045.png
- B: C:/Users/sebas/.codex/generated_images/01a233b7-a57c-7730-84f7-08deb183560e/exec-ad69a259-de00-4db5-a515-a6f967506293.png
- C aprobada: C:/Users/sebas/.codex/generated_images/01a233b7-a57c-7730-84f7-08deb183560e/exec-0f9f8a14-84d1-4a04-8739-5950780a4bac.png

## Próximo paso y recuperación

Continuar con test/widget_test.dart adaptado al chat, ejecutar pruebas, compilar preview aislada y revisar emulador. P0/controller y V2 ya escritos; no recrearlos. Antes de retomar, leer este archivo, git status y los archivos de trabajo con studio_read_file. No repetir auditoría de referencias. Todas las ediciones deben usar las herramientas del IDE y preservar sus buffers. Nunca guardar secretos ni contenido privado en este registro.
