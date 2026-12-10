# ESTADO DE LA OLEADA 4 (2026-12-10, terminada)

Todo integrado en `mejoras-w4`, subida y fusionada en `ccr-a7209c0c-soukyo`. `master` es solo la web construida (GitHub Pages). Resultado, medidas, dudas y decisiones
pendientes: `ENTREGA.md`. Medidas de partida: `LINEA_BASE.md`.

**Estado actual:** `mejoras-w4` está integrada con `w4-peso3` (`da42290`) y `w4-uilayout` (`4d5c1fc`). El último commit
de la rama es el de documentación de esta fecha (`git log -1`). El `.pck` mide 89.700.528 bytes (89,7 MB), por debajo
de la meta de 90 MB. ui_layout en `4d5c1fc`: ES 100 % 2251, ES 130 % 2231, EN 100 % 2244, EN 130 % 2224, sin fallos.
Detalle y auditoría en `ENTREGA.md`.

**Pendiente:** que Juan juegue y evalúe; sus decisiones (lista en `ENTREGA.md`); con su permiso, publicar la web nueva y limpiar los
worktrees de `.worktrees/` y las ramas `w4-*`. `w4-peso` (sin el 3) está descartada: no integrar. `w4-peso3` ya está integrada.

**Comandos:**
- Jugar: `./jugar.sh`. Construir: `tools/build_linux.sh` (sale en `export/linux/`, que no está en git).
- Prueba: `XDG_DATA_HOME=$(mktemp -d) timeout 400 godot --headless --path . --script tests/run_traces.gd`, o la escena
  `res://tests/<prueba>.tscn`. En una copia nueva, `godot --headless --path . --import` dos veces antes.
- Balance: `--script tests/balance.gd -- 400 0 all <semilla>`.

**Cuidado con:**
- Contenido y balance se cambian en `tools/make_cards_w1.py` y `tools/make_content_w2.py`, nunca en el JSON.
- Los `.import` no están en git. `build_linux.sh` los iguala antes de exportar: calidad general de `project.godot`,
  y por carpeta cartas a 400 px, iconos a 176 px y fondos y mapas a calidad 0,6. Reimporta lo que cambia. Exportar desde
  el editor sin el guion da un `.pck` mayor. Los originales de `assets/` no se tocan.
- `tests/muse_mem_test` es sensible a la carga: ejecútala sola. Con cuatro pruebas en paralelo falló una vez por
  tiempo («salir del combate no se bloquea», 167,6 ms); sola pasó en las tres ejecuciones.
- `load_threaded_request` suma una referencia por llamada: cada una necesita su `load_threaded_get`
  (`scripts/ui/muse_sprite.gd`, `tests/muse_mem_test`).

---

# HANDOFF · Verso de Musas · cierre de la noche 2026-11-19/20

Proyecto: `/home/juang/projects/IngenieriaInversa/VersoDeMusas-w2` (Godot 4.7.2), rama `ccr-a7209c0c-soukyo`.
Plan maestro: `ROADMAP.md`. Este archivo es el índice único de lo que falta; los `HANDOFF_AGENTE_A..J.md`
y los `HANDOFF_FASE*.md` son historial (no se actualizan; dicen el porqué de cada cifra).

## Hecho esta noche (commits en orden)

| Commit | Qué |
|---|---|
| `668c51f` | **Bug de Juan**: las cartas no aparecían (alpha 0 eterno en `_layout_hand`, rama `spawned` con `continue`). |
| `aa73661` | Escarabajo Real `shellCap` 10→12 (derrotas 13,8→10,1 %); textura de partículas cacheada; perfil por fotograma opcional (`VDM_PROF=1`). |
| `225bb24` | Auditoría de mando: `focus_audit_test` (34 estados), foco de mapa/recompensa, flecos de layout (`flecos_layout_test`). |
| `4975c30` | Fichas de reliquia, filtros de pilas, mazo desde cualquier sala, hoguera «6→9», escala de texto 100/115/130 %, remapeo de teclado, fuente de reserva DejaVu (flechas ➜). |
| `2fdd618` | **Rendimiento**: fotograma de reparto 18–33 ms → ~7 ms (irene boss ~135 fps). Causa: emoji de reserva oculto en cada carta + re-estilos. |
| `52c8c5d` | `ui_layout_test` rehecho (antes devolvía «0 ok, 0 fallan» sin medir nada), `focus_reach` 56/0, foco de selección. |
| `51c0769` | **Fase 4**: 2 arquetipos viables por musa (≥34 %), pool podado, élites 8,0 %, jefes 19,3 %, victoria global 35,4→41,3 %. |
| `c875df9` | Retratos propios de los 3 élites (spectralbosun, rootwarden, royalbeetle). |
| `c4c9784` | Layout: `ui_layout_test` 12 233 ok / 0 fallan; eventos a 130 %; tooltips que siguen la escala. |
| `ccfb607` | **i18n contenido**: 1327 textos EN; `CardText` por frases; Supernova «+35 %»; Pozo de Vida da +18 (como dice su texto). |
| `cc2be2e` | **i18n UI**: 417 textos, selector ES/EN en Opciones con cambio en caliente, `loc_test`. |

## Tests (todo verde al cierre)
Siempre con `ulimit -c 0` y `XDG_DATA_HOME=$(mktemp -d)` (los tests sin aislar ensuciaron el perfil real, ver «Para Juan»).
```sh
godot --headless --path . res://tests/<x>.tscn     # loc_test 22 · focus_audit_test 484 · focus_reach 56 · shop_pad_test 36
                                                   # flecos_layout_test 66 · event_layout_test 2261 · options_test 31
                                                   # inspect_test 87 · sfx_test 195 · hand_stagger 0 fallan · perf_budget_test 19
godot --headless --path . --script tests/content_loc_test.gd   # 4442 ok (+ content_loc_fx_test 1500)
godot --headless --path . --script tests/events_test.gd        # 143.302 ok
godot --path . res://tests/ui_layout_test.tscn [-- lang en]    # con ventana: 12 233 ok (es), en ~6099
godot --headless --path . --script tests/balance.gd -- 1000 0  # balance (VDM_ARCH=1 / VDM_EXPLORE=1 para stats)
```
`run_traces`, `risk`, `progress_test`, `boss_phase_test`, `save_test` pasaron tras los cambios de datos (agentes C, E, J).

## Para Juan (necesita tu decisión o tus manos)
1. **Perfil real ensuciado**: `~/.local/share/godot/app_userdata/Verso de Musas/` (`meta.json`, `.bak`, `save.json`) puede tener datos falsos (historial inventado, rachas de 120) de tests sin aislar. Nadie lo ha tocado; decide si restaurar de copia o limpiar.
2. **Plantillas Linux 4.7.2** (~1 GB) para exportar el binario; luego probar en ventana y en Deck.
3. **Decisiones abiertas**: Premium vs free-to-play con demo; EN en el lanzamiento o después; reto diario online; Fuerza de fase 2 de jefes.
4. **Validación humana**: 3 partidas por musa, 1 tienda con mando, 3 eventos, 1 jefe con Irene; probar el cambio ES/EN a mano.
5. Confirmar: el tooltip de una ficha de estado ya no se cierra al jugar una carta que no cambia estados; el tooltip de controles bajos va encima; Pozo de Vida +18 (o 25 vía `pozo.hp` en el generador).

## Lo que FALTA (por valor)
1. ~~Muerte/historial en otro idioma~~ HECHO (`ad54dc4`): `deathBy` guarda ids, `DB.death_by_text` traduce al mostrar.
2. **Balance** (2026-11-20, `6dd5a58`, `d96ba9d`): Hivemind 3,2→5,3 % de derrotas (ciclo de 6, Golpe 28); Engranajes 63→55 % y Luz 61→59 % (`gear_bonus`/`glow_cut` en `eng.gd`, solo `DB.extra`). Resta: cartas extremas de `HANDOFF_AGENTE_E.md`; Lia|cuchillas (34,6 %) es el arquetipo más justo.
3. ~~HUD de combate al 130 %~~ HECHO (2026-11-22): `SCREEN_MAX_TEXT_SCALE = {}`, `combat_screen.gd` y `enemy_view.gd` escalan hasta 130 % (`ui_layout_test -- only combat` 438/0 en ES y EN; `flecos_layout_test` 66/0).
4. **Idioma en caliente** en combate/tienda/evento/recompensa/hoguera/favor: se aplica en la siguiente sala (con aviso); rehacerlas repetiría el reparto.
5. ~~Origen de la reliquia~~ HECHO (2026-11-22): `Eng.add_relic(G, id, source)` guarda `G.relicOrigins[id]` (tienda/élite/jefe/evento/favor/diario) y `Dlg.relic_origin()` lo muestra (fallback por rareza si es partida antigua; `run_traces` 350/0).
6. ~~Coste de `_render_all` tras jugar carta~~ OPTIMIZADO (2026-11-22): `hp_bar.gd` (cachea `StyleBoxFlat` y evita recrear tweens si PV/máx. no cambian), `Main.update_top` (~0,33 ms → 0,02–0,03 ms cacheando retrato y pociones), `EnemyView.sync_status_box` (actualiza chips de estado in-place) y `_update_incoming` con firma (`CS._update_player` 0,5–1,1 ms → 0,02–0,07 ms; `_render_all` sin reparto ~45–50 % más rápido). Detalle previo en `HANDOFF_AGENTE_D.md`.
7. ~~Reliquias/pociones sin test texto-vs-motor~~ HECHO (2026-11-22): cubiertas las 10 reliquias y 3 pociones en `tests/content_loc_fx_test.gd` (1515 ok, 0 fallan).
8. **Fase 5 restante**: Steam/nube, demo, revisión en Steam Deck. (Hecho 2026-11-22: `tools/build_linux.sh release` verificado, `tests/soak_test.tscn` 50 partidas 4/0 sin fugas, B en portada con confirmación «¿Salir del juego?»).
9. **Arte opcional**: iconos de categoría de logros, ilustración del Compendio.

## Comandos
```sh
godot --path .                       # jugar a mano (./jugar.sh)
godot --headless --path . --import   # si algo «no existe» en res://
python3 tools/make_cards_w1.py && python3 tools/make_content_w2.py   # regenerar datos
python3 tools/extract_content_loc.py --check ; python3 tools/extract_loc.py --check   # traducciones sin hueco
tools/build_linux.sh [release|debug]
```

## Reglas (no romper)
- Contenido/balance nuevo SOLO con `DB.extra=true`; datos base congelados por las 350 trazas. Editar el generador y regenerar, nunca el JSON.
- El español es el idioma fuente: la clave de `tr()` es el texto en español; traducciones en `translations/*.po`. Ids no cambian.
- Ningún texto se sale de su caja (`UIK.fit_*`, vigila `ui_layout_test` en es y en, 100/115/130 %).
- Un dueño por archivo con agentes en paralelo. Nunca `git checkout/restore` desde un agente.
- Tests con `ulimit -c 0`, `timeout` y `XDG_DATA_HOME` temporal. ComfyUI solo con `comfy-start`.

## Pendiente para otra sesión (anotado 2026-11-20)
- ~~Tamaño del export Linux (520 MB de .pck, ~566 MB total)~~ RESUELTO (2026-11-22): `compress/mode=1` (WebP Lossy `0.9`, `mipmaps/generate=false`) en las 627 texturas + `[importer_defaults]` en `project.godot` + 30 `.ogg` de música recomprimidos (`libvorbis -q:a 2`, 41,9→33,8 MB). El `.pck` bajó de **519,8 MB → 109,4 MB** (−79,0 %; total `export/linux/` ~183 MB con binario). Sprites 290,8→34,4 MB, cartas 57,9→14,8 MB, lore 37,2→4,9 MB, bg 34,4→4,7 MB. Sin pérdida de resolución ni regresiones (`zafiro/boss` e `irene/boss` 0 % >8 ms; `sfx_test` 195/0; smoke test OK). Queda pendiente solo revisión visual/auditiva a ojo en ventana.
- **Carta de Irene de coste 3 con «texto basura»** que Juan vio jugando: no reproducida; Obra Maestra, Perpetuum Mobile y Autómata Colosal generan texto correcto en ES/EN. Falta nombre/captura/idioma.
- **Hecho hoy:** perfil real reiniciado (copia en ~/automation/backups/verso-perfil-2026-11-20), plantillas Linux instaladas, precio decidido (10 USD, 5 USD el primer mes).


## Balance: escalera de dificultad (2026-11-20)
Juan jugó el normal y lo sintió en ~10/100. Solo con `DB.extra` (trazas intactas). Generador: `tools/make_content_w2.py` (`NM_BASE`, `NM_STEPS`, textos en `NM_TEXTS`).
- **Base (nm0) endurecido**: `nm_base` en balance_w2.json (`nm_mods(0)` lo devuelve con extra): PV enemigos x1.04, daño x1.05, élites +10 % PV. Bots: 41 % -> ~24 % global; todas las musas con algún arquetipo >= 20 %.
- **Escalera nm1..nm10** (acumulativa, 1-3 cambios por paso): daño/PV enemigos, oro -15 %, élites con Fuerza y Bloqueo inicial, 2 ranuras de poción, Herida por combate, hoguera 22 %, Duda, jefes con Fuerza y Bloqueo, PV máx. -2 %, 1 ranura de poción, élites Fuerza 2.
- Claves nuevas en `eng.gd` (`nm_mods`): `eliteHp`, `bossHp`, `eliteBlock`, `bossBlock`, `plHp`, `pots`, `wound` ahora es un número de Heridas.
- Simulador paralelo (bots, N=400/musa): 24 -> 20 -> 17 -> 13 -> 11 -> 9,6 -> 7 -> 4,6 -> 3,2 -> 2 -> 1 %. Con 11 niveles x 6 musas, `godot --headless ... balance.gd -- N <nivel> <musa> <semilla>` en paralelo tarda ~1 min por N=300.
- **La calibración final depende de que Juan pruebe a mano** (un humano gana mucho más que el bot). Si aún es fácil, subir `NM_BASE` (hp/dmg) o eliteStr/bossStr y regenerar.
- UI pendiente (no tocada): el selector de Pesadilla (`select_screen.gd:302`) muestra `DB.nm_texts[nm]` y «(y los niveles anteriores)»; con 1 ranura de poción y PV máx. menores conviene comprobar a mano la barra de pociones.
- `tests/nm_test.gd` ahora admite 1-3 cambios por paso y comprueba las claves nuevas.

## Validación a mano (Juan, 2026-11-20)
- Partida normal (nm0) con la musa de las orbes: «más difícil», ganó con 1 PV. Parte de la dificultad vino de su propia elección de evento (renunciar a curarse en hogueras por un bono) y llegó al jefe golpeado, con el aviso de muerte segura encendido. Base nuevo (PV ×1,04, daño ×1,05, élites +10 % PV) validado en una partida.
- **Siguiente prueba:** una partida normal «limpia» (sin riesgos opcionales) con otra musa (Zafiro es la más débil en bots) y una con Irene. Si sigue cómoda, subir `NM_BASE` o Fuerza de élites/jefes en `tools/make_content_w2.py` y regenerar. Mirar también la barra de pociones con 1-2 ranuras (nm5+) y confirmar que el lag de la mano con muchas cartas desapareció (arreglo `9602edb`, medido solo en headless).
- ~~Tests de foco (`focus_audit_test`, `focus_reach`) dependen de esperas por tiempo~~ HECHO (2026-11-22): esperas deterministas por `process_frame` (`focus_reach` 56/0, `focus_audit_test` 484/0).

