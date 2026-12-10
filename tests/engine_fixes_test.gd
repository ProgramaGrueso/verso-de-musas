extends SceneTree
## Regresiones de la pasada de bugs del motor (oleada 4). Uso: godot --headless --path . --script tests/engine_fixes_test.gd

var fails := 0
var checks := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLA: ", msg)


func _init() -> void:
	DB.load_all()
	_ancla()
	_naufragio()
	_pool_vacio_reward()
	print("RESULTADO: %d comprobaciones, %d fallan" % [checks, fails])
	quit(1 if fails else 0)


## «Empiezas cada combate con 10 de Bloqueo»: start_turn lo borraba antes del primer turno.
func _ancla() -> void:
	var G := Eng.new_run("zafiro", {"seed": 5})
	G.relics.append("ancla")
	var C := Eng.start_combat(G, ["dockrat"])
	ok(C.pl.block == 10, "ancla: 10 de Bloqueo en el primer turno (hay %d)" % C.pl.block)
	# el Bloqueo sigue caducando de turno en turno
	Eng.end_player_turn(C)
	Eng.enemy_phase_instant(C)
	ok(C.pl.block == 0 or C.turn == 2, "ancla: el Bloqueo caduca al turno siguiente (hay %d)" % C.pl.block)
	# con la Égida de Clío se suman
	var G2 := Eng.new_run("zafiro", {"seed": 5})
	G2.relics.append("ancla")
	G2["favor"] = {"id": "egida", "act": G2.act}
	var C2 := Eng.start_combat(G2, ["dockrat"])
	ok(C2.pl.block == 18, "ancla + Égida suman 18 (hay %d)" % C2.pl.block)


## Ninguna opción de evento deja los PV en 0 o menos (la pantalla los subía a 1 a escondidas).
func _naufragio() -> void:
	var bitten := 0
	for s in 60:
		for hp in [1, 3, 6]:
			var G := Eng.new_run("zafiro", {"seed": 900 + s})
			G.hp = hp
			var opts: Array = EventsLogic.options(G, "naufragio")
			if not opts[0].ok:
				continue
			var before: int = G.hp
			await opts[0].run.call(null)
			if G.hp < before:
				bitten += 1
			ok(G.hp >= 1, "naufragio con %d PV deja %d" % [hp, G.hp])
	ok(bitten > 0, "naufragio: la prueba llegó a probar el mordisco")


## reward_cards no se rompe aunque queden menos cartas desbloqueadas que las pedidas.
func _pool_vacio_reward() -> void:
	var G := Eng.new_run("zafiro", {"seed": 7})
	var pl: Array = DB.pool["zafiro"]
	G["locked"] = pl.slice(2)
	var out := Eng.reward_cards(G, 3, 0.0, 0.0)
	ok(out.size() == 3, "reward_cards con 2 cartas libres devuelve 3 ofertas (%d)" % out.size())
