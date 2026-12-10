class_name Pacts
extends RefCounted
## Consecuencias aplazadas de los eventos raros: lo que se firma en un evento se cobra o se paga más adelante.
## G.pacts = {id: n} (n = contador, oro pendiente o 1). La clave no existe hasta el primer pacto.
## Todo se salda en on_reward (tras ganar), nunca al empezar el combate: recargar la partida no lo gasta ni lo duplica.

const SEED_FIGHTS := 3
const SEED_HP := 14
const LOAN := 120
const DEBT := 160
const BOND_COST := 60
const BOND_PAY := 140
const HUNT_GOLD := 100
const CANDLE_HP := 3

## static var (no const): DB traduce «n» y «d» en su sitio (la marca loc-strings los lleva a extract_content_loc.py). {n} = valor guardado en G.pacts.
static var DEFS := {
	"faro": {"n": "Luz del faro", "d": "El próximo élite o jefe empieza con {n} de Fuerza."},   # loc-strings
	"deuda": {"n": "Deuda de las mareas", "d": "El oro de tus combates paga la deuda: quedan {n}."},   # loc-strings
	"pagare": {"n": "Pagaré", "d": "Cobras {n} de oro al derrotar al próximo jefe."},   # loc-strings
	"semilla": {"n": "Semilla plantada", "d": "Combates ganados que faltan para que germine: {n}."},   # loc-strings
	"caza": {"n": "Juramento de caza", "d": "Derrota a un élite antes que al jefe del acto o añadirás una Duda."},   # loc-strings
	"sombra": {"n": "Sin sombra", "d": "Hasta derrotar al jefe del acto, empiezas cada combate con {n} de Vulnerable."},   # loc-strings
	"vela": {"n": "Vela encendida", "d": "Empiezas cada combate con {n} de Fuerza. Al ganarlo pierdes 3 PV."},   # loc-strings
	"humo": {"n": "Humo de la vela", "d": "El jefe final empieza con {n} de Débil y {n} de Vulnerable."},   # loc-strings
	"jalea": {"n": "Jalea robada", "d": "El jefe final empieza con {n} de Fuerza."},   # loc-strings
}


static func all(G) -> Dictionary:
	var p = G.get("pacts")
	return p if p is Dictionary else {}


static func value(G, id: String) -> int:
	return int(all(G).get(id, 0))


static func add(G, id: String, n: int = 1) -> void:
	if not (G.get("pacts") is Dictionary):
		G["pacts"] = {}
	G.pacts[id] = int(G.pacts.get(id, 0)) + n


static func clear(G, id: String) -> void:
	if G.get("pacts") is Dictionary:
		G.pacts.erase(id)


## Descarta lo que no se reconozca en una partida guardada.
static func sanitize(G) -> void:
	if not G.has("pacts"):
		return
	if not (G.pacts is Dictionary):
		G.erase("pacts")
		return
	for k in G.pacts.keys():
		if not DEFS.has(k) or not (G.pacts[k] is int) or G.pacts[k] <= 0:
			G.pacts.erase(k)


## Líneas «Nombre: efecto» de los pactos vigentes (barra superior).
static func lines(G) -> Array:
	var out := []
	for k in all(G).keys():
		if DEFS.has(k):
			out.append("%s: %s" % [DEFS[k].n, str(DEFS[k].d).format({"n": G.pacts[k]})])
	return out


static func on_combat_start(C) -> void:
	var G = C.G
	if all(G).is_empty():
		return
	var big: bool = C.tier in ["elite", "boss"]
	var final: bool = C.tier == "boss" and int(G.act) >= 3
	for e in C.enemies:
		if e.def.tier != C.tier:   # los acompañantes no cuentan: los textos hablan del élite o del jefe
			continue
		if big and value(G, "faro"):
			Eng.add_status(C, e, "strength", value(G, "faro"))
		if final and value(G, "jalea"):
			Eng.add_status(C, e, "strength", value(G, "jalea"))
		if final and value(G, "humo"):
			Eng.add_status(C, e, "weak", value(G, "humo"))
			Eng.add_status(C, e, "vulnerable", value(G, "humo"))
	if value(G, "vela"):
		Eng.add_status(C, C.pl, "strength", value(G, "vela"))
	if value(G, "sombra"):
		Eng.add_status(C, C.pl, "vulnerable", value(G, "sombra"))


## Tras ganar un combate. Ajusta la recompensa y deja en rew.notes lo que conviene contar al jugador.
static func on_reward(G, tier: String, rew: Dictionary) -> void:
	if all(G).is_empty():
		return
	var notes := []
	var boss := tier == "boss"
	if value(G, "vela"):
		G.hp = maxi(1, G.hp - CANDLE_HP)
		notes.append(DB.tl("La vela se consume: pierdes {n} PV.").format({"n": CANDLE_HP}))
	if tier in ["elite", "boss"]:
		clear(G, "faro")
	if value(G, "semilla"):
		G.pacts.semilla -= 1
		if G.pacts.semilla <= 0:
			clear(G, "semilla")
			G.maxHp += SEED_HP
			G.hp += SEED_HP
			notes.append(DB.tl("La semilla germina: +{n} PV máx.").format({"n": SEED_HP}))
	if value(G, "caza"):
		if tier == "elite":
			clear(G, "caza")
			rew.gold += HUNT_GOLD
			var up: Array = EventsLogic._rand_upgrade(G, 1)
			notes.append(DB.tl("Juramento cumplido: +{n} de oro.").format({"n": HUNT_GOLD}) if up.is_empty() \
				else DB.tl("Juramento cumplido: +{n} de oro y {c} mejora.").format({"n": HUNT_GOLD, "c": up[0]}))
		elif boss:
			clear(G, "caza")
			G.deck.append(Eng.make_card(G, "doubt"))
			notes.append(DB.tl("Juramento roto: añades una Duda a tu mazo."))
	if boss:
		clear(G, "sombra")
		if value(G, "pagare"):
			rew.gold += value(G, "pagare")
			notes.append(DB.tl("Cobras el pagaré: +{n} de oro.").format({"n": value(G, "pagare")}))
			clear(G, "pagare")
	if value(G, "deuda"):   # lo último: cobra de todo el oro de esta recompensa
		var pay: int = mini(value(G, "deuda"), rew.gold)
		rew.gold -= pay
		G.pacts.deuda -= pay
		if G.pacts.deuda <= 0:
			clear(G, "deuda")
			notes.append(DB.tl("Pagas {n} de oro y saldas la deuda.").format({"n": pay}))
		elif pay > 0:
			notes.append(DB.tl("Pagas {n} de oro de tu deuda. Quedan {r}.").format({"n": pay, "r": G.pacts.deuda}))
	if not notes.is_empty():
		rew["notes"] = notes
