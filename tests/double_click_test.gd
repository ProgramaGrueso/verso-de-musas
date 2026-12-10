extends Node
## Regresión: un doble clic (dos `pressed` seguidos, antes de que el diálogo modal tape la pantalla) en una
## recompensa o en una compra da UN solo premio / cobra UNA vez.
## Uso: godot --headless --path . res://tests/double_click_test.tscn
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


func overlays() -> Array:
	return Main.I.overlay_host.get_children().filter(func(o): return o is Dlg.Overlay and not o.is_queued_for_deletion())


func _ready() -> void:
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	var G := Eng.new_run("zafiro", {"seed": 42})
	G.gold = 999
	G.map = RunGen.gen_map_game(G)
	Meta.run = G
	# --- tienda: doble clic en una carta ---
	Nav.shop()
	await wait(0.8)
	var cv: CardView = null
	var all := []
	_walk(Main.I.screen, all)
	for n in all:
		if n is CardView and n.focus_mode != Control.FOCUS_NONE:
			cv = n
			break
	check(cv != null, "tienda: hay una carta comprable")
	var price: int = Main.I.screen._shop.cards.filter(func(i): return not i.sold)[0].price
	var gold0: int = G.gold
	var deck0: int = G.deck.size()
	cv.pressed.emit(cv)
	cv.pressed.emit(cv)
	await wait(0.4)
	var ovs := overlays()
	print("  diálogos abiertos tras doble clic: ", ovs.size())
	for o in ovs:
		o.close(true)
		await wait(0.3)
	await wait(0.5)
	check(G.deck.size() == deck0 + 1, "tienda: el doble clic añade una sola carta (%d -> %d)" % [deck0, G.deck.size()])
	check(gold0 - G.gold == price, "tienda: se cobra una sola vez (%d de oro, precio %d)" % [gold0 - G.gold, price])
	# --- recompensa de jefe: doble clic en «Elige una reliquia de jefe» ---
	var rew := Eng.combat_reward(G, "boss")
	Nav.reward(rew, "boss")
	await wait(0.8)
	var items := []
	all = []
	_walk(Main.I.screen, all)
	for n in all:
		if n is Button and n.focus_mode == Control.FOCUS_ALL and n.has_meta("r"):
			items.append(n)
	var boss_btn: Button = items[-2] if items.size() >= 2 else null   # la última es «Añadir carta»
	for it in items:
		if "jefe" in (it.get_meta("r") as RichTextLabel).get_parsed_text():
			boss_btn = it
	check(boss_btn != null, "recompensa: hay un premio de reliquia de jefe")
	var rel0: int = G.relics.size()
	boss_btn.pressed.emit()
	boss_btn.pressed.emit()
	await wait(0.4)
	ovs = overlays()
	print("  diálogos abiertos tras doble clic: ", ovs.size())
	for o in ovs:
		var bs := []
		_walk(o, bs)
		for b in bs:
			if b is Button and not b.disabled and b.text != "":
				b.pressed.emit()
				break
		await wait(0.3)
	await wait(0.6)
	check(G.relics.size() == rel0 + 1, "recompensa: el doble clic da una sola reliquia (%d -> %d)" % [rel0, G.relics.size()])
	# --- «Salir de la tienda»: doble clic = una sola navegación ---
	var maps := [0]
	var counter := func(n: Node): if n is MapScreen: maps[0] += 1
	Main.I.screen_host.child_entered_tree.connect(counter)
	Nav.shop()
	await wait(0.8)
	var leave: Button = null
	all = []
	_walk(Main.I.screen, all)
	for n in all:
		if n is Button and n.text.begins_with(tr("Salir de la tienda")):
			leave = n
	check(leave != null, "tienda: existe «Salir de la tienda»")
	maps[0] = 0
	leave.pressed.emit()
	leave.pressed.emit()
	await wait(0.8)
	check(maps[0] == 1, "tienda: doble clic en «Salir» navega una vez (%d mapas)" % maps[0])
	# --- favor: doble clic en «Rechazar los favores» y en un favor ---
	Nav.favor()
	await wait(0.8)
	var fs: FavorScreen = Main.I.screen
	var skip: Button = fs._skip
	maps[0] = 0
	skip.pressed.emit()
	skip.pressed.emit()
	await wait(0.8)
	check(maps[0] == 1, "favor: doble clic en «Rechazar» navega una vez (%d mapas)" % maps[0])
	Nav.favor()
	await wait(0.8)
	fs = Main.I.screen
	var fb: Button = null
	all = []
	_walk(fs, all)
	for n in all:
		if n is Button and n != fs._skip and n.focus_mode == Control.FOCUS_ALL:
			fb = n
			break
	maps[0] = 0
	var hp0: int = G.maxHp
	var gold1: int = G.gold
	fb.pressed.emit()
	fb.pressed.emit()
	await wait(1.2)
	check(maps[0] == 1, "favor: doble clic en un favor navega una vez (%d mapas)" % maps[0])
	print("RESULTADO: %d ok, %d fallan" % [ok, fail])
	get_tree().quit(1 if fail > 0 else 0)
