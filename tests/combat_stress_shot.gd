extends Node
## Combate en situaciones límite: ranuras de poción, 4-5 enemigos, muchos estados, mano de 10, texto al 130 %
## y resoluciones grandes (capturas), más comprobaciones deterministas de arrastre, fin de turno y pausa:
##  · fin de turno con una carta en arrastre la suelta;
##  · con la pausa abierta a mitad del turno enemigo ni los PV ni el turno cambian (mucho más que el turno enemigo);
##    al cerrarla el turno avanza y el enemigo pega;
##  · «Guardar y salir» desde la pausa a mitad del turno enemigo no deja corrutinas sobre una pantalla liberada.
## Uso: godot --path . res://tests/combat_stress_shot.tscn -- <dir_salida> [lang]   (ventana: capturas + comprobaciones)
##      godot --headless --path . res://tests/combat_stress_shot.tscn               (solo comprobaciones)

var out := "/tmp/combat_stress"
var _ok := 0
var _fail := 0
var headless := DisplayServer.get_name() == "headless"


func _check(c: bool, m: String) -> void:
	print("  ", "ok " if c else "FALLA ", m) if OS.get_environment("VERBOSE") != "" else null
	if c:
		_ok += 1
	else:
		_fail += 1
		print("FALLA ", m)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func shot(tag: String) -> void:
	await wait(0.8)
	if headless:
		return   # frame_post_draw no se emite sin render
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, tag])


func _set_scale(s: float, w: Vector2i) -> void:
	UIK.text_scale = s
	Meta.settings["text_scale"] = s
	if not headless:
		get_window().size = w
	await wait(0.4)


func _start(ch: String, nm: int, ids: Array, potions: int, relics: int = 0) -> CombatScreen:
	var G := Eng.new_run(ch, {"seed": 11, "nm": nm})
	Meta.run = G
	if relics > 0:
		G.relics = DB.relics.keys().slice(0, relics)
	G.map = RunGen.gen_map_game(G)
	while G.potions.size() > potions:
		G.potions.pop_back()
	for p in G.potions.size():
		G.potions[p] = DB.potions.keys()[p % DB.potions.size()]
	Nav.combat(ids, "normal")
	await wait(1.2)
	return Main.I.screen


func _scenario(tag: String, nm: int, ids: Array, hand_n: int, ch: String, potions: int, pl_states: int, en_states: int, relics: int = 0) -> void:
	var cs: CombatScreen = await _start(ch, nm, ids, potions, relics)
	var G = Meta.run
	var C: Dictionary = cs.C
	var pks := ["strength", "dexterity", "weak", "vulnerable", "frail", "poison", "thorns", "metallicize", "barricade", "demon", "combust", "noxious", "accuracy", "cuts", "glow", "heat", "mirage", "cuerda", "resorte", "tictac", "precision", "maestro", "resonancia", "marea_alta"]
	var n := 0
	for k in pks:
		if DB.st.has(k) and n < pl_states:
			C.pl.status[k] = 3
			n += 1
	for e in C.enemies:
		n = 0
		for k in pks:
			if DB.st.has(k) and n < en_states:
				e.status[k] = 2
				n += 1
	var ids_c := DB.cards.keys()
	while C.hand.size() < hand_n:
		C.hand.append(Eng.make_card(G, ids_c[(C.hand.size() * 7) % ids_c.size()], C.hand.size() % 2 == 0))
	cs._render_all()
	await wait(1.0)
	await shot(tag)
	_check(cs.card_views.size() == C.hand.size(), "%s: vistas == mano (%d/%d)" % [tag, cs.card_views.size(), C.hand.size()])
	# geometría: ninguna ficha de estado visible puede tocar el botón de fin de turno ni las cartas de la mano
	var boxes := [["jugadora", cs.player_status]]
	for e in C.enemies:
		var ev: EnemyView = cs._enemy_view(e)
		if ev != null:
			boxes.append([e.name, ev.status_box])
	var blockers := [["botón fin de turno", cs.end_btn.get_global_rect()]]
	for uid in cs.card_views.keys():
		var cv: CardView = cs.card_views[uid]
		if is_instance_valid(cv):
			var r0: Rect2 = cv.get_global_rect()
			blockers.append(["carta", Rect2(r0.position + Vector2(16, 16), r0.size - Vector2(32, 32))])
	var card_polys := []
	for uid in cs.card_views.keys():
		var cv2: CardView = cs.card_views[uid]
		if is_instance_valid(cv2):
			card_polys.append(_poly(cv2))
	var n_chips := 0
	var rects_by_box := []
	for bx in boxes:
		var rs := []
		for c in bx[1].get_children():
			if c.is_queued_for_deletion() or not (c as Control).visible:
				continue
			n_chips += 1
			var r: Rect2 = (c as Control).get_global_rect()
			rs.append(r)
			# contra las cartas giradas (polígonos reales, no su caja): las 4 esquinas y el centro de la ficha
			for pt in [r.position + Vector2(1, 1), r.position + Vector2(r.size.x - 1, 1), r.position + Vector2(1, r.size.y - 1), r.end - Vector2(1, 1), r.get_center()]:
				var hit := false
				for poly in card_polys:
					if Geometry2D.is_point_in_polygon(pt, poly):
						hit = true
						break
				if hit:
					_check(false, "%s: ficha de %s tapada por una carta (%s)" % [tag, bx[0], str(r)])
					break
			for bl in blockers:
				if r.intersects(bl[1]):
					_check(false, "%s: ficha de %s solapa con %s (%s vs %s)" % [tag, bx[0], bl[0], str(r), str(bl[1])])
					break
		rects_by_box.append(rs)
	for i in rects_by_box.size():
		for j in range(i + 1, rects_by_box.size()):
			for ra in rects_by_box[i]:
				for rb in rects_by_box[j]:
					if ra.intersects(rb):
						_check(false, "%s: fichas de %s y %s se pisan (%s / %s)" % [tag, boxes[i][0], boxes[j][0], str(ra), str(rb)])
	_check(n_chips > 0, "%s: hay fichas que medir" % tag)
	# estados de enemigos: con 6 o menos se ven todos (sin «+N»); con más, el «+N» esconde lo menos importante
	for e in C.enemies:
		var ev2: EnemyView = cs._enemy_view(e)
		var vis_keys := []
		var more := false
		var total := 0
		for c in ev2.status_box.get_children():
			if c.is_queued_for_deletion():
				continue
			if c.has_meta("st_more"):
				more = true
			elif c.has_meta("st_key"):
				total += 1
				if (c as Control).visible:
					vis_keys.append(c.get_meta("st_key"))
		if en_states > 0 and en_states <= 6:
			_check(not more and vis_keys.size() == total and total == e.status.size(), "%s: %s enseña sus %d estados sin «+N» (%d visibles, +N=%s)" % [tag, e.name, e.status.size(), vis_keys.size(), str(more)])
		elif en_states >= 11:
			var must := ["vulnerable", "weak", "strength", "frail", "thorns", "poison"]
			var miss := []
			for k in must:
				if not (k in vis_keys):
					miss.append(k)
			_check(more and miss.is_empty(), "%s: %s con %d estados: «+N» y los que cambian el daño visibles (faltan %s)" % [tag, e.name, e.status.size(), str(miss)])
			_check(vis_keys.slice(0, 6) == must, "%s: %s orden por importancia %s" % [tag, e.name, str(vis_keys.slice(0, 6))])
	# PV de la jugadora: ninguna ficha de estado suya toca la barra
	var hp_r: Rect2 = cs.player_hp.get_global_rect()
	for c in cs.player_status.get_children():
		if c is Control and (c as Control).visible and not c.is_queued_for_deletion():
			var cr: Rect2 = (c as Control).get_global_rect()
			if hp_r.intersects(cr.grow(-1.0)):
				_check(false, "%s: ficha de la jugadora tapa la barra de PV (%s vs %s)" % [tag, str(cr), str(hp_r)])
				break
	# nombres de enemigos: caben en su hueco, no se pisan entre sí ni tocan fichas ni barra propia
	var name_boxes := []
	for e in C.enemies:
		var ev3: EnemyView = cs._enemy_view(e)
		var nl: Label = ev3.name_lbl
		var nb: Rect2 = nl.get_global_rect()
		var nfont: Font = nl.get_theme_font("font")
		var nfs := nl.get_theme_font_size("font_size")
		var ntw := nfont.get_string_size(nl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
		var ntxt := Rect2(nb.position.x + (nb.size.x - minf(ntw, nb.size.x)) / 2.0, nb.position.y, minf(ntw, nb.size.x), nb.size.y)
		name_boxes.append([e.name, ntxt, nb])
		_check(ntw <= nb.size.x + 1.0 or (nl.clip_text and nl.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS), "%s: nombre «%s» cabe en su caja (%.0f de %.0f, fuente %d)" % [tag, e.name, ntw, nb.size.x, nfs])
		for c in ev3.status_box.get_children():
			if c is Control and (c as Control).visible and not c.is_queued_for_deletion() and ntxt.intersects((c as Control).get_global_rect().grow(-1.0)):
				_check(false, "%s: nombre «%s» pisa una ficha" % [tag, e.name])
				break
		if ev3.hp_bar.get_global_rect().intersects(ntxt.grow(-1.0)):
			_check(false, "%s: nombre «%s» pisa su barra de PV" % [tag, e.name])
	for i in name_boxes.size():
		for j in range(i + 1, name_boxes.size()):
			_check(not name_boxes[i][1].intersects(name_boxes[j][1]), "%s: nombres «%s» y «%s» no se pisan (%s / %s)" % [tag, name_boxes[i][0], name_boxes[j][0], str(name_boxes[i][1]), str(name_boxes[j][1])])
	# botón de fin de turno y contadores: ninguna carta los tapa y el texto cabe entero
	_hand_checks(cs, tag)
	if relics > 0:
		await _tip_checks(cs, tag)
	Nav.title()
	await wait(0.3)


func txt_rect_of(tb: Label, tw: float) -> Rect2:
	var box := tb.get_global_rect()
	return Rect2(box.position.x + (box.size.x - tw) / 2.0, box.position.y, tw, box.size.y)


func _tip_checks(cs: CombatScreen, tag: String) -> void:
	## la pista de controles (los 4 textos posibles) no pisa ninguna reliquia ni se sale de su caja
	var relics := []
	for r in Main.I._tb_relics.get_children():
		if r is Control and not r.is_queued_for_deletion() and (r as Control).visible:
			relics.append((r as Control).get_global_rect())
	_check(relics.size() > 0, "%s: hay reliquias que medir (%d)" % [tag, relics.size()])
	var hand0 = cs.C.hand[0]
	for variant in 4:
		cs.pending = null
		cs.sel_uid = -1
		if variant == 1:
			cs.sel_uid = hand0.uid
		elif variant == 2:
			cs.sel_uid = hand0.uid
			Meta.settings["confirm"] = false
		elif variant == 3:
			cs.pending = {"kind": "potion"}
		cs._update_tip()
		await wait(0.05)
		var tb: Label = cs.tipbar
		var f: Font = tb.get_theme_font("font")
		var fs := tb.get_theme_font_size("font_size")
		var tw := f.get_string_size(tb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box: Rect2 = tb.get_global_rect()
		if not tb.visible:
			continue   # es solo una ayuda: si no cabe con letra legible se oculta (nada que pisar)
		_check(fs >= CombatScreen.TIP_MIN_FS, "%s: pista %d con fuente legible (%d, mín. %d)" % [tag, variant, fs, CombatScreen.TIP_MIN_FS])
		var al: Label = Main.I._tb_act
		var aw := 0.0
		for ln in al.text.split("\n"):
			aw = maxf(aw, al.get_theme_font("font").get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, al.get_theme_font_size("font_size")).x)
		var arect := Rect2(al.global_position.x + al.size.x - aw, al.global_position.y, aw, al.size.y)
		_check(not txt_rect_of(tb, tw).intersects(arect), "%s: pista %d no pisa «Acto…»" % [tag, variant])
		var txt := Rect2(box.position.x + (box.size.x - tw) / 2.0, box.position.y, tw, box.size.y)
		for rr in relics:
			if txt.intersects(rr):
				_check(false, "%s: pista %d (%s) pisa una reliquia (%s vs %s)" % [tag, variant, tb.text.left(18), str(txt), str(rr)])
				break
		_check(tw <= box.size.x, "%s: pista %d cabe en su caja (%.0f de %.0f, fuente %d)" % [tag, variant, tw, box.size.x, fs])
		_check(box.end.x <= 941.0, "%s: pista %d no invade «Acto…» (fin en x=%.0f)" % [tag, variant, box.end.x])
	cs.pending = null
	cs.sel_uid = -1
	Meta.settings["confirm"] = true


func _longest_names(n: int) -> Array:
	## ids de los n enemigos normales con el nombre más largo en el idioma actual (ES o EN)
	var arr := []
	for id in DB.enemies.keys():
		var d: Dictionary = DB.enemies[id]
		if d.get("tier", "normal") in ["normal", "elite"]:
			arr.append([str(d.name).length(), id])
	arr.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	for i in mini(n, arr.size()):
		out.append(arr[i][1])
	return out


func _poly(c: Control) -> PackedVector2Array:
	var t := c.get_global_transform()
	return PackedVector2Array([t * Vector2.ZERO, t * Vector2(c.size.x, 0), t * c.size, t * Vector2(0, c.size.y)])


func _covered(c: Control, cards: Array) -> int:
	## puntos de una rejilla de 8x4 sobre `c` que caen dentro de alguna carta (rotada)
	var t := c.get_global_transform()
	var hits := 0
	for ix in 8:
		for iy in 4:
			var pt: Vector2 = t * Vector2(c.size.x * (ix + 0.5) / 8.0, c.size.y * (iy + 0.5) / 4.0)
			for poly in cards:
				if Geometry2D.is_point_in_polygon(pt, poly):
					hits += 1
					break
	return hits


func _hand_checks(cs: CombatScreen, tag: String) -> void:
	var cards := []
	for uid in cs.card_views.keys():
		var cv: CardView = cs.card_views[uid]
		if is_instance_valid(cv):
			cards.append(_poly(cv))
	var things := {"botón Terminar turno": cs.end_btn, "contador de energía": cs.energy_panel, "mazo de robo": cs.draw_btn, "descarte": cs.discard_btn}
	if cs.exhaust_btn.visible:
		things["agotadas"] = cs.exhaust_btn
	for nm in things.keys():
		var n_cov := _covered(things[nm], cards)
		_check(n_cov == 0, "%s: %s tapado por la mano en %d de 32 puntos" % [tag, nm, n_cov])
	var f: Font = cs.end_btn.get_theme_font("font")
	var fs := cs.end_btn.get_theme_font_size("font_size")
	var tw := f.get_string_size(cs.end_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_check(tw <= cs.end_btn.size.x - 12.0, "%s: texto del botón cabe (%.0f de %.0f)" % [tag, tw, cs.end_btn.size.x])
	_check(cs.end_btn.get_global_rect().end.x <= get_viewport().get_visible_rect().size.x + 1.0, "%s: botón dentro de la pantalla" % tag)


## Estado fijo: 1 Cangrejito (ataque fijo de 4, sin bloqueo posible), mano con cartas, jugadora sin bloqueo.
func _pause_checks() -> void:
	var cs: CombatScreen = await _start("irene", 0, ["minicrab"], 3)
	var G = Meta.run
	var C: Dictionary = cs.C
	C.pl.block = 0
	G.hp = 50
	# arrastre colgado + fin de turno
	var v: CardView = cs.card_views[C.hand[0].uid]
	cs._press_card = v
	cs._dragging = true
	cs._drag_view = v
	var t0: int = C.turn
	cs._end_turn()
	_check(not cs._dragging and cs._press_card == null, "pausa: fin de turno suelta la carta arrastrada")
	# pausa abierta justo al empezar el turno enemigo (antes de su primer golpe)
	Dlg.pause_menu()
	await wait(0.1)
	var ov = Main.I.overlay_host.get_child(Main.I.overlay_host.get_child_count() - 1)
	_check(cs._pause_open() and ov.has_meta("pause"), "pausa: el menú está abierto")
	var hp0: int = G.hp
	await wait(5.0)   # el turno enemigo entero dura ~1,5 s (0,7 s con «rápido»)
	_check(G.hp == hp0 and C.turn == t0 and cs.busy, "pausa abierta: PV %d->%d, turno %d->%d (deben quedar igual)" % [hp0, G.hp, t0, C.turn])
	ov.close(null)
	await wait(4.0)
	_check(G.hp == hp0 - 4, "pausa cerrada: el Cangrejito pega 4 (PV %d->%d)" % [hp0, G.hp])
	_check(C.turn == t0 + 1 and not cs.busy, "pausa cerrada: el turno avanza (turno %d->%d, busy=%s)" % [t0, C.turn, str(cs.busy)])
	# Guardar y salir a mitad del turno enemigo
	cs.queue_free()
	await wait(0.2)
	cs = await _start("irene", 0, ["minicrab"], 3)
	G = Meta.run
	C = cs.C
	G.hp = 50
	cs._end_turn()
	Dlg.pause_menu()
	await wait(0.1)
	ov = Main.I.overlay_host.get_child(Main.I.overlay_host.get_child_count() - 1)
	ov.close(null)   # lo que hace «Guardar y salir»: cerrar, abandonar la partida y volver al título
	Nav.leave_run()
	Meta.run = null
	Nav.title()
	await wait(4.0)   # las corrutinas de _end_turn despiertan sobre la pantalla liberada
	_check(Main.I.current == "title" and not is_instance_valid(cs) or not cs.is_inside_tree(), "salir a mitad del turno enemigo: sigue el título, sin pantalla de combate")
	_check(G.hp == 50, "salir a mitad del turno enemigo: nadie pegó a una partida abandonada (PV %d)" % G.hp)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		Loc.set_lang(args[1], Meta.settings)
	DirAccess.make_dir_recursive_absolute(out)
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0
	Meta.settings["fast"] = false
	CombatScreen.test_mode = true
	CombatScreen.tutorial_force = false
	var m: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(m)
	await wait(0.6)
	await _set_scale(1.0, Vector2i(1280, 720))
	await _scenario("pot3_3en_mano7", 0, ["dockrat", "jelly", "crab"], 7, "irene", 3, 8, 3)
	await _scenario("pot2_5en_mano10", 5, ["dockrat", "jelly", "crab", "ghostpirate", "minicrab"], 10, "irene", 2, 12, 3)
	await _pause_checks()
	var longest := _longest_names(5)
	await _scenario("100_5en_nombres_largos", 8, longest, 10, "claudia", 1, 4, 5)
	for ps in [1, 4, 6, 10]:
		await _scenario("100_pl%dest" % ps, 8, ["wasp", "drone"], 7, "claudia", 2, ps, 2)
	for rn in [1, 7, 8, 15, 21]:
		await _scenario("100_%drel_pista" % rn, 8, ["wasp", "drone"], 7, "claudia", 2, 2, 2, rn)
	for hn in [5, 7, 10]:
		await _scenario("100_mano%d_4en_5est" % hn, 8, ["wasp", "drone", "drone", "nurse"], hn, "claudia", 2, 4, 5)
	for w in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(2560, 1440)]:
		await _set_scale(1.3, w)
		await _scenario("130_%dx%d_4en_4est" % [w.x, w.y], 8, ["wasp", "drone", "drone", "nurse"], 10, "claudia", 1, 12, 4)
		await _scenario("130_%dx%d_enemigo12est" % [w.x, w.y], 8, ["wasp", "drone", "drone", "nurse"], 10, "claudia", 1, 12, 12)
		for hn in [5, 7, 10]:
			await _scenario("130_%dx%d_mano%d_4en_6est" % [w.x, w.y, hn], 8, ["wasp", "drone", "drone", "nurse"], hn, "claudia", 1, 4, 6)
		await _scenario("130_%dx%d_5en_nombres_largos" % [w.x, w.y], 8, longest, 10, "claudia", 1, 4, 5)
		for ps in [1, 4, 6, 10]:
			await _scenario("130_%dx%d_pl%dest" % [w.x, w.y, ps], 8, ["wasp", "drone"], 7, "claudia", 2, ps, 2)
		for rn in [1, 7, 8, 15, 21]:
			await _scenario("130_%dx%d_%drel_pista" % [w.x, w.y, rn], 8, ["wasp", "drone"], 7, "claudia", 2, 2, 2, rn)
		await _scenario("130_%dx%d_5en_5est_mano10" % [w.x, w.y], 8, ["wasp", "drone", "drone", "nurse", "drone"], 10, "irene", 2, 4, 5)
	await _set_scale(1.0, Vector2i(1280, 720))
	print("RESULTADO: %d ok, %d fallan" % [_ok, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
