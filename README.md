# CicloPE

Organizador de la vida universitaria para iPhone y Android, pensado para universidades peruanas
(ciclos, créditos y notas de 0 a 20). Hecho en Flutter.
Todo se guarda en el teléfono (SQLite) y funciona sin internet.

## Qué hace hoy

### Fase 1: base académica

- **Carrera**: perfil, créditos totales, ciclos, nota mínima aprobatoria configurable y redondeo (10.5 → 11).
- **Ciclos**: fechas editables, ciclo actual, cierre de ciclo (los cursos pasan a aprobados o desaprobados y nada se borra).
- **Cursos**: color, ícono, docente, aula, créditos y estado (pendiente, en curso, aprobado, desaprobado, retirado).
- **Fórmula de notas**: componentes con peso, varias notas por componente y "se eliminan las N más bajas".
- **Cálculos**: promedio actual, cuánto necesitas para aprobar, máximo posible, simulador, promedio del ciclo y promedio acumulado ponderado por créditos.
- **Malla curricular**: todos los ciclos con el estado de cada curso.
- Modo claro y oscuro, según el teléfono, y cinco temas de color (ver [Diseño](#diseño)).

### Fase 2: día a día

- **Horario semanal** por curso (detalle del curso → Horario): varios días de una vez, tipo de clase y aula.
  Solo aparece mientras el curso está en curso y dentro de las fechas de su ciclo.
- **"No hay clase este día"**: se toca la clase en la agenda; queda tachada y no se avisa.
- **Agenda** con vista Día, Semana y Mes (puntos de color por examen, entrega o tarea).
- **Eventos**: examen, práctica calificada, exposición, entrega, reunión grupal, matrícula, estudio personal u otro.
- **Tareas**: fecha y hora de entrega, prioridad, estado, trabajo grupal y descripción; agrupadas en
  Vencidas, Hoy, Esta semana, Más adelante, Sin fecha y Completadas.
- **Hoy**: clase de ahora o la siguiente, tareas pendientes de la semana y próximas evaluaciones con cuenta regresiva.
- **Recordatorios** (Perfil → Recordatorios, o la campana de la Agenda), notificaciones locales sin internet:
  - antes de cada clase (10, 15, 30 o 60 minutos),
  - 1, 2, 3 o 7 días antes de exámenes y eventos (a las 8:00),
  - 2, 6, 24 o 48 horas antes de que venza una tarea,
  - resumen del día a la hora que elijas.

  Se programan los próximos 14 días (iOS guarda como máximo 64 avisos) y se renuevan cada vez que
  cambia algo o se abre la app. El permiso se pide recién al activarlos.

### Fase 3: widget y copia de seguridad

- **Widget "Tu día"** en la pantalla de inicio (iPhone y Android):
  - chico (2×2): la clase de ahora o la siguiente, y las tareas de la semana (en rojo si hay vencidas);
  - mediano (4×2): además la clase de después y la próxima evaluación con cuenta regresiva.

  La app le deja al widget las clases de los próximos días y el widget pasa de "Siguiente" a "Ahora"
  solo, sin abrir la app (iOS arma su línea de tiempo; en Android la app agenda el redibujo).
- **Copia de seguridad** (Perfil → Copia de seguridad): guardar en Archivos/iCloud Drive o
  Descargas/Google Drive, enviarla por correo o WhatsApp, y restaurarla. La bienvenida también ofrece
  **Ya tengo una copia de seguridad** para pasar los datos a un teléfono nuevo, incluso de iPhone a Android.
  El archivo es JSON (`lib/data/backup.dart`); se valida completo antes de tocar nada y se restaura
  en una sola transacción.

### Fase 4: estudio

- **Pomodoro** (Estudio → Pomodoro, o desde un curso, un tema o un bloque de estudio de la agenda):
  15, 25, 45 o 50 min de concentración y 5, 10 o 15 de descanso, con curso y tema. Sigue corriendo si cierras la app (avisa al terminar) y,
  al acabar, se guarda la sesión con los minutos reales. También se pueden **registrar** horas a mano.
- **Meta semanal y racha**: horas por semana (2 a 20 h), barra de avance, cuánto falta por día y días
  seguidos estudiando. Barras de los 7 días y tiempo por curso.
- **Temas por curso** (detalle del curso → Estudio): pendiente, estudiando o dominado, con apuntes y
  enlaces a materiales. El avance de temas dominados se ve en el curso.
- **Tarjetas con repetición espaciada (SM-2)**: se crean una a una o pegando varias líneas
  (`pregunta - respuesta`, `pregunta: respuesta`, con tab o con `|`). En el repaso: Otra vez, Difícil,
  Bien, Fácil; los intervalos siempre quedan en ese orden y nunca pasan del día antes del próximo
  examen del curso. "Otra vez" la vuelve a mostrar en la misma sesión.
- **Prioridades**: las evaluaciones de las próximas dos semanas, con días que faltan, temas por
  dominar, tarjetas pendientes y lo estudiado de ese curso en los últimos 7 días.
- **Hábitos** con meta de días por semana; se marcan tocando el día.
- **Búsqueda** en temas, apuntes, materiales y tarjetas (sin importar tildes ni mayúsculas).
- **Integraciones**: en Hoy, una tarjeta con lo estudiado hoy, la semana y las tarjetas por repasar;
  el resumen diario de las notificaciones suma "N tarjetas por repasar".

La lógica vive en `lib/domain/study.dart` y `lib/domain/spaced_repetition.dart` (con tests).

### Fase 5: malla completa

- **Requisitos** (detalle del curso → Malla → Requisitos): los cursos que hay que aprobar antes y,
  si hace falta, un mínimo de créditos aprobados (por ejemplo, 150 para las prácticas). No deja armar
  círculos (un curso no puede pedir algo que lo necesita a él).
- **Malla curricular** (Cursos → ícono de malla): créditos aprobados, en curso y por aprobar; qué
  puedes llevar ya, qué tienes por volver a llevar y la cadena de requisitos más larga, que marca
  cuántos ciclos te faltan como mínimo. Avisa si planeaste un curso en el mismo ciclo que su requisito
  o antes. Dos vistas: por ciclos y un **mapa**: tocas un curso y se resalta lo que lo necesita y lo
  que abre; con un toque largo se abre el curso.
- **Volver a llevar**: un curso desaprobado o retirado se vuelve a llevar en un ciclo posterior con
  la misma fórmula de notas. Los dos intentos cuentan como un solo curso de la malla: los requisitos
  valen para todos y el aprobado cumple lo que abre. Si el segundo intento se creó a mano con el mismo
  nombre o código, la app sugiere juntarlos; también se pueden separar.
- **Historial académico** (malla → ícono de historial): promedio acumulado y su cambio, créditos y
  cursos aprobados, mejor ciclo, cursos repetidos y retiros; un gráfico del promedio de cada ciclo y
  el acumulado (toca un ciclo para ver sus notas) y el detalle ciclo por ciclo. Se puede compartir
  como texto.

La lógica vive en `lib/domain/curriculum.dart` y `lib/domain/history.dart` (con tests).

## Diseño

- **Temas** (Perfil → Apariencia): Bosque (el de siempre), Océano, Lavanda, Mostaza y Terracota.
  Cada uno tiene su modo claro y oscuro, que sigue al teléfono. Se guarda en la carrera
  (`careers.theme`, esquema v5), así que viaja en la copia de seguridad.
- Los colores de cada tema están en `lib/ui/theme/app_theme.dart` (`Palette`); de ahí salen el
  `ColorScheme` de Material, los componentes y los colores del widget. En las pantallas se leen con
  `Brand.of(context)`.
- **Letra**: Plus Jakarta Sans (licencia OFL, `assets/fonts/OFL.txt`). Es una fuente variable: el
  grosor se pone con `w(estilo, peso)` de `app_theme.dart`; `TextStyle(fontWeight: ...)` solo no cambia nada.
- Piezas comunes en `lib/ui/common.dart`: `GroupCard` (filas en una tarjeta, con separadores),
  `IconTile` (ícono sobre un cuadrado suave de color) y `SaveAction` (botón Guardar del AppBar).
- La pantalla de inicio (splash) es neutra, crema en claro y casi negra en oscuro, porque el sistema la
  dibuja antes de que la app sepa qué tema elegiste.

## Cómo correrla

```bash
flutter pub get
flutter test
flutter run            # elige el simulador o el teléfono conectado
```

Si cambias las tablas de `lib/data/database.dart`, regenera el código de Drift:

```bash
dart run build_runner build
```

Para probar con datos, en la bienvenida toca **Probar con datos de ejemplo** (o en Perfil → Cargar datos de ejemplo).
Los datos de ejemplo traen horario, exámenes y tareas alrededor de la fecha de hoy.

Si cambias el esquema, sube `schemaVersion`, agrega el paso en `onUpgrade` y guarda la foto nueva:

```bash
dart run drift_dev schema dump lib/data/database.dart drift_schemas/
dart run drift_dev schema generate drift_schemas/ test/generated_migrations/
```

`test/migration_test.dart` comprueba que los datos de la versión anterior sobreviven.

## Publicar

Firma de Android, GitHub Pages para la política de privacidad, firma de iPhone y la lista de lo que
falta: [publicacion/README.md](publicacion/README.md). Los textos de las tiendas y las respuestas de
los formularios de privacidad están en [publicacion/textos-tiendas.md](publicacion/textos-tiendas.md).

## Identificadores

- Nombre visible: **CicloPE**. Paquete de Dart: `ciclope`.
- iOS (bundle id) y Android (applicationId): `io.github.isaacamp24.ciclope`; el widget de iOS es
  `io.github.isaacamp24.ciclope.MiVidaWidget` y los dos comparten el App Group
  `group.io.github.isaacamp24.ciclope`.
- Antes la app se llamaba "Mi vida U": sus copias de seguridad se siguen pudiendo restaurar.
  Los nombres internos del widget (`MiVidaWidget`, `MiVidaWidgetProvider`) quedaron como estaban.

## Estructura

```
lib/
  data/          base de datos (Drift), datos de ejemplo, avisos, widget y copia de seguridad
  domain/        cálculo de notas y estado académico (Dart puro, con tests)
  ui/            pantallas
  providers.dart estado con Riverpod
test/            tests del cálculo, la agenda, los avisos, la malla y la migración
```

Android compila contra el SDK 37 (lo exige `flutter_local_notifications` 23).

### Ícono y pantalla de inicio

Las fuentes están en `assets/icon/`: `symbol.svg` (birrete sobre libro, en blanco), `background.svg`
(degradado verde de Bosque, de `#3E5A43` a `#22362A`) e `icon.svg` (los dos juntos). Si cambias el dibujo, vuelve a
generar los PNG y luego los íconos y el splash:

```bash
cd assets/icon
rsvg-convert -w 1024 -h 1024 icon.svg -o icon.png
rsvg-convert -w 1024 -h 1024 symbol.svg -o foreground.png
rsvg-convert -w 1024 -h 1024 background.svg -o background.png
rsvg-convert -w 768 -h 768 symbol.svg -o splash.png
rsvg-convert -w 1152 -h 1152 symbol.svg -o splash_android12.png
cd ../..
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

En Android el ícono es adaptativo (con versión monocroma para los íconos temáticos). La configuración
está al final de `pubspec.yaml`.

### Widget

- iOS: el target `MiVidaWidget` (WidgetKit, `ios/MiVidaWidget/`) y Runner comparten el App Group
  `group.io.github.isaacamp24.ciclope`. En el simulador funciona tal cual; en un
  iPhone de verdad hay que registrar el App Group en tu cuenta de Apple Developer (Xcode → Runner y
  MiVidaWidget → Signing & Capabilities). Con una cuenta gratuita Xcode puede no dejar usar App Groups:
  entonces la app funciona igual, pero el widget muestra "Abre la app para empezar".
- Android: `MiVidaWidgetProvider.kt` + `res/layout/mi_vida_widget.xml`.
- Lo que muestran sale de `lib/domain/widget_snapshot.dart` (con test); los dos lados repiten la misma
  regla para "ahora", "siguiente" y "tareas de la semana".
- Los colores son los del tema elegido: la app los manda en el mismo JSON (`theme`, claro y oscuro,
  de `widgetColors()` en `app_theme.dart`) y el widget usa los del modo en que esté el teléfono. En
  Android 12 o más el cambio a modo oscuro se ve sin abrir la app. Antes de que la app los mande, usa
  los de Bosque (`res/values*/widget_colors.xml`).

Nota: desde Flutter 3.47, Material y Cupertino son paquetes aparte
(`package:material_ui` y `package:cupertino_ui`), por eso los imports no usan
`package:flutter/material.dart`.

## Fases

1. **Base** (hecha): carrera, ciclos, cursos, fórmula de notas y cálculos.
2. **Día a día** (hecha): horario semanal, agenda, tareas y notificaciones con anticipación configurable.
3. **Widgets y copia de seguridad** (hecha): widget de pantalla de inicio y respaldo en archivo.
4. **Estudio** (hecha): Pomodoro, tarjetas, horas de estudio, metas y hábitos.
5. **Malla completa** (hecha): prerrequisitos, volver a llevar e historial detallado.
