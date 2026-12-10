extends Node
## Texto de TODAS las cartas (normales y mejoradas) en ES y EN, sin combate y con combate (estados activos,
## orbes, Osty, 1 y varios enemigos): busca BBCode sin cerrar, rutas res://, marcadores {} / %s sin sustituir,
## "null", decimales sueltos (1.0, 0.5), claves internas (camelCase) y texto vacío. También Dlg.upgrade_note.
## Uso: godot --headless --path . res://tests/card_text_test.tscn

var fails := 0
var checks := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		if fails <= 60:
			print("FALLA: ", msg)


## Devuelve el problema del texto o "".
func _problem(t: String, plain_only: bool = false) -> String:
	if t.strip_edges() == "":
		return "vacío"
	if plain_only and (t.contains("[") or t.contains("]")):
		return "BBCode en un texto plano"
	# las líneas de carta van a un RichTextLabel: un icono [img] con ruta de assets/icons es legítimo
	t = RegEx.create_from_string("\\[img=\\d+x\\d+\\]res://assets/icons/[a-z_]+\\.webp\\[/img\\]").sub(t, "#", true)
	for bad in ["res://", ".webp", ".png", "%s", "%d", "{", "}", "<null>", "Object", "Dictionary"]:
		if t.contains(bad):
			return "contiene '%s'" % bad
	if RegEx.create_from_string("\\b(null|nan|inf|-?inf)\\b").search(t.to_lower()) != null:
		return "null/nan/inf"
	var rx_dec := RegEx.create_from_string("(^|[^\\d])\\d+\\.\\d+($|[^\\d])")
	if rx_dec.search(t) != null:
		return "decimal suelto"
	var rx_key := RegEx.create_from_string("\\b[a-z]+[A-Z][A-Za-z]*\\b")   # camelCase interno (dmgPerOrb…)
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(t, "", true)
	var m := rx_key.search(plain)
	if m != null:
		return "clave interna '%s'" % m.get_string()
	# BBCode equilibrado
	for tag in ["b", "i", "color", "img", "url"]:
		var o := RegEx.create_from_string("\\[%s[ =\\]]" % tag).search_all(t).size()
		var c := t.count("[/%s]" % tag)
		if o != c:
			return "[%s] sin cerrar (%d abre, %d cierra)" % [tag, o, c]
	var depth := 0
	for ch in t:
		if ch == "[": depth += 1
		elif ch == "]": depth -= 1
		if depth < 0 or depth > 1:
			return "corchetes desbalanceados"
	if depth != 0:
		return "corchetes desbalanceados"
	return ""


func _ctx(G: Dictionary, n_enemies: int) -> Dictionary:
	var ids := ["crab", "crab", "crab", "crab"].slice(0, n_enemies)
	var C := Eng.start_combat(G, ids, {})
	for k in ["wind", "strength", "dexterity", "weak", "vulnerable", "frail", "poison", "glow", "heat", "focus"]:
		if DB.st.has(k):
			C.pl.status[k] = 3 if k != "weak" else 2
	C.pl.block = 5
	for e in C.enemies:
		e.status["vulnerable"] = 2
		e.status["poison"] = 4
		e.status["glow"] = 1
	for t in DB.orb.keys().slice(0, 3):
		C.orbs.append({"t": t, "v": 2})
	return C


func _scan(lang: String) -> void:
	var G := Eng.new_run("irene", {"seed": 7})
	var combats := {"fuera": null, "1 enemigo": _ctx(G, 1), "3 enemigos": _ctx(G, 3)}
	var neg := _ctx(G, 1)
	neg.pl.status["strength"] = -2
	neg.pl.status["dexterity"] = -1
	combats["fuerza negativa"] = neg
	var n := 0
	for id in DB.cards.keys():
		for up in [false, true]:
			if up and DB.cards[id].up.is_empty():
				continue
			var d := Eng.card_def({"id": id, "up": up})
			for cname in combats.keys():
				var C = combats[cname]
				var r := CardText.lines(d, C)
				n += 1
				for ln in r.lines:
					var p := _problem(ln)
					ok(p == "", "[%s] %s%s (%s): %s -> %s" % [lang, id, "+" if up else "", cname, p, ln])
				ok(r.lines.size() > 0 or d.type in ["status", "curse"] or d.get("desc", "") != "", "[%s] %s sin líneas (%s)" % [lang, id, cname])
				ok(CardText.glossary_tip(r.kws) is String and _problem(CardText.glossary_tip(r.kws)) in ["", "vacío"], "[%s] glosario %s: %s" % [lang, id, _problem(CardText.glossary_tip(r.kws))])
			var nm := String(d.name)
			ok(nm.strip_edges() != "" and not nm.contains("res://") and not nm.contains("_"), "[%s] nombre de %s: '%s'" % [lang, id, nm])
			ok(str(d.cost) != "" and (Eng.is_x(d.cost) or int(d.cost) >= -1), "[%s] coste de %s: %s" % [lang, id, str(d.cost)])
		if Eng.can_upgrade({"id": id, "up": false}):
			var note := Dlg.upgrade_note({"id": id, "up": false})
			var p2 := _problem(note, true)
			ok(p2 == "", "[%s] upgrade_note %s: %s -> %s" % [lang, id, p2, note])
	print("[%s] %d combinaciones carta x contexto" % [lang, n])


func _ready() -> void:
	TranslationServer.set_locale("es")
	DB.load_all()
	Progress.defs()
	Loc.load_translations()
	for lang in ["es", "en"]:
		Loc.set_lang(lang, {})
		_scan(lang)
	Loc.set_lang("es", {})
	print("RESULTADO: %d ok, %d fallan" % [checks - fails, fails])
	get_tree().quit(0 if fails == 0 else 1)
