extends Node
## Soak test de 50 partidas seguidas (Fase 5): ejecuta 50 partidas completas rotando las 6 musas,
## ejercita guardado/carga, motor de combate/mapa/eventos y ciclos reales de todas las pantallas de UI,
## y verifica 0 crashes y ausencia de fugas acumuladas en ObjectDB y memoria estática.
##
## Uso: godot --headless --path . res://tests/soak_test.tscn -- [n_partidas=50]

## Límite absoluto de memoria estática (MB) en la partida 10 y al final: el delta solo no vio que be72bc5 retenía
## 955 MB desde la primera partida. 3177c2e midió 92,6 MB en la partida 10 y 103,5 / 111,1 MB al final con
## 50 / 200 partidas; el límite es eso +15 % (el contenido nuevo de la oleada 4 suma ~10 %).
const MEM_ABS_MAX_MB := 110.0
## El final depende del nº de partidas porque el contenido de la oleada 4 crece despacio con ellas: 3177c2e da
## 103,5 MB (50 partidas) y 111-114 MB (200); con +15 % y el contenido nuevo, 128 MB hasta 50 y 140 MB con 200.
static func mem_end_max(n_runs: int) -> float:
	return 128.0 if n_runs <= 50 else 140.0

var _ok := 0
var _fail := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_ok += 1
		print("ok   %s" % msg)
	else:
		_fail += 1
		print("FALLA %s" % msg)


func _wait(frames: int = 2) -> void:
	for _i in frames:
		await get_tree().process_frame


func _sim_combat(G: Dictionary, ids: Array, tier: String) -> String:
	var C := Eng.start_combat(G, ids, {"tier": tier})
	var guard := 0
	while C.over == "" and guard < 60:
		guard += 1
		# juega todas las cartas jugables del turno
		var played := true
		var sub := 0
		while played and C.over == "" and sub < 25:
			played = false
			sub += 1
			for c in C.hand.duplicate():
				if not Eng.can_play(C, c).ok:
					continue
				var target = null
				for e in C.enemies:
					if e.hp > 0:
						target = e
						break
				if Eng.play_card(C, c.uid, target):
					played = true
					if C.prompt != null:
						var picks := []
						for k in mini(C.prompt.n, C.hand.size()):
							picks.append(C.hand[k].uid)
						Eng.resolve_prompt(C, picks, C.prompt)
					break
		if C.over == "":
			Eng.end_player_turn(C)
			if C.over == "":
				Eng.enemy_phase_instant(C)
	return C.over


func _sim_full_run(ch: String, nm: int, seed_val: int) -> Dictionary:
	var G := Eng.new_run(ch, {"seed": seed_val, "nm": nm})
	G.map = RunGen.gen_map_game(G)
	var combats := 0
	var rooms := 0
	while G.hp > 0 and G.act <= 3 and rooms < 60:
		rooms += 1
		var av: Array = RunGen.next_nodes(G)
		if av.is_empty():
			break
		var node: Dictionary = av[(seed_val + rooms) % av.size()]
		G.pos = node
		G.floor += 1
		match node.type:
			"combat", "elite", "boss":
				var tier: String = ("easy" if G.floor <= 3 else "hard") if node.type == "combat" else node.type
				var ids: Array = RunGen.encounter_game(G, tier)
				var res := _sim_combat(G, ids, "normal" if node.type == "combat" else node.type)
				combats += 1
				if res != "win" or G.hp <= 0:
					break
				G.gold += 20 if tier == "combat" else (35 if tier == "elite" else 80)
				if tier == "boss":
					if G.act >= 3:
						break
					G.act += 1
					G.hp = mini(G.maxHp, G.hp + int(round((G.maxHp - G.hp) * 0.75)))
					G.pos = null
					G.map = RunGen.gen_map_game(G)
			"rest":
				G.hp = mini(G.maxHp, G.hp + int(round(G.maxHp * 0.3)))
			"shop":
				if G.gold >= 60 and not G.deck.is_empty():
					G.gold -= 60
			"treasure":
				G.gold += 30
			"event":
				G.gold += 10
	return {"G": G, "combats": combats, "rooms": rooms}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var n_runs: int = int(args[0]) if args.size() > 0 else 50
	CombatScreen.test_mode = true
	Meta.settings.fast = true
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0

	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _wait(4)

	var chars: Array = DB.playable()
	var t0 := Time.get_ticks_msec()
	var total_combats := 0
	var total_rooms := 0
	var wins := 0
	var save_ok := 0
	var obj_10 := 0
	var mem_10 := 0.0

	for i in n_runs:
		var ch: String = chars[i % chars.size()]
		var nm: int = i % 6
		var seed_val := 5000 + i * 37
		var r := _sim_full_run(ch, nm, seed_val)
		var G: Dictionary = r.G
		total_combats += int(r.combats)
		total_rooms += int(r.rooms)
		if G.hp > 0 and G.act >= 3:
			wins += 1

		# Guardado y recarga atómica en cada partida
		Meta.run = G
		Meta.save_run(G)
		var loaded = Meta.load_run()
		if loaded is Dictionary and loaded.get("char", "") == ch and int(loaded.get("seed", -1)) == seed_val:
			save_ok += 1

		# Cada 5 partidas (y en las 6 primeras para cubrir las 6 musas), cicla pantallas reales de UI
		if i < 6 or (i % 5 == 0) or i == n_runs - 1:
			var ui_G := Eng.new_run(ch, {"seed": seed_val + 1, "nm": nm})
			ui_G.map = RunGen.gen_map_game(ui_G)
			Meta.run = ui_G
			Nav.map()
			await _wait(2)
			Nav.combat(["crab"], "normal")
			await _wait(3)
			if Main.I.screen is CombatScreen:
				var cs := Main.I.screen as CombatScreen
				if not cs.C.is_empty() and not cs.C.hand.is_empty():
					var target = cs.C.enemies[0] if not cs.C.enemies.is_empty() else null
					Eng.play_card(cs.C, cs.C.hand[0].uid, target)
					cs._render_all()
					await _wait(2)
			Nav.shop()
			await _wait(2)
			Nav.rest()
			await _wait(2)
			Nav.title()
			await _wait(3)

		if i == 9:
			await _wait(4)
			obj_10 = int(Performance.get_monitor(Performance.OBJECT_COUNT))
			mem_10 = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0

	await _wait(6)
	var obj_end := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var mem_end := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var dt_s := (Time.get_ticks_msec() - t0) / 1000.0
	var obj_delta := obj_end - obj_10 if obj_10 > 0 else 0
	var mem_delta := mem_end - mem_10 if mem_10 > 0.0 else 0.0

	print("SOAK %d partidas en %.1fs · %d salas · %d combates · %d victorias" % [n_runs, dt_s, total_rooms, total_combats, wins])
	print("MEMORIA: partida 10 -> %d objs (%.1f MB) · final -> %d objs (%.1f MB) · delta %+d objs (%+.1f MB)" % [
		obj_10, mem_10, obj_end, mem_end, obj_delta, mem_delta])

	_check(total_combats >= n_runs, "soak: se jugaron >= %d combates (%d)" % [n_runs, total_combats])
	_check(save_ok == n_runs, "soak: guardado/carga integro en %d/%d partidas" % [save_ok, n_runs])
	_check(obj_10 == 0 or obj_delta < 800, "soak: sin fuga acumulada de objetos (delta=%+d)" % obj_delta)
	_check(mem_10 == 0.0 or mem_10 < MEM_ABS_MAX_MB, "soak: memoria estatica absoluta en la partida 10 < %.0f MB (%.1f)" % [MEM_ABS_MAX_MB, mem_10])
	_check(mem_end < mem_end_max(n_runs), "soak: memoria estatica absoluta al final < %.0f MB (%.1f)" % [mem_end_max(n_runs), mem_end])
	_check(mem_10 == 0.0 or mem_delta < 40.0, "soak: sin fuga acumulada de memoria estatica (delta=%+.1f MB)" % mem_delta)

	Meta.clear_save()
	print("RESULTADO: %d ok, %d fallan" % [_ok, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
