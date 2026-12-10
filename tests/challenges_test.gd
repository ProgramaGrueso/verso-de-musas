extends Node
## Retos: regla de cada uno, partida completa con las 6 musas, guardado a mitad, registro y logros.
## Uso: godot --headless --path . res://tests/challenges_test.tscn  (redirige los datos: XDG_DATA_HOME=/tmp/x)

var checks := 0
var fails := 0
var capped := 0


class Ctx extends RefCounted:
	var G

	func pick_card(_t: String, filter: Callable, n: int, _up: bool = false) -> Array:
		return G.deck.filter(filter).slice(0, n)

	func choose_new(_t: String, ids: Array) -> Array:
		return [] if ids.is_empty() else [Eng.make_card(G, ids[0])]


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLA: ", msg)


func _new(id: String, ch: String = "zafiro", seed_v: int = 77) -> Dictionary:
	var G := Eng.new_run(ch, {"seed": seed_v, "chal": id})
	G["seeded"] = true
	G.map = RunGen.gen_map_game(G)
	return G


func _ready() -> void:
	await get_tree().process_frame
	_rules()
	_none()
	for id in Challenges.DEFS:
		for ch in DB.playable():
			_full(id, ch)
	_save()
	_record()
	print("\nRESULTADO challenges_test: %d comprobaciones, %d fallan (%d combates cortados por turnos)" % [checks, fails, capped])
	get_tree().quit(1 if fails else 0)


func _fight_with(G, ids: Array) -> Dictionary:
	var C := Eng.start_combat(G, ids, {"tier": "normal"})
	for e in C.enemies:
		e.maxHp = 9999
		e.hp = 9999
	C.energy = 99
	C.hand = []
	return C


func _give(C, id: String) -> Dictionary:
	var c := Eng.make_card(C.G, id)
	C.hand.append(c)
	return c


func _ids(type: String) -> Array:
	return DB.starters.zafiro.filter(func(x): return DB.cards[x].type == type)


func _rules() -> void:
	var enc := ["dockrat"]
	var atk: String = _ids("attack")[0]
	var skl: String = _ids("skill")[0]
	# Verso Breve
	var G := _new("breve")
	var n: int = G.deck.size()
	var first: int = G.deck[0].uid
	Eng.gain_card(G, DB.pool.zafiro[0])
	ok(G.deck.size() == n and not G.deck.any(func(c): return c.uid == first) and G.deck[-1].id == DB.pool.zafiro[0], "breve: sustituye a la más antigua")
	Eng.gain_card(G, "doubt")
	ok(G.deck.size() == n + 1, "breve: una maldición se suma")
	EventsLogic._transform(G, G.deck[0])
	ok(G.deck.size() == n + 1, "breve: transformar no retira dos cartas")
	# Tres Voces
	G = _new("tres_voces")
	ok(Eng.start_combat(G, enc, {}).maxEnergy == Eng.start_combat(_new(""), enc, {}).maxEnergy + 1, "tres_voces: +1 de Energía")
	var C := _fight_with(G, enc)
	for i in 4:
		var c := _give(C, atk)
		var can := Eng.can_play(C, c)
		ok(can.ok == (i < 3) and (can.ok or can.why != ""), "tres_voces: carta %d" % (i + 1))
		ok(Eng.play_card(C, c.uid, C.enemies[0]) == (i < 3), "tres_voces: jugar %d" % (i + 1))
	Eng.end_player_turn(C)
	Eng.enemy_phase_instant(C)
	ok(C.over != "" or Eng.can_play(C, _give(C, atk)).ok, "tres_voces: el turno siguiente vuelve a permitir")
	# Contrapunto
	G = _new("contrapunto")
	ok(Eng.start_combat(G, enc, {}).hand.size() == Eng.start_combat(_new(""), enc, {}).hand.size() + 1, "contrapunto: roba 1 más")
	C = _fight_with(G, enc)
	ok(Eng.play_card(C, _give(C, atk).uid, C.enemies[0]), "contrapunto: primer ataque")
	var snap := Eng.snapshot(C)
	ok(not Eng.can_play(C, _give(C, atk)).ok, "contrapunto: segundo ataque bloqueado")
	ok(Eng.play_card(C, _give(C, skl).uid, C.enemies[0]) and Eng.can_play(C, _give(C, atk)).ok, "contrapunto: alternar lo permite")
	Eng.restore(C, snap)
	ok(not Eng.can_play(C, _give(C, atk)).ok and Eng.can_play(C, _give(C, skl)).ok, "contrapunto: deshacer recupera el último tipo")
	# Tinta Fugaz
	var hand := []
	for id in ["", "tinta_fugaz"]:
		C = _fight_with(_new(id), enc)
		var a := _give(C, atk)
		Eng.play_card(C, a.uid, C.enemies[0])
		hand.append(C.hand.size())
		ok(C.exhaust.has(a) == (id != ""), "tinta_fugaz: Agota la primera (%s)" % id)
		var b := _give(C, atk)
		Eng.play_card(C, b.uid, C.enemies[0])
		ok(C.discard.has(b), "tinta_fugaz: la segunda se descarta (%s)" % id)
	ok(hand == [0, 1], "tinta_fugaz: la primera roba 1 carta %s" % [hand])
	_ink_floor(atk)
	# Lengua Común
	G = _new("lengua_comun", "irene")
	ok(G.deck.filter(func(c): return c.up).size() == 3, "lengua_comun: 3 mejoradas")
	for tier in ["normal", "elite", "boss"]:
		ok(Eng.combat_reward(G, tier).cards.all(func(x): return x in DB.neutral), "lengua_comun: botín " + tier)
	ok(RunGen.gen_shop(G).cards.all(func(x): return x.id in DB.neutral), "lengua_comun: tienda")
	# Mecenazgo (id bolsa_llena)
	var A := _new("bolsa_llena")
	var B := _new("")
	A.rs = B.rs
	ok(A.gold == 250 and B.gold == 99, "bolsa_llena: oro inicial")
	var ra := Eng.combat_reward(A, "normal")
	ok(ra.cards.is_empty() and ra.gold == 2 * Eng.combat_reward(B, "normal").gold, "bolsa_llena: doble oro y sin cartas")


## Tinta Fugaz no deja sin cartas: con 5 o menos en el combate (sin estados ni maldiciones) ya no Agota.
func _ink_floor(atk: String) -> void:
	for junk in [0, 8]:
		for n in [7, 6, 5, 1]:
			var C := _fight_with(_new("tinta_fugaz"), ["dockrat"])
			C.draw = []
			C.discard = []
			var a := _give(C, atk)
			for i in n - 1:   # repartidas entre mano, robo y descarte
				[C.hand, C.draw, C.discard][i % 3].append(Eng.make_card(C.G, atk))
			for i in junk:
				C.discard.append(Eng.make_card(C.G, "wound" if i % 2 else "doubt"))
			Eng.play_card(C, a.uid, C.enemies[0])
			ok(C.exhaust.has(a) == (n > 5), "tinta_fugaz: con %d cartas y %d estorbos %s" % [n, junk, "Agota" if n > 5 else "no Agota"])
	# 60 turnos jugando solo la primera carta: el mazo inicial baja hasta 5 y ahí se queda
	for ch in DB.playable():
		var G := _new("tinta_fugaz", ch)
		G.deck = []
		for i in 12:
			G.deck.append(Eng.make_card(G, DB.starters[ch].filter(func(x): return DB.cards[x].type == "attack")[0]))
		G.maxHp = 99999
		G.hp = G.maxHp
		var C := Eng.start_combat(G, ["dockrat"], {"tier": "normal"})
		C.enemies[0].hp = 99999
		for t in 60:
			if not C.hand.is_empty() and C.over == "":
				Eng.play_card(C, C.hand[0].uid, C.enemies[0])
			if C.over == "":
				Eng.end_player_turn(C)
				Eng.enemy_phase_instant(C)
		var left: int = (C.hand + C.draw + C.discard).filter(func(c): return c.id == G.deck[0].id).size()
		ok(left == 5, "tinta_fugaz · %s: tras 60 turnos quedan 5 cartas (%d)" % [ch, left])


## Sin reto nada cambia y los ids raros no crean partida con reto.
func _none() -> void:
	var G := Eng.new_run("lia", {"seed": 9})
	ok(not G.has("chal") and Challenges.active(G) == "" and Challenges.title(G) == "", "partida normal sin clave")
	ok(not Eng.new_run("lia", {"seed": 9, "chal": "inventado"}).has("chal"), "id desconocido ignorado")
	ok(not Daily.new_run("2026-12-09").has("chal"), "el reto diario no lleva reto")
	DB.extra = false
	ok(not Eng.new_run("lia", {"seed": 9, "chal": "breve"}).has("chal"), "sin DB.extra no hay retos")
	DB.extra = true


## Un combate con un bot simple y PV de sobra: se comprueba la regla en cada jugada.
func _sim(G, ids: Array, tier: String) -> void:
	var id := Challenges.active(G)
	var C := Eng.start_combat(G, ids, {"tier": tier})
	while C.over == "" and C.turn <= 60:
		G.hp = G.maxHp
		var last := ""
		var n := 0
		var guard := 0
		while C.over == "" and guard < 60:
			guard += 1
			if C.prompt != null:
				Eng.resolve_prompt(C, C.hand.map(func(x): return x.uid))
				continue
			var pl: Array = C.hand.filter(func(c): return Eng.can_play(C, c).ok)
			if pl.is_empty():
				break
			pl.sort_custom(func(a, b): return Eng.card_def(a).type < Eng.card_def(b).type)
			var t: String = Eng.card_def(pl[0]).type
			if not Eng.play_card(C, pl[0].uid, Eng.living(C)[0]):
				break
			n += 1
			if id == "contrapunto" and t == last:
				ok(false, "contrapunto: %s repetido" % t)
			last = t
		if id == "tres_voces" and n > 3:
			ok(false, "tres_voces: %d cartas" % n)
		if C.over == "":
			Eng.end_player_turn(C)
		if C.over == "":
			Eng.enemy_phase_instant(C)
	if C.over == "":
		capped += 1
		var useful: Array = (C.hand + C.draw + C.discard).filter(func(c): return not (DB.cards[c.id].type in ["status", "curse"]))
		print("  corte: %s · %s · %s: quedan %d cartas útiles, %d agotadas" % [id, G.char, "+".join(ids), useful.size(), C.exhaust.size()])
	G.hp = G.maxHp


func _walk(G, steps: int = 999) -> void:
	var ctx := Ctx.new()
	ctx.G = G
	while steps > 0 and not G.get("finished", false):
		steps -= 1
		var opts: Array = RunGen.next_nodes(G)
		G.pos = opts[G.floor % opts.size()]
		G.pos.visited = true
		G.floor += 1
		G.maxHp = maxi(G.maxHp, 900)
		G.hp = G.maxHp
		var type: String = G.pos.type
		match type:
			"combat", "elite", "boss":
				var tier := "normal" if type == "combat" else type
				_sim(G, RunGen.encounter_game(G, tier), tier)
				var rew := Eng.combat_reward(G, tier)
				Eng.gain_gold(G, rew.gold)
				if not rew.cards.is_empty():
					Eng.gain_card(G, rew.cards[0])
			"event":
				var ev := RunGen.pick_event(G)
				var eo: Array = EventsLogic.options(G, ev.id).filter(func(o): return o.ok and not o.has("fight"))
				if not eo.is_empty():
					eo[G.floor % eo.size()].run.call(ctx)
			"shop":
				for it in RunGen.gen_shop(G).cards:
					if G.gold >= it.price:
						G.gold -= it.price
						Eng.gain_card(G, it.id)
		if type == "boss":
			if G.act >= 3:
				G["finished"] = true
				return
			G.act += 1
			G.pos = null
			G.rs = Eng.act_seed(G.seed, G.act)
			G.map = RunGen.gen_map_game(G)


func _state(G) -> Array:
	return [G.rs, G.gold, G.floor, G.act, G.deck.map(func(c): return [c.id, c.up, c.uid]), G.relics, G.get("chal", "")]


func _full(id: String, ch: String) -> void:
	var G := _new(id, ch, 500 + ch.length())
	var n0: int = G.deck.size()
	_walk(G)
	ok(G.get("finished", false) and G.act == 3 and Challenges.active(G) == id, "%s · %s: partida completa" % [id, ch])
	if id == "breve":
		ok(G.deck.filter(func(c): return not (DB.cards[c.id].type in ["curse", "status"])).size() <= n0, "%s · %s: el mazo no crece" % [id, ch])
	var H := _new(id, ch, 500 + ch.length())
	H["locked"] = G.get("locked", [])   # la primera partida desbloquea contenido en Meta: se compara con la misma foto
	_walk(H)
	ok(_state(G) == _state(H), "%s · %s: misma semilla, misma partida (bloqueadas %d y %d)" % [id, ch, G.get("locked", []).size(), H.get("locked", []).size()])


## Guardar en mitad del reto y seguir da la misma partida que no haber guardado.
func _save() -> void:
	for id in Challenges.DEFS:
		var G := _new(id, "selene", 31)
		_walk(G, 8)
		Meta.save_run(G)
		var H = Meta.load_run()
		ok(H != null and Challenges.active(H) == id and _state(G) == _state(H), id + ": se guarda")
		_walk(G)
		_walk(H)
		ok(H.get("finished", false) and _state(G) == _state(H), id + ": cargada continúa igual")
	var old := _new("")
	Meta.save_run(old)
	var L = Meta.load_run()
	ok(L != null and not L.has("chal"), "partida sin la clave: sin reto")
	for bad in ["inventado", 7, null]:
		old["chal"] = bad
		Meta.save_run(old)
		L = Meta.load_run()
		ok(L != null and not L.has("chal"), "reto roto %s: se descarta y la partida carga" % [bad])
	Meta.clear_save()


func _record() -> void:
	var s: Dictionary = Meta.data.s
	var nm0: Dictionary = Meta.data.nmBy.duplicate()
	var G := _new("breve", "lia")
	Meta.record_run(G, false)
	ok(not Challenges.beaten(s, "breve", "lia"), "una derrota no cuenta")
	G = Eng.new_run("lia", {"seed": 3, "chal": "breve", "easy": true})
	Meta.record_run(G, true)
	ok(not Challenges.beaten(s, "breve", "lia"), "en modo fácil no cuenta")
	ok(not Progress.has_ach(Meta.data, "otra_regla"), "sin logro todavía")
	var i := 0
	for id in Challenges.DEFS:
		G = _new(id, "lia")
		Meta.record_run(G, true)
		Meta.record_run(G, true)
		i += 1
		ok(int(s.get("chalid_" + id, 0)) == 1 and Challenges.beaten_by(s, id) == ["lia"], id + ": superado solo con Lía y una vez")
		ok(Progress.has_ach(Meta.data, "otra_regla") and Progress.has_ach(Meta.data, "seis_reglas") == (i == 6), id + ": logros")
	ok(Meta.data.nmBy == nm0 and Meta.history()[0].get("daily", "") == "", "no toca Pesadilla ni el reto diario")

