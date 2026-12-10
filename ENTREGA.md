# ENTREGA · Verso de Musas · oleada 4 (2026-12-10)

Rama `mejoras-w4`, subida a GitHub y fusionada en `ccr-a7209c0c-soukyo`. Punto de partida: `3177c2e`.

**Versiones medidas:** la suite de pruebas es de `e183508`; el balance y los guardados son de `be72bc5`; el tamaño del
`.pck` es de `da42290` (merge de `w4-peso3`, `3467926`); ui_layout, run_traces y muse_mem son de `4d5c1fc` (merge de
`w4-uilayout`, `1a1ee6d`). Después solo cambian `tools/build_linux.sh`, `export_presets.cfg`, `tests/ui_layout_test.gd` y
la documentación.

**Para jugar:** `./jugar.sh`, o el juego ya construido en `export/linux/VersoDeMusas.x86_64`.
**Para volver atrás:** `git switch --detach 3177c2e` (la versión anterior a esta oleada, ya fusionada en `ccr-a7209c0c-soukyo`).

## Qué hay de nuevo

- **30 cartas con ilustración propia, en español e inglés.**
  - Zafiro: Hoja Sedienta, Derribo de Muralla, Rugido Escarlata, Ira del Coloso.
  - Lía: Siembra de Cuchillas, Fundir Armas, Encadenar Filos, Sala de Armas.
  - Claudia: Último Suspiro, Ofrenda de Papel, Banquete Sombrío, Cripta Viviente.
  - Aurora: Reflejo Fugaz, Cúpula Solar, Prisma Quebrado, Veredicto del Sol.
  - Irene: Mordaza de Latón, Ajuste de Banco, Detonación Mecánica, Mecanismo de Cadena.
  - Selene: Relevo de Mareas, Sima Cavada, Perla Reventada, Torrente Final.
  - Neutrales: Golpe Encadenado, Zarzal, Paso de Esgrima, Hierro al Rojo, Savia Lenta, Cosecha de Guerra.
- **6 retos** que se eligen al empezar: Verso Breve, Tres Voces, Lengua Común, Tinta Fugaz, Contrapunto y Mecenazgo.
- **6 eventos raros** con consecuencias más adelante (una deuda, una semilla que crece, un jefe reforzado…).
- **Dos variantes de élite por acto** y 2 logros.
- **Inspección con teclado:** la tecla I recorre estados e intenciones en combate.

## Errores corregidos

- Ancla Oxidada daba 0 de Bloqueo.
- El evento del naufragio podía dejarte con 0 PV o menos.
- Las recompensas fallaban si no quedaban cartas libres.
- Un guardado dañado ya no rompe la carga: se valida y se recurre a la copia `.bak`.
- La pausa no congelaba el turno enemigo, y salir desde ella podía seguir actuando sobre una pantalla ya cerrada.
- Doble clic en tienda, recompensas, hoguera, eventos y Favor.
- Terminar el turno o usar una poción con una carta arrastrada.
- Textos e iconos que se pisaban con muchos estados, muchas reliquias, cinco enemigos o letra al 130 %.
- Tres eventos antiguos mostraban un emoji gigante en vez de una ilustración.

## Criterios

| Criterio | Antes | Ahora | ¿Cumplido? |
|---|---|---|---|
| Pruebas automáticas | 0 fallos | 0 fallos, con más pruebas | Sí |
| Cartas nuevas | – | 30 | Sí |
| Diferencia entre la musa más fuerte y la más débil (meta: 15 puntos o menos) | 26,0 | 14,8 | Sí, por poco |
| Tamaño del `.pck` (meta: 90 MB) | 109,4 MB | 89,7 MB (−18 %) | Sí |
| Guardados y ajustes anteriores | – | Cargan sin pérdidas (medido en `be72bc5`) | Sí |

El `.pck` mide 89.700.528 bytes (89,7 MB) en el commit `da42290`, construido con `tools/build_linux.sh`. Cómo se logró:
cartas a 400 px de lado mayor, iconos a 176 px, fondos y mapas a calidad 0,6, y se excluyen de la exportación 6 botones
sin uso (`assets/ui/*_button.png`, sin referencias en el código). El resto (sprites, retratos, finales, lore e interfaz de las musas)
mantiene la calidad general, sin recorte. Los originales de `assets/` no se modifican: los ajustes solo se aplican al
construir con `tools/build_linux.sh`, y exportar desde el editor sin el guion da un `.pck` mayor.

### Dificultad

Victorias del bot en Pesadilla 0, semillas 501-503, 1.200 partidas por musa. «Ahora» está medido en `be72bc5`; lo
posterior no toca reglas ni balance.

| | Zafiro | Lía | Claudia | Aurora | Irene | Selene | Global |
|---|---|---|---|---|---|---|---|
| Antes | 19,8 % | 24,4 % | 45,8 % | 24,9 % | 25,0 % | 27,4 % | 27,9 % |
| Ahora | 21,1 % | 23,6 % | 35,8 % | 28,3 % | 21,8 % | 25,8 % | 26,1 % |

La línea base de `LINEA_BASE.md` (`3177c2e`, semilla 1: 28,8 %) no es comparable con esta tabla, que usa las semillas
501-503.

Pesadilla 5: 9,0 % (solo semilla 501). Pesadilla 10: 1,25 % (solo semilla 501). Es un bot: sirve para comparar musas, no para saber cuánto
ganará una persona.

Retos (semilla 501, 100 partidas por musa y reto): Lengua Común 42,0 %, Verso Breve 27,2 %, Tinta Fugaz 26,3 %, Contrapunto 18,3 %,
Mecenazgo 18,2 %, Tres Voces 15,2 %.

## Pruebas ejecutadas

Suite medida en copia limpia de `e183508`, importada dos veces sin errores. Cada prueba con su perfil temporal:

    XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script res://tests/run_traces.gd
    XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/soak_test.tscn -- 50

Salida real (extracto):

    run_traces            RESULTADO: 350 ok, 0 fallan de 350
    cards_w4_test         RESULTADO: 9424 comprobaciones, 0 fallan
    card_text_test ES/EN  RESULTADO: 19780 ok, 0 fallan
    events_test ES/EN     174271 comprobaciones, 0 fallan
    rejuego_events_test   49239 comprobaciones, 0 fallan
    challenges_test       158 comprobaciones, 0 fallan (12 combates cortados por turnos)
    elite_variants_test   2554 comprobaciones, 0 fallan
    engine_fixes_test     185 comprobaciones, 0 fallan
    content_loc_test      4826 comprobaciones, 0 fallan
    ui_layout ES 100/130  2066 ok, 0 fallan / 2046 ok, 0 fallan (lanzado con el guion ui.sh de la revisión; el guion suite.sh falló
                          por espacios en el nombre del log: rc=1 en suite_out.txt, así que estas cifras son de ui_out.txt)
    ui_layout EN 100/130  2055 ok, 0 fallan / 2035 ok, 0 fallan
    combat_stress ES/EN   1352 ok, 0 fallan / 1400 ok, 0 fallan
    shop_relics 100/130   44 ok, 0 fallan / 44 ok, 0 fallan
    muse_mem_test         RESULTADO: 13 ok, 0 fallan
    save_test             SAVE_TEST OK
    soak 50               6 ok, 0 fallan · memoria final 116,3 MB
    soak 200              6 ok, 0 fallan · memoria final 129,8 MB
    export (e183508)      rc=0 · 96280224 bytes · arranca con 0 SCRIPT ERROR

`gamepad_test` da OK, pero sin ventana escribe 3 SCRIPT ERROR porque no puede guardar su captura; con ventana no salen.

### Integración (`4d5c1fc`)

Medido en el repo principal después de `git merge --no-ff w4-peso3` (`da42290`), de `tools/build_linux.sh` y de
`git merge --no-ff w4-uilayout` (`4d5c1fc`):

- Export: `export/linux/VersoDeMusas.pck` = 89.700.528 bytes; el guion sale con rc=0.
- Humo: `VersoDeMusas.x86_64 --headless --quit-after 600` con `XDG_DATA_HOME` temporal: rc=0, 0 `SCRIPT ERROR`. Un aviso al
  cerrar: `ERROR: 2 resources still in use at exit`.
- run_traces: 350 ok, 0 fallan de 350. muse_mem_test: 13 ok, 0 fallan. muse_async_test: 163 ok, 0 fallan.
- ui_layout, con los mismos argumentos que en `e183508` y cada uno con su perfil temporal: ES 100 %: 2251 ok, 0 fallan;
  ES 130 %: 2231 ok, 0 fallan; EN 100 %: 2244 ok, 0 fallan; EN 130 %: 2224 ok, 0 fallan.
- Estos totales no son comparables con los de `e183508` (2066, 2046, 2055, 2035) ni con los de la versión anterior de la
  prueba (2062, 2042, 2055, 2035), porque ahora se miden todas las cartas de la mano. No afecta a quien juega; solo cambia
  lo que mide la prueba.
- Causa, comprobada: la mano entra con tweens de 0,2 s y un retraso de 0,06 s por carta. La prueba medía 12 fotogramas
  después del montaje; si la última carta seguía transparente o a escala menor de 0,95, se omitía, y el total dependía de
  la velocidad de la máquina. La corrección (`1a1ee6d`, solo `tests/ui_layout_test.gd`) termina los tweens antes de medir
  y pone la rotación de las cartas a 0 para medirlas en ejes. Sin eso, la caja alineada de una carta girada daba 11
  falsos fallos de 2 a 5 px.
- Comprobado: con una copia en la que se fuerza un texto desbordado en una carta de la mano, la prueba marca 1 fallo
  (rc=1). Así que el cambio no oculta desbordes reales en las cartas.
- run_traces: 350 ok, 0 fallan de 350. muse_mem_test: 13 ok, 0 fallan (ver la nota de carga en «Dudas»).
- Logs: `/tmp/claude-1000/s/114535013320/scratchpad/integracion_uilayout/` y `integracion_peso/`.

## Auditoría independiente

Hecha por Sonnet sobre un clon limpio de `3e27fe7`. Logs en `/tmp/claude-1000/s/114535013320/scratchpad/auditoria/`.
Las cifras se contrastaron con esos logs.

- Fusiones: las 19 comprobadas. 18 con `remerge-diff` vacío (sin resolución manual ni pérdidas). La de tres padres
  (`b70a8a8`) se rehízo en un clon limpio con `git merge --no-ff` sobre sus padres 2 y 3, y el árbol resultante es
  idéntico al del commit (`a73b22a4552faa06f971220f3d08f1456ac574eb`).
- Generadores: las salidas de `gen/` son idénticas en el clon y en el repo, salvo los `.import`, que no están en git.
- Suite completa: 0 fallos salvo `muse_mem_test`, que falló 1 vez (12 ok, 1 fallan) con 4 pruebas en paralelo: «salir del
  combate no se bloquea», 167,6 ms, límite de tiempo. Repetida 2 de 2 sola: 13 ok, 0 fallan. `gamepad_test` sigue con
  3 SCRIPT ERROR sin ventana, como se esperaba.
- `combat_stress` EN: 1400 ok, 0 fallan.
- Tamaño del `.pck`: 89.700.528 bytes.
- Al cerrar el ejecutable sale también el aviso «4 ObjectDB instances were leaked at exit» (humo).
- ui_layout en el clon (`3e27fe7`, antes de `1a1ee6d`): EN 100 % dio 2059 en la suite y 2055 en la repetición; ES 100 %
  dio 2062. Es la misma variación que corrige `1a1ee6d`.

## Decisiones tuyas

1. **Logros con reto activo.** «Minimalista» y «Bolsillos Llenos» cuentan también con un reto. ¿Lo dejamos así?
2. **Tres Voces con Lía** solo se gana el 2 % de las veces. ¿Reto extremo o lo suavizamos?
3. **Claudia** sigue siendo la más fuerte. ¿La bajamos más?
4. **Si piensas vender el juego.** Hay nombres que coinciden con Slay the Spire: ids como `strike_ironclad`,
   `strike_silent`, `defend_necrobinder`, `bash`, `neutralize` y `survivor`; los actos underdocks, overgrowth y hive; la
   música `glory_*`, y Osty. No hay prueba de que se copiara nada y no se ha renombrado nada, pero el origen de la música
   no está documentado.

## Dudas y límites conocidos

Los datos marcados «medido por los agentes» vienen de pruebas de la oleada y no se han repetido en la suite final.

- **muse_mem_test es sensible a la carga del equipo.** Falló 1 de 3 veces en la auditoría, con 4 pruebas en paralelo. Conviene
  ejecutarla sola.
- **Pantalla 1440p:** la carta ampliada se estira 1,15x. Subir a 448 px costaría unos 1,3 MB (unos 91,0 MB, estimado, no
  medido). No se ha hecho.
- **Nadie ha jugado una partida completa a mano.** El mando solo se ha probado de forma simulada y no hay medida nueva de
  fluidez (ms por fotograma).
- **Memoria de vídeo** (medido por los agentes durante la oleada): unos 177 MB más que antes en la prueba de las 6 musas, estable. Evita un tirón de unos 600 ms al
  cargar animaciones. No está explicado del todo.
- **Arte:** los eventos nuevos y los tres del emoji reutilizan ilustraciones. Solo hay LoRA de Lía, así que las caras de
  las otras musas se parecen pero no son idénticas. Las más flojas: Relevo de Mareas, Sima Cavada y Golpe Encadenado.
- **Retos:** Tinta Fugaz puede dejar a Claudia casi sin cartas y Verso Breve puede dejarte sin ataques. Ganar con reto
  sube Pesadilla, y el historial no muestra qué reto llevabas.
- **Cartas:** Cosecha de Guerra se parece a Onda de Choque y quizá es floja para ser rara. Perla Reventada no explica un
  detalle con los orbes. Lía puede llegar a 160 de daño con 5 cartas (ya pasaba; medido por los agentes). Forzando el mazo de luz,
  Aurora ronda el 50 % (medido por los agentes).
- **Pantalla (ya pasaba):** con muchas reliquias, los avisos «¡se activa!» tapan las primeras cartas al empezar el
  combate. La línea de ayuda al inspeccionar queda encima de las cartas.
- **Menores:** con 1-6 PV, «Saquear» sigue diciendo que pierdes 6. Un reto diario reanudado al día siguiente cuenta como
  hecho a tiempo.
- **Calidades del `.pck`** (medido por los agentes durante la oleada): calidad 0,5 → 89,2 MB; 0,4 → 87,2; 0,2 → 84,3.
  Ya no se usan para la entrega.
- El texto basura que se había anotado con Irene no se ha podido reproducir.
- El `ROADMAP.md` decía no añadir más cartas; se han añadido porque lo pediste.

## Cómo se hizo

Más de 8 subagentes (arte, peso, cartas, textos, motor, rejugabilidad, pantallas, combate, balance, traducción) con
revisores aparte, de otro modelo. Las revisiones devolvieron trabajo varias veces. Lo más serio fue un consumo de unos
900 MB (medido por los agentes durante la oleada) introducido en esta misma oleada por la precarga de animaciones: corregido y con prueba propia (`muse_mem_test`).

El orquestador hizo directamente las fusiones, las pruebas finales, `tools/build_linux.sh` (`e7282d0`) y la primera
versión de `ENTREGA.md` y `HANDOFF.md`. Esa parte la revisó después Haiku, un modelo distinto; sus correcciones son las
que aparecen en esta versión. Las fusiones y las pruebas del orquestador las auditó después Sonnet, sobre un clon limpio de
`3e27fe7`. El guion de build y los documentos los revisó Haiku.
