# NoteLink — Flutter

Migración a Flutter de la app **NoteLink** (React Native / Expo), ahora **100 % gratis**:
se eliminó el paywall, los planes, la suscripción, la compra única y todo el código de
compras (RevenueCat). No hay límites de líneas, enlaces, notas ni carpetas.

La app mantiene el paquete original `com.dannstone.notelink`, así que esta build
**actualiza la ficha existente de Google Play** en lugar de crear una app nueva.
Android 7.0+.

## APK/AAB para probar y publicar

Los APK y AAB ya no se guardan en el repositorio (pesaban más de 100 MB en el
historial). Se generan en local con `flutter build apk --release` /
`flutter build appbundle --release` y, si se quieren compartir, se suben como
**GitHub Release**.

Versión: `versionName 1.5.0` / `versionCode 67`. Firmado con la **upload key**
del proyecto original, no con la clave de depuración.

## App de escritorio (Windows y Mac)

Es la misma app y el mismo código, en `windows/` y `macos/`. Cada una se compila
en su propio sistema; el flujo **Desktop** de GitHub Actions compila las dos y deja
los instaladores (`.exe` y `.dmg`) en la sección *Artifacts* de cada ejecución y en un
borrador de *Releases*, que solo ve el dueño del repositorio hasta publicarlo.
Requiere Windows 10 (1809) o posterior, o macOS 12 o posterior.

- En Windows también se puede compilar en local (Visual Studio con «Desarrollo para
  el escritorio con C++»): `flutter build windows --release` y luego
  `iscc /DAppVersion=1.5.0 windows\installer\notelink.iss` (Inno Setup 6).
- Diferencias con el teléfono: el menú queda fijo a la izquierda en ventanas anchas,
  hay atajos de teclado (Comandos → Atajos de teclado), el escáner lee una foto del
  disco con el OCR del sistema, el dictado es el del sistema (Win + H / Dictado de
  macOS) y la copia de seguridad y el CSV se guardan con «Guardar como».
- Las notas no se sincronizan con el teléfono: se pasan con la copia de seguridad.
- Al abrirse (y cada 12 horas) la app mira si la landing publica una versión más
  nueva y, si la hay, lo dice en una ventana pequeña. En Windows se descarga e
  instala sola; en Mac el navegador descarga el `.dmg` y la app explica los pasos.
  También está en Ajustes → Buscar actualizaciones.
- Los instaladores no llevan firma comercial, así que Windows y macOS avisan la
  primera vez que se abren.

## Publicar una versión

Android, Windows y Mac salen siempre juntos y con el mismo número:

1. Sube `version` en `pubspec.yaml` y `appVersion` en `lib/core/version.dart`
   (una prueba comprueba que coinciden).
2. Compila el APK y toma los instaladores del flujo **Desktop**.
3. En `notelink-landing`, `node scripts/release.mjs <versión> …` pone los tres en la
   página y actualiza `version.json`, el archivo que leen las apps de escritorio. No
   acepta publicar uno sin los otros.
4. Al fusionar en `main` la página se publica y las apps de Windows y Mac avisan.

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

- **Gastos en texto libre.** Cada línea se escribe como uno habla y se entiende:
  `almuerzo 12,50`, `renta 1.200`, `peluquería 10 mil`, `mercado 20 lucas`,
  `gasté veinte en gasolina`, `cine 2x10`, `cena 60 entre 3`, `internet 30 (mitad)`,
  `gimnasio 30 x mes`, `pan 2 y leche 3`, `200 arroz` (el número delante es el precio; `arroz 200 x 4` multiplica), `sueldo 2.000` (ingreso sin `+`),
  fechas como `ayer`, `el lunes`, `15/05` o `15 de mayo`. Coma o punto decimal se
  detectan solos (`12,50` y `12.50`; `1.200` y `1,200` son miles).
- **Moneda y formato propios.** Ajustes → Moneda (automática según la región del
  teléfono) y Formato de números (1.234,56 o 1,234.56). Un `$` suelto es la moneda
  del usuario cuando es peso o dólar.
- **Lo que entendió la app.** Al tocar el monto de una línea se ve monto, tipo, categoría y fecha, y se puede cambiar la
  categoría (la app recuerda la corrección). Las líneas con números que no se
  pudieron leer muestran un `?` con ejemplos.
- **Categorías automáticas** por palabras (comida, mercado, transporte, hogar,
  salud, ocio, compras, educación, deudas, mascotas) o con `#etiqueta`.
- **Varios gastos en una línea:** `almuerzo 12 y taxi 8` + Enter se separa en dos
  líneas (con deshacer).
- **Resumen del mes** (menú lateral o acceso directo): gastado, ingresos, balance,
  comparación con el mes anterior, totales por categoría, movimientos y
  presupuesto mensual y por categoría con aviso al 80 % y al 100 %.
- **Exportar CSV** (mes o todo) y **agregar las suscripciones del calendario** del
  mes a una nota.
- **Dictado por voz** (micrófono en la barra de teclas) con el reconocedor del
  teléfono: no requiere permiso de micrófono.
- **Accesos directos** al mantener pulsado el icono: Agregar gasto, Dictar gasto,
  Resumen del mes.
- No hay base de datos: las fechas de las líneas y los presupuestos viven en el mismo
  JSON de siempre (SharedPreferences) y la categoría se calcula del texto.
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
- Escanear nota (menú lateral): foto con la cámara o elegida de la galería de una
  nota escrita a mano o de un recibo. El lector de texto del teléfono (PP-OCRv6, sin conexión, también lee letra a mano) reconstruye
  las filas aunque descripción y monto queden en columnas y corrige confusiones
  típicas (`O`→`0`, `l`→`1`). En una nota a mano se copian **todas** las líneas
  (la primera es el título); en un recibo solo los productos (o el total si no se
  leen). Se revisa/edita la lista antes de **crear una nota nueva** o agregarla a
  la nota actual.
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
