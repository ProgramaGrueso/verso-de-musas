class_name Challenges
extends RefCounted
## Retos: reglas propias que se eligen al empezar la partida y cambian cómo se construye el mazo o se juega un turno.
## La partida guarda solo G.chal = id; sin esa clave (partidas antiguas, reto diario, partida normal) no hay reto.
## El registro de superados vive en meta.s: chal_<reto>_<musa> y chalid_<reto> (sin modo fácil).

## static var (no const): DB traduce «n» y «d» en su sitio.
static var DEFS := {
	"breve": {"n": "Verso Breve", "d": "Tu mazo no crece: cada carta que añades sustituye a la más antigua. Las maldiciones no cuentan."},   # loc-strings
	"tres_voces": {"n": "Tres Voces", "d": "Solo puedes jugar 3 cartas por turno, pero tienes 1 de Energía más."},   # loc-strings
	"lengua_comun": {"n": "Lengua Común", "d": "Los combates y la tienda solo ofrecen cartas neutrales. Empiezas con 3 cartas mejoradas."},   # loc-strings
	"tinta_fugaz": {"n": "Tinta Fugaz", "d": "La primera carta de cada turno se Agota y robas 1. No se Agota si en el combate tienes 5 cartas o menos, contándola a ella y sin contar estados ni maldiciones. Si la carta es un estado o una maldición, siempre se Agota."},   # loc-strings
	"contrapunto": {"n": "Contrapunto", "d": "No puedes jugar seguidas dos cartas del mismo tipo en un turno. Robas 1 carta más por turno."},   # loc-strings
	"bolsa_llena": {"n": "Mecenazgo", "d": "Los combates no ofrecen cartas, pero dan el doble de oro. Empiezas con 250 de oro."},   # loc-strings
}

const MAX_PLAYS := 3
const START_GOLD := 250
const INK_FLOOR := 5


static func active(G) -> String:
	if G == null or not DB.extra:
		return ""
	var id = G.get("chal", "")
	return id if id is String and DEFS.has(id) else ""


static func title(G) -> String:
	var id := active(G)
	return DEFS[id].n if id != "" else ""


static func sanitize(G) -> void:
	if G.has("chal") and not (G.chal is String and DEFS.has(G.chal)):
		G.erase("chal")


## Al crear la partida, con el mazo inicial ya hecho.
static func start(G, id) -> void:
	if not DB.extra or not (id is String) or not DEFS.has(id):
		return
	G["chal"] = id
	match id:
		"lengua_comun":
			var ups: Array = G.deck.filter(func(c): return Eng.can_upgrade(c))
			for c in Eng.shuffle(G, ups).slice(0, 3):
				c.up = true
		"bolsa_llena":
			G.gold = START_GOLD


## `c` acaba de entrar en el mazo.
static func on_gain(G, c: Dictionary) -> void:
	if active(G) != "breve" or DB.cards[c.id].type in ["curse", "status"]:
		return
	for i in G.deck.size():
		var x: Dictionary = G.deck[i]
		if x.uid != c.uid and not (DB.cards[x.id].type in ["curse", "status"]):
			G.deck.remove_at(i)
			return


static func on_combat_start(C) -> void:
	match active(C.G):
		"tres_voces": C.maxEnergy += 1
		"contrapunto": C.extraDraw += 1


## Motivo por el que el reto impide jugar la carta; "" si la permite.
static func blocks(C, d: Dictionary) -> String:
	match active(C.G):
		"tres_voces":
			if C.playedThisTurn >= MAX_PLAYS:
				return DB.tl("Tres Voces: ya has jugado 3 cartas este turno.")
		"contrapunto":
			if C.playedThisTurn > 0 and C.get("lastType", "") == d.type:
				return DB.tl("Contrapunto: la carta anterior era del mismo tipo.")
	return ""


## ¿Es la carta a la que se aplica Tinta Fugaz? Se consulta con la carta ya contada en playedThisTurn.
static func is_fleeting(C) -> bool:
	return active(C.G) == "tinta_fugaz" and C.playedThisTurn == 1


## ¿Agota Tinta Fugaz la carta que se está jugando? No, si con ella quedan INK_FLOOR o menos en el combate. Los estados y
## maldiciones no cuentan: un mazo con solo Heridas tampoco tiene salida.
static func ink_exhausts(C, inst: Dictionary) -> bool:
	var useful := func(c): return not (DB.cards[c.id].type in ["curse", "status"])
	if not useful.call(inst):
		return true
	var n := 1
	for pile in [C.hand, C.draw, C.discard]:
		n += pile.filter(useful).size()
	return n > INK_FLOOR


static func on_reward(G, rew: Dictionary) -> void:
	if active(G) == "bolsa_llena":
		rew.gold *= 2
		rew.cards = []


static func beaten(s: Dictionary, id: String, ch: String) -> bool:
	return int(s.get("chal_%s_%s" % [id, ch], 0)) > 0


## Musas que ya han superado el reto.
static func beaten_by(s: Dictionary, id: String) -> Array:
	return DB.playable().filter(func(ch): return beaten(s, id, ch))


## Anota la victoria en las estadísticas de Meta (una vez por partida, sin modo fácil).
static func record(s: Dictionary, G, won: bool) -> void:
	var id := active(G)
	if not won or id == "" or G.get("easy", false):
		return
	for k in ["chal_%s_%s" % [id, G.char], "chalid_" + id]:
		s[k] = int(s.get(k, 0)) + 1
