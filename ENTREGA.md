# ENTREGA · Verso de Musas · oleada 4 (2026-12-10)

Rama local `mejoras-w4`, sin push. Punto de partida: `3177c2e`. Todo lo medido aquí es de `e183508`, salvo donde se
indica; después solo cambian `tools/build_linux.sh` y la documentación.

**Para jugar:** `./jugar.sh`, o el juego ya construido en `export/linux/VersoDeMusas.x86_64`.
**Para volver atrás:** `git switch ccr-a7209c0c-soukyo` (la rama original no se ha tocado).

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
| Tamaño del `.pck` (meta: 90 MB) | 109,4 MB | 96,3 MB (−12 %) | **No** |
| Guardados y ajustes anteriores | – | Cargan sin pérdidas (medido en `be72bc5`) | Sí |

Bajar de 90 MB exige comprimir más las hojas de animación, y eso emborrona las caras. Calidad 0,5 → 89,2 MB;
0,4 → 87,2; 0,2 → 84,3. Se ha preferido la calidad.

### Dificultad

Victorias del bot en Pesadilla 0, semillas 501-503, 1.200 partidas por musa. «Ahora» está medido en `be72bc5`; lo
posterior no toca reglas ni balance.

| | Zafiro | Lía | Claudia | Aurora | Irene | Selene | Global |
|---|---|---|---|---|---|---|---|
| Antes | 19,8 % | 24,4 % | 45,8 % | 24,9 % | 25,0 % | 27,4 % | 27,9 % |
| Ahora | 21,1 % | 23,6 % | 35,8 % | 28,3 % | 21,8 % | 25,8 % | 26,1 % |

Pesadilla 5: 9,0 %. Pesadilla 10: 1,25 % (semilla 501). Es un bot: sirve para comparar musas, no para saber cuánto
ganará una persona.

Retos (100 partidas por musa): Lengua Común 42,0 %, Verso Breve 27,2 %, Tinta Fugaz 26,3 %, Contrapunto 18,3 %,
Mecenazgo 18,2 %, Tres Voces 15,2 %.

## Pruebas ejecutadas

Copia limpia de `e183508`, importada dos veces sin errores. Cada prueba con su perfil temporal:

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
    ui_layout ES 100/130  2066 ok, 0 fallan / 2046 ok, 0 fallan
    ui_layout EN 100/130  2055 ok, 0 fallan / 2035 ok, 0 fallan
    combat_stress ES/EN   1352 ok, 0 fallan / 1400 ok, 0 fallan
    shop_relics 100/130   44 ok, 0 fallan / 44 ok, 0 fallan
    muse_mem_test         RESULTADO: 13 ok, 0 fallan
    save_test             SAVE_TEST OK
    soak 50               6 ok, 0 fallan · memoria final 116,3 MB
    soak 200              6 ok, 0 fallan · memoria final 129,8 MB
    export                rc=0 · 96280224 bytes · arranca con 0 SCRIPT ERROR

`gamepad_test` da OK, pero sin ventana escribe 3 SCRIPT ERROR porque no puede guardar su captura; con ventana no salen.

## Decisiones tuyas

1. **Logros con reto activo.** «Minimalista» y «Bolsillos Llenos» cuentan también con un reto. ¿Lo dejamos así?
2. **Tres Voces con Lía** solo se gana el 2 % de las veces. ¿Reto extremo o lo suavizamos?
3. **Claudia** sigue siendo la más fuerte. ¿La bajamos más?
4. **Los 90 MB.** ¿Merece la pena perder nitidez en las animaciones?
5. **Si piensas vender el juego.** Hay nombres que coinciden con Slay the Spire: ids como `strike_ironclad`,
   `strike_silent`, `defend_necrobinder`, `bash`, `neutralize` y `survivor`; los actos underdocks, overgrowth y hive; la
   música `glory_*`, y Osty. No hay prueba de que se copiara nada y no se ha renombrado nada, pero el origen de la música
   no está documentado.

## Dudas y límites conocidos

- **Nadie ha jugado una partida completa a mano.** El mando solo se ha probado de forma simulada y no hay medida nueva de
  fluidez (ms por fotograma).
- **Memoria de vídeo:** unos 177 MB más que antes en la prueba de las 6 musas, estable. Evita un tirón de unos 600 ms al
  cargar animaciones. No está explicado del todo.
- **Arte:** los eventos nuevos y los tres del emoji reutilizan ilustraciones. Solo hay LoRA de Lía, así que las caras de
  las otras musas se parecen pero no son idénticas. Las más flojas: Relevo de Mareas, Sima Cavada y Golpe Encadenado.
- **Retos:** Tinta Fugaz puede dejar a Claudia casi sin cartas y Verso Breve puede dejarte sin ataques. Ganar con reto
  sube Pesadilla, y el historial no muestra qué reto llevabas.
- **Cartas:** Cosecha de Guerra se parece a Onda de Choque y quizá es floja para ser rara. Perla Reventada no explica un
  detalle con los orbes. Lía puede llegar a 160 de daño con 5 cartas (ya pasaba). Forzando el mazo de luz, Aurora ronda el
  50 %.
- **Pantalla (ya pasaba):** con muchas reliquias, los avisos «¡se activa!» tapan las primeras cartas al empezar el
  combate. La línea de ayuda al inspeccionar queda encima de las cartas.
- **Menores:** con 1-6 PV, «Saquear» sigue diciendo que pierdes 6. Un reto diario reanudado al día siguiente cuenta como
  hecho a tiempo.
- El texto basura que se había anotado con Irene no se ha podido reproducir.
- El `ROADMAP.md` decía no añadir más cartas; se han añadido porque lo pediste.

## Cómo se hizo

Más de 8 subagentes (arte, peso, cartas, textos, motor, rejugabilidad, pantallas, combate, balance, traducción) con
revisores aparte, de otro modelo. Las revisiones devolvieron trabajo varias veces. Lo más serio fue un consumo de unos
900 MB introducido en esta misma oleada por la precarga de animaciones: corregido y con prueba propia (`muse_mem_test`).
