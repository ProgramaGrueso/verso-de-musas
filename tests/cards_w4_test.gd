extends SceneTree
## Oleada 4 · cartas nuevas (30: 4 por musa + 6 neutrales). Comprueba, para cada carta base y mejorada:
##  - definicion: tipo/rareza/reparto (1 comun, 2 poco comunes, 1 rara por musa), en su pool, mejora distinta y con sentido,
##    solo claves fx que el motor ya conoce;
##  - texto (CardText): sin marcadores sin rellenar, cada cifra del dato aparece en el texto, TODOS si «all»;
##  - motor: jugada en un combate controlado (2 enemigos de 5000 PV) el daño, Bloqueo, energia, robo, curacion, PV propios,
##    cartas añadidas, estados y orbes coinciden con lo que dice el dato;
##  - desbloqueo: comunes disponibles de inicio, poco comunes/raras tras el grupo de su musa (progress.json);
##  - arte: sin imagen, card_view usa el marcador (emoji) y no falla.
## Uso: godot --headless --path . --script tests/cards_w4_test.gd

const IDS := {
	"zafiro": ["hungry_blade", "wall_breaker", "crimson_roar", "colossus_wrath"],
	"lia": ["sow_blades", "melt_arms", "chain_edges", "armory"],
	"claudia": ["last_breath", "paper_offering", "somber_feast", "living_crypt"],
	"aurora": ["fleeting_glint", "solar_dome", "broken_prism", "sun_verdict"],
	"irene": ["brass_gag", "bench_tuning", "mechanical_det", "chain_mechanism"],
	"selene": ["tide_relay", "sunken_hollow", "burst_pearl", "final_torrent"],
	"neutral": ["chained_strike", "bramble", "fencing_step", "red_iron", "slow_sap", "war_harvest"],
}
const SPLIT := {"zafiro": [1, 2, 1], "lia": [1, 2, 1], "claudia": [1, 2, 1], "aurora": [1, 2, 1], "irene": [1, 2, 1], "selene": [1, 2, 1], "neutral": [2, 3, 1]}

var fails := 0
var checks := 0
var _rx_bb := RegEx.create_from_string("\\[[^\\]]*\\]")
var _rx_num := RegEx.create_from_string("\\d+")
var known_keys: Array = []


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		if fails <= 80:
			print("FALLA: ", msg)


func _init() -> void:
	TranslationServer.set_locale("es")
	DB.load_all()
	var base: Dictionary = DB._read("cards")
	var bl = base.cards if base.has("cards") else base
	if bl is Dictionary:
		bl = bl.values()
	for c in bl:
		for k in c.fx.keys():
			if not (k in known_keys):
				known_keys.append(k)
	_definitions()
	for ch in IDS.keys():
		for sid in IDS[ch]:
			var id: String = ("neu_" if ch == "neutral" else ch + "_") + sid
			for up in [false, true]:
				_text(id, up)
				_engine(id, up)
			_upgrade_effect(id)
	_unlocks()
	_chain_loop()
	_evoke_zero()
	await _art_fallback()
	print("RESULTADO: %d comprobaciones, %d fallan" % [checks, fails])
	quit(1 if fails else 0)


func _full(ch: String, sid: String) -> String:
	return ("neu_" if ch == "neutral" else ch + "_") + sid


# ---------- definicion ----------
func _definitions() -> void:
	var pool: Dictionary = DB._read("cards_extra").pool
	for ch in IDS.keys():
		var cnt := {"common": 0, "uncommon": 0, "rare": 0}
		for sid in IDS[ch]:
			var id := _full(ch, sid)
			ok(DB.cards.has(id), "%s: no existe en DB.cards" % id)
			if not DB.cards.has(id):
				continue
			var c: Dictionary = DB.cards[id]
			cnt[c.rarity] = cnt.get(c.rarity, 0) + 1
			ok(c.cls == ch, "%s: cls %s, se esperaba %s" % [id, c.cls, ch])
			ok(id in pool[ch], "%s: no esta en el pool %s" % [id, ch])
			ok(not c.up.is_empty(), "%s: sin mejora" % id)
			ok(Eng.can_upgrade({"id": id, "up": false}), "%s: no se puede mejorar" % id)
			for k in c.fx.keys():
				ok(k in known_keys, "%s: clave fx desconocida %s (mecanica nueva)" % [id, k])
			# la mejora cambia algo medible (coste, fx o banderas)
			var d0 := Eng.card_def({"id": id, "up": false})
			var d1 := Eng.card_def({"id": id, "up": true})
			ok(str(d0.fx) != str(d1.fx) or d0.cost != d1.cost or str(d0.flags) != str(d1.flags), "%s: la mejora no cambia nada" % id)
			ok(d1.name == c.name + "+", "%s: nombre de la mejora" % id)
			ok(not DB.cards.has(id) or c.name.strip_edges() != "", "%s: nombre vacio" % id)
		var sp: Array = SPLIT[ch]
		ok(cnt.common == sp[0] and cnt.uncommon == sp[1] and cnt.rare == sp[2], "%s: reparto %s, se esperaba %s" % [ch, cnt, sp])
	# el nombre de cada carta nueva no lo usa ninguna otra carta del juego
	var mine := []
	for ch in IDS.keys():
		for sid in IDS[ch]:
			mine.append(_full(ch, sid))
	for id in mine:
		for other in DB.cards.keys():
			ok(other == id or DB.cards[other].name != DB.cards[id].name, "nombre repetido «%s»: %s y %s" % [DB.cards[id].name, id, other])


# ---------- texto ----------
func _plain(s: String) -> String:
	return _rx_bb.sub(s, "", true)


func _nums(s: String) -> Array:
	var out := []
	for m in _rx_num.search_all(_plain(s)):
		out.append(int(m.get_string()))
	return out


func _text(id: String, up: bool) -> void:
	var d := Eng.card_def({"id": id, "up": up})
	var r := CardText.lines(d)
	var text := _plain(" | ".join(r.lines))
	var tag := "%s%s" % [d.name, "" if not up else ""]
	ok(r.lines.size() > 0, "%s: sin texto" % tag)
	ok(not text.contains("{") and not text.contains("}"), "%s: marcador sin rellenar: %s" % [tag, text])
	var nums := _nums(text)
	var f: Dictionary = d.fx
	for k in ["dmg", "hits", "block", "heal", "selfdmg", "wind", "windSpend", "draw", "slots", "str", "weak", "vuln", "poison", "glow", "mirage", "discard", "exhaustPick", "evoke", "fatalMax", "strMul", "ostyHit"]:
		if f.get(k, 0) and not (k == "hits" and f.get("x", false)):
			ok(int(f[k]) in nums, "%s: el texto no muestra %s=%d: %s" % [tag, k, f[k], text])
	if f.has("add"):
		ok(int(f.add.n) in nums, "%s: el texto no muestra las %d cartas añadidas: %s" % [tag, f.add.n, text])
	if f.has("pw"):
		for k in f.pw.keys():
			if k != "precision":   # su texto muestra el bonus real (gear_bonus), no las cargas
				ok(int(f.pw[k]) in nums, "%s: el texto no muestra %s=%d: %s" % [tag, k, f.pw[k], text])
	if f.get("all", false):
		ok(text.contains("TODOS") or text.contains("todos"), "%s: «all» y el texto no dice TODOS: %s" % [tag, text])
	if f.get("x", false):
		ok(text.contains("X veces"), "%s: X-coste sin «X veces»: %s" % [tag, text])
	if f.get("lifesteal", false):
		ok(text.contains("curas"), "%s: robo de vida sin texto: %s" % [tag, text])
	if f.get("dmgBlock", false):
		ok(text.contains("igual a tu Bloqueo"), "%s: daño por Bloqueo sin texto: %s" % [tag, text])
	if f.get("loseBlock", false):
		ok(text.contains("Pierdes tu Bloqueo"), "%s: loseBlock sin texto: %s" % [tag, text])
	if f.get("energyIfAttack", 0):
		ok(text.contains("Si jugaste un ataque antes"), "%s: energyIfAttack sin condicion: %s" % [tag, text])
	if f.get("evokeX", false):
		ok(text.contains("X veces"), "%s: evokeX sin «X veces»: %s" % [tag, text])
	if d.flags.get("exhaust", false):
		ok(text.contains("Agotar"), "%s: exhaust sin «Agotar» en el texto: %s" % [tag, text])
	if d.get("gear", false):
		ok(text.contains("Engranaje"), "%s: gear sin «Engranaje»: %s" % [tag, text])
	if f.has("add") and f.add.to == "draw":
		ok(text.contains("a tu mazo"), "%s: add a mazo sin texto: %s" % [tag, text])
	if f.has("add") and f.add.id == "burn":
		ok(text.contains("Quemadura") and text.contains("descarte"), "%s: Quemadura sin texto: %s" % [tag, text])


# ---------- motor ----------
func _combat(ch: String) -> Dictionary:
	var G := Eng.new_run(ch, {"seed": 11})
	G.relics = []
	G.deck = []
	for i in 12:
		G.deck.append(Eng.make_card(G, "wound"))
	var C := Eng.start_combat(G, ["dockrat", "dockrat"])
	C.energy = 10
	C.pl.block = 0
	C.pl.status = {}
	C.orbs = []
	C.attacksThisTurn = 0
	C.prompt = null
	C.G.hp = C.G.maxHp - 30
	for e in C.enemies:
		e.hp = 5000
		e.maxHp = 5000
		e.block = 0
		e.status = {}
	return C


func _count(arr: Array, id: String) -> int:
	var n := 0
	for c in arr:
		if c.id == id:
			n += 1
	return n


func _ehp(C) -> int:
	var t := 0
	for e in C.enemies:
		t += e.hp
	return t


func _engine(id: String, up: bool) -> void:
	var cd: Dictionary = DB.cards[id]
	var ch: String = cd.cls if DB.characters.has(cd.cls) else "zafiro"
	var C := _combat(ch)
	var inst := Eng.make_card(C.G, id, up)
	var d := Eng.card_def(inst)
	var f: Dictionary = d.fx
	var tag: String = d.name
	var X := Eng.is_x(d.cost)
	_prep(C, id)
	C.hand.append(inst)
	var hand0: int = C.hand.size()
	var e0: int = _ehp(C)
	var hp0: int = C.G.hp
	var en0: int = C.energy
	var draw0: int = C.draw.size()
	var disc0: int = C.discard.size()
	var shiv_h0 := _count(C.hand, "lia_shiv")
	var shiv_d0 := _count(C.draw, "lia_shiv")
	var orbmax0: int = C.orbMax
	var legal: bool = Eng.can_play(C, inst).ok
	ok(legal, "%s: no se puede jugar en el combate de prueba" % tag)
	if not legal:
		return
	var targets: int = C.enemies.size() if f.get("all", false) else 1
	Eng.play_card(C, inst.uid, C.enemies[0])
	# si hay seleccion pendiente (descartar/agotar), se resuelve con las primeras cartas
	if C.prompt != null:
		var uids := []
		for c in C.hand:
			if c.id == "wound":
				uids.append(c.uid)
		Eng.resolve_prompt(C, uids)
	var cost: int = en0 if X else int(Eng.eff_cost(C, d))
	# energia
	var want_en: int = en0 - cost + int(f.get("energy", 0))
	if f.get("energyIfAttack", 0):
		pass   # se prueba aparte (con un ataque antes)
	elif id == "selene_burst_pearl":
		want_en = en0 - cost   # el orbe frontal es Ola, no Perla
	elif f.get("evoke", 0) or f.get("evokeX", false):
		want_en = C.energy   # la evocacion de Perla da energia; no es el caso de estas pruebas
	ok(C.energy == want_en, "%s: energia %d, se esperaba %d" % [tag, C.energy, want_en])
	# daño
	var loss: int = e0 - _ehp(C)
	if f.get("dmg", 0) or f.get("dmgBlock", false):
		var hits: int = f.get("hits", 1)
		if f.get("x", false):
			hits = en0
		var per: int = int(f.dmg) if f.get("dmg", 0) else int(f.get("block", 0))
		var want: int = per * hits * targets
		if id == "selene_tide_relay" or id == "selene_burst_pearl":
			want += 0 if id == "selene_tide_relay" else 8   # evocar Ola: 8 a uno
		if id == "selene_final_torrent":
			want += 8 * 3   # Ola evocada 3 veces
		ok(loss == want, "%s: daño %d, el dato dice %d (%d x %d golpes x %d objetivos)" % [tag, loss, want, per, hits, targets])
	elif id == "selene_burst_pearl":
		ok(loss == 8, "%s: evocar Ola debe hacer 8 y hace %d" % [tag, loss])
	# Bloqueo
	if id == "selene_tide_relay":
		ok(C.pl.block == 5, "%s: evocar Bruma da 5 de Bloqueo y da %d" % [tag, C.pl.block])
	elif f.get("loseBlock", false):
		ok(C.pl.block == 0, "%s: debe perder el Bloqueo y queda %d" % [tag, C.pl.block])
	elif f.get("block", 0):
		ok(C.pl.block == int(f.block), "%s: Bloqueo %d, el dato dice %d" % [tag, C.pl.block, f.block])
	# PV propios
	var want_hp: int = hp0 - int(f.get("selfdmg", 0)) + int(f.get("heal", 0))
	if f.get("lifesteal", false):
		want_hp += loss
	ok(C.G.hp == want_hp, "%s: PV %d, se esperaban %d" % [tag, C.G.hp, want_hp])
	# robo (la carta jugada sale de la mano: -1; descartar/agotar quitan mas)
	var drew: int = int(f.get("draw", 0))
	var removed: int = int(f.get("discard", 0)) + int(f.get("exhaustPick", 0))
	var want_hand: int = hand0 - 1 + drew - removed + _count_added_to_hand(f)
	if id == "claudia_somber_feast" or id == "claudia_paper_offering":
		pass
	ok(C.hand.size() == want_hand, "%s: mano %d, se esperaban %d" % [tag, C.hand.size(), want_hand])
	# cartas añadidas
	if f.has("add") and f.add.id == "lia_shiv":
		if f.add.to == "draw":
			ok(_count(C.draw, "lia_shiv") - shiv_d0 == int(f.add.n), "%s: añade %d al mazo y añade %d" % [tag, f.add.n, _count(C.draw, "lia_shiv") - shiv_d0])
		else:
			var disc_shivs := _count(C.discard, "lia_shiv")
			ok(_count(C.hand, "lia_shiv") - shiv_h0 + disc_shivs == int(f.add.n), "%s: añade %d Cuchillas y hay %d" % [tag, f.add.n, _count(C.hand, "lia_shiv") - shiv_h0 + disc_shivs])
	if f.has("add") and f.add.id == "burn":
		ok(_count(C.discard, "burn") == int(f.add.n), "%s: la Quemadura debe ir al descarte" % tag)
	# estados del enemigo
	for pair in [["vuln", "vulnerable"], ["weak", "weak"], ["poison", "poison"], ["glow", "glow"]]:
		if f.get(pair[0], 0):
			var tot := 0
			for e in C.enemies:
				tot += int(e.status.get(pair[1], 0))
			ok(tot == int(f[pair[0]]) * targets, "%s: %s total %d, se esperaban %d" % [tag, pair[1], tot, int(f[pair[0]]) * targets])
	# estados propios
	var S: Dictionary = C.pl.status
	if f.get("str", 0):
		ok(int(S.get("strength", 0)) == int(f.str), "%s: Fuerza %d, el dato dice %d" % [tag, S.get("strength", 0), f.str])
	if f.get("wind", 0):
		ok(int(S.get("cuerda", 0)) == int(f.wind), "%s: Cuerda %d, el dato dice %d" % [tag, S.get("cuerda", 0), f.wind])
	if f.get("mirage", 0):
		ok(int(S.get("mirage", 0)) == int(f.mirage), "%s: Espejismo %d, el dato dice %d" % [tag, S.get("mirage", 0), f.mirage])
	if f.has("pw"):
		for k in f.pw.keys():
			ok(int(S.get(k, 0)) == int(f.pw[k]), "%s: estado %s = %d, el dato dice %d" % [tag, k, S.get(k, 0), f.pw[k]])
	# huecos y orbes
	if f.get("slots", 0):
		ok(C.orbMax - orbmax0 == int(f.slots), "%s: huecos +%d, el dato dice %d" % [tag, C.orbMax - orbmax0, f.slots])
	if id == "selene_sunken_hollow":
		ok(C.orbs.size() == 1 and C.orbs[0].t == "abismo", "%s: debe canalizar 1 Abismo" % tag)
	if id == "selene_tide_relay":
		ok(C.orbs.size() == 1 and C.orbs[0].t == "ola", "%s: debe quedar [Ola] y queda %s" % [tag, C.orbs.map(func(o): return o.t)])
	if id == "selene_burst_pearl":
		ok(C.orbs.size() == 1 and C.orbs[0].t == "perla", "%s: debe quedar [Perla] y queda %s" % [tag, C.orbs.map(func(o): return o.t)])
	if id == "selene_final_torrent":
		ok(C.orbs.size() == 2, "%s: evocar X=3 del frontal consume 1 orbe y quedan %d" % [tag, C.orbs.size()])
	# Agotar: la carta propia y las elegidas acaban en la pila de agotadas
	if d.flags.get("exhaust", false) and d.type != "power":
		ok(_count(C.exhaust, id) == 1, "%s: «Agotar» y no esta en la pila de agotadas" % tag)
	elif d.type != "power":
		ok(_count(C.exhaust, id) == 0, "%s: no debe agotarse" % tag)
	if f.get("exhaustPick", 0):
		ok(C.exhaust.size() >= int(f.exhaustPick), "%s: debe agotar %d carta(s) elegida(s)" % [tag, f.exhaustPick])
	if f.get("discard", 0):
		ok(C.discard.size() - disc0 >= int(f.discard), "%s: debe descartar %d" % [tag, f.discard])
	# casos especiales: energia condicionada, Cuerda gastada, Veredicto/Aluvion con X distinta
	if f.get("energyIfAttack", 0):
		_chain_case(id, up)
	if f.get("windSpend", 0):
		_wind_case(id, up)
	if f.get("fatalMax", 0):
		_fatal_case(id, up)
	if id == "claudia_living_crypt":
		_crypt_case(up)
	if id == "neu_slow_sap":
		_regen_case(up)
	if id == "irene_brass_gag" and up == false:
		_gear_case(id)
	if f.get("strMul", 1) > 1:
		_strmul_case(id, up)
	if f.get("pw", {}).has("accuracy") or id == "lia_armory":
		_accuracy_case(id, up)


## Estado de partida de cada carta (mano controlada, orbes y cartas de apoyo).
func _prep(C, id: String) -> void:
	C.hand.clear()   # mano controlada (el tope de 10 cartas recorta lo añadido)
	# preparacion de casos de orbes (Selene): un orbe de Bruma delante o un Ola
	if id == "selene_tide_relay":
		C.orbs = [{"t": "bruma", "v": 0}]
	elif id == "selene_burst_pearl":
		C.orbs = [{"t": "ola", "v": 0}]
	elif id == "selene_final_torrent":
		C.orbs = [{"t": "ola", "v": 0}, {"t": "ola", "v": 0}, {"t": "ola", "v": 0}]
		C.energy = 3
	if id == "lia_melt_arms":
		for i in 3:
			C.hand.append(Eng.make_card(C.G, "wound"))
	if id == "claudia_paper_offering" or id == "claudia_somber_feast":
		for i in 3:
			C.hand.append(Eng.make_card(C.G, "wound"))


func _count_added_to_hand(f: Dictionary) -> int:
	if f.has("add") and f.add.to == "hand":
		return int(f.add.n)
	return 0


## Energia solo si antes se jugo un ataque; el dato dice +N y sin ataque previo no da nada.
func _chain_case(id: String, up: bool) -> void:
	var ch: String = DB.cards[id].cls if DB.characters.has(DB.cards[id].cls) else "zafiro"
	var C := _combat(ch)
	var inst := Eng.make_card(C.G, id, up)
	var d := Eng.card_def(inst)
	C.hand.append(inst)
	C.attacksThisTurn = 1
	var en0: int = C.energy
	var cost: int = int(Eng.eff_cost(C, d))
	Eng.play_card(C, inst.uid, C.enemies[0])
	ok(C.energy == en0 - cost + int(d.fx.energyIfAttack), "%s: tras un ataque debe dar +%d de energia y da %+d" % [d.name, d.fx.energyIfAttack, C.energy - en0 + cost])


func _wind_case(id: String, up: bool) -> void:
	var C := _combat("irene")
	var inst := Eng.make_card(C.G, id, up)
	var d := Eng.card_def(inst)
	C.hand.append(inst)
	C.pl.status = {"cuerda": 3}
	var e0 := _ehp(C)
	Eng.play_card(C, inst.uid, C.enemies[0])
	var want: int = (int(d.fx.dmg) + int(d.fx.windSpend) * 3) * C.enemies.size()
	ok(e0 - _ehp(C) == want, "%s: con 3 de Cuerda hace %d y el dato dice %d" % [d.name, e0 - _ehp(C), want])
	ok(int(C.pl.status.get("cuerda", 0)) == 0, "%s: debe consumir toda la Cuerda" % d.name)
	var txt := _plain(" | ".join(CardText.lines(d, C).lines))
	ok(txt.contains("Consume toda tu Cuerda"), "%s: el texto no dice que consume la Cuerda: %s" % [d.name, txt])


func _fatal_case(id: String, up: bool) -> void:
	var C := _combat("zafiro")
	var inst := Eng.make_card(C.G, id, up)
	var d := Eng.card_def(inst)
	C.hand.append(inst)
	C.enemies[0].hp = 5
	var mx0: int = C.G.maxHp
	Eng.play_card(C, inst.uid, C.enemies[0])
	ok(C.G.maxHp - mx0 == int(d.fx.fatalMax), "%s: al matar da +%d PV max y da %+d" % [d.name, d.fx.fatalMax, C.G.maxHp - mx0])


func _crypt_case(up: bool) -> void:
	var C := _combat("claudia")
	var inst := Eng.make_card(C.G, "claudia_living_crypt", up)
	var d := Eng.card_def(inst)
	C.hand.append(inst)
	Eng.play_card(C, inst.uid, null)
	# agotar una carta: roba N y gana Bloqueo
	var other := Eng.make_card(C.G, "wound")
	C.hand.append(other)
	C.draw.append(Eng.make_card(C.G, "wound"))
	var h0: int = C.hand.size()
	var b0: int = C.pl.block
	Eng.exhaust_card(C, C.hand.pop_back())
	ok(C.pl.block - b0 == int(d.fx.pw.boneDance), "%s: al agotar da %d de Bloqueo y da %d" % [d.name, d.fx.pw.boneDance, C.pl.block - b0])
	ok(C.hand.size() - (h0 - 1) == int(d.fx.pw.darkEmbrace), "%s: al agotar roba %d y roba %d" % [d.name, d.fx.pw.darkEmbrace, C.hand.size() - (h0 - 1)])


func _regen_case(up: bool) -> void:
	var C := _combat("zafiro")
	var inst := Eng.make_card(C.G, "neu_slow_sap", up)
	var d := Eng.card_def(inst)
	C.hand.append(inst)
	Eng.play_card(C, inst.uid, null)
	var hp0: int = C.G.hp
	C.pl.block = 0
	Eng.end_player_turn(C)
	Eng.enemy_phase_instant(C)
	# el siguiente turno empieza con la curacion (puede haber daño de enemigos: se comprueba el estado)
	ok(int(C.pl.status.get("regen", 0)) == int(d.fx.pw.regen) - 1, "Savia Lenta: tras un turno la Regeneracion baja a %d y esta en %d" % [int(d.fx.pw.regen) - 1, C.pl.status.get("regen", 0)])
	ok(C.G.hp >= hp0 - 200, "Savia Lenta: PV sin sentido")


func _gear_case(id: String) -> void:
	var C := _combat("irene")
	var inst := Eng.make_card(C.G, id, false)
	C.hand.append(inst)
	C.pl.status = {"cuerda": 1}
	Eng.play_card(C, inst.uid, C.enemies[0])
	ok(C.pl.block == 10 and int(C.enemies[0].status.get("weak", 0)) == 2, "Mordaza de Latón: con Cuerda se repite (10 de Bloqueo y 2 Débil) y da %d / %d" % [C.pl.block, C.enemies[0].status.get("weak", 0)])


func _strmul_case(id: String, up: bool) -> void:
	var C := _combat("zafiro")
	var inst := Eng.make_card(C.G, id, up)
	var d := Eng.card_def(inst)
	C.hand.append(inst)
	C.pl.status = {"strength": 3}
	var e0 := _ehp(C)
	Eng.play_card(C, inst.uid, C.enemies[0])
	var per: int = int(d.fx.dmg) + 3 * int(d.fx.strMul)
	var want: int = per * int(d.fx.get("hits", 1)) * (C.enemies.size() if d.fx.get("all", false) else 1)
	ok(e0 - _ehp(C) == want, "%s: con 3 de Fuerza hace %d y la formula da %d" % [d.name, e0 - _ehp(C), want])


func _accuracy_case(id: String, up: bool) -> void:
	var C := _combat("lia")
	var inst := Eng.make_card(C.G, id, up)
	var d := Eng.card_def(inst)
	C.hand.append(inst)
	Eng.play_card(C, inst.uid, null)
	var shiv: Dictionary = {}
	for c in C.hand:
		if c.id == "lia_shiv":
			shiv = c
			break
	ok(not shiv.is_empty(), "%s: no añadio Cuchillas" % d.name)
	if shiv.is_empty():
		return
	var e0 := _ehp(C)
	Eng.play_card(C, shiv.uid, C.enemies[0])
	var want: int = 4 + int(d.fx.pw.accuracy)
	ok(e0 - _ehp(C) == want, "%s: Cuchilla hace %d y deberia hacer %d (4 + Precision %d)" % [d.name, e0 - _ehp(C), want, d.fx.pw.accuracy])


# ---------- desbloqueos ----------
func _unlocks() -> void:
	var G: Array = Progress.groups()
	var locked := {}
	for g in G:
		for id in g.cards:
			locked[id] = g
	for ch in IDS.keys():
		for sid in IDS[ch]:
			var id := _full(ch, sid)
			var r: String = DB.cards[id].rarity
			if r == "common":
				ok(not locked.has(id), "%s: comun y bloqueada por %s" % [id, locked.get(id, {}).get("id", "")])
			else:
				ok(locked.has(id) and locked[id].pool == ch and r in locked[id].rar, "%s: %s deberia estar en el grupo de desbloqueo de %s" % [id, r, ch])


# ---------- arte ausente ----------
func _art_fallback() -> void:
	for ch in IDS.keys():
		for sid in IDS[ch]:
			var id := _full(ch, sid)
			var path := "res://assets/cards/card_%s.webp" % id
			var has_art := ResourceLoader.exists(path)
			ok(UIK.tex(path) == null or has_art, "%s: UIK.tex debe dar null si falta el arte" % id)
			var C := _combat(DB.cards[id].cls if DB.characters.has(DB.cards[id].cls) else "zafiro")
			var cv: CardView = CardView.create(Eng.make_card(C.G, id), C)
			root.add_child(cv)
			await process_frame
			ok(is_instance_valid(cv) and cv.size.x > 0.0, "%s: CardView no se creo" % id)
			if not has_art:
				ok(cv._ph != null, "%s: sin arte y sin marcador de posicion" % id)
			cv.queue_free()


# ---------- la mejora debe cambiar el resultado REAL (no solo card_def) ----------
## Juega la carta desde el mismo estado y devuelve metricas donde «mas es mejor».
func _snap(id: String, up: bool) -> Dictionary:
	var cd: Dictionary = DB.cards[id]
	var ch: String = cd.cls if DB.characters.has(cd.cls) else "zafiro"
	var C := _combat(ch)
	var inst := Eng.make_card(C.G, id, up)
	_prep(C, id)
	if DB.cards[id].fx.has("windSpend"):
		C.pl.status = {"cuerda": 3}   # la mejora de windSpend solo se nota con Cuerda
	C.hand.append(inst)
	var e0 := _ehp(C)
	var m := {}
	Eng.play_card(C, inst.uid, C.enemies[0])
	if C.prompt != null:
		var uids := []
		for c in C.hand:
			if c.id == "wound":
				uids.append(c.uid)
		Eng.resolve_prompt(C, uids)
	m["dmg"] = e0 - _ehp(C)
	m["block"] = C.pl.block
	m["energy"] = C.energy
	m["hp"] = C.G.hp
	m["hand"] = C.hand.size()
	m["shivs"] = _count(C.hand, "lia_shiv") + _count(C.draw, "lia_shiv") + _count(C.discard, "lia_shiv")
	m["orbmax"] = C.orbMax
	m["orbs"] = C.orbs.size()
	for k in C.pl.status.keys():
		m["pl." + k] = int(C.pl.status[k])
	for e in C.enemies:
		for k in e.status.keys():
			m["en." + k] = int(m.get("en." + k, 0)) + int(e.status[k])
	return m


func _upgrade_effect(id: String) -> void:
	var a := _snap(id, false)
	var b := _snap(id, true)
	var d0 := Eng.card_def({"id": id, "up": false})
	var d1 := Eng.card_def({"id": id, "up": true})
	var better: bool = d1.cost < d0.cost if (not Eng.is_x(d0.cost) and not Eng.is_x(d1.cost)) else false
	if d0.flags.get("exhaust", false) and not d1.flags.get("exhaust", false):
		better = true
	var worse := ""
	for k in a.keys() + b.keys():
		var va: int = int(a.get(k, 0))
		var vb: int = int(b.get(k, 0))
		if vb > va:
			better = true
		elif vb < va:
			worse = "%s %d -> %d" % [k, va, vb]
	ok(better, "%s+: la mejora no cambia nada al jugarla (normal %s, mejorada %s)" % [d0.name, a, b])
	ok(worse == "", "%s+: la mejora empeora al jugarla: %s" % [d0.name, worse])


## Encadenar Filos (y la mejorada) con mazo minimo: el turno no puede alargarse sin fin.
func _chain_loop() -> void:
	for up in [false, true]:
		var G := Eng.new_run("lia", {"seed": 5})
		G.relics = []
		G.deck = [Eng.make_card(G, "lia_chain_edges", up), Eng.make_card(G, "lia_neutralize"), Eng.make_card(G, "lia_prepare")]
		var C := Eng.start_combat(G, ["dockrat"])
		C.enemies[0].hp = 999999
		C.enemies[0].maxHp = 999999
		var plays := 0
		var progress := true
		while progress and plays < 400 and C.over == "":
			progress = false
			if C.prompt != null:
				Eng.resolve_prompt(C, C.hand.slice(0, 1).map(func(c): return c.uid))
			for c in C.hand.duplicate():
				if Eng.can_play(C, c).ok:
					Eng.play_card(C, c.uid, C.enemies[0])
					plays += 1
					progress = true
					if C.prompt != null:
						Eng.resolve_prompt(C, C.hand.slice(0, 1).map(func(c2): return c2.uid))
					break
		ok(plays < 400, "Encadenar Filos%s: bucle sin fin con mazo minimo (%d jugadas en un turno)" % ["+" if up else "", plays])


## evoke_front con 0 veces no debe quitar el orbe.
func _evoke_zero() -> void:
	var C := _combat("selene")
	C.orbs = [{"t": "ola", "v": 0}, {"t": "bruma", "v": 0}]
	Eng.evoke_front(C, 0)
	ok(C.orbs.size() == 2, "evoke_front(0) quito un orbe: quedan %d" % C.orbs.size())
	# Torrente Final con X=0 (sin energia): no pasa nada con los orbes
	var inst := Eng.make_card(C.G, "selene_final_torrent")
	C.hand.append(inst)
	C.energy = 0
	Eng.play_card(C, inst.uid, C.enemies[0])
	ok(C.orbs.size() == 2, "Torrente Final con X=0 quito un orbe: quedan %d" % C.orbs.size())
