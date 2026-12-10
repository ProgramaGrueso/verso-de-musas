class_name ChallengeDlg
extends RefCounted
## Elección de reto antes de empezar la partida, y los textos del reto y los pactos para la cabecera.

const W := 1000.0
const LIST_H := 500.0   # las 7 filas a la vez con el texto al 100 %; al 130 % cede sitio al título y se desplaza


## Devuelve el id elegido ("" = sin reto) o null si se cancela.
static func choose(current: String, ch: String):
	var o := Dlg._overlay()
	o.cancel_result = null
	var v := Dlg._center_col(o, 10)
	v.add_child(Dlg._title(Loc.t("Elige un reto"), 34))
	var sub := UIK.label(Loc.t("Un reto cambia las reglas de toda la partida. En modo fácil no cuenta como superado."), 16, UIK.DIM, "sans", HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(W, 0)
	v.add_child(sub)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(W, LIST_H - 200.0 * maxf(0.0, UIK.text_scale - 1.0))
	sc.follow_focus = true
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)
	v.add_child(sc)
	var btns := []
	var first: Button = null
	for id in [""] + Challenges.DEFS.keys():
		var b := _option(id, ch, id == current)
		b.pressed.connect(func(): o.close(id))
		list.add_child(b)
		btns.append(b)
		if id == current:
			first = b
	var cancel := UIK.button(Loc.t("Cancelar"), "red")
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(func(): o.close(null))
	v.add_child(cancel)
	btns.append(cancel)
	for i in btns.size():   # lista vertical para el mando y el teclado, también con filas fuera de la vista
		var up: Control = btns[maxi(0, i - 1)]
		var down: Control = btns[mini(btns.size() - 1, i + 1)]
		btns[i].focus_neighbor_top = up.get_path()
		btns[i].focus_neighbor_bottom = down.get_path()
		btns[i].focus_previous = up.get_path()
		btns[i].focus_next = down.get_path()
	(first if first != null else btns[0]).grab_focus.call_deferred()
	return await o.done


## Fila de un reto: nombre, regla y con quién se ha superado. El alto sigue al texto (también al 130 %).
static func _option(id: String, ch: String, on: bool) -> Button:
	var b := UIK.button("", "green" if on else "")
	b.name = "Chal_" + (id if id != "" else "none")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var txt := "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [Loc.t("Sin reto"), Loc.t("Las reglas de siempre.")]
	if id != "":
		var won := ""
		var by := Challenges.beaten_by(Meta.data.s, id)
		if not by.is_empty():
			var names := ", ".join(by.map(func(c): return DB.characters[c].name))
			won = "   [color=%s]%s[/color]" % ["#8bf0a4" if ch in by else ("#e6e0f5" if on else "#a79fc0"), Loc.t("Superado con: %s") % names]
		txt = "[b][color=#f0cf7a]%s[/color][/b]%s\n%s" % [Challenges.DEFS[id].n, won, Challenges.DEFS[id].d]
	var r := UIK.rich(txt, 17)
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = Vector2(20, 6)
	r.size = Vector2(W - 60, 0)
	r.custom_minimum_size.x = W - 60
	b.add_child(r)
	var fit := func():
		var h := r.get_content_height() + 14.0
		if not is_equal_approx(b.custom_minimum_size.y, h):
			b.set_meta("fit_min0", h)   # UIK.fit_button repone este mínimo al reajustar el botón
			b.custom_minimum_size.y = h
	r.minimum_size_changed.connect(fit)
	r.finished.connect(fit)
	b.ready.connect(fit, CONNECT_DEFERRED)
	return b


static func button_text(id: String) -> String:
	return Loc.t("Reto: %s") % (Challenges.DEFS[id].n if id != "" else Loc.t("ninguno"))


## Línea de la cabecera: el reto y, en combate, lo que cuenta su regla (C = combate en curso o null).
static func status_text(G, C) -> String:
	var id := Challenges.active(G)
	var out := button_text(id)
	if not (C is Dictionary) or C.is_empty():
		return out
	match id:
		"tres_voces":
			out += " · %d/%d" % [C.playedThisTurn, Challenges.MAX_PLAYS]
		"contrapunto":
			out += " · " + Loc.t("última: %s") % (CardText.TYPE_ES.get(C.get("lastType", ""), "—") if C.playedThisTurn > 0 else "—")
	return out


## Clave y líneas del retrato de la cabecera: reto activo y pactos pendientes.
static func who_lines(G) -> String:
	var out := ""
	var id := Challenges.active(G)
	if id != "":
		out += "\n[color=#ffb27a]%s[/color] %s" % [button_text(id), Challenges.DEFS[id].d]
	for l in Pacts.lines(G):
		out += "\n[color=#caa5ff]%s[/color]" % l
	return out
