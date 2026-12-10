# Línea base · medidor (rama mejoras-w4)

Medido 2026-12-09 sobre la rama mejoras-w4. Otros cuatro agentes usaban la CPU: las medidas de rendimiento son orientativas. Sin commits. Salidas crudas en /tmp/claude-1000/s/114535013320/scratchpad/medidor/ (tests_out.txt, log_<test>.txt, balance_normal.txt, balance_arch.txt, export_log.txt).

## 1. Tests (cada uno con XDG_DATA_HOME temporal, ulimit -c 0, timeout 600; todos rc=0 y SCRIPT ERROR=0)

| test | resultado |
|---|---|
| loc_test | 22 ok / 0 fallan |
| focus_audit_test | 484 ok / 0 fallan |
| focus_reach | 57 ok / 0 fallan |
| shop_pad_test | 36 ok / 0 fallan |
| flecos_layout_test | ok, sin fallos (ver log) |
| event_layout_test | 2261 ok / 0 fallan |
| options_test | 31 ok / 0 fallan |
| inspect_test | 87 ok / 0 fallan |
| sfx_test | 29 sonidos referenciados, 0 fallan |
| hand_stagger | 0 fallan |
| perf_budget_test | 19 ok / 0 fallan (CPU compartida: orientativo) |
| content_loc_test | 4442 comprobaciones / 0 fallan (1328 msgids EN) |
| content_loc_fx_test | 1515 comprobaciones / 0 fallan |
| events_test | 5688 eventos x musas x modos, 143302 comprobaciones / 0 fallan |
| run_traces | 350 ok / 0 fallan de 350 |
| risk | 891 comprobaciones / 0 fallan |
| progress_test | 708 ok / 0 fallan |
| boss_phase_test | ok, 0 fallan |
| save_test | rc=0, SCRIPT ERROR=0, pero sin línea de resumen: revisar log_save_test.txt |
| nm_test | 0 fallan |
| soak_test | 4 ok / 0 fallan (delta memoria estática +8,1 MB) |
| ui_layout_test (headless, 1280x720) | 6098 ok / 0 fallan |

Nota: ui_layout_test completo con ventana no se ha ejecutado (necesita pantalla). Salida completa: /tmp/claude-1000/s/114535013320/scratchpad/medidor/tests_out.txt.

## 2. Balance (tests/balance.gd -- 400 0 all 1; 2400 partidas por variante)

### Normal (sin VDM_ARCH)
| musa | partidas | victorias | % victoria | piso medio | mazo medio | muertes I/II/III |
|---|---|---|---|---|---|---|
| zafiro | 400 | 80 | 20,0 % | 17,3 | 18,0 | 146/101/73 |
| lia | 400 | 107 | 26,8 % | 18,7 | 20,9 | 102/131/60 |
| claudia | 400 | 181 | 45,2 % | 21,4 | 20,3 | 84/51/84 |
| aurora | 400 | 110 | 27,5 % | 18,4 | 18,6 | 122/105/63 |
| irene | 400 | 100 | 25,0 % | 17,1 | 18,0 | 153/92/55 |
| selene | 400 | 114 | 28,5 % | 17,5 | 18,1 | 149/82/55 |
| **global** | 2400 | 692 | **28,8 %** | | | |

Jefes (combates · % derrotas · PV perdidos de media): crabking 1058 · 28,1 % · 40,1; drowncaptain 1041 · 15,2 % · 26,7; mycelking 717 · 21,5 % · 33,9; queen 485 · 24,9 % · 33,7; rootmother 742 · 30,1 % · 39,0; waxcolossus 485 · 32,4 % · 39,8.

Élites con más derrotas: chainwarden 20,1 %; spectralbosun 18,8 %; royalbeetle 17,6 %; royalguard 17,5 %; mantis 13,1 %; treant 13,5 %. Mínimo: hivemind 5,7 %, hornet 7,3 %.

Normales más duros (PV perdidos, mín. 10 combates): ghostpirate+jelly 24,4; thornbeast+sprout+sprout 16,8; wasp+wasp 15,6.

Arquetipos (mazo final, % victorias): claudia|osty 53,0 % (338 p.); claudia|mixto 3,6 %; aurora|calor 39,2 %; aurora|mixto 5,7 %; selene|marea 40,6 %; selene|mixto 4,2 %; irene|mixto 6,9 %; irene|descarga 34,2 %; zafiro|mixto 2,2 %; zafiro|coraza 28,6 %; lia|mixto 10,2 %; lia|veneno 35,8 %.

### Con VDM_ARCH=1
| musa | % victoria |
|---|---|
| zafiro | 22,8 % |
| lia | 26,8 % |
| claudia | 45,2 % |
| aurora | 31,0 % |
| irene | 32,8 % |
| selene | 30,0 % |
| **global** | **31,4 %** (754/2400) |

Jefes (% derrotas): crabking 22,1 %; drowncaptain 17,7 %; mycelking 17,5 %; queen 23,7 %; rootmother 29,4 %; waxcolossus 31,3 %.

Diferencia arquitectura frente a normal: global +2,6 puntos; zafiro +2,8 y aurora +3,5 y irene +7,8. Claudia no cambia.

Resumen JSON de cada variante: /tmp/tmp.vKK3CcYZBF/godot/app_userdata/Verso de Musas/balance.json (normal) y /tmp/tmp.55MEJAlIJa/... (arch). Son directorios temporales; copia si hace falta conservarlos.

## 3. Export .pck Linux (export a /tmp de scratch, fuera del repo)
- Archivo: /tmp/claude-1000/s/114535013320/scratchpad/medidor/VersoDeMusas.pck. Total: **109,4 MB** (109.415.400 bytes), 1429 entradas. Export rc=0.
- Desglose por origen (calculado del directorio del pck; ctex/ogg/fontdata de .godot/imported asignados al asset por nombre de archivo):
  - Música (.ogg): 35,41 MB (30 entradas)
  - Sprites: 34,39 MB (36)
  - Cartas: 14,78 MB (244)
  - Fondos (bg): 5,78 MB (37)
  - Lore: 4,81 MB (50)
  - Enemigos: 4,01 MB (46)
  - Final (end): 3,28 MB (22)
  - Iconos: 2,28 MB (158)
  - UI: 1,55 MB (18)
  - Fuentes (fontdata): 1,52 MB (5)
  - Texturas sin asset directo: 0,33 MB (16)
  - Scripts 0,49 MB; translations 0,25 MB; data 0,20 MB; resto de .godot (cfg, scn) < 0,1 MB.
- Nota: el .godot importado ocupa 108,2 MB del total. Las medidas son aproximadas.

## 4. Contenido (desde data/)
- Cartas: 244 (cards.json 165 + cards_extra.json 79). Por musa (base+extra): zafiro 36, lia 36, claudia 35, aurora 36, irene 37, selene 37; neutral 23; especiales 4.
  - Rarezas base: common 54, uncommon 54, rare 29, starter 23, special 4, token 1.
  - Rarezas extra: uncommon 34, common 29, rare 16.
  - Por musa (base+extra), common/uncommon/rare: zafiro 13/12/8; lia 12/14/5; claudia 11/13/7; aurora 12/13/7; irene 13/13/7; selene 12/14/7.
- Enemigos: 26 base + 12 extra (38). Por acto, 9/9/8 base.
- Encuentros (base+extra): acto I élites chainwarden, tentacle, sirena, spectralbosun; jefes crabking, drowncaptain. Acto II élites treant, stag, mantis, rootwarden+sprouts; jefes rootmother, mycelking. Acto III élites royalguard, hivemind, hornet, royalbeetle; jefes queen, waxcolossus.
- Eventos: 7 base + 20 extra (27).
- Reliquias: 28 base (común 17, inicio 6, jefe 5) + 26 extra (poco común 13, jefe 6, común 4, rara 3). Pociones: 8 + 8.

Generadores (leído el código):
- cards.json, characters.json, enemies.json, relics.json, events.json, lore.json, music.json, states.json: tools/export_data.mjs. Necesita VDM_WEB o /mnt/Datos/IngenieriaInversa/VersoDeMusas, ruta que NO existe en esta máquina. No se puede regenerar desde aquí.
- cards_extra.json: tools/make_cards_w1.py.
- enemies_extra, events_extra, relics_extra, states_extra, balance_w2: tools/make_content_w2.py.
- progress.json: no hay generador en tools/ que lo escriba. Sin determinar.

## 5. Procedencia (hechos, sin conclusión de copia)
- data/cards.json campo img: strike_ironclad, defend_ironclad, bash, strike_silent, defend_silent, neutralize, survivor, strike_necrobinder, defend_necrobinder. Mismos nombres en assets/cards/ (p. ej. bash.webp, neutralize.webp).
- data/enemies.json campo acts: ids underdocks, overgrowth, hive. Assets assets/bg/{underdocks,overgrowth,hive}.webp y assets/music/{underdocks,overgrowth,hive,glory}_*.ogg. data/music.json usa glory_combat y glory_explore.
- relics.json: id sello_osty. Mecánica «Osty» en HANDOFF_FASE01.md y ROADMAP.md.
- Nombres Ironclad, Silent, Necrobinder, Osty, Underdocks, Overgrowth, Hive, Glory coinciden con Slay the Spire 1/2. No se ha verificado el contenido.
- Origen del arte (HANDOFF_ARTE.md): generado con Krea2 en ComfyUI local (gen/comfy.py, tools/gen_art_w3.py), recorte BiRefNet.
- Origen de la música: ninguna nota en los .md ni en tools/. Sin prueba.
