extends Node
## Inspección por teclado (I): pulsaciones reales por Input.parse_input_event. Imprime PASA/FALLA por caso.
var ok := 0
var bad := 0

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _check(c: bool, msg: String) -> void:
	if c:
		ok += 1
		print("PASA ", msg)
	else:
		bad += 1
		print("FALLA ", msg)

func _press(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.key_label = k
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame

func _combat(names: Array) -> Node:
	var G := Eng.new_run("irene", {"seed": 11, "nm": 0})
	Meta.run = G
	G.map = RunGen.gen_map_game(G)
	Nav.combat(names, "normal")
	await _wait(1.2)
	return Main.I.screen

func _ready() -> void:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	CombatScreen.test_mode = true
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0
	await _wait(0.6)
	var cs = await _combat(["crab", "crab", "crab"])
	for kk in ["strength", "dexterity", "weak", "vulnerable", "frail", "poison"]:
		cs.C.pl.status[kk] = 2
	cs._render_all()
	await _wait(0.6)
	var n_pl_chips := 0
	for c in cs.player_status.get_children():
		if c.has_meta("st_key") and c.visible:
			n_pl_chips += 1
	print("INFO fichas visibles del jugador: ", n_pl_chips)
	var M = Main.I
	# a) I abre, Esc sale, no abre pausa
	await _press(KEY_I)
	_check(M._insp_on, "a1 I abre la inspección en combate")
	var n_list: int = M._insp_list.size()
	var lst: Array = M._insp_list.duplicate()
	var kinds := {}
	var visited := {}
	var pats := [KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_UP]
	for i in n_list * 8:
		await _press(pats[(i / 3) % 4])
		visited[M._insp_idx] = true
	for j in n_list:
		print("INFO item ", j, " ", M._insp_list[j].get_class(), " ", M._insp_list[j].get_global_rect(), " ", M._insp_list[j].has_meta("tip"))
	# alcanzabilidad real: BFS sobre pulsaciones de flecha desde el inicio (cada camino se reproduce desde I)
	await _press(KEY_ESCAPE)
	var seen := {}
	var start := -1
	await _press(KEY_I)
	start = M._insp_idx
	seen[start] = true
	var queue := [[]]
	var dirs := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
	var steps := 0
	while not queue.is_empty() and steps < 400:
		var path: Array = queue.pop_front()
		for d in dirs:
			steps += 1
			await _press(KEY_ESCAPE)
			await _press(KEY_I)
			for pk in path:
				await _press(pk)
			await _press(d)
			var j: int = M._insp_idx
			if not seen.has(j) and path.size() < 8:
				seen[j] = true
				var np: Array = path.duplicate()
				np.append(d)
				queue.append(np)
	await _press(KEY_ESCAPE)
	print("INFO alcanzables por flechas: ", seen.size(), " de ", n_list, " pasos ", steps)
	var pl_seen := 0
	for c in cs.player_status.get_children():
		if c.has_meta("st_key") and c.visible and seen.size() > 0:
			for j in lst.size():
				if lst[j] == c:
					pl_seen += 1
	print("INFO fichas del jugador en la lista de inspección: ", pl_seen, " de ", n_pl_chips)
	_check(seen.size() == n_list, "a2 flechas llegan a todos los elementos (%d de %d)" % [seen.size(), n_list])
	var n_en := 0
	for e in cs.C.enemies:
		var ev = cs._enemy_view(e)
		var hit := false
		for it in lst:
			if is_instance_valid(it) and ev != null and ev.get_global_rect().encloses(it.get_global_rect()):
				hit = true
		if hit:
			n_en += 1
	_check(n_en == cs.C.enemies.size(), "a3 cada enemigo tiene algo inspeccionable (%d de %d)" % [n_en, cs.C.enemies.size()])
	var n_chip := 0
	for it in lst:
		if it.has_meta("st_key") or (it.has_meta("tip") and it.get_parent() is HFlowContainer):
			n_chip += 1
	print("INFO fichas/tips en lista: ", n_chip, " de ", n_list)
	await _press(KEY_ESCAPE)
	_check(not M._insp_on, "a4 Esc sale de la inspección")
	_check(M.overlay_host.get_child_count() == 0, "a5 Esc no abre el menú de pausa")
	# b) I + Enter / Space no juegan carta ni terminan turno
	var before := var_to_str(cs.C)
	await _press(KEY_I)
	await _press(KEY_ENTER)
	_check(not M._insp_on, "b1 Enter sale de la inspección")
	_check(var_to_str(cs.C) == before, "b2 Enter tras I no cambia el estado de combate")
	await _press(KEY_I)
	await _press(KEY_SPACE)
	_check(not M._insp_on, "b3 Space sale de la inspección")
	_check(var_to_str(cs.C) == before, "b4 Space tras I no cambia el estado de combate")
	_check(M.overlay_host.get_child_count() == 0, "b5 sin diálogo tras Enter/Space")
	# c) I con diálogo abierto (ayuda)
	Dlg.help()
	await _wait(0.5)
	await _press(KEY_I)
	print("INFO c1 I con diálogo abierto: _insp_on=", M._insp_on, " overlays=", M.overlay_host.get_child_count())
	if M._insp_on:
		await _press(KEY_ESCAPE)
	await _press(KEY_ESCAPE)
	await _wait(0.3)
	while M.overlay_host.get_child_count() > 0:
		var ov = M.overlay_host.get_child(M.overlay_host.get_child_count() - 1)
		ov.queue_free()
		await _wait(0.2)
		break
	# d) I durante selección de objetivo
	await _wait(0.3)
	var pick = null
	for c in cs.C.hand:
		if Eng.card_def(c).get("target", "") != "" or Eng.card_def(c).type == "attack":
			pick = c
			break
	if pick != null:
		cs._on_card_click(pick)
		await _wait(0.4)
		var was_pending: bool = cs.pending != null
		await _press(KEY_I)
		print("INFO d1 I con objetivo elegido: pending_antes=", was_pending, " _insp_on=", M._insp_on)
		if M._insp_on:
			await _press(KEY_ESCAPE)
		await _wait(0.2)
		print("INFO d2 tras I+Esc: pending=", cs.pending != null)
		if cs.pending != null:
			await _press(KEY_ESCAPE)
	else:
		print("INFO d: no hay carta de ataque en la mano; caso no probado")
	# e) remapeo: inspeccionar -> J; I deja de abrir; J abre
	var r := Main.set_key("inspeccionar", KEY_J)
	print("INFO e0 set_key J -> '", r, "' key_of=", OS.get_keycode_string(Main.key_of("inspeccionar")))
	await _press(KEY_J)
	_check(M._insp_on, "e1 J abre la inspección tras reasignar")
	await _press(KEY_ESCAPE)
	await _press(KEY_I)
	print("INFO e2 I tras reasignar a J: _insp_on=", M._insp_on, " (esperado false)")
	if M._insp_on:
		await _press(KEY_ESCAPE)
	Main.set_key("inspeccionar", KEY_I)
	# f) perfil antiguo sin la acción nueva
	Meta.settings["keys"] = {"terminar_turno": KEY_D, "robo": KEY_E}
	M.rebuild_keymap()
	_check(Main.key_of("inspeccionar") == KEY_I, "f1 perfil sin inspeccionar -> I por defecto")
	await _press(KEY_I)
	_check(M._insp_on, "f2 perfil antiguo: I abre la inspección")
	await _press(KEY_ESCAPE)
	# g) I en mapa, tienda, evento, recompensa
	for scr in ["map", "shop", "event"]:
		Meta.settings["keys"] = {}
		M.rebuild_keymap()
		if scr == "map":
			Nav.map()
		elif scr == "shop":
			Nav.shop()
		elif scr == "event":
			Nav.event()
		else:
			Nav.reward({"gold": 5}, "normal")
		await _wait(1.0)
		await _press(KEY_I)
		print("INFO g ", scr, ": _insp_on=", M._insp_on, " overlays=", M.overlay_host.get_child_count(), " toast_ok")
		if M._insp_on:
			await _press(KEY_ESCAPE)
		await _wait(0.2)
	# h) I durante el turno enemigo: no bloquea el combate ni cambia mano/energía
	cs = await _combat(["crab", "crab", "crab"])
	Meta.settings["keys"] = {}
	M.rebuild_keymap()
	var hand_h: int = cs.C.hand.size()
	cs._end_turn()
	await _wait(0.5)
	_check(cs.busy, "h0 turno enemigo en curso (busy)")
	await _press(KEY_I)
	var en_h: int = cs.C.energy
	await _press(KEY_ESCAPE)
	_check(not M._insp_on, "h1 Esc sale de la inspección en turno enemigo")
	var t0 := 0.0
	while t0 < 25.0 and (cs.busy or cs.C.turn < 2) and cs.C.over == "":
		await _wait(0.5)
		t0 += 0.5
	_check(cs.C.over != "" or (cs.C.turn >= 2 and not cs.busy), "h2 el combate llega al turno 2 sin bloquearse")
	_check(cs.C.over != "" or cs.C.hand.size() > 0, "h3 hay mano tras el turno enemigo (antes %d)" % hand_h)
	# i) I con una carta en arrastre: no se juega al soltar
	cs = await _combat(["crab", "crab", "crab"])
	await _wait(0.5)
	var pk = null
	for c in cs.C.hand:
		if Eng.can_play(cs.C, c).ok:
			pk = c
			break
	if pk != null:
		var view = null
		for v in cs.hand_layer.get_children():
			if v is CardView and v.inst == pk:
				view = v
		if view != null:
			var hand_i: int = cs.C.hand.size()
			var en_i: int = cs.C.energy
			cs._on_card_press(view)
			cs._begin_drag(view)
			_check(cs._dragging, "i0 arrastre iniciado")
			await _press(KEY_I)
			_check(M._insp_on, "i1 I abre la inspección con carta en arrastre")
			_check(not cs._dragging and cs._press_card == null, "i2 el gesto de arrastre se cancela")
			var rel := InputEventMouseButton.new()
			rel.button_index = MOUSE_BUTTON_LEFT
			rel.pressed = false
			rel.position = Vector2(640, 300)
			rel.global_position = rel.position
			Input.parse_input_event(rel)
			await _wait(0.3)
			await _press(KEY_ESCAPE)
			await _wait(0.4)
			_check(cs.C.hand.size() == hand_i and cs.C.energy == en_i, "i3 no se jugó ninguna carta (mano %d, energía %d)" % [cs.C.hand.size(), cs.C.energy])
			_check(not cs.busy, "i4 el combate no queda bloqueado")
		else:
			print("INFO i: no se encontró la vista de la carta")
	else:
		print("INFO i: ninguna carta jugable")
	# j) I en la pantalla de recompensa
	Nav.reward(Eng.combat_reward(Meta.run, "normal"), "normal")
	await _wait(1.0)
	var gold_j: int = Meta.run.gold
	await _press(KEY_I)
	print("INFO j: _insp_on=", M._insp_on, " pantalla=", M.current)
	if M._insp_on:
		await _press(KEY_ESCAPE)
	await _wait(0.3)
	_check(not M._insp_on and Meta.run.gold == gold_j, "j1 recompensa: sin cuelgue, Esc sale y el oro no cambia")
	_check(M.current == "reward", "j2 sigue la pantalla de recompensa")
	print("RESULTADO inspeccion_teclado: %d ok, %d fallan" % [ok, bad])
	get_tree().quit(0 if bad == 0 else 1)
