# Integrar la encuesta Tec en Windows

Esta versión se preparó sobre el commit `ecc7859` de `main` (1 de diciembre de 2026). Si tu carpeta local tiene cambios adicionales, **no copies encima de ella el ZIP ni uses el parche anterior**.

## Opción más simple: abrir una copia independiente

1. Descomprime `jcv_encuesta_tec_codigo.zip` en una **carpeta nueva** junto a tu proyecto actual. Abre esa carpeta en Android Studio.
2. En la terminal de la nueva carpeta, ejecuta:

   ```powershell
   flutter pub get
   flutter analyze
   flutter test
   flutter run
   ```

3. Ingresa con una cuenta existente y pulsa **Participa** en la navegación inferior. Verás la vista previa de 14 preguntas; el botón de envío permanecerá deshabilitado mientras el instrumento sea borrador. Con una cuenta de lector también puedes abrir **Resultados Tec y AMG**; las gráficas AMG se muestran aunque todavía no haya respuestas Tec.
4. Para guardar el borrador en tu proyecto Supabase, en el SQL Editor del proyecto correcto aplica `012_tec_private_structure.sql` si aún no está aplicada, comprueba que `013_ask_reader.sql` ya esté aplicada, y después ejecuta `015_tec_survey.sql`. El SQL deja `status='draft'`, por lo que **no acepta respuestas**. Ejecuta `supabase/test_tec_survey.sql` y comprueba 14 preguntas y permisos `false, false, true, false`.

## Si necesitas conservar exactamente tu carpeta local

El archivo `jcv_encuesta_tec.bundle` contiene la rama con este cambio y permite un merge Git de tres vías. Primero asegura o guarda tus cambios locales en tu propia rama; no borres ni reemplaces archivos del proyecto. Con la carpeta descargada en Downloads y estando en tu rama local:

```powershell
git status --short
git stash push -u -m "respaldo antes de encuesta Tec"
git fetch "$env:USERPROFILE\Downloads\jcv_encuesta_tec.bundle" "feat/encuesta-tec:refs/remotes/encuesta/tec"
git merge --no-commit encuesta/tec
```

Si Git indica conflictos, resuélvelos en Android Studio y revisa `git status --short`; el merge es intencionalmente sin commit para que puedas revisar el resultado. Cuando esté correcto, haz `git commit`. Después recupera tus modificaciones guardadas con `git stash pop` y vuelve a resolver cualquier conflicto con los mismos criterios. Elimina solo tus archivos temporales generados (`supabase/.temp`, etc.) si sabes que no contienen cambios que quieras conservar.

Si prefieres evitar conflictos de merge, trabaja con la copia independiente y transfiere luego tus cambios locales uno por uno. El proyecto no se publicó en GitHub ni se ejecutó ninguna migración en tu Supabase desde este entorno.

## Para abrir respuestas reales posteriormente

El consentimiento y aviso de privacidad de `docs/CONSENTIMIENTO_TEC_BORRADOR.md` aún requieren datos de responsable, contacto, conservación y aprobación. Valida también que el dominio institucional real de las cuentas sea `tec.mx` o un subdominio; si es distinto, hay que ajustar el instrumento y el alta antes de permitir respuestas. Solo después de esa revisión se actualiza el instrumento del servidor a `approved` con su texto y versión finales. Ve los detalles en `docs/TEC_ENCUESTA.md`.

Los resultados Tec consultan agregados para lectores autorizados y ocultan porcentajes cuando hay menos de 30 respuestas válidas. La pantalla de comparación incluye la advertencia de que Tec (participación voluntaria, sin ponderar) y AMG (muestra ponderada) no son poblaciones equivalentes.
