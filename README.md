# NoteLink — Flutter

Migración a Flutter de la app **NoteLink** (React Native / Expo), ahora **100 % gratis**:
se eliminó el paywall, los planes, la suscripción, la compra única y todo el código de
compras (RevenueCat). No hay límites de líneas, enlaces, notas ni carpetas.

La app mantiene el paquete original `com.dannstone.notelink`, así que esta build
**actualiza la ficha existente de Google Play** en lugar de crear una app nueva.
Android 7.0+.

## APK/AAB para probar y publicar

- `NoteLink-1.0.0.apk` (raíz) y `dist/NoteLink-1.0.0.apk` — release universal para
  instalar en el móvil.
- El bundle para Play (`NoteLink-1.0.0.aab` / `dist/NoteLink-1.0.0.aab`) se genera
  localmente con `flutter build appbundle --release`; no se guarda en git por tamaño.

Versión: `versionName 1.0.0` / `versionCode 10` (el `4` del proyecto React Native
queda atrás; Play exige un código mayor que el último subido). Firmado con la
**upload key** del proyecto original, no con la clave de depuración.

Los antiguos `NoteLink-Free*.apk` eran una build de pruebas con paquete
`com.dannstone.notelinkfree` y firma debug; ya no son la versión de distribución.

## Publicar en Play Store

- Keystore: `android/app/notelink-upload.jks`, alias `notelink-upload` (la misma
  upload key declarada en el proyecto React Native).
- Credenciales: `android/key.properties` (está en `.gitignore`: no lo compartas).
- SHA-256 del certificado:
  `DE:AE:22:50:A0:44:8D:C8:E8:F7:F0:C8:FA:9D:59:00:11:DB:0B:EF:58:02:29:45:8E:06:3A:ED:42:9D:CC:42`
- Compilar:

  ```powershell
  flutter build appbundle --release   # -> NoteLink-1.0.0.aab
  flutter build apk --release         # -> NoteLink-1.0.0.apk
  ```

- Para una nueva subida sube `version` en `pubspec.yaml` (por ejemplo `1.0.1+6`)
  y vuelve a compilar; Play rechaza un `versionCode` repetido.
- Si Play Console rechaza el AAB por "clave de carga incorrecta", revisa en
  **Integridad de la app → Certificado de clave de carga** la huella registrada.
  La build del proyecto React Native se hizo con EAS; si esa clave gestionada por
  EAS es la que quedó registrada, hay que exportarla/usarla o restablecer la upload
  key en Play Console con esta keystore.

## Qué incluye

- Notas con calculadora por línea: operaciones, porcentajes, cantidades × precio,
  rangos, atajos `3k` / `1.5m`, separadores de miles, variables, monedas.
- Líneas `Total` (con saldo inicial), ingresos `+`, what-if `?`, comentarios `//`,
  secciones plegables `#`, resúmenes `Total gastos/ingresos/balance`.
- Pestañas de notas + Portapapeles; barra de resumen; teclado rápido.
- Portapapeles: captura automática del enlace copiado mientras la app está en primer
  plano (al volver a la app y sondeo en la pestaña Portapapeles), detección de título/
  imagen/precio (Open Graph, JSON-LD, Amazon, precios con separadores de miles), chips
  de precio, fijados, filtro por plataforma, deslizar a la derecha para editar y a la
  izquierda para borrar, detalle de enlace y hoja “añadir a la nota” con impacto en
  Total/Balance (abre la nota para ver la línea agregada).
- Cámara: apartado “Escanear recibo” en el menú lateral. Muestra la cámara con un
  recuadro guía, toma la foto, lee el recibo con OCR en el dispositivo (ML Kit), detecta
  el total (TOTAL A PAGAR, GRAN TOTAL, etc.) y agrega la línea del gasto a la nota activa
  (con opción de deshacer).
- Menú de línea al mantener pulsado: compartir, fijar, estadísticas, copiar línea/resultado,
  seleccionar y borrar. Selección múltiple.
- Compartir como imagen: una nota entera (logo, título y líneas con sus valores) o una
  sola línea se exportan como tarjeta PNG y se envían por el menú de compartir.
- Historial con papelera (restaurar en su posición, borrar definitivo).
- Carpetas y vista de tarjetas (dashboard).
- Deudas (“quién debe a quién”) con checks, totales y edición de monto.
- Calendario con movimientos planificados, suscripciones mensuales y recordatorios
  locales (2 días antes y el mismo día).
- Copia de seguridad JSON: exportar/compartir e importar. **Acepta las copias de la app
  React Native original**.
- Ajustes: estilo Clásico / Tarjetas / Moderno (antes “Pro”), temas de color
  desbloqueados, modo oscuro, centavos, idioma ES/EN, tamaño de texto.
  El estilo Moderno es **solo notas**: oculta la pestaña de portapapeles/enlaces.
- Onboarding de 5 pasos, buscador de notas/líneas, pantalla de comandos y enlaces legales.

## Estructura

```
lib/
  core/         modelos, motor de cálculo, importes, monedas, unidades, store, i18n
  screens/      inicio, onboarding, historial, deudas, calendario, comandos, búsqueda
  widgets/      editor de notas, filas de enlaces, hojas/modales, ajustes, tarjetas
  services/     metadatos de enlaces, copias de seguridad, notificaciones
  theme/        tokens de diseño y temas (incluidos los temas de color)
test/           pruebas del motor, cálculo de notas, backups y smoke tests de UI
```

## Ejecutar / compilar

```powershell
flutter pub get
flutter test
flutter analyze
flutter run -d <dispositivo>
flutter build apk --release
```

En esta máquina el SDK de Android instalado es 36 y el NDK 27.1. Para que los plugins
más recientes compilen sin descargar SDK/NDK 37/28, el proyecto usa copias locales en
`third_party/` (`jni`, `jni_flutter`, `flutter_timezone`,
`flutter_local_notifications`) con esos mínimos ajustados. No se cambió su lógica,
salvo quitar dos llamadas opcionales a `setSemanticStyle` (estilo de texto en la barra
de progreso de notificaciones) para poder usar `androidx.core` 1.17. Los overrides
están en `pubspec.yaml`.

Si en otro equipo se dispone de SDK 37 / NDK 28.2, se pueden quitar los overrides y
actualizar `android/app/build.gradle.kts`.

## Notas de la migración

- No hay backend: todo se guarda en el dispositivo (SharedPreferences + JSON).
- El portapapeles solo se puede leer con la app en primer plano (limitación de Android/iOS);
  igual que en la app original, no se promete captura en segundo plano.
- La copia de seguridad de la app original se puede importar sin conversión.
- Los recordatorios se programan en local y no salen del teléfono.
- La build de release se firma con la upload key de Play (`android/key.properties`
  + `android/app/notelink-upload.jks`). Si falta `key.properties`, Gradle cae en la
  clave debug para no romper `flutter run --release`.
