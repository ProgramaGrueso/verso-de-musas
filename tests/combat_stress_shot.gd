extends Node
## Combate en situaciones límite (ranuras de poción 1/2/3, 4-5 enemigos, muchos estados, mano de 10) con
## capturas y comprobaciones de que el drag/fin de turno/pausa no dejan el combate colgado.
## Uso: godot --path . res://tests/combat_stress_shot.tscn -- <dir_salida> [lang]
## (con ventana para las capturas; en headless solo corre las comprobaciones.)

var out := "/tmp/combat_stress"
var _ok := 0
var _fail := 0


func _check(c: bool, m: String) -> void:
	if c:
		_ok += 1
	else:
		_fail += 1
		print("FALLA ", m)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func shot(tag: String) -> void:
	await wait(0.8)
	await RenderingServer.frame_post_draw
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, tag])


func _scenario(tag: String, nm: int, ids: Array, hand_n: int, ch: String = "irene") -> void:
	var G := Eng.new_run(ch, {"seed": 11, "nm": nm})
	Meta.run = G
	G.map = RunGen.gen_map_game(G)
	for p in G.potions.size():
		G.potions[p] = DB.potions.keys()[p % DB.potions.size()]
	Nav.combat(ids, "normal")
	await wait(1.2)
	var cs: CombatScreen = Main.I.screen
	var C: Dictionary = cs.C
	for k in ["strength", "dexterity", "weak", "vulnerable", "frail", "poison", "thorns", "metallicize", "barricade", "demon", "combust", "noxious", "accuracy", "cuts", "glow", "heat", "mirage", "cuerda", "resorte", "tictac", "precision", "maestro", "resonancia", "marea_alta"]:
		if DB.st.has(k):
			C.pl.status[k] = 3
	for e in C.enemies:
		for k in ["vulnerable", "weak", "poison", "strength", "thorns", "glow", "frail"]:
			e.status[k] = 2
	var ids_c := DB.cards.keys().filter(func(i): return DB.cards[i].cls == DB.characters[ch].get("cls", ch) or true)
	while C.hand.size() < hand_n:
		C.hand.append(Eng.make_card(G, ids_c[(C.hand.size() * 7) % ids_c.size()], C.hand.size() % 2 == 0))
	cs._render_all()
	await wait(1.0)
	await shot(tag)
	_check(is_instance_valid(cs) and cs.card_views.size() == C.hand.size(), "%s: vistas == mano (%d/%d)" % [tag, cs.card_views.size(), C.hand.size()])
	# arrastre + fin de turno por teclado/mando: no debe quedar el gesto colgado
	if hand_n >= 1 and not C.hand.is_empty():
		var v: CardView = cs.card_views[C.hand[0].uid]
		cs._press_card = v
		cs._dragging = true
		cs._drag_view = v
		cs._end_turn()
		_check(not cs._dragging and cs._press_card == null, "%s: fin de turno suelta la carta arrastrada" % tag)
		await wait(0.3)
		# pausa a mitad del turno enemigo: el combate no avanza mientras el menú está abierto
		Dlg.pause_menu()
		await wait(0.1)
		_check(cs._pause_open(), "%s: _pause_open detecta el menú" % tag)
		var hp0: int = C.pl_hp if C.has("pl_hp") else G.hp
		var t0: int = C.turn
		await wait(6.0)
		_check(C.turn == t0 and G.hp == hp0, "%s: con pausa el turno enemigo no avanza (turno %d->%d, PV %d->%d)" % [tag, t0, C.turn, hp0, G.hp])
		var o = Main.I.overlay_host.get_child(Main.I.overlay_host.get_child_count() - 1)
		o.close(null)
		await wait(6.0)
		_check(C.over != "" or C.turn > t0 or not cs.busy, "%s: tras cerrar la pausa el combate sigue" % tag)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		Loc.set_lang(args[1], Meta.settings)
	DirAccess.make_dir_recursive_absolute(out)
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0
	CombatScreen.test_mode = true
	CombatScreen.tutorial_force = false
	var m: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(m)
	await wait(0.6)
	get_window().size = Vector2i(1280, 720)
	await wait(0.4)
	await _scenario("pot3_3en_mano7", 0, ["dockrat", "jelly", "crab"], 7)
	await _scenario("pot2_5en_mano10", 5, ["dockrat", "jelly", "crab", "ghostpirate", "minicrab"], 10)
	await _scenario("pot1_4en_mano10", 8, ["wasp", "drone", "drone", "nurse"], 10, "claudia")
	print("RESULTADO: %d ok, %d fallan" % [_ok, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
