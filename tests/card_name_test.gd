extends Node
## El nombre de TODAS las cartas (ES y EN, normales y mejoradas, 4 anchos de carta) cabe en su banda:
## no pisa el círculo del coste, no se sale de la banda, usa como mucho 2 líneas y no baja de NAME_MIN_FS.
## Uso: godot --headless --path . res://tests/card_name_test.tscn

var ok := 0
var fail := 0
var shown := 0


func wait_frame() -> void:
	await get_tree().process_frame


func bad(label: String) -> void:
	fail += 1
	if shown < 40:
		print("FALLA ", label)
		shown += 1


func _ready() -> void:
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0
	var host := Control.new()
	add_child(host)
	var ids: Array = DB.cards.keys()
	var worst := {}
	for lang in ["es", "en"]:
		Loc.set_lang(lang, {})
		for w in [112.0, 142.0, 168.0, 230.0]:
			for up in [false, true]:
				var batch := []
				for id in ids:
					var inst := {"uid": 1, "id": id, "up": false}
					if up:
						if not Eng.can_upgrade(inst):
							continue
						inst.up = true
					var cv := CardView.create(inst, null, w, false)
					host.add_child(cv)
					batch.append(cv)
				await wait_frame()
				for cv in batch:
					var c := cv as CardView
					var nm: String = c._name.text
					var tag := "%s %s w=%d%s «%s»" % [lang, c.inst.id, int(w), " (+)" if up else "", nm]
					var fs := int(c._name.get_theme_font_size("font_size"))
					var ok_all := true
					var f := c._name.get_theme_font("font")
					if fs < c.name_min_fs():
						bad(tag + ": fuente %d < mínimo %d" % [fs, CardView.NAME_MIN_FS]); ok_all = false
					if not c._name_fits(f, fs, c._name.size.x):
						bad(tag + ": no cabe en la banda a %d px" % fs); ok_all = false
					if c._name.position.x < c._cost_bg.position.x + c._cost_bg.size.x:
						bad(tag + ": el nombre pisa el coste"); ok_all = false
					var band := Rect2(c._name_band.position, c._name_band.size)
					if not band.encloses(Rect2(c._name.position, c._name.size)):
						bad(tag + ": el nombre se sale de la banda"); ok_all = false
					if c._name.position.x + c._name.size.x > c.w:
						bad(tag + ": el nombre se sale de la carta"); ok_all = false
					var lines := c._name.get_line_count()
					if lines > 2 or lines * f.get_height(fs) > c._name.size.y + 0.5:
						bad(tag + ": %d líneas no caben (alto %.1f)" % [lines, c._name.size.y]); ok_all = false
					var key := "%s w=%d" % [lang, int(w)]
					worst[key] = mini(int(worst.get(key, 99)), fs)
					if ok_all:
						ok += 1
				for cv in batch:
					host.remove_child(cv)
					cv.queue_free()
	print("tamaño mínimo de fuente usado: ", worst)
	print("RESULTADO: %d ok, %d fallan" % [ok, fail])
	get_tree().quit(1 if fail > 0 else 0)
