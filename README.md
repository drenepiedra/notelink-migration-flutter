# NoteLink — Flutter (Free edition)

Migración a Flutter de la app **NoteLink** (React Native / Expo), ahora **100 % gratis**:
se eliminó el paywall, los planes, la suscripción, la compra única y todo el código de
compras (RevenueCat). No hay límites de líneas, enlaces, notas ni carpetas.

## APK para probar

- `NoteLink-Free.apk` (raíz del proyecto) — build release universal.
- `dist/NoteLink-Free-1.0.0.apk` — misma compilación con nombre de versión.

Instálalo en el móvil. Está firmado con la clave de depuración de Android (válido para
probar; para publicar en Play Store hay que firmarlo con una keystore de release).
El paquete es `com.dannstone.notelinkfree`, así que puede convivir con la app original
(`com.dannstone.notelink`) sin sobrescribirla. Android 7.0+.

## Qué incluye

- Notas con calculadora por línea: operaciones, porcentajes, cantidades × precio,
  rangos, atajos `3k` / `1.5m`, separadores de miles, variables, monedas.
- Líneas `Total` (con saldo inicial), ingresos `+`, what-if `?`, comentarios `//`,
  secciones plegables `#`, resúmenes `Total gastos/ingresos/balance`.
- Pestañas de notas + Portapapeles; barra de resumen; teclado rápido.
- Portapapeles: captura en primer plano, detección de título/imagen/precio (Open Graph,
  JSON-LD, Amazon), chips de precio, fijados, filtro por plataforma, swipe para editar/
  borrar, detalle de enlace y hoja “añadir a la nota” con impacto en Total/Balance.
- Menú de línea al mantener pulsado: compartir, fijar, estadísticas, copiar línea/resultado,
  seleccionar y borrar. Selección múltiple.
- Historial con papelera (restaurar en su posición, borrar definitivo).
- Carpetas y vista de tarjetas (dashboard).
- Deudas (“quién debe a quién”) con checks, totales y edición de monto.
- Calendario con movimientos planificados, suscripciones mensuales y recordatorios
  locales (2 días antes y el mismo día).
- Copia de seguridad JSON: exportar/compartir e importar. **Acepta las copias de la app
  React Native original**.
- Ajustes: estilo Clásico / Tarjetas / Moderno (antes “Pro”), temas de color
  desbloqueados, modo oscuro, centavos, idioma ES/EN, tamaño de texto.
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
- La firma actual es de depuración. Para Play Store: crear keystore, configurar
  `signingConfigs` y volver a compilar.
