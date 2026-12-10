extends Node
## Teclas remapeables: cada acción queda con una tecla única aunque el perfil guardado traiga teclas hoy reservadas
## (el 0 de un perfil antiguo) o repetidas. Uso: godot --headless --path . res://tests/keys_test.tscn

var _ok := 0
var _fail := 0


func _check(c: bool, m: String) -> void:
	if c:
		_ok += 1
	else:
		_fail += 1
		print("FALLA ", m)


func _unique(r: Dictionary) -> bool:
	var seen := {}
	for id in r.keys():
		if seen.has(r[id]) or r[id] in Main.KEYS_RESERVED:
			return false
		seen[r[id]] = true
	return r.size() == Main.KEY_ACTIONS.size()


func _ready() -> void:
	var def := Main.resolved_keys({})
	_check(_unique(def), "sin perfil: teclas únicas")
	for a in Main.KEY_ACTIONS:
		_check(def[a[0]] == a[2], "sin perfil: %s = tecla por defecto" % a[0])
	# perfil del revisor: terminar_turno=0 (hoy reservada) y robo=E (la de defecto de terminar_turno)
	var r1 := Main.resolved_keys({"terminar_turno": KEY_0, "robo": KEY_E})
	_check(_unique(r1), "terminar_turno=0 + robo=E: teclas únicas (%s)" % str(r1))
	_check(r1["robo"] == KEY_E, "robo conserva la E elegida por el jugador")
	_check(r1["terminar_turno"] != KEY_E and r1["terminar_turno"] != KEY_0, "terminar_turno no se queda con la E ni con el 0")
	# dos conflictos a la vez: 0 reservado en dos acciones y dos acciones con la misma tecla
	var r2 := Main.resolved_keys({"terminar_turno": KEY_0, "robo": KEY_E, "descarte": KEY_0, "agotadas": KEY_Q, "pocion_1": KEY_Q, "deshacer": KEY_M})
	_check(_unique(r2), "dos conflictos a la vez: teclas únicas (%s)" % str(r2))
	_check(r2["robo"] == KEY_E and r2["deshacer"] == KEY_M, "las elecciones válidas del jugador se conservan")
	_check((r2["agotadas"] == KEY_Q) != (r2["pocion_1"] == KEY_Q), "de dos acciones con la misma tecla, solo una la conserva")
	# key_of usa lo mismo y no devuelve reservadas
	Meta.settings["keys"] = {"terminar_turno": KEY_0, "robo": KEY_E}
	var seen := {}
	for a in Main.KEY_ACTIONS:
		var k := Main.key_of(a[0])
		_check(not seen.has(k) and not (k in Main.KEYS_RESERVED), "key_of(%s) único y no reservada" % a[0])
		seen[k] = true
	Meta.settings["keys"] = {}
	print("RESULTADO: %d ok, %d fallan" % [_ok, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
