extends SceneTree
## Rejuego · los 6 eventos raros con consecuencia posterior: cada opción con PV y oro mínimos, y el cobro de cada pacto.
## Uso: godot --headless --path . --script tests/rejuego_events_test.gd

const IDS := {"faro_sumergido": 1, "prestamista": 1, "semilla_dormida": 2, "cazador_sin_sombra": 2, "ultima_vela": 3, "heredera_dormida": 3}
var checks := 0
var fails := 0


class Ctx extends RefCounted:
	var G
	var cancel := false

	func pick_card(_t: String, filter: Callable, n: int, _up: bool = false) -> Array:
		return [] if cancel else G.deck.filter(filter).slice(0, n)

	func choose_new(_t: String, ids: Array) -> Array:
		return [] if cancel or ids.is_empty() else [Eng.make_card(G, ids[0])]


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLA: ", msg)


func _run(act: int = 1, ch: String = "zafiro") -> Dictionary:
	var G := Eng.new_run(ch, {"seed": 4242})
	G.act = act
	return G


func _choose(G, id: String, i: int) -> void:
	var ctx := Ctx.new()
	ctx.G = G
	await EventsLogic.options(G, id)[i].run.call(ctx)


func _reward(G, tier: String) -> Dictionary:
	return Eng.combat_reward(G, tier)


func _init() -> void:
	DB.load_all()
	for act in [1, 2, 3]:
		ok(IDS.keys().filter(func(k): return IDS[k] == act).size() == 2, "dos eventos en el acto %d" % act)
	for id in IDS:
		var found: Array = DB.events.filter(func(e): return e.id == id)
		ok(found.size() == 1 and found[0].act == IDS[id] and found[0].once, "%s: datos" % id)
		ok(ResourceLoader.exists("res://assets/bg/ev_%s.webp" % found[0].bg), "%s: fondo existente" % id)
	await _extremes()
	await _pacts()
	_zero_gold()
	_only_boss()
	_save()
	print("\nRESULTADO rejuego_events_test: %d comprobaciones, %d fallan" % [checks, fails])
	quit(1 if fails else 0)


## Todas las opciones permitidas con PV y oro en los límites: nunca PV <= 0 ni oro negativo, tampoco al cobrar.
func _extremes() -> void:
	for id in IDS:
		for ch in DB.characters.keys():
			for hp in [1, 2, 6, 7, 9, 10, 11, 999]:
				for gold in [0, 59, 60, 500]:
					for cancel in [false, true]:
						for i in 3:
							var G := _run(IDS[id], ch)
							G.hp = mini(hp, G.maxHp)
							G.gold = gold
							Eng.gain_card(G, DB.pool[ch].filter(func(c): return DB.cards[c].rarity == "rare")[0])
							var o: Dictionary = EventsLogic.options(G, id)[i]
							var tag := "%s/%s/pv%d/oro%d/op%d" % [id, ch, hp, gold, i]
							if not o.ok:
								continue
							var ctx := Ctx.new()
							ctx.G = G
							ctx.cancel = cancel
							var res = await o.run.call(ctx)
							ok(res is String and res != "" and not res.contains("{") and not res.contains("%s"), tag + ": texto")
							ok(G.hp > 0 and G.hp <= G.maxHp and G.gold >= 0, tag + ": PV u oro fuera de rango")
							for tier in ["normal", "elite", "boss"]:
								var C := Eng.start_combat(G, [RunGen.encounter_for(G, "normal")[0]], {"tier": tier})
								ok(C.over == "", tag + ": combate")
								var rew := _reward(G, tier)
								ok(rew.gold >= 0 and G.hp > 0 and G.hp <= G.maxHp, tag + ": cobro fuera de rango")
							for k in Pacts.lines(G):
								ok(not str(k).contains("{"), tag + ": línea de pacto sin rellenar")


func _pacts() -> void:
	# Faro: el siguiente élite o jefe, no los normales; se gasta al ganar, no al empezar
	var G := _run()
	await _choose(G, "faro_sumergido", 0)
	ok(G.relics.size() == 2, "faro: da reliquia")
	var base: int = Eng.get_s(Eng.start_combat(_run(), ["chainwarden"], {"tier": "elite"}).enemies[0], "strength")
	ok(Eng.get_s(Eng.start_combat(G, ["dockrat"]).enemies[0], "strength") == 0, "faro: no afecta a normales")
	_reward(G, "normal")
	for _i in 2:
		ok(Eng.get_s(Eng.start_combat(G, ["chainwarden"], {"tier": "elite"}).enemies[0], "strength") == base + 2, "faro: +2 de Fuerza, también al recargar")
	_reward(G, "elite")
	ok(Pacts.value(G, "faro") == 0, "faro: se gasta")
	# Préstamo: se paga justo la deuda con el oro de los combates
	G = _run()
	await _choose(G, "prestamista", 0)
	ok(G.gold == 99 + Pacts.LOAN and Pacts.value(G, "deuda") == Pacts.DEBT, "deuda: alta")
	var H := _run()
	H.rs = G.rs
	var paid := 0
	for _i in 40:
		var a := _reward(G, "normal")
		var b := _reward(H, "normal")
		paid += b.gold - a.gold
	ok(paid == Pacts.DEBT and Pacts.value(G, "deuda") == 0, "deuda: se paga exacta (%d)" % paid)
	# Pagaré: lo cobra el jefe
	G = _run()
	await _choose(G, "prestamista", 1)
	ok(G.gold == 99 - Pacts.BOND_COST, "pagaré: coste")
	_reward(G, "elite")
	ok(_reward(G, "boss").gold >= Pacts.BOND_PAY + 80 and Pacts.value(G, "pagare") == 0, "pagaré: cobro")
	# Semilla
	G = _run(2)
	var mh: int = G.maxHp
	await _choose(G, "semilla_dormida", 0)
	for i in Pacts.SEED_FIGHTS:
		ok(G.maxHp == mh, "semilla: aún no (%d)" % i)
		_reward(G, "normal")
	ok(G.maxHp == mh + Pacts.SEED_HP and Pacts.value(G, "semilla") == 0, "semilla: germina una vez")
	# Caza cumplida y rota
	for tier in ["elite", "boss"]:
		G = _run(2)
		await _choose(G, "cazador_sin_sombra", 0)
		var ups: int = G.deck.filter(func(c): return c.up).size()
		_reward(G, "normal")
		ok(Pacts.value(G, "caza") == 1, "caza: un normal no cuenta")
		var rew := _reward(G, tier)
		var doubts: int = G.deck.filter(func(c): return c.id == "doubt").size()
		if tier == "elite":
			ok(rew.gold >= Pacts.HUNT_GOLD + 20 and G.deck.filter(func(c): return c.up).size() == ups + 1 and doubts == 0, "caza: premio")
			_reward(G, "boss")
			ok(not G.deck.any(func(c): return c.id == "doubt"), "caza: cumplida, sin castigo")
		else:
			ok(doubts == 1, "caza: castigo")
	# Sombra
	G = _run(2)
	var n: int = G.deck.size()
	await _choose(G, "cazador_sin_sombra", 1)
	ok(G.deck.size() == n - 2 and Eng.get_s(Eng.start_combat(G, ["sporecap"]).pl, "vulnerable") == 1, "sombra: efecto")
	_reward(G, "boss")
	ok(Eng.get_s(Eng.start_combat(G, ["sporecap"]).pl, "vulnerable") == 0, "sombra: termina con el jefe")
	# Vela encendida: con 1 PV no mata
	G = _run(3)
	await _choose(G, "ultima_vela", 0)
	ok(Eng.get_s(Eng.start_combat(G, ["drone"]).pl, "strength") == 2, "vela: Fuerza")
	G.hp = 1
	ok(_reward(G, "normal").has("notes") and G.hp == 1, "vela: nunca mata")
	# Humo y jalea: solo el jefe final
	for spec in [["ultima_vela", "weak"], ["heredera_dormida", "strength"]]:
		G = _run(3)
		await _choose(G, spec[0], 1)
		var b0: int = Eng.get_s(Eng.start_combat(_run(3), ["queen"], {"tier": "boss"}).enemies[0], spec[1])
		ok(Eng.get_s(Eng.start_combat(G, ["queen"], {"tier": "boss"}).enemies[0], spec[1]) == b0 + 2, "%s: jefe final" % spec[0])
		ok(Eng.get_s(Eng.start_combat(G, ["drone"]).enemies[0], spec[1]) == 0, "%s: no en normales" % spec[0])
	# Sin pactos no cambia nada
	G = _run()
	ok(not G.has("pacts") and not _reward(G, "elite").has("notes"), "sin pactos no hay clave ni notas")


## La deuda que se queda con 0 de oro no avisa; si cobra algo, sí.
func _zero_gold() -> void:
	for g in [0, 10]:
		var G := _run()
		Pacts.add(G, "deuda", 160)
		var rew := {"gold": g, "cards": []}
		Pacts.on_reward(G, "normal", rew)
		ok(rew.gold == 0 and Pacts.value(G, "deuda") == 160 - g, "deuda: cobra %d" % g)
		ok(rew.get("notes", []).is_empty() == (g == 0), "deuda: aviso con %d de oro %s" % [g, rew.get("notes", [])])


## «El jefe final…» y «el próximo élite o jefe…» no alcanzan a sus acompañantes.
func _only_boss() -> void:
	for pact in ["jalea", "humo", "faro"]:
		var G := _run(3)
		Pacts.add(G, pact, 2)
		var st: String = "weak" if pact == "humo" else "strength"
		var C0 := Eng.start_combat(_run(3), ["queen", "drone"], {"tier": "boss"})
		var C := Eng.start_combat(G, ["queen", "drone"], {"tier": "boss"})
		ok(Eng.get_s(C.enemies[0], st) == Eng.get_s(C0.enemies[0], st) + 2, pact + ": afecta al jefe")
		ok(C.enemies[1].status == C0.enemies[1].status, "%s: no afecta al súbdito %s" % [pact, C.enemies[1].status])
	var G := _run(1)
	Pacts.add(G, "faro", 2)
	G["eliteTrait"] = {"enc": "sirena", "id": "escolta"}
	var C := Eng.start_combat(G, ["sirena"], {"tier": "elite"})
	ok(C.enemies.size() == 2 and Eng.get_s(C.enemies[0], "strength") == 2 and Eng.get_s(C.enemies[1], "strength") == 0, "faro: el élite sí, su escolta no")


func _save() -> void:
	var G := _run()
	G["pacts"] = {"deuda": 30, "inventado": 4, "faro": "x"}
	Pacts.sanitize(G)
	ok(G.pacts == {"deuda": 30}, "sanitize descarta lo desconocido")
	G["pacts"] = [1]
	Pacts.sanitize(G)
	ok(not G.has("pacts") and Pacts.lines(G).is_empty(), "sanitize quita una forma rota")
