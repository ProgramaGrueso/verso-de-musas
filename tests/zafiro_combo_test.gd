extends SceneTree
## Zafiro · límite de daño en un turno con cartas de coraza. Prueba todas las manos de 6 cartas tomadas de
## {Escudo, Barrera de Llamas, Encogerse, Espaldarazo, Metalizar, Atrincherarse, Sacudida de Coraza}, normales y
## mejoradas, con 3 de Energía, sin robar y sin Bloqueo inicial, jugando cada mano en varios órdenes (el mejor cuenta;
## también se puede dejar cartas sin jugar). Ninguna debe pasar del límite de cada caso (LIM_BASE + 25 %) de daño a un enemigo en un turno.
## Uso: godot --headless --path . --script tests/zafiro_combo_test.gd [-- <límite>]
## Límites de coraza por caso [Energía, Bloqueo inicial]: LIM_BASE es el daño máximo medido con este mismo test en el
## commit 3847d60 (antes de los ajustes de fase 2); el límite aplicado es ese valor + 25 %. Revisor: 8cf2779 (Sacudida a
## coste 1) daba 36/63/120 sin Bloqueo inicial y hasta 220 con 10 → el test falla con esa versión.
const LIM_CASOS := [[3, 0], [4, 0], [5, 0], [3, 10], [4, 10], [5, 10]]
var LIM_BASE := {[3, 0]: 24, [4, 0]: 32, [5, 0]: 48, [3, 10]: 26, [4, 10]: 44, [5, 10]: 84}
const BASE := ["zafiro_defend", "zafiro_flamebarrier", "zafiro_shrug", "zafiro_shoulder", "zafiro_metal", "zafiro_entrench", "zafiro_shatter"]
var types: Array = []
var energy := 3
var init_block := 0
var best_dmg := 0
var best_hand := ""
var combos := 0
var fails := 0

func _prio(id: String) -> int:
	# Orden voraz: Bloqueo puro → Metalizar → Atrincherarse (dobla) → Sacudida (daño = Bloqueo)
	if id == "zafiro_shatter": return 5
	if id == "zafiro_entrench": return 4
	if id == "zafiro_metal": return 3
	if id == "zafiro_shoulder": return 2
	return 1

func _run(G, hand: Array, order: Array) -> int:
	var C := Eng.start_combat(G, ["crabking"])
	C.draw = []
	C.discard = []
	C.pl.block = init_block
	var e = C.enemies[0]
	e.hp = 100000
	e.maxHp = 100000
	C.hand = []
	for t in hand:
		C.hand.append(Eng.make_card(G, t[0], t[1]))
	C.energy = energy
	var insts: Array = C.hand.duplicate()
	for idx in order:
		var inst = insts[idx]
		if Eng.can_play(C, inst).ok:
			Eng.play_card(C, inst.uid, e if Eng.needs_target(Eng.card_def(inst)) else null)
	return 100000 - e.hp

func _rec(start: int, left: int, cur: Array, G) -> void:
	if left == 0:
		combos += 1
		var idxs := range(cur.size())
		var o1 := idxs.duplicate()
		o1.sort_custom(func(a, b): return _prio(cur[a][0]) < _prio(cur[b][0]))
		var o2 := idxs.duplicate()   # Atrincherarse/Sacudida primero los mejorados baratos
		o2.sort_custom(func(a, b): return (_prio(cur[a][0]) * 2 + (1 if cur[a][1] else 0)) < (_prio(cur[b][0]) * 2 + (1 if cur[b][1] else 0)))
		var o3 := o1.duplicate()
		o3.reverse()
		for o in [o1, o2, o3]:
			var d := _run(G, cur, o)
			if d > best_dmg:
				best_dmg = d
				best_hand = ", ".join(cur.map(func(t): return t[0].trim_prefix("zafiro_") + ("+" if t[1] else "")))
		return
	for i in range(start, types.size()):
		cur.append(types[i])
		_rec(i, left - 1, cur, G)
		cur.pop_back()

## Otros multiplicadores (Puntería+Cuchillas, Fuerza+Torbellino, Luna+golpes de Osty): manos de 5 cartas, 3 de Energía,
## política voraz (preparar → Cuchillas → daño). Ninguna debe pasar de LIMITE_JEFE (un jefe tiene ≥150 PV).
const GRUPOS := {
	"lia": ["lia_accuracy", "lia_blade", "lia_steel_burst", "lia_hidden_knife", "lia_storm", "lia_chain_edges", "lia_sow_blades", "lia_armory", "lia_blade_dance"],
	"zafiro": ["zafiro_inflame", "zafiro_flex", "zafiro_warcry", "zafiro_old_blood", "zafiro_crimson_roar", "zafiro_whirl", "zafiro_quake", "zafiro_guillotine", "zafiro_colossus_wrath"],
	"claudia": ["claudia_moon", "claudia_might", "claudia_blood_ritual", "claudia_charge", "claudia_twin_bite", "claudia_osty_claw", "claudia_double", "claudia_violet_eclipse", "claudia_osty"],
}
## OJO: este límite de los grupos (Lia, Zafiro Fuerza, Claudia) vale solo para 3 de Energía y manos de 5 cartas.
const LIMITE_JEFE := 160   # = lo que ya permitía 3847d60 (180 con Puntería 5/7 se descartó)

func _score(C, inst) -> float:
	var f: Dictionary = Eng.card_def(inst).fx
	var atk: bool = f.get("dmg", 0) or f.get("ostyHit", 0) or f.get("x", false)
	return (50.0 if atk else 100.0) - (0.0 if inst.id.ends_with("shiv") else 0.0) + (-30.0 if inst.id.ends_with("shiv") else 0.0)

func _greedy(G, hand: Array) -> int:
	var C := Eng.start_combat(G, ["crabking"])
	C.draw = []
	C.discard = []
	var e = C.enemies[0]
	e.hp = 100000
	e.maxHp = 100000
	C.hand = []
	for t in hand:
		C.hand.append(Eng.make_card(G, t[0], t[1]))
	C.energy = 3
	for _i in 40:
		var best = null
		var bs := -1e9
		for inst in C.hand:
			if Eng.can_play(C, inst).ok:
				var sc := _score(C, inst)
				if sc > bs:
					bs = sc
					best = inst
		if best == null:
			break
		Eng.play_card(C, best.uid, e if Eng.needs_target(Eng.card_def(best)) else null)
	return 100000 - e.hp

var g_best := 0
var g_hand := ""

func _rec2(ids: Array, start: int, left: int, cur: Array, G) -> void:
	if left == 0:
		var d := _greedy(G, cur)
		if d > g_best:
			g_best = d
			g_hand = ", ".join(cur.map(func(t): return t[0].substr(t[0].find("_") + 1) + ("+" if t[1] else "")))
		return
	for i in range(start, ids.size()):
		if cur.filter(func(t): return t[0] == ids[i][0]).size() >= 2:
			continue   # como mucho 2 copias de la misma carta en una mano
		cur.append(ids[i])
		_rec2(ids, i, left - 1, cur, G)
		cur.pop_back()

func _init() -> void:
	Eng.meta_add = Callable()
	Eng.meta_max = Callable()
	Eng.meta_see_relic = Callable()
	DB.extra = true
	DB.load_all()
	for b in BASE:
		types.append([b, false])
		types.append([b, true])
	var G := Eng.new_run("zafiro", {"seed": 777, "nm": 0})
	G.deck = []
	for caso in LIM_CASOS:
		energy = caso[0]
		init_block = caso[1]
		best_dmg = 0
		combos = 0
		_rec(0, 6, [], G)
		var lim_c: int = int(ceil(LIM_BASE[caso] * 1.25))
		print("Energía %d, Bloqueo inicial %d: %d manos; daño máximo %d (límite %d = %d de 3847d60 + 25 %%) con [%s]" % [energy, init_block, combos, best_dmg, lim_c, LIM_BASE[caso], best_hand])
		if best_dmg > lim_c:
			fails += 1
			print("FALLA: %d > límite %d" % [best_dmg, lim_c])
	energy = 3
	init_block = 0
	for ch in GRUPOS:
		var G2 := Eng.new_run(ch, {"seed": 777, "nm": 0})
		G2.deck = []
		var ids: Array = []
		for b in GRUPOS[ch]:
			if DB.cards.has(b):
				ids.append([b, false])
				ids.append([b, true])
		g_best = 0
		_rec2(ids, 0, 5, [], G2)
		print("%s: mejor mano de 5 cartas (máx. 2 copias) = %d de daño [%s]" % [ch, g_best, g_hand])
		if g_best > LIMITE_JEFE:
			fails += 1
			print("FALLA: %s pasa de %d" % [ch, LIMITE_JEFE])
	print("RESULTADO: %d fallan" % fails)
	quit(1 if fails > 0 else 0)
