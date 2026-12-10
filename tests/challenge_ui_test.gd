extends Node
## Elección de reto en la pantalla de selección: mando, teclado y ratón, al 100 y 130 %, y reto visible en la partida.
## Uso: [VDM_LANG=en] godot --headless --path . res://tests/challenge_ui_test.tscn

var checks := 0
var fails := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLA: ", msg)


func wait(n: int = 6) -> void:
	for _i in n:
		await get_tree().process_frame


func send(e: InputEvent) -> void:
	for p in [true, false]:
		var x := e.duplicate()
		x.pressed = p
		Input.parse_input_event(x)
		await wait()


func pad(b: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	await send(e)


func key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	await send(e)


func focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func dialogs() -> int:
	return Main.I.overlay_host.get_child_count()


func inside(c: Control, what: String) -> void:
	var r := c.get_global_rect()
	ok(Rect2(0, 0, 1280, 720).grow(2).encloses(r), "%s dentro de la pantalla %s" % [what, r])


func _ready() -> void:
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0
	Meta.settings["calm"] = true
	for id in Challenges.DEFS:   # el texto más largo posible: superados con las 6 musas
		for ch in DB.playable():
			Meta.data.s["chal_%s_%s" % [id, ch]] = 1
	add_child(load("res://scenes/main.tscn").instantiate())
	await wait(30)
	for sc in [1.0, 1.3]:
		UIK.text_scale = sc
		await _pick(" @%d" % roundi(sc * 100))
		await _hud(" @%d" % roundi(sc * 100))
	UIK.text_scale = 1.0
	await _zero_gold()
	print("\nRESULTADO challenge_ui_test (%s): %d comprobaciones, %d fallan" % [Loc.lang(), checks, fails])
	get_tree().quit(1 if fails else 0)


func _pick(tag: String) -> void:
	Nav.select()
	await wait(20)
	var ss: SelectScreen = Main.I.screen
	# mando: avatar ↓ Modo fácil ← Reto, A abre
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_LEFT)
	ok(focus() == ss._ch, "el mando llega a «Reto»" + tag)
	await pad(JOY_BUTTON_A)
	await wait(10)
	ok(dialogs() == 1 and focus() != null and focus().name == "Chal_none", "A abre el diálogo con foco en «Sin reto»" + tag)
	if dialogs() == 0:
		return
	var ov := Main.I.overlay_host.get_child(0)
	for b in ov.find_children("*", "Button", true, false):
		ok(b.get_global_rect().position.x >= 0 and b.get_global_rect().end.x <= 1280, "ancho de %s%s" % [b.name, tag])
		for r in b.find_children("*", "RichTextLabel", true, false):
			ok(r.get_content_height() > 0 and r.position.y + r.get_content_height() <= b.size.y + 1 and r.position.x + r.get_content_width() <= b.size.x, "texto de %s en su caja%s (%s en %s)" % [b.name, tag, r.get_content_height(), b.size])
	for l in ov.find_children("*", "Label", true, false):
		inside(l, "rótulo «%s»%s" % [l.text, tag])
	var seen := [focus().name]
	var sc: ScrollContainer = ov.find_children("*", "ScrollContainer", true, false)[0]
	inside(sc, "lista" + tag)
	if UIK.text_scale <= 1.0:
		for b in sc.find_children("Chal_*", "Button", true, false):
			ok(sc.get_global_rect().grow(1).encloses(b.get_global_rect()), "%s visible sin desplazar%s" % [b.name, tag])
	for _i in 7:
		await pad(JOY_BUTTON_DPAD_DOWN)
		seen.append(focus().name)
		if sc.is_ancestor_of(focus()):
			ok(sc.get_global_rect().grow(2).encloses(focus().get_global_rect()), "%s visible al enfocarlo%s" % [focus().name, tag])
		else:
			inside(focus(), "«Cancelar»" + tag)
	var uniq := {}
	for s in seen:
		uniq[s] = true
	ok(uniq.size() == 8, "el D-Pad recorre 7 filas y «Cancelar»%s %s" % [tag, seen])
	await pad(JOY_BUTTON_B)
	await wait(10)
	ok(dialogs() == 0 and ss.chal == "" and Main.I.current == "select" and focus() == ss._ch, "B cancela y devuelve el foco" + tag)
	# mando: elegir con A
	await pad(JOY_BUTTON_A)
	await wait(10)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await wait(10)
	ok(dialogs() == 0 and ss.chal == "tres_voces" and focus() == ss._ch, "el mando elige Tres Voces%s (%s)" % [tag, ss.chal])
	ss.chal = ""
	ss._render_toggle()
	ss._ch.grab_focus()
	await wait()
	# teclado: Intro abre, ↓ y Intro eligen; Esc cancela
	await key(KEY_ENTER)
	await wait(10)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await wait(10)
	ok(dialogs() == 0 and ss.chal == "breve" and focus() == ss._ch, "el teclado elige Verso Breve%s (%s)" % [tag, ss.chal])
	await key(KEY_ENTER)
	await wait(10)
	ok(focus() != null and focus().name == "Chal_breve", "al reabrir, foco en el elegido" + tag)
	await key(KEY_ESCAPE)
	await wait(10)
	ok(dialogs() == 0 and ss.chal == "breve" and Main.I.current == "select", "Esc cancela sin cambiar" + tag)
	# ratón
	for id in Challenges.DEFS:
		await _click(ss._ch)
		await wait(10)
		ok(dialogs() == 1, "clic abre%s" % tag)
		if dialogs() == 0:
			return
		var b: Control = Main.I.overlay_host.get_child(0).find_child("Chal_" + id, true, false)
		b.grab_focus()
		await wait()
		await _click(b)
		await wait(10)
		ok(ss.chal == id, "clic elige %s%s" % [id, tag])
		for x in [ss._back, ss._ch, ss._cb, ss._sd, ss._go]:
			inside(x, "fila inferior con %s%s" % [id, tag])
		await _start(id, tag)
		Nav.select()
		await wait(20)
		ss = Main.I.screen


func _click(c: Control) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = get_viewport().get_final_transform() * c.get_global_rect().get_center()
	e.global_position = e.position
	var m := InputEventMouseMotion.new()
	m.position = e.position
	m.global_position = e.position
	Input.parse_input_event(m)
	await wait(2)
	await send(e)


func _start(id: String, tag: String) -> void:
	(Main.I.screen as SelectScreen)._go.pressed.emit()
	await wait(15)
	var G = Meta.run
	ok(G != null and Challenges.active(G) == id, "la partida empieza con %s%s" % [id, tag])
	Nav.map()
	await wait(15)
	var l: Label = Main.I._tb_act
	ok(l.is_visible_in_tree() and l.text.contains(Challenges.DEFS[id].n), "cabecera con el reto%s: %s" % [tag, l.text])
	inside(l, "cabecera" + tag)
	ok(l.get_minimum_size().x <= 402, "cabecera: cabe a lo ancho%s (%s)" % [tag, l.get_minimum_size()])
	var tips: Array = Main.I._tb_who.get_children().filter(func(c): return c.has_meta("tip") and not c.is_queued_for_deletion())
	ok(tips.size() == 1 and str(tips[0].get_meta("tip")).contains(Challenges.DEFS[id].d), "retrato con la regla" + tag)
	Nav.rematch(G)
	await wait(10)
	ok(Challenges.active(Meta.run) == id, "la revancha conserva el reto" + tag)
	Meta.run = null


## Estado del reto en la cabecera del combate, jugando con la pantalla real.
func _hud(tag: String) -> void:
	CombatScreen.test_mode = true
	for id in ["tres_voces", "contrapunto"]:
		var G := Eng.new_run("zafiro", {"seed": 7, "chal": id})
		G.map = RunGen.gen_map_game(G)
		G.maxHp = 9999
		G.hp = 9999
		Meta.run = G
		Nav.combat(["crab"], "normal")
		await wait(30)
		var cs: CombatScreen = Main.I.screen
		cs.C.enemies[0].hp = 9999
		var l: Label = Main.I._tb_act
		var start := l.text
		ok(start.ends_with("· 0/3") if id == "tres_voces" else start.ends_with(": —"), "%s al empezar%s: %s" % [id, tag, start])
		for type in ["attack", "skill"]:
			while cs.busy:
				await wait(2)
			var c := Eng.make_card(G, DB.starters.zafiro.filter(func(x): return DB.cards[x].type == type)[0])
			cs.C.hand = [c]
			cs._render_all()
			cs._play_now(c, cs.C.enemies[0])
			for _i in 600:
				await wait(1)
				if cs.C.playedThisTurn > 0 and not cs.busy:
					break
			var want: String = "· %d/3" % (1 if type == "attack" else 2) if id == "tres_voces" else ": " + CardText.TYPE_ES[type]
			ok(l.text.ends_with(want), "%s tras %s%s: %s" % [id, type, tag, l.text])
			ok(l.get_minimum_size().x <= 402, "cabecera de combate cabe%s (%s)" % [tag, l.get_minimum_size()])
		cs._end_turn()
		for _i in 1500:
			await wait(1)
			if cs.C.turn == 2 and not cs.busy:
				break
		ok(cs.C.turn == 2 and l.text == start, "%s: el turno nuevo lo reinicia%s: %s" % [id, tag, l.text])


## Con la recompensa en 0 de oro no hay fila de oro.
func _zero_gold() -> void:
	for g in [0, 10]:
		Meta.run = Eng.new_run("lia", {"seed": 7})
		Meta.run.map = RunGen.gen_map_game(Meta.run)
		Nav.reward({"gold": g, "cards": [], "relic": null, "potion": null, "bossRelics": null}, "normal")
		await wait(15)
		var rs: RewardScreen = Main.I.screen
		ok(rs._list.get_child_count() == (1 if g else 0), "recompensa de %d de oro: %d filas" % [g, rs._list.get_child_count()])
		ok(focus() != null and rs.is_ancestor_of(focus()), "recompensa de %d de oro: hay foco" % g)
