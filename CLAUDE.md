# GeoPark — Contexto del proyecto

App móvil académica (UTS, Bucaramanga) para gestión y reserva del parqueadero de motocicletas del campus. Basada en un proyecto previo ("Parking UTS") que se está renombrando, refactorizando y ampliando con geolocalización, según el documento F-DC 124.

## Stack

Flutter (exclusivo Android por ahora), Firebase (Auth, Realtime Database) en plan Spark (sin costo). Storage ya no se usa. Sin librerías de geolocalización/mapas todavía — se agregan en este trabajo.

## Estado actual del código

- Proyecto renombrado de `parkinguts` a `geopark` (`pubspec.yaml`, nombre visible en `AndroidManifest.xml` y `MaterialApp`).
- **`applicationId`/`namespace` de Android sigue en `com.example.parkinguts` — NO TOCAR.** Está registrado tal cual en `google-services.json`; cambiarlo rompe la conexión con Firebase.
- Estructura de `lib/`:
  - `main.dart` — solo inicializa Firebase (`Firebase.initializeApp`) y enruta según sesión/rol.
  - `screens/` (16 archivos) — UI. Ya no importan paquetes de Firebase; usan los servicios.
  - `models/` — `Usuario` (+ enum `RolUsuario`), `Espacio` (+ `EstadoEspacio`), `Reserva` (+ `EstadoReserva`). Reflejan los datos **tal como están hoy** en Firebase, no el modelo objetivo.
  - `services/` — único punto de acceso a Firebase: `AuthService`, `UsuarioService` (perfil, rol, lista de usuarios y notificaciones), `EspacioService`, `CuentasService` (crear cuentas de personal), `ReservaService` (incluye los cambios de `espacios/` que acompañan a una reserva y la expiración perezosa), `RelojServidor` (hora corregida con `.info/serverTimeOffset`; se inicia en `main.dart`). `auth_service.dart` re-exporta `FirebaseAuthException` y `User`.
  - `utils/` — `codigo_qr.dart`: formato único del QR de reserva (generar/leer).
  - `widgets/` — vacía (con `.gitkeep`).
- Las pantallas siguen pasándose reservas como `Map<String, String>` entre sí (home → QR, inicio, reservar); los servicios devuelven modelos y las pantallas los convierten a esos mapas. Reemplazar los mapas por modelos queda para un refactor posterior.
- Datos reales en Firebase hoy (difieren del modelo objetivo): `usuarios/{uid}` usa `nombre`/`email` (no `nombreCompleto`/`correo`) + `fechaRegistro`, `ultimoAcceso`, `fotoUrl`, `notificaciones` (lista). (`dispositivoId` se eliminó del código; en Firebase nunca tuvo valores distintos de `null`.) `espacios/{espacioId}` con clave `S<sótano>-<número 3 dígitos>` (p. ej. `S1-007`, que también es el código visible) tiene `sotano`, `numero`, `estado`, `usuarioId`, `reservaId`, `horaEntrada`, `expiraEn` (ms, solo mientras está reservado). La "Sección A/B" ya no existe. Si `espacios/` está vacío, al abrir el panel admin se crean 2 × 100 (`EspacioService.crearEspaciosIniciales`). `reservas/{RES-<ms>}` guarda `espacio` (= `espacioId`), `sotano`, `numero` (ya no `seccion`), `fecha` (`d/m/yyyy`), `horaInicio` (`HH:mm`), `fechaReserva`, `fechaExpiracion` (UTC, texto ISO), `expiraEn` (el mismo límite en ms; las reservas anteriores a la fase B no lo tienen y se lee el ISO), `horaEntrada`, `horaSalida`, `tiempoTotal`.

## Decisiones de diseño ya tomadas (no reabrir sin avisar)

- **Roles:** `usuario` (antes `estudiante`; se renombró el 25/09/2026 porque incluye a docentes; el valor viejo se sigue leyendo como `usuario`), `admin`, `super_admin`. Nunca se autoasignan por dominio de correo. El primer `super_admin` se crea manualmente en Firebase.
- **Cambio de rol solo entre personal (25/09/2026):** el `super_admin` solo cambia roles entre `admin` y `super_admin`. Las cuentas de `usuario` (estudiantes/docentes) nunca pasan a personal; el personal se crea con "Crear cuenta". Para los usuarios se evaluará otra acción (propuesta: bloqueo/suspensión).
- **Duración de la reserva en Firebase (25/09/2026, reemplaza la constante en código):** `configuracion/duracionReservaMin` (1–30 min, 10 por defecto). El super_admin la cambia desde Gestión → Ajustes; aplica al instante a las reservas nuevas, sin recompilar, y queda en la auditoría. `ConfiguracionService`.
- **Suspensión de cuentas (25/09/2026):** solo el `super_admin`, solo cuentas de `usuario`; 1 día, 7 días, 30 días o indefinida; se puede revocar en cualquier momento. Suspendido = puede entrar pero no reservar (lo imponen las reglas). Al suspender, una reserva `activa` se cancela (`cancelada_admin`); una `en_curso` se deja terminar. Motivo obligatorio, visible para el usuario y auditado. Sin suspensión automática por ahora.
- **Quién crea cuentas (25/09/2026):** solo los usuarios normales se registran solos. El `super_admin`, desde su panel, **crea cuentas** de `admin` y de `super_admin` (nombre, correo, contraseña temporal; sin cerrar su propia sesión) y **cambia el rol** de usuarios existentes.
- **Correos institucionales (25/09/2026):** `@uts.edu.co` = estudiantes, `@correo.uts.edu.co` = docentes. Ambos son usuarios normales con los mismos permisos (rol `usuario` en la BD); el dominio solo se usa para mostrar "Estudiante"/"Docente" (`lib/utils/correo_institucional.dart`). `@admin.uts.edu.co` ya no se acepta.
- **Selección de espacio:** 100% manual por el usuario (evita que muchos converjan sobre "el espacio óptimo"). La geolocalización no filtra, oculta ni ordena espacios.
- **Duración de la reserva (25/09/2026, reemplaza la opción (c), que se descartó):** igual para todos, 10 min por defecto; configurable desde la app (ver abajo). El usuario prefirió que la app funcione así y ajustar el F-DC 124 si hace falta.
- **Interfaz del requisito de llegada:** tarjeta informativa en Reservar (opción B, 28/09/2026) **+ mapa dentro de la app (opción D, 30/09/2026)**: pantalla "Ruta al parqueadero" (`ruta_screen.dart`, `flutter_map`) con posición en vivo, ruta de TomTom, siguiente indicación en español, tiempo/distancia restantes, fuente del cálculo y cuenta regresiva de la reserva. Se abre desde el QR (reserva activa) y desde la tarjeta de Reservar. Sin navegación por voz. La ubicación es obligatoria para reservar y **se vuelve a verificar al confirmar** (con GPS apagado no deja reservar).
- **Zona de llegada (30/09/2026):** a ≤ 300 m en línea recta de la entrada se considera que el usuario ya llegó (1 min) y no se consulta a TomTom (desde dentro del campus TomTom calculaba una vuelta por calles: 1,4 km / 8 min).
- **Fuente del cálculo visible (30/09/2026):** la tarjeta y el mapa dicen si el tiempo vino de TomTom (ruta por calles con tráfico), del respaldo (línea recta ÷ 25 km/h) o de la zona de llegada.
- **Requisito de llegada para reservar (25/09/2026):** al entrar a Reservar, la app obtiene la ubicación del usuario y calcula el tiempo estimado de llegada a la entrada del parqueadero **considerando el tráfico**. Si ese tiempo es **menor o igual** a la duración de la reserva, puede elegir espacio y reservar; si es **mayor**, no puede reservar (ni seleccionar espacio). Coordenadas de la entrada: **7.105830, -73.123216**. Se guardan `distanciaEstimada` y `tiempoEstimadoLlegada` en la reserva.
- **Estados de espacio:** `0 disponible | 1 ocupado | 2 reservado`.
- **Espacios fuera de servicio en vez de eliminarlos (28/09/2026, reemplaza "un espacio dañado se elimina"):** el super_admin no elimina espacios: los **inhabilita** (flag `fueraDeServicio: true`, independiente del estado) y puede habilitarlos de nuevo. Sin motivo (se audita quién y cuándo con texto automático). Se ve para todos como "Fuera de servicio", nadie lo puede reservar (lo imponen las reglas) y no cuenta en la capacidad. Si estaba reservado, la reserva se cancela (`cancelada_admin`, el usuario recibe el aviso); si está ocupado, no se puede inhabilitar hasta que salga la moto. Crear espacios y Liberar/Marcar ocupado (con motivo) siguen igual.
- **Capacidad:** edificio de 2 sótanos, 100 espacios cada uno, numerados 1–100 **dentro de cada sótano** (200 total). No depende de las cifras citadas en la justificación académica (el F-DC 124 menciona ~450).
- **Datos actuales en Firebase son de prueba** (confirmado por el usuario): se pueden borrar; no hace falta migrarlos.
- **Sin contador de permanencia:** no se mide cuánto tiempo se queda la moto. El único control de tiempo es el plazo del QR para validar el ingreso.
- **`super_admin`** puede crear e inhabilitar/habilitar espacios y forzar el cambio de estado de un espacio bloqueado por error — siempre pidiendo un motivo, que queda en un historial de auditoría.
- **Panel del `super_admin`:** no es una pantalla separada. Es el mismo panel de admin, con las secciones de CRUD de espacios, override y gestión de roles visibles solo si el rol es `super_admin`.
- (Reemplazado el 28/09/2026 por "fuera de servicio", ver arriba.)
- **Pantalla de reservar:** con ~200 espacios la grilla actual de botones no escala. Se reemplaza por una lista filtrable (por sótano/estado/número), no una grilla completa.
- **Capacidad:** se deriva del número de nodos en `espacios/`. No hay un valor configurado aparte.
- **Expiración de reservas (bug 5):** expiración "perezosa" en el cliente (quien lea reservas/espacios expira las vencidas que encuentre) + el admin rechaza un QR vencido al escanear. **Sin Cloud Functions ni plan Blaze: el proyecto no usa servicios de pago.**
- **Nombres de campo:** el SRS no exige nombres literales; se mantienen los nombres reales actuales (`nombre`, `email`, …). No se migran datos por nombres.
- **Sin foto de perfil (opción B, 24/09/2026):** Cloud Storage requiere plan Blaze; se quitó la foto (y las dependencias `firebase_storage` e `image_picker`). El perfil muestra la inicial del nombre.
- **Sin sesión de un solo dispositivo:** ni el SRS ni el F-DC 124 la mencionan. El campo `dispositivoId` se elimina.

## Modelo de datos objetivo en Firebase Realtime Database

Usa los nombres de campo reales actuales (decisión de la revisión: el SRS no exige nombres literales). Lo marcado *(nuevo)* aún no existe en el código.

```
usuarios/{uid}: nombre, email, placa, rol (usuario|admin|super_admin),
  fechaRegistro, ultimoAcceso, notificaciones (lista)
espacios/{espacioId = S<sotano>-<numero:3>}: sotano (1|2), numero, estado (0|1|2),
  usuarioId, reservaId, horaEntrada, expiraEn (ms, solo mientras está reservado),
  fueraDeServicio (true solo si está inhabilitado)
reservas/{reservaId}: usuarioId, espacio (= espacioId), sotano, numero,
  estado (activa|en_curso|completada|cancelada|cancelada_admin|expirada),
  fecha, horaInicio, fechaReserva, fechaExpiracion, expiraEn (ms), horaEntrada, horaSalida, tiempoTotal,
  distanciaEstimada (m), tiempoEstimadoLlegada (s), llegadaConTrafico (bool)
reservasVigentes/{uid}: id de la reserva activa o en curso de la cuenta (no existe si no tiene)
suspensiones/{uid}: motivo, por, desde, indefinida, hasta (ms)
configuracion: duracionReservaMin (1-30), actualizadoPor, actualizadoEn
historialAuditoria/{logId}: accion (forzar_estado|crear_espacio|eliminar_espacio (ya no se usa)|inhabilitar_espacio|habilitar_espacio|suspender_cuenta|revocar_suspension|cambiar_duracion), espacioId, usuarioId, superAdminId, estadoAnterior, estadoNuevo, reservaId, motivo, timestamp
```

Los modelos toleran el formato viejo (espacios `"1"`…`"24"` y reservas con `seccion`): se muestran como sótano 1.

## Bugs conocidos, encontrados en la revisión del código original

> Tras el paso 4, la lógica Firebase de estos bugs vive en `lib/services/` (p. ej. el #4 está en `ReservaService.crearReserva`, el #5 en `ReservaService.registrarEntrada`); la pantalla citada es donde se origina la llamada.

1. ✅ **Corregido.** `register_screen.dart` asignaba `rol='admin'` si el correo terminaba en `@admin.uts.edu.co`; ahora todo registro nuevo es `estudiante`. El dominio `@admin.uts.edu.co` se sigue aceptando como correo institucional válido en registro/login/recuperación (no otorga permisos). **Pendiente fuera del código:** los usuarios que se registraron con ese dominio antes del arreglo siguen teniendo `rol: 'admin'` en Firebase — revisar `usuarios/` a mano.
2. ✅ **Corregido.** Capacidad hardcodeada en `24` (14 apariciones en `admin_home_screen`, `inicio_screen`, `reservar_screen`). Ahora la capacidad es la cantidad de espacios leídos de `espacios/` (`admin_home`/`home` la calculan y la pasan a las tarjetas y a Inicio).
3. ✅ **Corregido.** `pubspec.yaml` referenciaba `assets: Imagen/`, carpeta inexistente y sin uso; se quitó la sección `assets`.
4. ✅ **Corregido.** Condición de carrera al reservar el mismo espacio casi a la vez. `ReservaService.crearReserva` ahora reclama el espacio con `runTransaction` sobre `espacios/{n}` (solo confirma si está `disponible`) y después escribe la reserva; si esa escritura falla, libera el espacio con otra transacción que solo actúa si sigue reservado por esa reserva. Si pierde la carrera lanza `EspacioNoDisponibleException` y `reservar_screen` muestra "Espacio no disponible". Riesgo residual: si la app muere entre el reclamo y la escritura de la reserva (o falla la liberación), el espacio queda `reservado` con un `reservaId` inexistente — lo resolverá el override del `super_admin` (paso 8).
5. ✅ **Corregido.** La expiración de 10 min solo existía en el celular del usuario (`Timer` de `qr_screen`): si cerraba la app, el espacio quedaba `reservado` para siempre; el admin no validaba el vencimiento y se usaba el reloj del celular. Ahora: (1) `RelojServidor` corrige la hora con el desfase del servidor para calcular y comparar vencimientos; (2) el límite también se guarda en ms (`expiraEn`) en la reserva **y en el espacio** mientras está reservado, porque `espacios/` lo puede leer cualquiera; (3) expiración perezosa `ReservaService.expirarVencidas(espacios)`, llamada al abrir Inicio, al abrir Reservar (+ cada minuto mientras está abierta) y cada minuto en el panel admin; (4) el admin rechaza un QR vencido y expira la reserva en el acto. Las reservas anteriores sin `expiraEn` en el espacio se resuelven leyendo la reserva (tras el paso 7, solo podrá hacerlo un admin/el dueño).
6. ✅ **Corregido.** `database.rules.json` versionado y probado en el emulador (`test/reglas/reglas_test.mjs`). Se publica copiándolo en la consola (Realtime Database → Reglas).
7. `test/widget_test.dart` sigue siendo el test de plantilla por defecto de Flutter (busca un contador que no existe en la app real).
8. ✅ **Corregido.** `QRScreen` usaba un solo callback (`onCancelarReserva`) tanto para "el usuario pide cancelar" como para "la reserva ya terminó", así que `home_screen` sobrescribía `completada`/`expirada` con `cancelada`. Además, abrir la pestaña QR >10 min después de reservar con la reserva ya `en_curso` disparaba la "expiración" y **cancelaba una reserva en curso**, y desde `reservas_screen` el botón "Sí, cancelar" nunca escribía en Firebase. Ahora hay dos callbacks: `onCancelarReserva` (el padre escribe la cancelación) y `onReservaFinalizada(estado)` (solo estado local + notificación acorde). `QRScreen` arranca en modo salida si la reserva ya está `en_curso`, y `ReservaService.expirarReserva` devuelve si realmente expiró.
9. ✅ **Corregido.** Cancelar, entrada, salida y expirar hacían dos escrituras separadas. Ahora cada una es un único `update()` multi-ruta desde la raíz (todo o nada). Crear reserva no puede serlo (RTDB no tiene transacciones sobre varios nodos): ver #4.
10. ✅ **Corregido.** `main.dart` (leía `rol == 'admin'`) y `login_screen.dart` (miraba el dominio del correo) decidían el panel admin distinto. Ahora ambos usan `UsuarioService.tieneAccesoAdmin(uid)`: panel admin si el rol en BD es `admin` o `super_admin` (`RolUsuario.accedePanelAdmin`); si el rol no se puede leer o falta el nodo, panel de estudiante. Antes un `super_admin` entraba al panel de estudiante.
11. ✅ **Corregido.** `home_screen` solo se enteraba de que la reserva terminó si la pestaña QR estaba abierta. Ahora `home_screen` tiene su propio listener sobre la reserva vigente (`_escucharReservaVigente`), activo en cualquier pestaña: actualiza el `estado` local al pasar a `en_curso` y llama a `_onReservaFinalizada` al terminar. El listener de `QRScreen` se mantiene (lo necesita la ruta del historial); `_onReservaFinalizada` es idempotente. De paso se corrigió `hayReservaActiva`, que solo miraba `'activa'`: con una reserva `en_curso` cargada al abrir la app permitía reservar un segundo espacio.
12. ✅ **Corregido.** Al abrir el QR desde el historial (`reservas_screen`, ruta con `Navigator.push`), después de cancelar o finalizar seguía mostrando el QR viejo. Ahora `_abrirQR` guarda la ruta y la cierra (una sola vez, solo si sigue abierta) al cancelar con éxito o al recibir `onReservaFinalizada`; si la cancelación falla, el QR queda abierto para reintentar. La notificación la agrega el listener de `home_screen` (#11).
13. ✅ **Corregido por las reglas** (una vez publicadas). Antes: las transiciones de estado solo se validan en el cliente, leyendo antes de escribir: p. ej. `expirarReserva` lee `activa` y luego escribe, así que si el admin registra la entrada en ese mismo instante la expiración puede pisarla; y nada impide cancelar una reserva ya `completada`. Las escrituras ya son multi-ruta, así que basta con que `database.rules.json` (#6, paso 7) valide las transiciones permitidas (`activa→en_curso|cancelada|expirada`, `en_curso→completada`, espacio `0→2` solo al reservar, etc.) para que el servidor rechace la operación completa.
14. ✅ **Corregido.** **Seguridad:** `admin_qr_screen` buscaba la reserva por el `RES` del QR, pero escribía en el espacio `ESP` y con el usuario `UID` **tal como venían en el QR** (texto plano, sin firma). Ahora usa `reserva.espacio`/`reserva.usuarioId` de la BD y, si el `ESP`/`UID` del QR no coinciden con la reserva, rechaza el QR como alterado.
15. ✅ **Corregido.** `ReservaService.obtenerReservasDeUsuario` (home, perfil, historial) descargaba **todo** `reservas/` y filtraba en el celular. Ahora usa `orderByChild('usuarioId').equalTo(uid)`. **Falta en la fase E:** `.indexOn: ["usuarioId"]` en `reservas` (sin él Firebase filtra en el cliente y avisa en el log). Las pantallas admin siguen leyendo `reservas/` completo, lo cual es correcto para ese rol.
16. ✅ **Corregido.** `dispositivoId` era un campo muerto (solo se escribía `null`); eliminado del modelo, el servicio y los cierres de sesión.
17. ✅ **Corregido.** El QR empezaba por `PARKING-UTS`. Ahora genera `GEOPARK|…` (formato centralizado en `utils/codigo_qr.dart`) y al leer sigue aceptando `PARKING-UTS` para no invalidar reservas en curso.
18. ✅ **Corregido (25/09/2026).** Causaba que "a veces" no se pudiera cerrar sesión: tras iniciar sesión, `login_screen` reemplazaba su propia pantalla por el panel, y el botón de salir llamaba a una función de esa pantalla ya destruida (cerraba la sesión en Firebase pero no cambiaba de pantalla). Ahora solo `main.dart` decide la pantalla (`StreamBuilder` sobre la sesión); el login no navega y todos los roles cierran sesión con la misma función `cerrarSesion()` de `main.dart` (vuelve a la ruta raíz y cierra la sesión). Antes: navegación de sesión duplicada: `main.dart` decide la pantalla con un `StreamBuilder`, pero `login_screen` también navega (`pushReplacement` sobre la ruta raíz) y el cierre de sesión se hace de 3 formas (`main`, `login`, `admin_home` con `navigatorKey`). Funciona porque las decisiones coinciden (tras #10); dejar un solo lugar que decida.
20. ✅ **Corregido (25/09/2026).** Una cuenta abierta en dos dispositivos podía tener dos reservas: la verificación "ya tienes una reserva" solo existía en la memoria de cada celular. Ahora el servidor la impone: `reservasVigentes/{uid}` guarda la reserva activa/en curso de la cuenta; `crearReserva` la reclama con una transacción antes del espacio (si ya hay una, `ReservaVigenteException`), y toda forma de terminar la reserva la libera en la misma escritura. Las reglas exigen ese puntero para crear la reserva y reclamar el espacio, y solo dejan borrarlo cuando su reserva ya terminó. Inicio escucha ese nodo, así todos los dispositivos de la cuenta muestran la misma reserva. (Sesión en varios dispositivos sigue permitida: el problema era la doble reserva.)
21. ✅ **Corregido (25/09/2026).** El admin no veía liberarse un espacio vencido: la lista "Reservas" del panel admin se cargaba una sola vez (ahora escucha los cambios), y con la pantalla apagada Android pausa la revisión periódica (ahora revisa al volver a la app y cada 30 s). Límite del diseño sin servidor: si nadie tiene la app abierta, la reserva vencida se libera cuando alguien la abra.
19. ✅ **Corregido.** `admin_reservas_screen` escribía `cancelada` al cancelar el admin. Ahora escribe `cancelada_admin` (`EstadoReserva.canceladaAdmin`, `cancelarReserva(porAdmin: true)`); el usuario recibe la notificación "cancelada por administración". De paso, el historial mostraba `expirada` en verde y con el texto crudo: ahora cancelada/cancelada_admin/expirada van en rojo con texto legible.

## Librerías a agregar para geolocalización

- `geolocator` — ubicación GPS, permisos, y `Geolocator.distanceBetween()` para la distancia (Haversine).
- `flutter_map` (OpenStreetMap) — sin costo ni API key, preferido sobre `google_maps_flutter` por presupuesto académico.
- Tiempo estimado **con tráfico**: TomTom Routing API (en uso). Google Routes exige cuenta de facturación (descartado). Respaldo si la API falla: distancia ÷ 25 km/h.
- **Cuotas gratuitas de TomTom (sin tarjeta, por mes):** Routing 20.000 consultas; Map Display 200.000 mosaicos. Por eso el mapa solo recalcula la ruta si el usuario se desvía > 60 m, como mucho cada 45 s y 20 veces por sesión. El mapa usa mosaicos de TomTom (la clave necesita el producto "API de visualización de mapas") y, si fallan, OpenStreetMap.

## Plan de 8 pasos (metodología Scrum, alineada al F-DC 124)

1. ✅ Renombrar proyecto (`parkinguts` → `geopark`), sin tocar `applicationId`
2. ✅ Reestructurar `lib/` en `models/ services/ widgets/ utils/`
3. ✅ Extraer modelos: `Usuario`, `Espacio`, `Reserva` como clases Dart
4. ✅ Mover la lógica de Firebase de las pantallas a `services/` (sin cambiar comportamiento aún)
5. ✅ Corregir los bugs listados arriba (queda el #7, tests, en la fase G)
6. ✅ Migrar el modelo de espacios a sótano/número, quitar los `24` hardcodeados
7. ✅ Escribir `database.rules.json` para los 3 roles (falta que el usuario lo publique en la consola)
8. ✅ Construir CRUD de espacios + override con auditoría (`super_admin`) + geolocalización (requisito de llegada)

## Plan de trabajo por fases (ejecución de los pasos 5–8)

Orden por dependencias. Al cerrar cada fase: `flutter analyze` + `flutter build apk --debug`, checklist de prueba en dispositivo para el usuario, y marcar aquí la fase y los bugs.

- ✅ **Fase 0 — Control de versiones:** `git init` local + commit inicial, para revisar cada cambio como diff y poder revertir.
- ✅ **Fase A — Limpieza y arreglos chicos (paso 5):** bug 3 (`Imagen/`), #16 (quitar `dispositivoId`), #19 (`cancelada_admin`), #14 (el admin usa los datos de la reserva, no los del QR), #17 (prefijo del QR, aceptando el viejo durante la transición).
- ✅ **Fase B — Expiración (bug 5):** hora del servidor (`.info/serverTimeOffset`) para calcular y comparar `fechaExpiracion`; el admin rechaza (y expira) un QR vencido; expiración perezosa de reservas `activa` vencidas al leer espacios/reservas.
- ✅ **Fase C — Consultas por usuario (#15):** reservas del usuario por consulta indexada, no descargando todo `reservas/`. Prerrequisito de la fase E.
- ✅ **Fase D — Sótanos y capacidad (paso 6 + bug 2):** `sotano`/`numero` en espacios y reservas, capacidad = nodos en `espacios/`, quitar los `24`, reservar con lista filtrable, migrar los espacios existentes.
- ✅ **Fase A2 — Correos y duración configurable:** acepta `@uts.edu.co` y `@correo.uts.edu.co` (antes los docentes eran rechazados), quita `@admin.uts.edu.co`, muestra Estudiante/Docente; `ConfigReserva.duracion` única; textos "Parking UTS" → GeoPark.
- ✅ **Fase C2 — Requisito de llegada para reservar (28/09/2026):** `LlegadaService` (`geolocator` + TomTom Routing API, `travelMode=motorcycle` con reintento como `car`, `traffic=true`; respaldo sin clave/sin respuesta: distancia en línea recta ÷ 25 km/h). Reservar calcula al entrar: sin ubicación/permiso → bloqueo obligatorio con botón a ajustes (recalcula al volver a la app); llegada > duración → bloqueo con "Volver a calcular"; si llega → tarjeta (opción B) "Llegas en ~X min (Y km) · Tienes Z min" + lista. Al confirmar recalcula si la estimación tiene > 5 min. La reserva guarda `distanciaEstimada` (m), `tiempoEstimadoLlegada` (s) y `llegadaConTrafico`. Clave en `lib/config/secretos.dart` (en `.gitignore`; plantilla `secretos.example.dart`). Clave probada: ruta de prueba 2,8 km / ~8 min.
- 🔄 **Fase E — Reglas de seguridad (paso 7 + bugs 6 y 13):** escritas en `database.rules.json` (+ `firebase.json`, `.firebaserc`, pruebas en `test/reglas/reglas_test.mjs` contra el emulador: **94/94 correctas** con `firebase emulators:exec --only database "node test/reglas/reglas_test.mjs"`); falta desplegar. Listo para desplegar cuando el usuario haga `firebase login`. `database.rules.json` para los 3 roles + validación de transiciones + índices; `firebase.json`; despliegue con Firebase CLI (el login lo hace el usuario). Requisitos que dejaron las fases B/C: `.indexOn: ["usuarioId"]` en `reservas`; **cualquier usuario autenticado** debe poder hacer `activa→expirada` de una reserva ajena (y liberar su espacio) solo si `expiraEn < now`; registrar la entrada solo si `now <= expiraEn` (así expiración y entrada quedan mutuamente excluidas con la hora del servidor).
- ✅ **Fase F1 — Gestión de cuentas (super_admin):** pestaña "Gestión" en el panel admin, visible solo con rol `super_admin` (`gestion_usuarios_screen.dart`): lista de cuentas con búsqueda y filtro por rol, cambio de rol (no el propio), crear cuentas de admin/super_admin con contraseña temporal (`CuentasService`, instancia secundaria de Firebase para no cerrar la sesión; si falla guardar el perfil, borra la cuenta). Pruebas de reglas: 56/56.
- ✅ **Fase F2 — Espacios y override (super_admin):** la pestaña Gestión tiene 3 secciones (Cuentas · Espacios · Historial, `gestion_screen.dart`). Espacios: agregar uno o un rango por sótano (omite los existentes), eliminar solo si está disponible (transacción; si no, liberarlo antes), override "Liberar" (si tenía reserva activa/en curso la cancela como `cancelada_admin` y libera `reservasVigentes`) y "Marcar ocupado" (moto sin reserva). Todo pide motivo y se registra en `historialAuditoria` (campo `accion`: `forzar_estado`/`crear_espacio`/`eliminar_espacio`); el override es un solo `update()` atómico con su registro. `AuditoriaService`, `RegistroAuditoria`. Reglas: 69/69.
- ✅ **Fase F3 — Suspensiones y duración configurable:** Gestión tiene 4 secciones (Cuentas · Espacios · Historial · Ajustes). Cuentas: tocar un usuario → suspender (4 duraciones) o quitar la suspensión; se marca en rojo. Reservar muestra un aviso y bloquea si la cuenta está suspendida. Ajustes: duración de la reserva con −/+ y atajos. `SuspensionService`, `Suspension`, `ConfiguracionService`, `AjustesScreen`. Reglas: nodos `configuracion` y `suspensiones`; reclamar `reservasVigentes` exige no estar suspendido. 88/88.
- ✅ **Fase F4 — Fuera de servicio (28/09/2026):** "Eliminar espacio" reemplazado por "Poner fuera de servicio"/"Habilitar de nuevo" (`AuditoriaService.inhabilitar/habilitar`, `EspacioOcupadoException`); Reservar e Inicio/panel admin los excluyen de disponibles y capacidad. Arreglado el desborde de 30 px del diálogo de motivo con el teclado abierto (`AlertDialog(scrollable: true)`). Reglas 94/94.
- ✅ **Fase D2 — Mapa "Ruta al parqueadero" (30/09/2026):** `RutaScreen` + `LlegadaService` ampliado (ruta con puntos e instrucciones `instructionsType=text`, `language=es-ES`; `FuenteEstimacion`; zona de llegada 300 m; `escucharUbicacion`). Reservar re-verifica ubicación y llegada al confirmar. Dependencias `flutter_map` y `latlong2`.
- ⬜ **Fase G — Calidad:** bug 7 (tests de modelos y lógica pura), #18 (un solo lugar para la navegación de sesión), warnings del analizador, reemplazar los `Map<String, String>` entre pantallas por modelos.

**Tareas manuales del usuario** (la consola de Firebase ignora las reglas, así que estas ediciones siempre funcionan):
1. ✅ Crear su `super_admin`: Authentication → copiar su *User UID* → Realtime Database → `usuarios/<uid>/rol` = `"super_admin"`.
2. ✅ Revisar `usuarios/` (borró todas las cuentas salvo el super_admin y una de usuario; no hay admin): bajar a `"estudiante"` a quien tenga `"admin"` sin serlo (bug 1); poner `"admin"` a cada admin real.
3. 🔄 Borrados `espacios` y `reservas` ✅; falta abrir la versión nueva y abrir la app con la cuenta `super_admin` → se crean los 200 espacios.
4. ⬜ Probar en el celular las fases A, B/C y D (checklists en la conversación).
5. ⬜ Fase E: autorizar la descarga del emulador; `firebase login` (lo hace el usuario); confirmar el despliegue de reglas; probar la app después.
6. ✅ Coordenadas de la entrada: 7.105830, -73.123216. (Opción (c) descartada.)
7. ⬜ Avisar al chat de documentación: opción (c) descartada; duración fija configurable + requisito de llegada con tráfico; dominios estudiante/docente; super_admin crea cuentas (SRS y F-DC 124).
8. ⬜ Antes del F-DC 125: unificar el nombre de la institución en el F-DC 124 y quitar la frase suelta "Esta separación queda mucho más limpia…".
9. ⬜ Al final: crear un repositorio privado en GitHub (entregable).

## Estado real de Firebase (capturas del usuario, 24/09/2026)

- Proyecto `testfirebase-61235`, plan **Spark** (sin costo). Datos **ficticios**.
- Authentication: 10 cuentas; `superadmin@uts.edu.co` creada desde la consola → **no tiene nodo en `usuarios/`** (el nodo solo lo crea el registro de la app); hay que crearlo a mano con `rol: "super_admin"`.
- `usuarios/`: `admin@admin.uts.edu.co` tiene `rol: "admin"` (sirve como admin de prueba); el resto `estudiante`.
- `espacios/` (formato viejo 1–24) y `reservas/` (con `seccion`) → a borrar.
- Nodo `contacts` (no era de GeoPark): el usuario lo borró. Reglas que había en la consola antes de la fase E: respaldo en `docs/reglas_consola_antes_de_fase_E.json` (tenían un nodo raíz `notificaciones` que la app no usa).
- **Storage no disponible en Spark** (la consola pide Blaze para recuperar el bucket) → resuelto quitando la foto de perfil.

## Documentación relacionada (fuera de este repo, en otro chat del Project)

- **F-DC 124:** documento de propuesta del proyecto (ya entregado). Copia local: `C:\Users\USUARIO\Desktop\Escritorio\Geo Park\TrabajoGeoPark.docx`. Puntos que condicionan el código: título y objetivos prometen **"asignación dinámica de espacios"** y el título dice **"análisis de tráfico"**; objetivo específico 3 pide módulos de usuarios **y motocicletas**, geolocalización, tiempo de desplazamiento, reservas, asignación dinámica y QR, "desplegados en la nube"; entregables incluyen **repositorio en GitHub**, manual de usuario, documento de requerimientos, documentación técnica e informe de pruebas (Sprint 4: pruebas funcionales y de integración). **Pendiente de decidir con el usuario:** cómo encaja "asignación dinámica" / "análisis de tráfico" con la decisión de selección 100% manual y tiempo = distancia ÷ velocidad fija.
- **SRS (formato IEEE 830):** especificación de requisitos ya redactada previamente, pendiente de actualizar con todas las decisiones de arriba.
- **F-DC 125:** documento adicional aún no iniciado (más extenso que el F-DC 124).
- **Manual de usuario:** pendiente de actualizar — quitar el selector de duración de reserva (45/90/135/180 min) que no se va a implementar.
