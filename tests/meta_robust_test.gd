extends Node
## Guardado y progreso ante archivos corruptos, antiguos o con ids que ya no existen.
## Uso: XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/meta_robust_test.tscn

var fails := 0
var checks := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLA: ", msg)


func dump(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text)


func _good_run() -> Dictionary:
	var G := Eng.new_run("selene", {"seed": 321})
	G.map = RunGen.gen_map(G)
	G.pos = G.map.rows[0][0]
	G.pos.visited = true
	return G


func _ready() -> void:
	Meta.clear_save()
	# --- save válido como JSON pero que no es una partida ---
	for junk in ["[1,2,3]", "5", "null", "{}", "{\"_epoch\":\"godot1\"}", "{\"_epoch\":\"godot1\",\"char\":\"selene\"}"]:
		dump(Meta.SAVE_PATH, junk)
		ok(Meta.load_run() == null, "load_run con %s devuelve null sin romper" % junk)
		ok(not Meta.has_save(), "has_save con %s es false" % junk)
	Meta.clear_save()

	# --- el principal tiene forma rota pero el .bak es bueno ---
	var G := _good_run()
	Meta.save_run(G)
	Meta.save_run(G)   # deja .bak
	var txt := FileAccess.get_file_as_string(Meta.SAVE_PATH)
	var d = JSON.parse_string(txt)
	d.map.rows[0][0].next = [99]   # índice fuera de la fila siguiente
	dump(Meta.SAVE_PATH, JSON.stringify(d))
	var H = Meta.load_run()
	ok(H != null, "enlace de mapa roto: cae en el .bak")
	Meta.clear_save()

	# --- ids que ya no existen y tipos tras JSON ---
	Meta.save_run(G)
	d = JSON.parse_string(FileAccess.get_file_as_string(Meta.SAVE_PATH))
	d.deck.append({"uid": 9001, "id": "carta_que_ya_no_existe", "up": false})
	d.relics.append("reliquia_fantasma")
	d.potions[0] = "pocion_fantasma"
	d["favor"] = {"id": "favor_fantasma", "act": 1}
	d["perm"] = {"strength": 2.0}
	d.erase("onceEvents")
	d.erase("removed")
	dump(Meta.SAVE_PATH, JSON.stringify(d))
	var L = Meta.load_run()
	ok(L != null, "partida con ids desconocidos carga")
	if L != null:
		ok(L.deck.all(func(c): return DB.cards.has(c.id)), "cartas desconocidas descartadas")
		ok(L.relics.all(func(r): return DB.relics.has(r)), "reliquias desconocidas descartadas")
		ok(L.potions[0] == null, "poción desconocida vaciada")
		ok(not L.has("favor"), "favor desconocido descartado")
		ok(L.perm.strength is int and L.perm.strength == 2, "G.perm vuelve como int")
		ok(L.onceEvents == [] and L.removed == 0, "claves ausentes repuestas")
		var C := Eng.start_combat(L, ["dockrat"])
		ok(C.over == "", "se puede empezar un combate con la partida cargada")
	Meta.clear_save()

	# --- meta.json con tipos cambiados ---
	Meta.data["s"] = "roto"
	Meta.data["history"] = [5, {"char": "selene", "win": true}, "x"]
	Meta.data["daily"] = {"2026-01-01": 4, "2026-01-02": {"tries": 1, "win": true}}
	Meta.data["nmBy"] = {"selene": "alto"}
	Meta.data["relics"] = null
	Meta._sanitize_types()
	ok(Meta.data.s is Dictionary and Meta.data.nmBy.is_empty() and Meta.data.relics is Array, "tipos de meta repuestos")
	ok(Meta.history().size() == 1 and Meta.data.daily.size() == 1, "historial y diario sin entradas ajenas")
	Meta.add("kills", 1)   # no debe romper
	ok(Meta.data.s.kills == 1, "Meta.add tras sanear")
	print("META_ROBUST ", checks, " comprobaciones, ", fails, " fallan")
	get_tree().quit(0 if fails == 0 else 1)
