class_name EnemyView
extends Control
## Un enemigo en combate: intención, imagen animada, barra de vida, nombre y estados.

signal clicked(view)

const ENEMY_SCALE := 1.3
## Enemigos cuyo arte mira a la derecha: se voltean para que miren a la musa (izquierda).
const FLIP := ["dockrat", "vinelasher", "crab"]
const MV := {"dockrat": "skitter", "minicrab": "skitter", "slime": "slither", "honeyslime": "slither", "crab": "stomp", "crabking": "stomp", "thornbeast": "stomp",
	"mossgolem": "stomp", "chainwarden": "stomp", "beetle": "stomp", "royalguard": "stomp", "stag": "stomp", "ghostpirate": "hover", "jelly": "hover", "wasp": "hover",
	"drone": "hover", "nurse": "hover", "queen": "hover", "hivemind": "hover", "tentacle": "sway", "sporecap": "sway", "vinelasher": "sway", "sprout": "sway",
	"treant": "sway", "rootmother": "sway", "dryad": "sway",
	# Oleada 2
	"eel": "sway", "sirena": "hover", "drowncaptain": "stomp", "brambwolf": "skitter", "mantis": "sway", "mycelking": "stomp",
	"workerbee": "stomp", "hornet": "hover", "waxcolossus": "stomp"}
const EMOJI := {"dockrat": "🐀", "slime": "🟢", "crab": "🦀", "jelly": "🪼", "ghostpirate": "👻", "minicrab": "🦀", "chainwarden": "⛓️", "tentacle": "🐙", "crabking": "🦀",
	"sporecap": "🍄", "vinelasher": "🌿", "thornbeast": "🐗", "mossgolem": "🗿", "dryad": "🌳", "sprout": "🌱", "treant": "🌲", "stag": "🦌", "rootmother": "🌳", "drone": "🐝",
	"wasp": "🐝", "honeyslime": "🍯", "nurse": "🐛", "beetle": "🪲", "royalguard": "🛡️", "hivemind": "🧠", "queen": "👑",
	"eel": "🐍", "sirena": "🧜", "drowncaptain": "🏴‍☠️", "brambwolf": "🐺", "mantis": "🦗", "mycelking": "🍄", "workerbee": "🐝",
	"hornet": "🐝", "waxcolossus": "🕯️"}

var e: Dictionary
var eh := 150.0
var img_w := 150.0
var body: Control
var img: Control
var hp_bar: HpBar
var block_badge: Panel
var block_lbl: Label
var name_lbl: Label
var intent_box: Control
var status_box: HFlowContainer
var _view_w := 150.0   ## ancho de la vista
var slot_w := 0.0
var _name_size := 15
const STATUS_MAX_H := 48.0
var target_icon: Control
var dying := false
var _idle_tw: Tween
var _bright := 1.0
var rest := Vector2.ZERO   ## posición de reposo del cuerpo: todas las animaciones vuelven a ella (no a la posición de mitad de animación)
var _x_tw: Tween
var _y_tw: Tween
var _intent_txt := ""   ## resumen de la intención (para el tooltip del cuerpo)
var _phase2 := false    ## retrato de fase 2 ya aplicado (Fase 4)
var _intent_row: HBoxContainer   ## fila de la intención, creada una vez y rehacida solo si cambia su contenido
var _intent_sig := ""
var _status_sig := "#"   ## firma de las fichas de estado pintadas («#» = ninguna pintada aún)
var _phase2_path := ""   ## retrato de fase 2 pedido en segundo plano al montar la vista (jefes)


func setup(p_e: Dictionary, k: float) -> void:
	e = p_e
	var cap := 260.0 if e.def.tier == "boss" else (225.0 if e.def.tier == "elite" else 190.0)
	eh = roundf(minf(e.def.h * 0.85, cap) * k * 0.65 * ENEMY_SCALE)
	var tex := UIK.tex("res://assets/enemies/%s.webp" % e.id)
	img_w = eh * 0.9
	if tex != null:
		img_w = eh * tex.get_width() / tex.get_height()
	var w := maxf(190.0, img_w + 20.0)
	var name_h := roundf(22.0 * UIK.text_scale)
	var hp_h := roundf(18.0 * minf(UIK.text_scale, 1.22))
	custom_minimum_size = Vector2(w, 68 + eh + 6 + hp_h + 6 + name_h + 36)
	size = custom_minimum_size
	pivot_offset = Vector2(size.x / 2.0, size.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# intención (arriba)
	intent_box = Control.new()
	intent_box.position = Vector2(0, 0)
	intent_box.size = Vector2(w, 68)
	intent_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(intent_box)
	# cuerpo
	body = Control.new()
	body.position = Vector2((w - img_w) / 2.0, 72)
	body.size = Vector2(img_w, eh)
	rest = body.position
	body.pivot_offset = Vector2(img_w / 2.0, eh)
	body.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(body)
	var shadow := TextureRect.new()
	shadow.texture = UIK.grad_tex([[0.0, Color(0, 0, 0, 0.8)], [1.0, Color(0, 0, 0, 0)]])
	var gs := GradientTexture2D.new()
	gs.gradient = Gradient.new()
	gs.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0)])
	gs.fill = GradientTexture2D.FILL_RADIAL
	gs.fill_from = Vector2(0.5, 0.5)
	gs.fill_to = Vector2(1.0, 0.5)
	gs.width = 64
	gs.height = 64
	shadow.texture = gs
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_SCALE
	shadow.size = Vector2(img_w * 0.9, 22)
	shadow.position = Vector2(img_w * 0.05, eh - 14)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(shadow)
	if tex != null:
		var t := TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.size = Vector2(img_w, eh)
		t.flip_h = e.id in FLIP
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(t)
		img = t
	else:
		var l := UIK.label(EMOJI.get(e.id, "👾"), int(eh * 0.6), Color.WHITE, "sans", HORIZONTAL_ALIGNMENT_CENTER)
		l.size = Vector2(img_w, eh)
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		body.add_child(l)
		img = l
	body.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit(self))
	target_icon = Icons.rect("ui", "target", 48)
	target_icon.position = Vector2((img_w - 48) / 2.0, eh * 0.3)
	target_icon.pivot_offset = Vector2(24, 24)
	target_icon.visible = false
	body.add_child(target_icon)
	# barra
	var by := 72.0 + eh + 6.0
	hp_bar = HpBar.new(150, hp_h)
	hp_bar.font_size = mini(16, UIK.ts(13))
	hp_bar.position = Vector2((w - 150) / 2.0, by)
	add_child(hp_bar)
	var bsz := roundf(38.0 * minf(UIK.text_scale, 1.2))
	block_badge = Panel.new()
	block_badge.size = Vector2(bsz, bsz)
	block_badge.position = Vector2((w - 150) / 2.0 - bsz * 0.32, by + (hp_h - bsz) / 2.0)
	block_badge.add_theme_stylebox_override("panel", _block_style())
	block_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block_badge.visible = false
	block_lbl = UIK.label("", 19, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	block_lbl.size = Vector2(bsz, bsz)
	block_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIK.outlined(block_lbl, 4)
	block_badge.add_child(block_lbl)
	add_child(block_badge)
	name_lbl = UIK.label(e.name, 15, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	UIK.outlined(name_lbl, 5)
	# nombres largos («Contramaestre Espectral» con 3 enemigos): la fuente baja antes de fijar el tamaño,
	# así la etiqueta no crece por encima del ancho de la vista (el contorno también ocupa)
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_size = name_lbl.get_theme_font_size("font_size")
	UIK.fit_title(name_lbl, w - 10.0, 11)
	# anclada a lo ancho de la vista: si su mínimo cambia al entrar en el árbol, Godot la recoloca a partir
	# de las anclas (no se queda con un ancho mayor que la vista, como pasaba con size fijo)
	name_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	name_lbl.offset_left = 0
	name_lbl.offset_right = 0
	name_lbl.offset_top = by + hp_h + 4.0
	name_lbl.offset_bottom = by + hp_h + 4.0 + name_h
	name_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if e.def.tier == "boss":
		name_lbl.add_theme_color_override("font_color", Color("#ff9aa0"))
	elif e.def.tier == "elite":
		name_lbl.add_theme_color_override("font_color", Color("#ffcf80"))
	add_child(name_lbl)
	status_box = HFlowContainer.new()
	status_box.position = Vector2(0, by + hp_h + 6.0 + name_h)
	status_box.size = Vector2(w, 34)
	_view_w = w
	status_box.alignment = FlowContainer.ALIGNMENT_CENTER
	status_box.add_theme_constant_override("h_separation", 4)
	status_box.add_theme_constant_override("v_separation", 3)
	status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_box)
	_start_idle()
	# retrato de fase 2 de los jefes: se carga en segundo plano ya (antes, load() en el golpe que abre la fase 2:
	# ~4 ms de lectura y subida de textura en el mismo fotograma del rótulo y la sacudida)
	var p2 := "res://assets/enemies/%s_fase2.webp" % e.id
	if e.def.tier == "boss" and ResourceLoader.exists(p2) \
			and ResourceLoader.load_threaded_request(p2) == OK:
		_phase2_path = p2


func _exit_tree() -> void:
	# la carga en segundo plano que no llegó a usarse se recoge (si no, el cargador la retiene hasta salir);
	# si aún está en curso (combate muy corto), load_threaded_get espera a que termine
	if _phase2_path != "":
		var st := ResourceLoader.load_threaded_get_status(_phase2_path)
		if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(_phase2_path)
		_phase2_path = ""


static func _block_style() -> StyleBoxFlat:
	var s := UIK.stylebox(Color("#3b83d6"), Color("#dff0ff"), 2, 19, 4)
	return s


func _start_idle() -> void:
	var kind: String = MV.get(e.id, "sway")
	if _idle_tw and _idle_tw.is_valid():
		_idle_tw.kill()
	body.rotation = 0.0
	body.scale = Vector2.ONE
	var ph := randf() * 1.5
	_idle_tw = body.create_tween().set_loops()
	match kind:
		"skitter":
			_idle_tw.tween_property(body, "position:y", rest.y - 6, 0.18 + ph * 0.05).set_trans(Tween.TRANS_SINE)
			_idle_tw.tween_property(body, "position:y", rest.y, 0.18).set_trans(Tween.TRANS_SINE)
			_idle_tw.tween_interval(0.35 + ph * 0.3)
		"slither":
			_idle_tw.tween_property(body, "scale", Vector2(1.05, 0.95), 1.2 + ph * 0.2).set_trans(Tween.TRANS_SINE)
			_idle_tw.tween_property(body, "scale", Vector2(0.97, 1.04), 1.2 + ph * 0.2).set_trans(Tween.TRANS_SINE)
		"stomp":
			_idle_tw.tween_property(body, "scale", Vector2(1.02, 0.975), 1.4 + ph * 0.2).set_trans(Tween.TRANS_SINE)
			_idle_tw.tween_property(body, "scale", Vector2(0.99, 1.02), 1.4 + ph * 0.2).set_trans(Tween.TRANS_SINE)
		"hover":
			_idle_tw.tween_property(body, "position:y", rest.y - 12, 1.1 + ph * 0.2).set_trans(Tween.TRANS_SINE)
			_idle_tw.tween_property(body, "position:y", rest.y + 2, 1.1 + ph * 0.2).set_trans(Tween.TRANS_SINE)
		_:
			_idle_tw.tween_property(body, "rotation", deg_to_rad(2.2), 1.5 + ph * 0.3).set_trans(Tween.TRANS_SINE)
			_idle_tw.tween_property(body, "rotation", deg_to_rad(-2.2), 1.5 + ph * 0.3).set_trans(Tween.TRANS_SINE)


func body_center() -> Vector2:
	return body.global_position + Vector2(img_w / 2.0, eh * 0.4)


func refresh(C) -> void:
	var _pt := UIK.prof_t()
	if e.hp > 0:
		_check_phase2()
		_rebuild_intent(C)
		block_badge.visible = e.block > 0
		block_lbl.text = str(e.block)
		_rebuild_status()
	else:
		for c in intent_box.get_children():
			c.queue_free()
		for c in status_box.get_children():
			c.queue_free()
		_status_sig = "#"
		block_badge.visible = false
	hp_bar.set_values(e.hp, e.maxHp)
	UIK.prof_add("EnemyView.refresh", _pt)


## Fase 4 · al entrar en fase 2 usa el retrato <id>_fase2.webp si existe; si no, conserva el original.
func _check_phase2() -> void:
	if _phase2 or int(e.get("phase", 1)) < 2 or not (img is TextureRect):
		return
	var tex: Texture2D = null
	if _phase2_path != "":
		# pedido al montar la vista: ya está cargado (si no, espera aquí lo que le falte, como hacía load)
		tex = ResourceLoader.load_threaded_get(_phase2_path) as Texture2D
		_phase2_path = ""
	else:
		tex = UIK.tex("res://assets/enemies/%s_fase2.webp" % e.id)
	if tex == null:
		return
	_phase2 = true
	img.texture = tex


func _rebuild_status() -> void:
	var _pt := UIK.prof_t()
	# solo se actualiza si cambió algún estado; cuando solo cambia el valor de un estado activo, se actualiza in-place
	var sig := status_sig(e.status)
	if sig == _status_sig:
		UIK.prof_add("EnemyView._rebuild_status", _pt)
		return
	_status_sig = sig
	sync_status_box(status_box, e.status)
	_fit_status()
	UIK.prof_add("EnemyView._rebuild_status", _pt)


## Fichas de estado del enemigo: hasta 2 filas y 48 px de alto (así nunca llegan al botón de fin de turno ni a la
## mano), sobre el ancho del hueco que le toca (`slot_w`). Se encogen hasta 0,7; lo que aun así no cabe pasa a una
## ficha «+N» con su tooltip (y la lista completa sigue disponible con la inspección).
func _fit_status() -> void:
	var w := slot_w if slot_w > 0.0 else _view_w
	fit_status_box(status_box, w, _view_w / 2.0, 2, 0.7, STATUS_MAX_H)


## Hueco horizontal que le toca en la fila de enemigos (lo fija la pantalla de combate); 0 = el ancho de la vista.
func set_slot_w(w: float) -> void:
	if not is_equal_approx(slot_w, w):
		slot_w = w
		_fit_name()
		if status_box != null and is_instance_valid(status_box):
			_fit_status()


## El nombre se ciñe al hueco del enemigo: primero baja la fuente (mínimo 11) y, si aun así no cabe, puntos suspensivos
## (el tooltip y la inspección siguen dando el nombre entero).
func _fit_name() -> void:
	if name_lbl == null or not is_instance_valid(name_lbl):
		return
	var avail := minf((slot_w if slot_w > 0.0 else _view_w) - 8.0, _view_w)
	name_lbl.offset_left = (_view_w - avail) / 2.0
	name_lbl.offset_right = -(_view_w - avail) / 2.0
	name_lbl.add_theme_font_size_override("font_size", _name_size)
	UIK.fit_title(name_lbl, avail - 6.0, 10)


## Orden de las fichas: primero lo que cambia el daño de este turno, luego el resto en el orden del diccionario.
const STATUS_FIRST := ["vulnerable", "weak", "strength", "frail", "thorns", "poison"]


static func status_order(st: Dictionary) -> Array:
	var out := []
	for k in STATUS_FIRST:
		if st.has(k):
			out.append(k)
	for k in st.keys():
		if not (k in STATUS_FIRST):
			out.append(k)
	return out


## Ajusta una caja de fichas (HFlowContainer) a `rows` filas y `max_h` de alto: elige la mayor escala (1 a min_sc) en la
## que caben todas; si ni con min_sc, muestra cap-1 fichas y un «+N». `cx` es el centro horizontal, `w` el ancho de diseño.
static func fit_status_box(box: Control, w: float, cx: float, rows: int, min_sc: float, max_h: float = INF) -> void:
	var chips := []
	for c in box.get_children():
		if c.has_meta("st_more"):
			box.remove_child(c)
			c.queue_free()
		elif c.has_meta("st_key") and not c.is_queued_for_deletion():
			c.visible = true
			chips.append(c)
	var n := chips.size()
	var sc := 1.0
	var cap := n
	if n > 0:
		var cw := 0.0
		var ch := 0.0
		for c in chips:
			var ms: Vector2 = (c as Control).get_combined_minimum_size()
			cw = maxf(cw, maxf(ms.x, (c as Control).size.x))
			ch = maxf(ch, maxf(ms.y, (c as Control).size.y))
		var chosen := false
		for cand in [1.0, 0.85, 0.7, 0.55]:
			if cand < min_sc - 0.001:
				continue
			sc = cand
			var per_row := maxi(int(floorf((w / sc + 4.0) / (cw + 4.0))), 1)
			var rows_ok := mini(rows, maxi(int(floorf((max_h / sc + 3.0) / (ch + 3.0))), 1))
			cap = per_row * rows_ok
			if n <= cap:
				chosen = true
				break
		if not chosen:
			var hidden := []
			for i in range(maxi(cap - 1, 0), n):
				chips[i].visible = false
				hidden.append("%s %d" % [Eng.st_name(chips[i].get_meta("st_key")), chips[i].get_meta("st_val")])
			var more := UIK.label("+%d" % hidden.size(), 15, Color("#f0cf7a"), "bold")
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", _chip_style(false))
			p.add_child(more)
			p.set_meta("st_more", true)
			UIK.tip(p, "\n".join(hidden))
			box.add_child(p)
	box.scale = Vector2(sc, sc)
	box.size = Vector2(w / sc, 34)
	box.pivot_offset = Vector2(w / sc / 2.0, 0.0)
	box.position.x = cx - w / sc / 2.0


## Firma de lo que pintan las fichas de estado (las que se ven: valor distinto de 0 y estado conocido, en orden).
static func status_sig(st: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in st.keys():
		var v: int = st[k]
		if v != 0 and DB.st.has(k):
			parts.append("%s:%d" % [k, v])
	return ",".join(parts)


static var _chip_sb_bad: StyleBoxFlat
static var _chip_sb_good: StyleBoxFlat


static func _chip_style(bad: bool) -> StyleBoxFlat:
	if bad:
		if _chip_sb_bad == null:
			_chip_sb_bad = UIK.stylebox(Color(0, 0, 0, 0.66), Color("#ff6a74", 0.66), 1, 14, 0)
			_chip_sb_bad.content_margin_left = 6; _chip_sb_bad.content_margin_right = 7
			_chip_sb_bad.content_margin_top = 1; _chip_sb_bad.content_margin_bottom = 1
		return _chip_sb_bad
	if _chip_sb_good == null:
		_chip_sb_good = UIK.stylebox(Color(0, 0, 0, 0.66), Color("#7ef0a0", 0.66), 1, 14, 0)
		_chip_sb_good.content_margin_left = 6; _chip_sb_good.content_margin_right = 7
		_chip_sb_good.content_margin_top = 1; _chip_sb_good.content_margin_bottom = 1
	return _chip_sb_good


static func status_chip(k: String, v: int) -> Control:
	var has_ic := Icons.has("status", k)
	var bad := Eng.st_neg(k, v)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _chip_style(bad))
	var col := Color("#ffb3b9") if bad else Color("#c9ffd8")
	var lbl: Label
	if has_ic:
		var hb := Icons.with_text("status", k, str(v), 22, 15, col)
		lbl = hb.get_node("Text") as Label
		p.add_child(hb)
	else:
		lbl = UIK.label("%s%d" % [Eng.st_icon(k), v], 15, col, "bold")
		p.add_child(lbl)
	p.set_meta("st_key", k)
	p.set_meta("st_bad", bad)
	p.set_meta("st_has_ic", has_ic)
	p.set_meta("st_lbl", lbl)
	p.set_meta("st_val", v)
	UIK.tip(p, "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [Eng.st_name(k), Eng.st_desc(k, v)])
	return p


## Sincroniza las fichas de estado de un contenedor reutilizando los nodos existentes cuando solo cambia el valor.
static func sync_status_box(box: Control, st: Dictionary) -> void:
	var existing := {}
	for c in box.get_children():
		if not c.is_queued_for_deletion() and c.has_meta("st_key"):
			existing[c.get_meta("st_key")] = c
		else:
			c.queue_free()
	var kept := {}
	var idx := 0
	for k in status_order(st):
		var v: int = st[k]
		if v == 0 or not DB.st.has(k):
			continue
		var bad := Eng.st_neg(k, v)
		var chip: Control = existing.get(k)
		if chip != null and bool(chip.get_meta("st_bad", false)) == bad:
			kept[k] = true
			if int(chip.get_meta("st_val", 0)) != v:
				chip.set_meta("st_val", v)
				var lbl: Label = chip.get_meta("st_lbl")
				lbl.text = str(v) if bool(chip.get_meta("st_has_ic", true)) else ("%s%d" % [Eng.st_icon(k), v])
				UIK.tip(chip, "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [Eng.st_name(k), Eng.st_desc(k, v)])
			if chip.get_index() != idx:
				box.move_child(chip, idx)
		else:
			if chip != null:
				chip.queue_free()
			var nc := status_chip(k, v)
			box.add_child(nc)
			if nc.get_index() != idx:
				box.move_child(nc, idx)
		idx += 1
	for k in existing.keys():
		if not kept.has(k):
			var old: Control = existing[k]
			if is_instance_valid(old) and not old.is_queued_for_deletion():
				old.queue_free()


func _rebuild_intent(C) -> void:
	var _pt := UIK.prof_t()
	var it = e.intent
	if it == null:
		_clear_intent()
		UIK.prof_add("EnemyView._rebuild_intent", _pt)
		return
	# firma barata de lo que se pinta: si no cambió, no se reconstruye nada. Mientras la fase del jugador
	# lo golpea, el motor refresca la intención en cada golpe (p. ej. al romper el Cañonazo la deja
	# «¡Aturdido!» con el mismo contenido): antes cada uno de esos refrescos fabricaba un HBox y decenas de
	# nodos nuevos con su tooltip, y eso se veía como un tirón en cuanto hay golpes encadenados.
	var dmg := Eng.intent_damage(C, e) if it.get("dmg", 0) > 0 else 0
	var sig := "%s|%d|%s|%s|%s|%s|%s|%s|%s" % [it.name, dmg, it.get("hits", 1), it.get("block", 0), it.get("selfStr", 0),
		it.get("thorns", 0), str(it.get("apply", "")), str(it.get("add", "")), it.get("heal", 0) + it.get("healAll", 0) + (1 if it.has("summon") else 0)]
	if _intent_row != null and is_instance_valid(_intent_row) and _intent_row.get_parent() == intent_box and sig == _intent_sig:
		UIK.prof_add("EnemyView._rebuild_intent", _pt)
		return
	_intent_sig = sig
	_clear_intent()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.size = Vector2(intent_box.size.x, 64)
	var tips := []
	var parts := 0
	var atk: bool = it.get("dmg", 0) > 0
	if atk:
		var d := dmg
		var hits: int = it.get("hits", 1)
		row.add_child(_intent_icon("attack"))
		var n := UIK.label(str(d), 30, Color("#ffb0b6"), "bold")
		UIK.outlined(n, 6)
		row.add_child(n)
		if hits > 1:
			var hl := UIK.label("×%d" % hits, 18, Color("#ffffdd"), "bold")
			UIK.outlined(hl, 5)
			row.add_child(hl)
		tips.append(tr("Atacará por %d (%d veces).") % [d, hits] if hits > 1 else tr("Atacará por %d.") % d)
		parts += 1
	if it.get("block", 0):
		row.add_child(_intent_icon("block"))
		tips.append(tr("Ganará %d de Bloqueo.") % it.block)
		parts += 1
	if it.get("selfStr", 0) or it.get("thorns", 0):
		row.add_child(_intent_icon("buff"))
		tips.append((tr("Ganará %d de Fuerza.") % it.selfStr) if it.get("selfStr", 0) else (tr("Ganará %d de Espinas.") % it.thorns))
		parts += 1
	if it.has("apply"):
		row.add_child(_intent_icon("debuff"))
		var ap := []
		for k in it.apply.keys():
			ap.append("%d %s" % [it.apply[k], Eng.st_name(k)])
		tips.append(tr("Te aplicará: %s.") % ", ".join(ap))
		parts += 1
	if it.has("add"):
		row.add_child(_intent_icon("curse"))
		tips.append(tr("Añadirá %d %s a tu mazo.") % [it.add.n, DB.cards[it.add.id].name])
		parts += 1
	if it.get("heal", 0) or it.get("healAll", 0):
		row.add_child(_intent_icon("heal"))
		tips.append(tr("Curará."))
		parts += 1
	if it.has("summon"):
		row.add_child(_intent_icon("summon"))
		tips.append(tr("Invocará aliados."))
		parts += 1
	if parts == 0:
		row.add_child(_intent_icon("unknown"))
	intent_box.add_child(row)
	_intent_row = row
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	UIK.tip(row, "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [it.name, " ".join(tips)])
	_intent_txt = "[b]%s[/b]: %s" % [it.name, " ".join(tips)]
	# flota suavemente
	row.position.y = 0
	var tw := row.create_tween().set_loops()
	tw.tween_property(row, "position:y", -7.0, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(row, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	UIK.prof_add("EnemyView._rebuild_intent", _pt)


## Quita la fila de la intención (mata también su tween de flotación al liberarla).
func _clear_intent() -> void:
	_intent_row = null
	_intent_sig = ""
	for c in intent_box.get_children():
		c.queue_free()


## Tooltip del cuerpo: PV, Bloqueo, intención y cada mejora/penalización con su explicación.
func tip_text() -> String:
	if e.hp <= 0 or dying:
		return ""
	var col := "#ff9aa0" if e.def.tier == "boss" else ("#ffcf80" if e.def.tier == "elite" else "#f0cf7a")
	var t := "[b][color=%s]%s[/color][/b]\n[color=#d8d2e6]%s%s[/color]" % [col, e.name, tr("PV %d/%d") % [e.hp, e.maxHp], ("  ·  " + tr("Bloqueo %d") % e.block) if e.block > 0 else ""]
	if e.intent != null and _intent_txt != "":
		t += "\n[color=#ffb0b6]%s[/color] · %s" % [tr("Intención"), _intent_txt]
	var good := []
	var bad := []
	for k in e.status.keys():
		var v: int = e.status[k]
		if v == 0 or not DB.st.has(k):
			continue
		var ic: String = Icons.bb("status", k, 18) if Icons.has("status", k) else Eng.st_icon(k)
		var line := "%s [b]%s %d[/b] · %s" % [ic, Eng.st_name(k), v, Eng.st_desc(k, v)]
		(bad if Eng.st_neg(k, v) else good).append(line)
	if not good.is_empty():
		t += "\n\n[color=#7ef0a0]%s[/color]\n" % tr("Mejoras") + "\n".join(good)
	if not bad.is_empty():
		t += "\n\n[color=#ff8a94]%s[/color]\n" % tr("Penalizaciones") + "\n".join(bad)
	if good.is_empty() and bad.is_empty():
		t += "\n[color=#9a94ad]%s[/color]" % tr("Sin mejoras ni penalizaciones.")
	return t


func _intent_icon(id: String) -> Control:
	if Icons.has("intent", id):
		return Icons.rect("intent", id, 44)
	return UIK.label("?", 38)


func set_target_ok(on: bool) -> void:
	target_icon.visible = on
	body.modulate = Color(1.25, 1.2, 0.9) if on else Color.WHITE
	if on:
		var tw := target_icon.create_tween().set_loops()
		tw.tween_property(target_icon, "scale", Vector2(1.25, 1.25), 0.4)
		tw.tween_property(target_icon, "scale", Vector2.ONE, 0.4)


func set_target_cur(on: bool) -> void:
	name_lbl.add_theme_color_override("font_color", UIK.GOLD if on else Color.WHITE)
	scale = Vector2(1.06, 1.06) if on else Vector2.ONE


func _kill_x() -> void:
	if _x_tw and _x_tw.is_valid():
		_x_tw.kill()
	body.position.x = rest.x


## Destello (blanco → rojo → normal) y sacudida proporcional al golpe. strength 0 = solo destello.
func flash_hit(strength: float = 1.0, tint: Color = Color(2.6, 2.6, 2.6)) -> void:
	var tw := body.create_tween()
	body.modulate = tint
	tw.tween_property(body, "modulate", Color(1.6, 0.55, 0.55) if tint.g > 2.0 else tint.lerp(Color.WHITE, 0.4), 0.06)
	tw.tween_property(body, "modulate", Color.WHITE, 0.2)
	if strength <= 0.0 or Juice.calm():
		return
	_kill_x()
	var a := 12.0 * strength   # empuja hacia la derecha: lejos de la musa
	_x_tw = body.create_tween()
	_x_tw.tween_property(body, "position:x", rest.x + a, 0.04)
	_x_tw.tween_property(body, "position:x", rest.x - a * 0.7, 0.06)
	_x_tw.tween_property(body, "position:x", rest.x + a * 0.4, 0.06)
	_x_tw.tween_property(body, "position:x", rest.x, 0.07)


func act_attack() -> void:
	_kill_x()
	body.scale = Vector2.ONE
	_x_tw = body.create_tween()
	_x_tw.tween_property(body, "position:x", rest.x - 110, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_x_tw.parallel().tween_property(body, "scale", Vector2(1.12, 1.12), 0.16)
	_x_tw.tween_property(body, "position:x", rest.x, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_x_tw.parallel().tween_property(body, "scale", Vector2.ONE, 0.28)


func act_buff() -> void:
	if _y_tw and _y_tw.is_valid():
		_y_tw.kill()
	_y_tw = body.create_tween()
	_y_tw.tween_property(body, "position:y", rest.y - 30, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_y_tw.parallel().tween_property(body, "scale", Vector2(1.06, 1.06), 0.2)
	_y_tw.tween_property(body, "position:y", rest.y, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_y_tw.parallel().tween_property(body, "scale", Vector2.ONE, 0.25)


func die() -> void:
	dying = true
	if _idle_tw and _idle_tw.is_valid():
		_idle_tw.kill()
	_clear_intent()
	body.modulate = Color(3.0, 3.0, 3.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(body, "modulate", Color(0.2, 0.2, 0.2, 0.0), 0.8).set_delay(0.06)
	tw.tween_property(body, "position:y", rest.y + 30, 0.8)
	tw.tween_property(body, "scale", Vector2(0.8, 0.8), 0.8)
	tw.chain().tween_callback(func(): visible = false)


func spawn_in() -> void:
	modulate.a = 0.0
	scale = Vector2(0.3, 0.3)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.5)
	tw.tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
