class_name Main
extends Control
## Raíz del juego: contiene la pantalla actual, la barra superior, los diálogos y los avisos.

static var I: Main

const TOP_H := 128.0   # alto de la barra superior (retrato, vida, oro, pociones y reliquias)

## Teclas remapeables (Opciones ▸ Controles): [acción, nombre (en español; se traduce al mostrarlo), tecla por defecto]. Las pantallas siguen
## escuchando la tecla por defecto; `_input` traduce la tecla elegida por el jugador a la de defecto (y se traga
## la de defecto si ya no es de nadie), así que combate/mapa no necesitan saber nada del remapeo.
const KEY_ACTIONS := [
	["ver_mazo", "Ver tu mazo", KEY_M],   # loc
	["ayuda", "Ayuda", KEY_H],   # loc
	["terminar_turno", "Terminar turno", KEY_E],   # loc
	["pocion_1", "Poción del hueco 1", KEY_Q],   # loc
	["pocion_2", "Poción del hueco 2", KEY_W],   # loc
	["pocion_3", "Poción del hueco 3", KEY_R],   # loc
	["pocion_4", "Poción del hueco 4", KEY_T],   # loc
	["robo", "Mazo de robo", KEY_D],   # loc
	["descarte", "Descarte", KEY_S],   # loc
	["agotadas", "Agotadas", KEY_X],   # loc
	["deshacer", "Deshacer la última carta", KEY_Z],   # loc
	["inspeccionar", "Inspeccionar estados e intenciones", KEY_I],   # loc
]
## No se pueden asignar: navegación, confirmar/cancelar, 0–9 (elegir carta), F1, F11 y modificadores.
const KEYS_RESERVED := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE,
	KEY_ESCAPE, KEY_F1, KEY_F11, KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9,
	KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_BACKSPACE, KEY_UNKNOWN]
## Tope del tamaño del texto al construir ciertas pantallas (vacío: combate, eventos y el resto escalan hasta 130 %).
const SCREEN_MAX_TEXT_SCALE := {}
var _key_tr := {}   # tecla pulsada -> tecla por defecto que se inyecta (0 = se traga)

var screen_host: Control
var overlay_host: Control
var top: Control
var toast_lbl: Label
var current := ""
var screen: Control = null
var on_potion := Callable()

var _tb_who: HBoxContainer
var _tb_hp: Label
var _tb_gold: Label
var _tb_act: Label
var _tb_deck_n: Label
var _tb_potions: HBoxContainer
var _tb_relics: HFlowContainer
var _tb_who_key := ""             # se reconstruye solo si cambia musa/bendiciones/reto diario
var _tb_potions_key := "-"        # se reconstruyen solo si cambian las pociones
var _tb_relics_end := 0.0           # borde derecho de la fila de reliquias (0 = sin reliquias): las pantallas lo respetan
var _tb_relics_key := "-"         # se reconstruyen solo si cambia la lista (así el pulso de una reliquia no se corta)
var _relic_last := {}             # id -> ms del último pulso
var _relic_tags := 0              # rótulos de reliquia visibles a la vez (se apilan)
var _toast_tw: Tween
var _full_btn: Button


func _ready() -> void:
	I = self
	UIK.text_scale = float(Meta.settings.get("text_scale", 1.0))
	rebuild_keymap()
	_apply_display_settings()
	for k in ["sans", "bold", "title"]:   # precarga fuentes (evita tirón en la primera pantalla)
		UIK.font(k)
	UIK.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = UIK.BG
	UIK.full_rect(bg)
	add_child(bg)
	screen_host = Control.new()
	UIK.full_rect(screen_host)
	screen_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen_host)
	_build_top()
	overlay_host = Control.new()
	UIK.full_rect(overlay_host)
	overlay_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay_host)
	toast_lbl = UIK.label("", 22, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	toast_lbl.position = Vector2(40, 646)   # ancho completo: los avisos largos no se salen de la pantalla
	toast_lbl.size = Vector2(1200, 34)
	toast_lbl.modulate.a = 0.0
	toast_lbl.z_index = 3000
	UIK.outlined(toast_lbl, 6)
	add_child(toast_lbl)
	var tip := Tip.new()
	add_child(tip)
	add_child(UnlockBanner.new())   # avisos de Galería, logros y contenido nuevo (Fase 3)
	# todo ScrollContainer sigue al control con foco (mando/teclado llegan a lo que queda fuera de vista)
	get_tree().node_added.connect(func(n: Node): if n is ScrollContainer: (n as ScrollContainer).follow_focus = true)
	_insp_frame = Panel.new()
	_insp_frame.visible = false
	_insp_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_insp_frame.z_index = 3500
	_insp_frame.add_theme_stylebox_override("panel", UIK.stylebox(Color(0, 0, 0, 0), UIK.GOLD, 3, 8, 10))
	add_child(_insp_frame)
	Nav.title()


var _stick_h := 0.0
var _stick_v := 0.0
var _trigger_lt := false
var _trigger_rt := false

# ---------- Inspeccionar con mando (R3): lee estados, intenciones, reliquias, pociones... ----------
var _insp_on := false
var _insp_list: Array = []
var _insp_idx := 0
var _insp_ov := 0
var _insp_scr := ""
var _insp_sh := 0.0
var _insp_sv := 0.0
var _insp_frame: Panel


func _insp_collect(n: Node, out: Array) -> void:
	if n == _insp_frame or n is Tip:
		return
	if n is Control:
		var c := n as Control
		if not c.visible:
			return
		if c.has_meta("tip") and c.is_visible_in_tree() and c.size.x > 2 and c.size.y > 2:
			var tv = c.get_meta("tip")
			if tv is Callable:
				tv = tv.call()
			var r := c.get_global_rect()
			if str(tv) != "" and get_viewport_rect().grow(-1).intersects(r):
				out.append(c)
	for ch in n.get_children():
		_insp_collect(ch, out)


func _insp_start(keyboard := false) -> void:
	var root: Node = self
	if overlay_host.get_child_count() > 0:
		root = overlay_host.get_child(overlay_host.get_child_count() - 1)
	var l := []
	_insp_collect(root, l)
	if l.is_empty():
		Sfx.play("error")
		toast(tr("No hay nada que inspeccionar aquí."))
		return
	# el primero: el más cercano al centro de la pantalla
	var best := 0
	var bd := INF
	var mid := get_viewport_rect().size / 2.0
	for i in l.size():
		var d: float = (l[i].get_global_rect().get_center() - mid).length()
		if d < bd:
			bd = d
			best = i
	_insp_list = l
	_insp_on = true
	_insp_ov = overlay_host.get_child_count()
	_insp_scr = current
	_insp_stop_input_state()
	_insp_show(best)
	toast(tr("Inspeccionar: flechas mover · Esc o I salir") if keyboard else tr("Inspeccionar: D-Pad / Stick mover · B o R3 salir"))


func _insp_stop_input_state() -> void:
	if is_instance_valid(screen) and screen.has_method("cancel_gesture"):
		screen.cancel_gesture()
	_insp_sh = 0.0
	_insp_sv = 0.0


func _insp_show(i: int) -> void:
	_insp_idx = i
	var c: Control = _insp_list[i]
	if not is_instance_valid(c):
		_insp_end()
		return
	var r := c.get_global_rect().grow(5)
	_insp_frame.global_position = r.position
	_insp_frame.size = r.size
	_insp_frame.visible = true
	Tip.show_at(c)
	Sfx.play("select_soft", 0.5)


func _insp_end() -> void:
	_insp_on = false
	_insp_list = []
	_insp_frame.visible = false
	Tip.hide_all()


func _insp_move(dir: Vector2) -> void:
	var cur: Control = _insp_list[_insp_idx]
	var c0 := cur.get_global_rect().get_center()
	var best := -1
	var bs := INF
	for i in _insp_list.size():
		if i == _insp_idx or not is_instance_valid(_insp_list[i]):
			continue
		var d: Vector2 = (_insp_list[i] as Control).get_global_rect().get_center() - c0
		var dist := d.length()
		if dist < 1.0:
			continue
		var cs := d.normalized().dot(dir)
		if cs < 0.35:
			continue
		var sc := dist * (2.2 - cs)
		if sc < bs:
			bs = sc
			best = i
	if best >= 0:
		_insp_show(best)


func _insp_input(ev: InputEvent) -> bool:
	if ev is InputEventKey:
		if ev.pressed and not ev.echo:
			match ev.keycode:
				KEY_LEFT:
					_insp_move(Vector2.LEFT)
				KEY_RIGHT:
					_insp_move(Vector2.RIGHT)
				KEY_UP:
					_insp_move(Vector2.UP)
				KEY_DOWN:
					_insp_move(Vector2.DOWN)
				KEY_I, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					var cur = _insp_list[_insp_idx] if _insp_idx < _insp_list.size() else null
					var rid: String = cur.get_meta("relic_id", "") if cur != null and is_instance_valid(cur) else ""
					_insp_end()
					if rid != "" and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
						Dlg.relic_info(rid)
		return true
	if ev is InputEventJoypadButton:
		if not ev.pressed:
			return true
		match ev.button_index:
			JOY_BUTTON_DPAD_LEFT:
				_insp_move(Vector2.LEFT)
			JOY_BUTTON_DPAD_RIGHT:
				_insp_move(Vector2.RIGHT)
			JOY_BUTTON_DPAD_UP:
				_insp_move(Vector2.UP)
			JOY_BUTTON_DPAD_DOWN:
				_insp_move(Vector2.DOWN)
			JOY_BUTTON_A:
				# A sobre una reliquia abre su ficha (Fase 2.3); sobre lo demás, sale como antes
				var cur = _insp_list[_insp_idx] if _insp_idx < _insp_list.size() else null
				var rid: String = cur.get_meta("relic_id", "") if cur != null and is_instance_valid(cur) else ""
				_insp_end()
				if rid != "":
					Dlg.relic_info(rid)
			JOY_BUTTON_B, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_START, JOY_BUTTON_BACK:
				_insp_end()
		return true
	if ev is InputEventJoypadMotion:
		if ev.axis == JOY_AXIS_LEFT_X:
			if absf(ev.axis_value) > 0.5 and _insp_sh == 0.0:
				_insp_sh = signf(ev.axis_value)
				_insp_move(Vector2(_insp_sh, 0))
			elif absf(ev.axis_value) < 0.25:
				_insp_sh = 0.0
		elif ev.axis == JOY_AXIS_LEFT_Y:
			if absf(ev.axis_value) > 0.5 and _insp_sv == 0.0:
				_insp_sv = signf(ev.axis_value)
				_insp_move(Vector2(0, _insp_sv))
			elif absf(ev.axis_value) < 0.25:
				_insp_sv = 0.0
		return true
	return false


# ---------- Scroll con el stick derecho ----------
func _find_scrolls(n: Node, out: Array) -> void:
	if n is ScrollContainer and (n as ScrollContainer).is_visible_in_tree():
		out.append(n)
	for ch in n.get_children():
		_find_scrolls(ch, out)


func _process(dt: float) -> void:
	UIK.watch_tick()   # reajusta los botones cuyo texto cambió en caliente (precios, turnos, contadores)
	if _insp_on:
		if overlay_host.get_child_count() != _insp_ov or current != _insp_scr:
			_insp_end()
		return
	var ay := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	var ax := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(ay) < 0.25 and absf(ax) < 0.25:
		return
	var root: Node = self
	if overlay_host.get_child_count() > 0:
		root = overlay_host.get_child(overlay_host.get_child_count() - 1)
	var l := []
	_find_scrolls(root, l)
	for s in l:
		var sc := s as ScrollContainer
		var vmax := sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page
		var hmax := sc.get_h_scroll_bar().max_value - sc.get_h_scroll_bar().page
		if vmax > 1.0 and absf(ay) >= 0.25:
			sc.scroll_vertical = int(clampf(sc.scroll_vertical + ay * 1100.0 * dt, 0.0, vmax))
			return
		if hmax > 1.0 and absf(ax) >= 0.25:
			sc.scroll_horizontal = int(clampf(sc.scroll_horizontal + ax * 1100.0 * dt, 0.0, hmax))
			return


func _exit_tree() -> void:
	UIK._fonts.clear()   # libera las fuentes cacheadas (evita 'resources still in use' al salir)
	EnemyView._chip_sb_bad = null
	EnemyView._chip_sb_good = null
	Tip.I = null
	I = null


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and _remap_key(ev):
		get_viewport().set_input_as_handled()
		return
	if _insp_on:
		if _insp_input(ev):
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_RIGHT_STICK:
		_insp_start()
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventJoypadButton and ev.pressed:
		if _handle_joypad_button(ev.button_index):
			get_viewport().set_input_as_handled()
			return
	elif ev is InputEventJoypadMotion:
		if _handle_joypad_motion(ev.axis, ev.axis_value):
			get_viewport().set_input_as_handled()
			return


func _handle_joypad_button(btn: int) -> bool:
	if overlay_host.get_child_count() > 0:
		if btn == JOY_BUTTON_BACK and can_open_deck():
			open_deck_dialog()   # Back / View: el mazo también sobre un diálogo (o lo cierra si ya es el mazo)
			return true
		if btn in [JOY_BUTTON_B, JOY_BUTTON_BACK]:
			var top_overlay = overlay_host.get_child(overlay_host.get_child_count() - 1)
			if top_overlay is Dlg.Overlay and top_overlay.allow_esc:
				top_overlay.close(top_overlay.cancel_result)
				return true
		elif btn == JOY_BUTTON_START:
			var top_overlay = overlay_host.get_child(overlay_host.get_child_count() - 1)
			if top_overlay is Dlg.Overlay and top_overlay.allow_esc:
				top_overlay.close(top_overlay.cancel_result)
				return true
		return false

	if btn == JOY_BUTTON_START:
		if Meta.run != null and current in ["map", "combat", "reward", "shop", "rest", "event"]:
			Dlg.pause_menu()
			return true
	elif btn == JOY_BUTTON_BACK:
		if can_open_deck():
			open_deck_dialog()
			return true

	if current == "map" and btn == JOY_BUTTON_X and screen != null and screen.has_method("_focus"):
		screen._focus(true)   # X: centrar el mapa en tu posición
		return true

	if current == "combat" and screen is CombatScreen:
		if (screen as CombatScreen).handle_gamepad_button(btn):
			return true

	if btn == JOY_BUTTON_B:
		if screen != null and screen.has_method("on_escape"):
			screen.on_escape()
			return true
		elif Meta.run != null and current in ["map", "reward", "shop", "rest", "event"]:
			Dlg.pause_menu()
			return true

	return false


func _handle_joypad_motion(axis: int, value: float) -> bool:
	if overlay_host.get_child_count() > 0:
		return false

	if current == "combat" and screen is CombatScreen:
		var cs := screen as CombatScreen
		if axis == JOY_AXIS_TRIGGER_LEFT:
			if value > 0.5 and not _trigger_lt:
				_trigger_lt = true
				return cs.handle_gamepad_trigger(true)
			elif value < 0.2:
				_trigger_lt = false
		elif axis == JOY_AXIS_TRIGGER_RIGHT:
			if value > 0.5 and not _trigger_rt:
				_trigger_rt = true
				return cs.handle_gamepad_trigger(false)
			elif value < 0.2:
				_trigger_rt = false
		elif axis == JOY_AXIS_LEFT_X:
			if value > 0.45 and _stick_h <= 0.0:
				_stick_h = 1.0
				cs.cycle_card(1)
				return true
			elif value < -0.45 and _stick_h >= 0.0:
				_stick_h = -1.0
				cs.cycle_card(-1)
				return true
			elif absf(value) < 0.25:
				_stick_h = 0.0
		elif axis == JOY_AXIS_LEFT_Y:
			if value > 0.45 and _stick_v <= 0.0:
				_stick_v = 1.0
				cs.cycle_target(1)
				return true
			elif value < -0.45 and _stick_v >= 0.0:
				_stick_v = -1.0
				cs.cycle_target(-1)
				return true
			elif absf(value) < 0.25:
				_stick_v = 0.0

	return false


## Salas donde el mazo se consulta con M, Back/View o el botón de la barra (Fase 2.3: también sobre un
## diálogo abierto, p. ej. al elegir carta en la recompensa, la hoguera o un evento).
const DECK_ROOMS := ["map", "combat", "reward", "shop", "rest", "event", "favor"]


func can_open_deck() -> bool:
	return Meta.run != null and current in DECK_ROOMS and top.visible


func _deck_overlay() -> Node:
	var n := overlay_host.get_child_count()
	if n > 0 and overlay_host.get_child(n - 1).get_meta("deck_view", false):
		return overlay_host.get_child(n - 1)
	return null


## Abre el mazo (o lo cierra si ya está arriba). Al cerrarse, el foco vuelve a donde estaba; si el control
## que lo tenía ya no existe (la sala se rehízo debajo), pasa al primero enfocable de lo que quede arriba.
func open_deck_dialog() -> void:
	if Meta.run == null:
		return
	var dv := _deck_overlay()
	if dv != null:
		dv.close(null)
		return
	var had_focus := get_viewport().gui_get_focus_owner() != null
	await Dlg.view_cards(tr("Tu mazo"), _sorted_deck(), null, true)
	if not had_focus or not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if get_viewport().gui_get_focus_owner() == null:
		var root: Node = screen
		if overlay_host.get_child_count() > 0:
			root = overlay_host.get_child(overlay_host.get_child_count() - 1)
		var f := _first_focusable(root)
		if f != null:
			f.grab_focus()


func _first_focusable(n: Node) -> Control:
	if n == null:
		return null
	if n is Control:
		var c := n as Control
		if c.focus_mode != Control.FOCUS_NONE and c.is_visible_in_tree() and not c.is_queued_for_deletion() and not (c is BaseButton and (c as BaseButton).disabled):
			return c
	for ch in n.get_children():
		var f := _first_focusable(ch)
		if f != null:
			return f
	return null


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_F11 or (ev.keycode in [KEY_ENTER, KEY_KP_ENTER] and ev.alt_pressed):
			_toggle_fullscreen()
		elif ev.keycode == KEY_M and can_open_deck():
			open_deck_dialog()
		elif ev.keycode == KEY_I and not _insp_on and not (current in ["select", "title"]):
			_insp_start(true)
		elif ev.keycode in [KEY_H, KEY_F1] and overlay_host.get_child_count() == 0 and not (current in ["select"]):
			Dlg.help()
		elif ev.keycode == KEY_ESCAPE:
			if overlay_host.get_child_count() == 0 and screen != null and screen.has_method("on_escape"):
				screen.on_escape()
			elif overlay_host.get_child_count() == 0 and Meta.run != null and current in ["map", "combat", "reward", "shop", "rest", "event"]:
				Dlg.pause_menu()


func _toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


func is_fullscreen() -> bool:
	var m := get_window().mode
	return m == Window.MODE_FULLSCREEN or m == Window.MODE_EXCLUSIVE_FULLSCREEN


## Pantalla completa (se recuerda en settings.fullscreen). En Steam Deck siempre a pantalla completa.
func set_fullscreen(on: bool, save: bool = true) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED
	if save:
		Meta.settings.fullscreen = on
		Meta.save_settings()


## Ajustes de ventana al arrancar: pantalla completa (por defecto en el primer arranque del juego exportado y siempre
## en Steam Deck) y sincronización vertical.
func _apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not bool(Meta.settings.get("vsync", true)):   # activada por defecto en el proyecto; settings.json puede apagarla
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var sb := get_node_or_null("/root/SteamBridge")
	var deck: bool = sb != null and sb.on_deck
	var fs_default := OS.has_feature("template")   # desde el editor/tests se arranca en ventana
	if deck or bool(Meta.settings.get("fullscreen", fs_default)):
		set_fullscreen(true, false)


# ---------- Remapeo de teclas ----------
static func key_default(id: String) -> int:
	for a in KEY_ACTIONS:
		if a[0] == id:
			return a[2]
	return KEY_NONE


## Teclas efectivas de todas las acciones (id -> tecla), con el perfil guardado ya saneado: una tecla reservada (p. ej.
## el 0 de un perfil antiguo) se descarta y la acción vuelve a su tecla por defecto, salvo que otra acción ya la use;
## en ese caso (o si dos acciones acabarían con la misma) se le busca la primera tecla por defecto libre. Cada acción
## queda con una tecla única y se conservan las demás elecciones del jugador.
static func resolved_keys(saved) -> Dictionary:
	var out := {}
	var used := {}
	var pending := []
	# 1) elecciones válidas del perfil (en orden de acciones: la primera que reclama una tecla se la queda)
	for a in KEY_ACTIONS:
		var k := -1
		if saved is Dictionary and saved.has(a[0]):
			k = int(saved[a[0]])
		if k >= 0 and not (k in KEYS_RESERVED) and k != KEY_NONE and not used.has(k):
			out[a[0]] = k
			used[k] = true
		elif k < 0:
			pending.append(a)   # sin elección: tecla por defecto, si sigue libre
		else:
			pending.append(a)   # elección inválida o repetida
	# 2) el resto recibe su tecla por defecto si está libre
	var left := []
	for a in pending:
		if not used.has(a[2]):
			out[a[0]] = a[2]
			used[a[2]] = true
		else:
			left.append(a)
	# 3) conflicto con la de defecto (otra acción la reclamó): la primera tecla por defecto de otra acción que nadie use,
	#    y si no queda ninguna, una letra libre
	var spare := []
	for a in KEY_ACTIONS:
		spare.append(a[2])
	spare.append_array([KEY_A, KEY_B, KEY_C, KEY_F, KEY_G, KEY_H, KEY_V, KEY_Y])
	for a in left:
		for k in spare:
			if not used.has(k) and not (k in KEYS_RESERVED):
				out[a[0]] = k
				used[k] = true
				break
	return out


## Tecla que usa ahora la acción `id` (la elegida en Opciones o la de defecto).
static func key_of(id: String) -> int:
	var m = Meta.settings.get("keys", {})
	var r := resolved_keys(m)
	return int(r.get(id, key_default(id)))


static func key_name(id: String) -> String:
	return OS.get_keycode_string(key_of(id))


## Asigna `k` a la acción `id`. Si otra acción ya la usaba, se intercambian. Devuelve "" o el motivo del rechazo.
static func set_key(id: String, k: int) -> String:
	if k in KEYS_RESERVED or k == KEY_NONE:
		return Loc.t("La tecla %s está reservada.") % OS.get_keycode_string(k)
	var old := key_of(id)
	var m := {}
	for a in KEY_ACTIONS:
		m[a[0]] = key_of(a[0])
	for a in KEY_ACTIONS:
		if a[0] != id and m[a[0]] == k:
			m[a[0]] = old
	m[id] = k
	var store := {}
	for a in KEY_ACTIONS:
		if m[a[0]] != a[2]:
			store[a[0]] = m[a[0]]
	Meta.settings.keys = store
	Meta.save_settings()
	if I != null:
		I.rebuild_keymap()
	return ""


static func reset_keys() -> void:
	Meta.settings.keys = {}
	Meta.save_settings()
	if I != null:
		I.rebuild_keymap()


func rebuild_keymap() -> void:
	_key_tr.clear()
	var used := {}
	for a in KEY_ACTIONS:
		var k := key_of(a[0])
		used[k] = true
		if k != a[2]:
			_key_tr[k] = a[2]
	for a in KEY_ACTIONS:
		if key_of(a[0]) != a[2] and not used.has(a[2]):
			_key_tr[a[2]] = KEY_NONE   # la tecla de defecto ya no es de nadie: no debe disparar su acción vieja


## Traduce la tecla del jugador a la de defecto. Devuelve true si el evento original se consume.
func _remap_key(ev: InputEventKey) -> bool:
	if _key_tr.is_empty() or ev.has_meta("remapped") or not _key_tr.has(ev.keycode):
		return false
	if ev.ctrl_pressed or ev.alt_pressed or ev.meta_pressed:
		return false
	var fo := get_viewport().gui_get_focus_owner()
	if fo is LineEdit or fo is TextEdit:
		return false   # escribiendo (semilla…): las letras son letras
	if overlay_host.get_child_count() > 0 and overlay_host.get_child(overlay_host.get_child_count() - 1).has_meta("controls"):
		return false   # en Opciones ▸ Controles se captura la tecla tal cual
	var to: int = _key_tr[ev.keycode]
	if to != KEY_NONE:
		var e2 := ev.duplicate() as InputEventKey
		e2.keycode = to
		e2.physical_keycode = to
		e2.key_label = to
		e2.unicode = 0
		e2.set_meta("remapped", true)
		Input.parse_input_event(e2)
	return true


# ---------- Idioma (Fase 5) ----------
## Pantallas que se pueden rehacer al cambiar de idioma sin perder nada (no tiran dados al construirse).
## Combate, tienda, evento, recompensa, hoguera y favor repetirían el reparto o la tirada: esas se ven en el
## idioma nuevo desde la siguiente sala.
const RELOC_SCREENS := ["title", "map", "select", "gallery", "history", "achievements", "compendium", "daily"]


## El idioma cambió en Opciones (ya cerrado): rehace la barra superior, el menú de pausa si estaba debajo y la
## pantalla actual si es de las que se pueden rehacer.
func relocalize() -> void:
	var idx := top.get_index()
	remove_child(top)
	top.queue_free()
	_tb_who_key = ""
	_tb_potions_key = "-"
	_tb_relics_key = "-"
	_build_top()
	move_child(top, idx)
	var reopen_pause := false
	for ov in overlay_host.get_children():
		if ov is Dlg.Overlay and ov.get_meta("pause", false) and not ov._closed:
			ov.close(null)
			reopen_pause = true
	var open_left := 0
	for ov in overlay_host.get_children():
		if ov is Dlg.Overlay and not ov._closed:
			open_left += 1
	if open_left == 0 and current in RELOC_SCREENS and screen != null:
		match current:
			"title": Nav.title()
			"map": Nav.map()
			"select": Nav.select()
			"gallery": Nav.gallery(bool(screen.get("from_run")))
			"history": Nav.history()
			"achievements": Nav.achievements(str(screen.get("tab")))
			"compendium": Nav.compendium(bool(screen.get("from_run")))
			"daily": Nav.daily()
	else:
		update_top()
		if Meta.run != null:
			toast(tr("El idioma se aplicará del todo desde la siguiente sala."))
	if reopen_pause:
		Dlg.pause_menu()


# ---------- Pantallas ----------
func set_screen(node: Control, name: String) -> void:
	Tip.hide_all()
	Sfx.stop_fx()   # los golpes de la pantalla que se va no siguen sonando sobre la siguiente
	if screen != null and is_instance_valid(screen):
		# se retira del árbol al instante: si no, su _process sigue un fotograma leyendo el estado ya reemplazado
		screen_host.remove_child(screen)
		screen.queue_free()
	screen = node
	current = name
	UIK.full_rect(node)
	# la pantalla se construye con el tope de SCREEN_MAX_TEXT_SCALE; lo que se abre después (diálogos, tooltips,
	# cartas, que se ajustan solas) sigue el tamaño elegido
	var ts := UIK.text_scale
	UIK.text_scale = minf(ts, SCREEN_MAX_TEXT_SCALE.get(name, ts))
	screen_host.add_child(node)
	UIK.text_scale = ts
	update_top()
	_steam_presence(name)


## Presencia de Steam («Jugando con Lia · Acto II»). Sin Steam no hace nada.
func _steam_presence(name: String) -> void:
	var sb := get_node_or_null("/root/SteamBridge")
	if sb == null or not sb.active:
		return
	if Meta.run is Dictionary and name in ["map", "combat", "reward", "shop", "rest", "event", "favor"]:
		var c: Dictionary = DB.characters.get(str(Meta.run.get("char", "")), {})
		sb.presence("#InRun", {"muse": str(c.get("name", "")), "act": str(int(Meta.run.get("act", 1)))})
	else:
		sb.presence("#Menu")


## Borde derecho (x) de la fila de reliquias de la barra superior; 0 si no hay ninguna.
func relics_end() -> float:
	return _tb_relics_end


func update_top() -> void:
	var _pt := UIK.prof_t()
	var G = Meta.run
	var show_top: bool = G != null and not (current in ["title", "select", "gallery", "ending", "end", "history", "achievements", "compendium", "daily"])
	top.visible = show_top
	if not show_top:
		UIK.prof_add("Main.update_top", _pt)
		return
	# retrato (solo se reconstruye si cambia musa, bendiciones permanentes o reto diario)
	var perm := Eng.perm_text(G)
	var extra_tip := ChallengeDlg.who_lines(G)
	var who_key := "%s|%s|%s|%s|%s" % [G.char, perm, str(G.get("daily", "")), str(G.get("dailyMod", "")), extra_tip]
	if who_key != _tb_who_key:
		_tb_who_key = who_key
		for c in _tb_who.get_children():
			c.queue_free()
		var pic := Panel.new()
		pic.custom_minimum_size = Vector2(60, 60)
		pic.add_theme_stylebox_override("panel", UIK.stylebox(Color("#14101e"), Color("#c9a24a"), 3, 30, 6))
		pic.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var tr := TextureRect.new()
		tr.texture = UIK.tex("res://assets/ui/%s_icon.png" % G.char)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.size = Vector2(60, 60)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.add_child(tr)
		pic.mouse_filter = Control.MOUSE_FILTER_PASS
		var who_tip: String = "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [DB.characters[G.char].name, DB.characters[G.char].role]
		if perm != "":
			who_tip += "\n[color=#8bf0a4]%s[/color]" % (tr("Bendiciones permanentes: %s.") % perm)
		if G.get("daily", "") != "":
			who_tip += "\n[color=#caa5ff]%s[/color]" % (tr("Reto diario %s: %s") % [G.daily, Daily.mod_name(G.get("dailyMod", ""))])
		UIK.tip(pic, who_tip + extra_tip)
		_tb_who.add_child(pic)
	var hp_txt := "%d/%d" % [G.hp, G.maxHp]
	if _tb_hp.text != hp_txt:
		_tb_hp.text = hp_txt
	var gold_txt := "%d" % G.gold
	if _tb_gold.text != gold_txt:
		_tb_gold.text = gold_txt
	var act: Dictionary = DB.acts[G.act - 1]
	var act_txt := "%s · %s" % [act.sub, act.name]
	var fv := Favors.active(G)
	if not fv.is_empty():
		act_txt += "  [%s]" % fv.name
	if Challenges.active(G) != "":
		act_txt += "\n" + ChallengeDlg.status_text(G, screen.get("C") if current == "combat" and screen != null else null)
	if _tb_act.text != act_txt:
		_tb_act.text = act_txt
	var deck_txt := str(G.deck.size())
	if _tb_deck_n.text != deck_txt:
		_tb_deck_n.text = deck_txt
	# reliquias (bajo la cabecera)
	var rkey := ",".join(G.relics)
	if rkey != _tb_relics_key:
		_tb_relics_key = rkey
		for c in _tb_relics.get_children():
			c.queue_free()
		# hasta 7 reliquias: iconos de 44 px en una fila de 380 px; con más, iconos de 32 px en una sola fila
		# (hasta 21) para que la fila no baje a pisar el contenido de la pantalla
		var nr: int = G.relics.size()
		var isz := 44 if nr <= 7 else 32
		var rsep := 6 if nr <= 7 else 3
		var rw := 380.0 if nr <= 7 else minf(float(nr * (isz + rsep)), 21.0 * (isz + rsep))
		_tb_relics.add_theme_constant_override("h_separation", rsep)
		_tb_relics.custom_minimum_size = Vector2(rw, 0)
		_tb_relics.size = Vector2(rw, isz)
		_tb_relics_end = _tb_relics.position.x + minf(float(nr * (isz + rsep)), rw) if nr > 0 else 0.0
		for id in G.relics:
			var r: Dictionary = DB.relics[id]
			var l: Control = Icons.frame("relic", id, isz, Color("#c9a24a"), true) if Icons.has("relic", id) else UIK.label(r.i, int(isz * 0.6), Color.WHITE, "sans", HORIZONTAL_ALIGNMENT_CENTER)
			l.custom_minimum_size = Vector2(isz, isz)   # tamaño fijo: la columna de reliquias no mete empujones
			if l is Label:
				(l as Label).size = Vector2(isz, isz)
				(l as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			UIK.tip(l, "[b][color=#f0cf7a]%s[/color][/b]\n%s\n[i][color=#a79fc0]%s[/color][/i]" % [r.n, r.d, tr("Clic o A (con R3): ficha y origen.")])
			l.set_meta("relic_id", id)
			var rid: String = id
			l.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					l.accept_event()
					Tip.hide_all()
					Dlg.relic_info(rid))
			_tb_relics.add_child(l)
	# pociones (solo se reconstruyen si cambia la lista de huecos/pociones)
	var pparts := PackedStringArray()
	for id in G.potions:
		pparts.append(str(id) if id != null else "-")
	var pkey := ",".join(pparts)
	if pkey != _tb_potions_key:
		_tb_potions_key = pkey
		for c in _tb_potions.get_children():
			c.queue_free()
		for i in G.potions.size():
			var id = G.potions[i]
			var slot: int = i
			var b := Button.new()
			b.custom_minimum_size = Vector2(46, 46)
			b.focus_mode = Control.FOCUS_NONE
			var sb := UIK.stylebox(Color("#0d1418", 0.9), Color("#2a3d46"), 2, 23, 0)
			if id != null:
				var p: Dictionary = DB.potions[id]
				sb = UIK.stylebox(Color("#0d1418", 0.9), Color(p.c), 2, 23, 0)
				b.expand_icon = true
				b.icon = Icons.tex("potion", id)
				if b.icon == null:
					b.text = p.i   # sin icono pintado todavía: el emoji de la poción
					b.add_theme_font_override("font", UIK.font())
					b.add_theme_font_size_override("font_size", 22)
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.add_theme_constant_override("icon_max_width", 40)
				for c in ["icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_normal_color"]:
					b.add_theme_color_override(c, Color.WHITE)
				UIK.tip(b, "[b][color=#f0cf7a]%s[/color][/b]\n%s\n[i]%s[/i]" % [p.n, p.d, tr("Haz clic para usarla en combate.")])
				b.pressed.connect(func(): if on_potion.is_valid(): on_potion.call(slot) else: toast(tr("Solo puedes usar pociones en combate.")))
			else:
				b.modulate = Color(1, 1, 1, 0.55)
				UIK.tip(b, "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [tr("Hueco de poción"), tr("Aquí se guardan las pociones.")])
			for st in ["normal", "hover", "pressed", "disabled", "focus"]:
				b.add_theme_stylebox_override(st, sb)
			_tb_potions.add_child(b)
	UIK.prof_add("Main.update_top", _pt)


## Botón de icono sin marco (crece al pasar el ratón).
func _icon_btn(icon_id: String, size: float, tip: String, fn: Callable) -> Control:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(size, size)
	b.pivot_offset = Vector2(size, size) / 2.0
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, empty)
	var ir: Control = Icons.frame("ui", icon_id, size, Color("#c9a24a"), true, 3)
	if not Icons.has("ui", icon_id):
		b.text = icon_id
	b.add_child(ir)
	b.mouse_entered.connect(func():
		b.create_tween().tween_property(b, "scale", Vector2(1.14, 1.14), 0.1)
		Sfx.play("select_soft", 0.4))
	b.mouse_exited.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	b.pressed.connect(func(): Sfx.play("click"); fn.call())
	UIK.tip(b, tip)
	return b


func _build_top() -> void:
	top = Control.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 120
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.z_index = 100
	var sh := TextureRect.new()
	sh.texture = UIK.grad_tex([[0.0, Color(0, 0, 0, 0.78)], [1.0, Color(0, 0, 0, 0)]])
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.stretch_mode = TextureRect.STRETCH_SCALE
	sh.size = Vector2(1280, 96)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sh)
	var left := HBoxContainer.new()
	left.position = Vector2(14, 6)
	left.add_theme_constant_override("separation", 18)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(left)
	_tb_who = HBoxContainer.new()
	left.add_child(_tb_who)
	var hp_box := _stat_box("hp", Color("#ff5a68"))
	_tb_hp = hp_box.get_node("Text")
	left.add_child(hp_box)
	var gold_box := _stat_box("gold", Color("#f6d56a"))
	_tb_gold = gold_box.get_node("Text")
	left.add_child(gold_box)
	var tray := PanelContainer.new()
	var tsb := UIK.stylebox(Color("#0a161c", 0.88), Color("#294651"), 2, 30, 8)
	tsb.content_margin_left = 10; tsb.content_margin_right = 10; tsb.content_margin_top = 6; tsb.content_margin_bottom = 6
	tray.add_theme_stylebox_override("panel", tsb)
	tray.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tb_potions = HBoxContainer.new()
	_tb_potions.add_theme_constant_override("separation", 6)
	tray.add_child(_tb_potions)
	left.add_child(tray)
	_tb_relics = HFlowContainer.new()
	_tb_relics.position = Vector2(14, 70)
	_tb_relics.custom_minimum_size = Vector2(380, 0)
	_tb_relics.size = Vector2(380, 44)
	_tb_relics.add_theme_constant_override("h_separation", 6)
	_tb_relics.add_theme_constant_override("v_separation", 6)
	_tb_relics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_tb_relics)
	# derecha
	var right := HBoxContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -330
	right.offset_right = -14
	right.offset_top = 6
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 8)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(right)
	right.add_child(_icon_btn("help", 58, "[b][color=#f0cf7a]%s[/color][/b]" % tr("Cómo jugar"), func(): Dlg.help()))
	right.add_child(_icon_btn("menu", 58, "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [tr("Pausa"), tr("Guardar y salir, rendirse (Esc)")], func(): Dlg.pause_menu()))
	var deck_b := _icon_btn("deck", 64, "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [tr("Tu mazo"), tr("Mira todas tus cartas.")], func(): open_deck_dialog())
	_tb_deck_n = UIK.label("0", 20, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	_tb_deck_n.size = Vector2(30, 26)
	_tb_deck_n.position = Vector2(32, 34)
	UIK.outlined(_tb_deck_n, 6)
	var badge := Panel.new()
	badge.add_theme_stylebox_override("panel", UIK.stylebox(Color("#b3202e"), Color("#ffd2d6"), 2, 13, 0))
	badge.size = Vector2(30, 26)
	badge.position = Vector2(30, 32)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck_b.add_child(badge)
	deck_b.add_child(_tb_deck_n)
	right.add_child(deck_b)
	right.add_child(_icon_btn("gear", 58, "[b][color=#f0cf7a]%s[/color][/b]\n%s" % [tr("Opciones"), tr("Volumen, idioma y controles.")], func(): Dlg.options()))
	_tb_act = UIK.label("", 15, Color("#cfc7e6"), "bold", HORIZONTAL_ALIGNMENT_RIGHT)
	_tb_act.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_tb_act.offset_left = -420
	_tb_act.offset_right = -18
	_tb_act.offset_top = 72
	UIK.outlined(_tb_act, 5)
	top.add_child(_tb_act)
	add_child(top)
	top.visible = false


func _stat_box(icon_id: String, color: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic: Control = Icons.frame("ui", icon_id, 50, Color("#c9a24a"), true, 2)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := UIK.label("", 30, color, "bold")
	l.name = "Text"
	UIK.outlined(l, 7)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


func _sorted_deck() -> Array:
	var d: Array = Meta.run.deck.duplicate()
	d.sort_custom(func(a, b): return a.id < b.id)
	return d


# ---------- Avisos ----------
## Una reliquia acaba de hacer algo: su icono late y aparece un rótulo breve con su nombre y efecto.
func pulse_relic(id: String) -> void:
	if _tb_relics == null or not DB.relics.has(id) or not top.visible:
		return
	var now := Time.get_ticks_msec()
	var last: int = _relic_last.get(id, -100000)
	_relic_last[id] = now
	if now - last < 400:   # ráfagas (varios golpes seguidos): un solo pulso
		return
	Sfx.play("relic", 0.8)
	var icon: Control = null
	for c in _tb_relics.get_children():
		if not c.is_queued_for_deletion() and c.get_meta("relic_id", "") == id:
			icon = c
	if icon == null:
		return
	icon.pivot_offset = icon.size / 2.0
	icon.modulate = Color(2.3, 2.0, 1.2)
	var tw := icon.create_tween().set_parallel(true)
	tw.tween_property(icon, "modulate", Color.WHITE, 0.7)
	if not Juice.calm():
		icon.scale = Vector2(1.55, 1.55)
		tw.tween_property(icon, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		Juice.ring(self, icon.global_position + icon.size / 2.0, UIK.GOLD, 16.0, 46.0, 0.45, 3.0)
	# chip compacto (icono + nombre) en una columna a la izquierda, bajo la barra de reliquias;
	# la descripción completa sigue en el tooltip del icono
	var r: Dictionary = DB.relics[id]
	var p := PanelContainer.new()
	var sb := UIK.stylebox(Color("#120d1d", 0.92), UIK.GOLD, 2, 14, 8)
	sb.content_margin_left = 6; sb.content_margin_right = 12; sb.content_margin_top = 3; sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.z_index = 3500
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Icons.has("relic", id):
		var ic: Control = Icons.rect("relic", id, 24)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic)
	var lb := UIK.rich("[b][color=#f0cf7a]%s[/color][/b] [color=#bfb6d6]%s[/color]" % [r.n, tr("¡se activa!")], 14)
	lb.autowrap_mode = TextServer.AUTOWRAP_OFF
	lb.fit_content = true
	lb.custom_minimum_size = Vector2(0, 0)   # el chip mide su texto (crece hasta 420 px) en vez de cortar el nombre
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lb)
	p.add_child(hb)
	add_child(p)
	p.reset_size()
	if p.size.x > 420.0:
		p.size.x = 420.0
	var slot := _relic_tags
	_relic_tags += 1
	# columna bajo la barra superior, a la derecha de la vida (antes caía encima de «94/94»)
	p.position = Vector2(200, TOP_H + float(slot) * (p.size.y + 6.0))
	p.modulate.a = 0.0
	var pt := p.create_tween()
	pt.tween_interval(slot * 0.12)
	pt.tween_property(p, "modulate:a", 1.0, 0.15)
	pt.tween_interval(1.3)
	pt.tween_property(p, "modulate:a", 0.0, 0.35)
	pt.tween_callback(func():
		_relic_tags = maxi(0, _relic_tags - 1)
		p.queue_free())


func toast(msg: String) -> void:
	toast_lbl.text = msg
	# el aviso va en una línea: se baja la fuente (22 → 14) para que quepa entero antes que recortarlo
	var f := UIK.font("bold")
	var fs := 22
	while fs > 14 and f.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > toast_lbl.size.x - 8.0:
		fs -= 1
	toast_lbl.add_theme_font_size_override("font_size", fs)
	if _toast_tw and _toast_tw.is_valid():
		_toast_tw.kill()
	toast_lbl.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(1.9)
	_toast_tw.tween_property(toast_lbl, "modulate:a", 0.0, 0.4)
