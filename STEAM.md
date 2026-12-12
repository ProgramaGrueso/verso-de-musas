# Lanzamiento en Steam · Verso de Musas

Guía de lo que ya está preparado en el código y de lo que solo puedes hacer tú en Steamworks.
Precio decidido: 10 USD (5 USD el primer mes, ver `HANDOFF.md`).

## 0 · Bloqueantes antes de enviar a revisión

Estos puntos pueden costar el lanzamiento o una reclamación después. Van primero.

1. **Contenido parecido a Slay the Spire.** El juego hereda del web un mazo base que replica cartas de Slay the Spire
   y Slay the Spire 2, a veces con el nombre traducido: *Forma Demoníaca* (Demon Form), *Barricada*, *Metalizar*,
   *Neutralizar*, *Sobrevivir*, *Danza de Cuchillas*, *Ofrenda*, *Inmolar*, *Carnicería*, *Golpe Carmesí* (Bash)…
   También el compañero de Claudia, **Osty** (es el nombre del compañero de la Necrobinder en StS2), y los ids
   internos de los actos `underdocks` / `overgrowth` / `hive`, que son los de StS2. Las mecánicas de género (energía,
   Bloqueo, Fuerza, Veneno) no son un problema; los **nombres y la lista de cartas copiada sí lo son** para vender.
   Recomendación: renombrar Osty y las cartas base con nombre calcado, y rediseñar las que solo son una traducción.
   Los ids internos no se ven, pero renombrarlos también evita dudas si alguien mira los archivos.
   Ojo: tocar el contenido base rompe las 350 trazas de paridad con el web (`tests/run_traces.gd`); hay que decidir
   si la paridad con el web se abandona (ver «Decisiones abiertas» en `ROADMAP.md`).
2. **Divulgación de IA (obligatoria en Steam).** En el cuestionario de contenido de Steamworks hay que declarar
   contenido generado con IA «pre-generado»: ilustraciones de cartas, musas, enemigos y fondos (Krea2 + LoRA vía
   ComfyUI, `gen/comfy.py`) y la música (MiniMax Music, se ve en los metadatos de los `.ogg`). Revisa que las
   licencias de esos modelos permitan uso comercial y guarda prueba de ello.
3. **App ID real.** `project.godot` ▸ `[steam] app_id` vale 480 (Spacewar, la app de pruebas de Valve).
   `tools/steam/upload.sh` se niega a subir mientras siga en 480.
4. **Icono del juego.** `build/icon.ico` (ejecutable de Windows) es provisional: es el retrato de Claudia de 88 px
   ampliado a 256. Sustitúyelo por un icono diseñado (256×256 PNG → `.ico` con 16–256 px) y el icono de cliente
   de Steam (32×32 `.ico`).

## 1 · Lo que ya hace el juego

| Qué | Dónde |
|---|---|
| **Logros de Steam**: cada logro local (`Meta.achieved`) se marca en Steam como `ACH_<ID>`; al arrancar se suben los que ya tenías. `storeStats` agrupado. | `scripts/core/steam_bridge.gd` |
| **Presencia** («Jugando con Lia · Acto II») | `Main._steam_presence`, tokens en `tools/steam/rich_presence/*.vdf` |
| **Idioma del primer arranque** = el elegido en Steam (español/latam → ES, resto → EN); sin Steam, el del sistema | `Loc.system_default` |
| **Steam Deck**: detectado por Steam o por `SteamDeck=1`; arranca siempre a pantalla completa | `Main._apply_display_settings` |
| **Pantalla completa recordada** (`settings.fullscreen`), por defecto en el juego exportado; F11 y Alt+Intro | `Main.set_fullscreen` |
| **Créditos** con la licencia de Godot (obligatoria) y fuentes; versión en la portada | `Dlg.credits`, menú de la tuerca |
| **THIRD_PARTY_LICENSES.txt** junto al ejecutable, generado del propio motor | `tools/write_licenses.gd` |
| **Builds de Windows y Linux** con versión 1.0.0, icono, copyright y prueba de humo | `tools/build_release.sh` |
| **Sin Steam todo sigue igual**: editor, tests, web e itch.io no necesitan la extensión | `SteamBridge.active == false` |

Prueba: `XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/steam_bridge_test.tscn` (Steam simulado,
comprueba también que `achievements.csv` tiene todos los logros).

## 2 · Instalar GodotSteam (una vez)

El puente usa la extensión **GodotSteam GDExtension** para Godot 4 (MIT). Sin ella, los builds funcionan pero no
hablan con Steam.

1. Descarga la versión GDExtension que corresponda a Godot 4.7 desde la Asset Library del editor (busca
   «GodotSteam GDExtension») o desde las *releases* de GodotSteam.
2. Debe quedar en `addons/godotsteam/` (con `godotsteam.gdextension` y las bibliotecas `win64` / `linux64`, que ya
   incluyen `steam_api64.dll` y `libsteam_api.so`).
3. Añade «GodotSteam» a la lista de créditos si su licencia lo pide y ejecuta `tools/build_release.sh`: Godot copia
   las bibliotecas junto al ejecutable.
4. Para probar en local sin subir: crea `steam_appid.txt` con tu App ID junto al ejecutable (no lo subas al depot)
   y abre Steam con tu cuenta.

## 3 · Steamworks: configuración

### Logros
- `python3 tools/steam/make_steam_files.py` genera `tools/steam/achievements.csv` (39 logros con nombre de API,
  nombre y descripción en ES/EN) y `export/steam_achievement_icons/` (256×256 JPG, `<API>.jpg` y `<API>_locked.jpg`).
- En Steamworks ▸ Estadísticas y logros, da de alta cada fila con el **mismo nombre de API** (`ACH_PRIMER_JEFE`…).
  Publica los cambios de estadísticas (es un paso aparte del build).

### Presencia
- Steamworks ▸ Presencia: sube `tools/steam/rich_presence/spanish.vdf` y `english.vdf`.

### Steam Cloud (Auto-Cloud, sin código)
Godot guarda en `user://`. Configura en Steamworks ▸ Steam Cloud: cuota 10 MB, 20 archivos, y estas rutas:

| Raíz | Subdirectorio | Patrón | SO |
|---|---|---|---|
| `WinAppDataRoaming` | `Godot/app_userdata/Verso de Musas` | `*.json` | Windows |
| `WinAppDataRoaming` | `Godot/app_userdata/Verso de Musas` | `*.bak` | Windows |
| `LinuxHome` | `.local/share/godot/app_userdata/Verso de Musas` | `*.json` | Linux |
| `LinuxHome` | `.local/share/godot/app_userdata/Verso de Musas` | `*.bak` | Linux |

Archivos: `meta.json` (progreso, logros, historial), `settings.json`, `save.json` (partida en curso) y sus `.bak`.
Sin recursividad: así no se sube la carpeta `logs/`. Prueba: juega en un PC, cierra, abre en otro (o en el Deck).

### Depots y opciones de lanzamiento
- Dos depots: Windows (`export/windows/`) y Linux (`export/linux/`). Rellena los IDs en `tools/steam/scripts/*.vdf`.
- Opciones de lanzamiento: Windows `VersoDeMusas.exe`; Linux `VersoDeMusas.x86_64` (SteamOS + Linux).
- Subida: `STEAM_USER=tu_cuenta tools/steam/upload.sh` (construye y sube sin publicar). Publica la rama desde
  Steamworks ▸ Builds.

### Steam Deck
- Ya cumple: pantalla completa, mando completo (`focus_audit_test`, `focus_reach`, `gamepad_test`), texto escalable
  hasta 130 %, sin lanzador externo.
- A 1280×800 el juego (16:9) deja dos franjas de 40 px del color de fondo; es aceptable para «Verificado».
- Pendiente a mano: una partida completa en un Deck real (suspensión y reanudación, legibilidad, batería).
  El único campo de texto (la semilla) es opcional, así que no hace falta teclado en pantalla.

### Página de tienda (lo prepara el equipo)
- Cápsulas: cabecera 920×430, pequeña 462×174, principal 1232×706, vertical 748×896, fondo de biblioteca 3840×1240,
  logo de biblioteca 1280×720 (PNG con transparencia), cápsula de biblioteca 600×900, icono 184×184.
- Al menos 5 capturas a 1920×1080 (`tests/ui_shot` y `tests/combat_stress_shot` sirven para sacarlas sin datos de
  prueba a la vista; quita los avisos de logros antes).
- Descripción corta (≤300 caracteres) en ES y EN, tráiler opcional pero recomendable.
- Idiomas: interfaz y texto en español e inglés; sin voces.
- Requisitos mínimos (estimados, mídelos): Windows 10 64 bits, 4 GB RAM, gráfica con Vulkan 1.0 (renderer *Mobile*),
  400 MB de disco. Si quieres cubrir gráficas antiguas, valora el renderer *Compatibility* (OpenGL) y repite las
  pruebas visuales.

## 4 · Lista de lanzamiento

- [ ] Bloqueantes de la sección 0 resueltos.
- [ ] GodotSteam instalado y logros probados con `steam_appid.txt` y la cuenta de Steam.
- [ ] Logros, presencia y Auto-Cloud dados de alta y publicados en Steamworks.
- [ ] `tools/build_release.sh all release` sin errores; Windows probado en un PC real.
- [ ] Partida completa en Steam Deck con el build de Linux subido a una rama beta.
- [ ] Soak de 50 partidas (`tests/soak_test.tscn -- 50`) y suite de pruebas en verde.
- [ ] Página de tienda, cuestionario de contenido (con IA) y precio enviados a revisión (Valve tarda unos días).
- [ ] «Próximamente» publicado al menos 2 semanas antes del lanzamiento (requisito de Steam).
