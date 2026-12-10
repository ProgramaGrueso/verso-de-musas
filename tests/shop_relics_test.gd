extends Node
## Tienda con 0, 7, 14 y 20 reliquias: la fila de reliquias de la barra no pisa el rótulo, las cartas ni los
## bloques; el rótulo no pisa «Acto I · …»; con pocas reliquias el rótulo queda centrado en la pantalla.
## Uso: godot --headless --path . res://tests/shop_relics_test.tscn
var ok := 0
var fail := 0


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(cond: bool, label: String) -> void:
	if cond:
		ok += 1
		print("ok   ", label)
	else:
		fail += 1
		print("FALLA ", label)


func _walk(n: Node, out: Array) -> void:
	for c in n.get_children():
		out.append(c)
		_walk(c, out)


func _grect(c: Control) -> Rect2:
	return Rect2(c.global_position, c.size)


func _ready() -> void:
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		UIK.text_scale = float(args[0])   # tamaño de texto (1, 1.15, 1.3)
		Meta.settings["text_scale"] = UIK.text_scale
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	for combo in [[0, 1], [7, 1], [14, 2], [15, 1], [20, 3], [21, 2], [15, 3]]:
		var n: int = combo[0]
		var G := Eng.new_run("zafiro", {"seed": 42})
		G.act = combo[1]
		G.gold = 999
		G.map = RunGen.gen_map_game(G)
		G.relics = DB.relics.keys().slice(0, n)
		Meta.run = G
		Main.I._tb_relics_key = "-"
		Nav.shop()
		await wait(1.0)
		var all := []
		_walk(Main.I.screen, all)
		var title: Label = null
		for c in all:
			if c is Label and c.text == tr("La Tienda del Mercader"):
				title = c
		check(title != null, "%d reliquias: hay rótulo «La Tienda del Mercader»" % n)
		var f := title.get_theme_font("font")
		var fs := title.get_theme_font_size("font_size")
		var tsz := f.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var gr := _grect(title)
		var trect := Rect2(gr.position + (gr.size - tsz) / 2.0, tsz)
		# la fila de reliquias: bounding box de sus iconos
		var rr := Rect2()
		var first := true
		for c in Main.I._tb_relics.get_children():
			var r := _grect(c)
			rr = r if first else rr.merge(r)
			first = false
		check(rr.size.x == 0 or not rr.intersects(trect), "%d reliquias: la fila de reliquias %s no pisa el rótulo %s" % [n, rr, trect])
		var al: Label = Main.I._tb_act
		var asz := al.get_theme_font("font").get_string_size(al.text, HORIZONTAL_ALIGNMENT_LEFT, -1, al.get_theme_font_size("font_size"))
		var act := Rect2(Vector2(al.global_position.x + al.size.x - asz.x, al.global_position.y), asz)   # texto alineado a la derecha
		check(not act.intersects(trect), "%d reliquias: el rótulo no pisa «Acto I»" % n)
		var cards_ok := true
		var boxes := 0
		for c in all:
			if (c is CardView or c is PanelContainer or (c is Button and c.text.begins_with(tr("Salir")))) and c.is_visible_in_tree():
				boxes += 1
				if rr.size.x > 0 and rr.intersects(_grect(c)):
					cards_ok = false
					print("   pisa: ", c, _grect(c), rr)
		check(cards_ok and boxes > 5, "%d reliquias: la fila no pisa cartas ni bloques (%d elementos)" % [n, boxes])
		check(trect.position.y >= 0 and trect.end.x <= 1280.0, "%d reliquias: rótulo dentro de la pantalla" % n)
		if n <= 7:
			check(absf(trect.get_center().x - 640.0) <= 4.0, "%d reliquias: rótulo centrado (centro %.1f)" % [n, trect.get_center().x])
		# cartas y bloques centrados en la pantalla
		var cvs := all.filter(func(c): return c is CardView and c.is_visible_in_tree())
		var xmin := 9999.0
		var xmax := 0.0
		for c in cvs:
			var r2 := _grect(c)
			if r2.position.y < 300.0:
				xmin = minf(xmin, r2.position.x)
				xmax = maxf(xmax, r2.end.x)
		check(absf((xmin + xmax) / 2.0 - 640.0) <= 4.0, "%d reliquias: fila de cartas centrada (centro %.1f)" % [n, (xmin + xmax) / 2.0])
	print("RESULTADO: %d ok, %d fallan" % [ok, fail])
	get_tree().quit(1 if fail > 0 else 0)
