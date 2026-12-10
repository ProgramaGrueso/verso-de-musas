extends SceneTree
## Rejuego · variantes de élite: sorteo, visibilidad en el primer turno, efecto y que no se filtren a otras peleas.
## Uso: godot --headless --path . --script tests/elite_variants_test.gd

var checks := 0
var fails := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLA: ", msg)


func _run(act: int, seed_v: int = 7) -> Dictionary:
	var G := Eng.new_run("zafiro", {"seed": seed_v})
	G.act = act
	return G


func _with(G, enc: Array, trait_id: String) -> Dictionary:
	G["eliteTrait"] = {"enc": "+".join(enc), "id": trait_id}
	return Eng.start_combat(G, enc, {"tier": "elite"})


func _init() -> void:
	DB.load_all()
	var T: Dictionary = DB.bal.elite_traits
	for act in [1, 2, 3]:
		# sorteo: salen todas las variantes del acto y también el élite normal
		var seen := {}
		for s in 400:
			var G := _run(act, s + 1)
			var enc := RunGen.encounter_game(G, "elite")
			var t: String = G.eliteTrait.id
			seen[t] = true
			ok(t == "" or (int(T[t].act) == act and not T[t].get("not", []).any(func(x): return x in enc)), "acto %d: variante ajena %s" % [act, t])
			var H := _run(act, s + 1)
			ok(RunGen.encounter_game(H, "elite") == enc and H.eliteTrait == G.eliteTrait, "determinismo con semilla")
		ok(seen.size() >= 3, "acto %d: al menos 2 variantes más la normal (%s)" % [act, seen.keys()])
		# cada variante con cada élite: se ve antes de actuar y el combate avanza
		for t in T.keys().filter(func(k): return int(T[k].act) == act):
			for enc in DB.encounters[act].elite:
				if T[t].get("not", []).any(func(x): return x in enc):
					continue
				var tag := "%s/%s" % [t, "+".join(enc)]
				var C0 := _with(_run(act), enc, "")
				var C := _with(_run(act), enc, t)
				var e: Dictionary = C.enemies[0]
				ok(e.maxHp < C0.enemies[0].maxHp and e.hp == e.maxHp, tag + ": PV")
				ok(C.enemies.size() == enc.size() + T[t].get("with", []).size() and C.enemies.size() <= 5, tag + ": acompañantes")
				ok(T[t].has("status") or T[t].has("with"), tag + ": visible")
				for k in T[t].get("status", {}).keys():
					ok(DB.st.has(k) and Eng.get_s(e, k) == T[t].status[k] and not Eng.st_desc(k, 3).contains("{"), tag + ": estado " + k)
				for x in C.enemies:
					ok(x.intent != null, tag + ": intención anunciada")
				C.G.maxHp = 9999
				C.G.hp = 9999
				for _i in 8:
					Eng.end_player_turn(C)
					Eng.enemy_phase_instant(C)
				ok(C.over == "" and C.turn == 9, tag + ": 8 turnos sin errores")
	_effects()
	_scope()
	print("\nRESULTADO elite_variants_test: %d comprobaciones, %d fallan" % [checks, fails])
	quit(1 if fails else 0)


func _effects() -> void:
	var C := _with(_run(2), ["stag"], "rebrote")
	var e: Dictionary = C.enemies[0]
	e.hp -= 20
	var hp: int = e.hp
	Eng.run_enemy_turn(C, e)
	ok(e.hp == hp + DB.bal.elite_traits.rebrote.status.rebrote, "rebrote: cura")
	e.hp = e.maxHp - 2
	Eng.run_enemy_turn(C, e)
	ok(e.hp == e.maxHp, "rebrote: no pasa del máximo")
	C = _with(_run(3), ["hornet"], "encerado")
	e = C.enemies[0]
	e.intent = {"name": "x"}
	Eng.run_enemy_turn(C, e)
	Eng.run_enemy_turn(C, e)
	ok(e.block == 7, "encerado: 7 de Bloqueo que no se acumula")
	C = _with(_run(3), ["hornet"], "impaciente")
	e = C.enemies[0]
	var s0: int = Eng.get_s(e, "strength")
	for i in 3:
		ok(Eng.get_s(e, "strength") == s0 and Eng.get_s(e, "impaciencia") == 3 - i, "impaciencia: cuenta atrás")
		e.intent = {"name": "x"}
		Eng.run_enemy_turn(C, e)
	ok(Eng.get_s(e, "strength") == s0 + 3 and Eng.get_s(e, "impaciencia") == 3, "impaciencia: Fuerza y reinicio")


## La variante es solo de la pelea sorteada: ni normales, ni jefes, ni élites de evento, ni datos base.
func _scope() -> void:
	var G := _run(1)
	G["eliteTrait"] = {"enc": "tentacle", "id": "erizado"}
	ok(not Eng.start_combat(G, ["sirena"], {"tier": "elite"}).has("eliteTrait"), "otro élite no la hereda")
	ok(not Eng.start_combat(G, ["tentacle"], {"tier": "normal"}).has("eliteTrait"), "solo con tier élite")
	ok(not Eng.start_combat(_run(1), ["tentacle"], {"tier": "elite"}).has("eliteTrait"), "partida antigua sin la clave")
	G["eliteTrait"] = {"enc": "tentacle", "id": "ya_no_existe"}
	ok(not Eng.start_combat(G, ["tentacle"], {"tier": "elite"}).has("eliteTrait"), "variante desconocida se ignora")
