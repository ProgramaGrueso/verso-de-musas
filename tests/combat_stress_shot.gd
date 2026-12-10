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


func _start(ch: String, nm: int, ids: Array, potions: int) -> CombatScreen:
	var G := Eng.new_run(ch, {"seed": 11, "nm": nm})
	Meta.run = G
	G.map = RunGen.gen_map_game(G)
	while G.potions.size() > potions:
		G.potions.pop_back()
	for p in G.potions.size():
		G.potions[p] = DB.potions.keys()[p % DB.potions.size()]
	Nav.combat(ids, "normal")
	await wait(1.2)
	return Main.I.screen


func _scenario(tag: String, nm: int, ids: Array, hand_n: int, ch: String, potions: int, pl_states: int, en_states: int) -> void:
	var cs: CombatScreen = await _start(ch, nm, ids, potions)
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
	var n_chips := 0
	for bx in boxes:
		for c in bx[1].get_children():
			if c.is_queued_for_deletion() or not (c as Control).visible:
				continue
			n_chips += 1
			var r: Rect2 = (c as Control).get_global_rect()
			for bl in blockers:
				if r.intersects(bl[1]):
					_check(false, "%s: ficha de %s solapa con %s (%s vs %s)" % [tag, bx[0], bl[0], str(r), str(bl[1])])
					break
	_check(n_chips > 0, "%s: hay fichas que medir" % tag)
	Nav.title()
	await wait(0.3)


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
	for w in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(2560, 1440)]:
		await _set_scale(1.3, w)
		await _scenario("130_%dx%d_4en_4est" % [w.x, w.y], 8, ["wasp", "drone", "drone", "nurse"], 10, "claudia", 1, 12, 4)
		await _scenario("130_%dx%d_enemigo12est" % [w.x, w.y], 8, ["wasp", "drone", "drone", "nurse"], 10, "claudia", 1, 12, 12)
	await _set_scale(1.0, Vector2i(1280, 720))
	print("RESULTADO: %d ok, %d fallan" % [_ok, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
