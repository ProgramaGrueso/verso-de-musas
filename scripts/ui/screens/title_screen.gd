class_name TitleScreen
extends Control
## Menú principal.

const COL_W := 360.0   # columna estilizada: deja respirar el arte de la musa
const FIT_MARGIN := 6.0  # aire mínimo arriba y abajo de la columna cuando no cabe holgada

static var last_char := ""


func _ready() -> void:
	var chars := DB.playable()
	var ch: String = chars[randi() % chars.size()]
	if ch == last_char:
		ch = chars[(chars.find(ch) + 1 + randi() % (chars.size() - 1)) % chars.size()]
	last_char = ch
	var m: Dictionary = DB.characters[ch]
	var glow := Color(m.glow)
	var bg := TextureRect.new()
	bg.texture = UIK.tex("res://assets/ui/%s_select.webp" % ch)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = Vector2(1280, 720) * 1.06
	bg.position = Vector2(-38, -22)
	bg.pivot_offset = bg.size / 2
	add_child(bg)
	var tw := bg.create_tween().set_loops()
	tw.tween_property(bg, "position", Vector2(-10, -10), 14.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bg, "position", Vector2(-38, -22), 14.0).set_trans(Tween.TRANS_SINE)
	var sh := TextureRect.new()
	sh.texture = UIK.grad_tex([[0.0, Color(0, 0, 0, 0.92)], [0.34, Color(0, 0, 0, 0.66)], [0.62, Color(0, 0, 0, 0)]], true)
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.stretch_mode = TextureRect.STRETCH_SCALE
	UIK.full_rect(sh)
	add_child(sh)
	add_child(UIK.shade(0.0, 0.0))
	var sh2 := UIK.shade(0.0, 0.0)
	sh2.texture = UIK.grad_tex([[0.0, Color(0, 0, 0, 0)], [0.6, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.8)]])
	add_child(sh2)
	add_child(UIK.embers(glow))
	var save := Meta.has_save()
	# columna del menú: minimalista, tipografía limpia y acento lateral fino para que respire el arte
	var col := VBoxContainer.new()
	col.name = "Menu"
	col.position = Vector2(72, 0)
	col.size = Vector2(COL_W, 720)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var logo_fs := 76 if save else 82
	var logo := UIK.label("VERSO\nDE MUSAS", logo_fs, UIK.GOLD, "title")   # noloc: marca (logo), igual en todos los idiomas
	logo.add_theme_constant_override("line_spacing", -14)
	logo.add_theme_color_override("font_shadow_color", Color(glow, 0.7))
	logo.add_theme_constant_override("shadow_offset_x", 0)
	logo.add_theme_constant_override("shadow_offset_y", 4)
	UIK.outlined(logo, 7, Color(0.08, 0.04, 0.02))
	logo.set_meta("logo", true)
	col.add_child(logo)
	var sub := UIK.label(tr("MUSAS MÁGICAS DEL VERSO"), 15, Color("#e8dff5", 0.88), "bold")
	UIK.outlined(sub, 4)
	col.add_child(sub)
	# filete fino dorado que separa el título del menú
	var sep := TextureRect.new()
	sep.texture = UIK.grad_tex([[0.0, Color(UIK.GOLD, 0.85)], [0.7, Color(UIK.GOLD, 0.25)], [1.0, Color(UIK.GOLD, 0.0)]], true)
	sep.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sep.stretch_mode = TextureRect.STRETCH_SCALE
	sep.custom_minimum_size = Vector2(220, 2)
	sep.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(sep)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 6)
	menu.custom_minimum_size = Vector2(COL_W, 0)
	col.add_child(menu)
	var main_btns := []
	var add := func(t: String, tier: String, fn: Callable) -> Button:
		var b := _title_btn(t, tier, glow)
		b.pressed.connect(fn)
		menu.add_child(b)
		main_btns.append(b)
		return b
	var first: Button = null
	if save:
		first = add.call(tr("Continuar"), "primary_green", func():
			var g = Meta.load_run()
			if g != null:
				Meta.run = g
				Nav.map()
			else:
				Main.I.toast(tr("No se pudo cargar la partida.")))
	var nueva: Button = add.call(tr("Nueva partida"), "normal" if save else "primary", func(): Nav.select())
	if first == null:
		first = nueva
	var dkey := Daily.key_today()
	var dres := Meta.daily_result(dkey)
	var stk := Meta.daily_streak()
	add.call(tr("Reto diario") + ("  ✔" if dres.get("win", false) else "") + (("  · " + tr("racha %d") % stk.cur) if stk.cur > 1 else ""), "normal", func(): Nav.daily())
	add.call(tr("Salir"), "subtle", func(): get_tree().quit())
	# botón discreto de tuerca en la esquina superior derecha (Opciones, Cómo jugar, Logros, Historial, Galería)
	var gear := Button.new()
	gear.name = "ExtrasBtn"
	gear.custom_minimum_size = Vector2(48, 48)
	gear.size = Vector2(48, 48)
	gear.position = Vector2(1280 - 48 - 22, 20)
	gear.pivot_offset = Vector2(24, 24)
	gear.focus_mode = Control.FOCUS_ALL
	var gn := UIK.stylebox(Color("#0d0916", 0.45), Color(UIK.GOLD, 0.35), 1, 24, 0)
	var gh := UIK.stylebox(Color("#1e1630", 0.85), Color(UIK.GOLD, 0.9), 1, 24, 6)
	for st in ["normal", "disabled"]:
		gear.add_theme_stylebox_override(st, gn)
	for st in ["hover", "pressed", "focus"]:
		gear.add_theme_stylebox_override(st, gh)
	var gic := Icons.frame("ui", "gear", 30, UIK.GOLD, true, 1)
	gic.position = Vector2(9, 9)
	gear.add_child(gic)
	gear.mouse_entered.connect(func():
		gear.create_tween().tween_property(gear, "scale", Vector2(1.08, 1.08), 0.1)
		Sfx.play("select_soft", 0.4))
	gear.mouse_exited.connect(func(): gear.create_tween().tween_property(gear, "scale", Vector2.ONE, 0.1))
	gear.pressed.connect(func():
		Sfx.play("click")
		_open_extras(gear))
	UIK.tip(gear, "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [tr("Menú y opciones"), tr("Opciones, Cómo jugar, Logros, Historial, Galería y Créditos.")])
	add_child(gear)
	# navegación de mando: → desde cualquier botón principal lleva a la tuerca, ← vuelve al primer botón
	for b in main_btns:
		(b as Control).focus_neighbor_right = gear.get_path()
	gear.focus_neighbor_left = first.get_path()
	gear.focus_neighbor_bottom = first.get_path()
	var cred_bottom := 692.0   # pie de la firma de la musa (sube si hay aviso de Pesadilla debajo)
	if Meta.nm_unlocked(ch) > 0:
		cred_bottom = 662.0
		var nml := UIK.label(tr("Modo Pesadilla disponible (hasta nivel %d con %s)") % [Meta.nm_unlocked(ch), m.name], 16, Color("#caa5ff"), "bold")
		nml.position = Vector2(COL_W + 86, 666)   # a la derecha del menú: deja libre la fila de abajo
		add_child(nml)
	var cred := VBoxContainer.new()
	cred.position = Vector2(770, 600)
	cred.size = Vector2(480, 84)
	var nm := UIK.label(m.name, 34, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
	UIK.outlined(nm, 6)
	var rl := UIK.label(m.role, 18, UIK.GOLD, "sans", HORIZONTAL_ALIGNMENT_RIGHT)
	UIK.outlined(rl, 4)
	cred.add_child(nm)
	cred.add_child(rl)
	add_child(cred)
	# la firma se apoya en `cred_bottom` y crece hacia arriba: al 130 % el rol caía sobre el aviso de Pesadilla
	var place_cred := func():
		cred.size = Vector2(480, 0)
		cred.position.y = cred_bottom - cred.get_combined_minimum_size().y
	cred.minimum_size_changed.connect(place_cred)
	place_cred.call_deferred()
	_fit_column.call_deferred()
	var ver := UIK.label("v" + Dlg.game_version(), 13, Color(UIK.DIM, 0.7))
	ver.name = "Version"
	ver.position = Vector2(1280 - 120 - 22, 74)
	ver.size = Vector2(120, 18)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIK.outlined(ver, 4)
	add_child(ver)
	Sfx.music("menu", 1, ch)
	first.grab_focus.call_deferred()
	UIK.fade_in(self, 0.4)


## Botón minimalista de portada: cristal oscuro sutil con filete lateral que brilla en hover/foco.
func _title_btn(text: String, tier: String, glow: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.set_meta("uik", {"kind": tier})
	b.set_meta("fit_min0", 0.0)
	var is_prim := tier.begins_with("primary")
	var is_green := tier == "primary_green"
	var is_subtle := tier == "subtle"
	var fs := 23 if is_prim else (18 if is_subtle else 20)
	var accent := Color("#7ee8a8") if is_green else (glow.lightened(0.25) if is_prim else UIK.GOLD)
	var fc := Color("#e9fff0") if is_green else (Color("#f6ecd0") if is_prim else (Color("#b8b0cc") if is_subtle else Color("#e6dff2")))
	b.add_theme_font_override("font", UIK.font("title" if is_prim else "bold"))
	b.add_theme_font_size_override("font_size", UIK.ts(fs))
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", accent)
	b.add_theme_constant_override("outline_size", 4)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.72))
	var mk := func(bg: Color, bar: Color, bw: int, pad_l: int) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = bar
		s.border_width_left = bw
		s.border_width_right = 0; s.border_width_top = 0; s.border_width_bottom = 0
		s.corner_radius_top_right = 6; s.corner_radius_bottom_right = 6
		s.corner_radius_top_left = 2; s.corner_radius_bottom_left = 2
		s.content_margin_left = pad_l
		s.content_margin_right = 18
		s.content_margin_top = 10 if is_prim else 8
		s.content_margin_bottom = 10 if is_prim else 8
		return s
	var bg_n := Color("#12261c", 0.58) if is_green else (Color("#130e20", 0.52) if is_prim else (Color(0, 0, 0, 0.0) if is_subtle else Color("#0e0a18", 0.34)))
	var bg_h := Color("#1b3f2b", 0.86) if is_green else Color("#1e1633", 0.82)
	var bg_p := Color("#10291b", 0.92) if is_green else Color("#140e24", 0.92)
	var bar_n := Color(accent, 0.85) if is_prim else (Color(accent, 0.0) if is_subtle else Color(accent, 0.32))
	var sn: StyleBoxFlat = mk.call(bg_n, bar_n, 3 if is_prim else 2, 18)
	var sh: StyleBoxFlat = mk.call(bg_h, accent, 4, 24)
	var sp: StyleBoxFlat = mk.call(bg_p, accent, 4, 22)
	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("focus", sh)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("disabled", sn)
	b.mouse_entered.connect(func(): Sfx.play("select_soft", 0.38))
	b.pressed.connect(func(): Sfx.play("click"))
	UIK._auto_fit(b)
	return b


## Panel de la tuerca en portada: Opciones, Cómo jugar, Logros, Historial y Galería.
func _open_extras(opener: Control) -> void:
	var o := Dlg._overlay(true)
	var v := Dlg._center_col(o)
	var p := UIK.panel(28)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size = Vector2(380, 0)
	col.add_child(Dlg._title(tr("Menú y opciones"), 30))
	var first_b: Button = null
	var items := [
		[tr("Opciones"), func(): o.close(null); Dlg.options()],
		[tr("Cómo jugar"), func(): o.close(null); Dlg.help()],
		[tr("Logros  %d/%d") % [Progress.ach_count(Meta.data), Progress.achievements().size()], func(): o.close(null); Nav.achievements()],
		[tr("Historial"), func(): o.close(null); Nav.history()],
		[tr("Galería  %d/%d") % [Meta.data.gal.size(), DB.lore.size()], func(): o.close(null); Nav.gallery()],
		[tr("Créditos"), func(): o.close(null); Dlg.credits()],
	]
	for it in items:
		var b := UIK.button(it[0])
		b.pressed.connect(it[1])
		col.add_child(b)
		if first_b == null:
			first_b = b
	var cl := UIK.button(tr("Cerrar"), "small")
	cl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cl.pressed.connect(func(): o.close(null))
	col.add_child(cl)
	p.add_child(col)
	v.add_child(p)
	first_b.grab_focus.call_deferred()
	await o.done
	if is_instance_valid(opener) and opener.is_inside_tree():
		opener.grab_focus.call_deferred()


## Con muchas opciones (partida guardada, pesadilla, racha…) o con el texto al 115/130 % el menú puede pasar
## de 720 px. Cede primero el logo (hasta 40), luego el aire entre botones y por último su relleno vertical,
## para que nunca se salga ni empuje «Salir» fuera de la pantalla. Se compara con 720 fijo: la columna ya ha
## crecido a su mínimo cuando esto corre, así que `col.size.y` no sirve de tope.
func _fit_column() -> void:
	var col: VBoxContainer = get_node_or_null("Menu") as VBoxContainer
	if col == null:
		return
	var room := 720.0 - 2.0 * FIT_MARGIN
	var logo: Label = null
	var menu: VBoxContainer = null
	for c in col.get_children():
		if c is Label and c.has_meta("logo"):
			logo = c
		elif c is VBoxContainer:
			menu = c
	var too_tall := func() -> bool:
		col.update_minimum_size()
		return col.get_combined_minimum_size().y > room
	if logo != null:
		var fs := int(logo.get_theme_font_size("font_size"))
		while fs > 40 and too_tall.call():
			fs -= 2
			logo.add_theme_font_size_override("font_size", fs)
	if menu != null and too_tall.call():
		menu.add_theme_constant_override("separation", 2)
		col.add_theme_constant_override("separation", 4)
	if menu != null:
		var pad := 7
		while pad >= 2 and too_tall.call():
			for b in menu.get_children():
				for st in ["normal", "hover", "pressed", "disabled", "focus"]:
					var sb := (b as Button).get_theme_stylebox(st) as StyleBoxFlat
					if sb != null:
						sb.content_margin_top = pad
						sb.content_margin_bottom = pad
				(b as Button).update_minimum_size()
			pad -= 1
	col.size = Vector2(COL_W, 720)   # vuelve a su alto de diseño (si creció, encoge a lo que pide)
	col.position.y = 0.0


## Reto diario: confirma y arranca el de ese día (el calendario está en DailyScreen).
func _daily(key: String) -> void:
	DailyScreen.start(key)


## B / Esc en portada: pide confirmación antes de salir (evita salidas accidentales con mando).
func on_escape() -> void:
	if await Dlg.confirm(tr("¿Salir del juego?"), tr("Salir"), tr("Cancelar")):
		get_tree().quit()
