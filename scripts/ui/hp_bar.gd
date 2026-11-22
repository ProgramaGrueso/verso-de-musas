class_name HpBar
extends Control
## Barra de vida con relleno animado y texto "hp / max".

var hp := 0
var max_hp := 1
var shown := 1.0          # fracción mostrada (animada)
var trail := 1.0          # estela de daño
var fill_top := Color("#ff6572")
var fill_bot := Color("#b31b2a")
var font_size := 13
var _tw: Tween
var _tw2: Tween
var _init_done := false
var _sb_r := -1
var _sb_bot_col := Color()
var _sb_top_col := Color()
var _sb_bg: StyleBoxFlat
var _sb_trail: StyleBoxFlat
var _sb_bot: StyleBoxFlat
var _sb_top: StyleBoxFlat


func _init(w: float = 230.0, h: float = 18.0) -> void:
	custom_minimum_size = Vector2(w, h)
	size = Vector2(w, h)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(p_hp: int, p_max: int, animate: bool = true) -> void:
	var new_max := maxi(1, p_max)
	if _init_done and p_hp == hp and new_max == max_hp:
		return
	var first := not _init_done
	_init_done = true
	hp = p_hp
	max_hp = new_max
	var target := clampf(float(maxi(0, hp)) / max_hp, 0.0, 1.0)
	if not animate or first or not is_inside_tree():
		shown = target
		trail = target
		queue_redraw()
		return
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(v): shown = v; queue_redraw(), shown, target, 0.3)
	if _tw2 and _tw2.is_valid():
		_tw2.kill()
	_tw2 = create_tween()
	if target < trail:
		_tw2.tween_interval(0.35)
	_tw2.tween_method(func(v): trail = v; queue_redraw(), trail, target, 0.4)


func _ensure_styles(ri: int) -> void:
	if _sb_bg != null and _sb_r == ri and _sb_bot_col == fill_bot and _sb_top_col == fill_top:
		return
	_sb_r = ri
	_sb_bot_col = fill_bot
	_sb_top_col = fill_top
	_sb_bg = UIK.stylebox(Color(0, 0, 0, 0.72), Color.BLACK, 2, ri, 0)
	var ri2 := maxi(0, ri - 2)
	_sb_trail = UIK.stylebox(Color("#ffd0a0", 0.85), Color(0, 0, 0, 0), 0, ri2, 0)
	_sb_bot = UIK.stylebox(fill_bot, Color(0, 0, 0, 0), 0, ri2, 0)
	_sb_top = UIK.stylebox(fill_top, Color(0, 0, 0, 0), 0, ri2, 0)


func _draw() -> void:
	var ri := int(size.y / 2.0)
	_ensure_styles(ri)
	draw_style_box(_sb_bg, Rect2(Vector2.ZERO, size))
	var inner := Rect2(Vector2(2, 2), size - Vector2(4, 4))
	if trail > shown:
		var tw := inner.size.x * trail
		draw_style_box(_sb_trail, Rect2(inner.position, Vector2(maxf(tw, 0.0), inner.size.y)))
	var fw := inner.size.x * shown
	if fw > 1.0:
		var h2 := inner.size.y / 2.0
		draw_style_box(_sb_bot, Rect2(inner.position, Vector2(fw, inner.size.y)))
		draw_style_box(_sb_top, Rect2(inner.position, Vector2(fw, h2 + 1)))
	var txt := "%d / %d" % [maxi(0, hp), max_hp]
	var f := UIK.font("bold")
	var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var pos := Vector2((size.x - ts.x) / 2.0, (size.y + ts.y) / 2.0 - f.get_descent(font_size))
	draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color.BLACK)
	draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
