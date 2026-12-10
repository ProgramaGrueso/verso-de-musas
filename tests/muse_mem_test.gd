extends Node
## Las hojas de sprites que MuseSprite pide en segundo plano y no llegan a usarse no se quedan retenidas.
## Entra y sale de un combate real con cada una de las 6 musas (2 vueltas, sin jugar cartas) y mide la
## memoria estática (y, con ventana, la de texturas y vídeo). También cubre: dos sprites de la misma musa a la
## vez, revancha inmediata, salir con la carga en curso, y que salir no bloquee.
## Uso: godot --headless --path . res://tests/muse_mem_test.tscn [-- <límite MB estática, 600>]
## Referencia medida sin ventana (6 musas x 2 vueltas): ver ENTREGA del arreglo.

const LIMIT_DEFAULT := 600.0
var ok := 0
var fail := 0
var main: Control


func check(cond: bool, label: String) -> void:
	if cond:
		ok += 1
		print("ok   ", label)
	else:
		fail += 1
		print("FALLA ", label)


func frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func mem() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0


func _ready() -> void:
	var limit := LIMIT_DEFAULT
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		limit = float(args[0])
	Meta.settings.music = 0.0
	Meta.settings.sfx = 0.0
	Meta.settings["calm"] = true
	CombatScreen.test_mode = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await frames(30)
	var base := mem()
	var worst_leave := 0.0
	var peak := 0.0
	for round_i in 2:
		for mu in DB.sprites.keys():
			var G := Eng.new_run(mu, {"seed": 7})
			Meta.run = G
			G.map = RunGen.gen_map_game(G)
			Nav.combat(["dockrat", "jelly", "crab"], "normal")
			await frames(6)
			var t0 := Time.get_ticks_usec()
			Nav.map()
			await frames(1)
			worst_leave = maxf(worst_leave, (Time.get_ticks_usec() - t0) / 1000.0)
			await frames(3)
			peak = maxf(peak, mem())
			print("  %s r%d: estatica %.0f MB, texturas %.0f MB, video %.0f MB" % [mu, round_i + 1, mem(),
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	await frames(60)
	var after := mem()
	print("MEM estatica: base %.0f MB, pico %.0f MB, final %.0f MB | texturas %.0f MB, video %.0f MB | salir del combate (peor) %.1f ms" % [
		base, peak, after,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, worst_leave])
	check(peak < limit, "memoria estática tras 6 musas x 2 vueltas < %.0f MB (pico %.0f)" % [limit, peak])
	check(worst_leave < 150.0, "salir del combate no se bloquea (%.1f ms)" % worst_leave)
	# la mejora se conserva: pedir las hojas cuesta poco y la primera animación de ataque no da tirón
	var e := MuseSprite.new("selene", 273.0)
	add_child(e)
	var t1 := Time.get_ticks_usec()
	e._sheet("idle")
	var t_idle := (Time.get_ticks_usec() - t1) / 1000.0
	t1 = Time.get_ticks_usec()
	e.preload_all()
	var t_req := (Time.get_ticks_usec() - t1) / 1000.0
	await frames(90)
	t1 = Time.get_ticks_usec()
	e.play("attack")
	var t_atk := (Time.get_ticks_usec() - t1) / 1000.0
	print("  pedir hojas %.2f ms (idle aparte %.1f ms), primer ataque %.2f ms" % [t_req, t_idle, t_atk])
	check(t_req < 10.0, "preparar las animaciones < 10 ms (%.2f)" % t_req)
	check(t_atk < 10.0, "primera animación de ataque sin tirón (%.2f ms)" % t_atk)
	e.free()
	# dos sprites de la misma musa: uno no le quita la carga al otro
	var a := MuseSprite.new("lia", 273.0)
	var b := MuseSprite.new("lia", 273.0)
	add_child(a)
	add_child(b)
	a.preload_all()
	b.preload_all()
	a.play("attack")
	check(a._tex_rect.texture != null and a._tex_rect.texture.atlas != null, "gemelo A dibuja su hoja")
	b.play("die")
	check(b._tex_rect.texture != null and b._tex_rect.texture.atlas != null, "gemelo B dibuja su hoja tras recogerla A")
	a.free()
	b.free()
	# revancha inmediata: se libera con cargas en curso y se vuelve a pedir enseguida
	var c := MuseSprite.new("zafiro", 273.0)
	add_child(c)
	c.preload_all()
	c.free()
	var d := MuseSprite.new("zafiro", 273.0)
	add_child(d)
	d.preload_all()
	d.play("cast")
	check(d._tex_rect.texture != null and d._tex_rect.texture.atlas != null, "revancha inmediata dibuja")
	d.free()
	await frames(120)
	# estado del cargador: tras liberar todo, ninguna hoja puede quedar pedida y sin recoger (3 = LOADED retenida)
	var cases := [["revancha x2", "lia", 2, 0], ["revancha x4", "aurora", 4, 0], ["revancha x3 con 3 fotogramas", "irene", 3, 3]]
	for cs in cases:
		for _i in int(cs[2]):
			var r := MuseSprite.new(cs[1], 273.0)
			add_child(r)
			r.preload_all()
			r.free()
			await frames(int(cs[3]))
	for order in [0, 1]:   # dos vivos a la vez, liberados en distinto orden; el primero usa una hoja
		var p1 := MuseSprite.new("selene", 273.0)
		var p2 := MuseSprite.new("selene", 273.0)
		add_child(p1)
		add_child(p2)
		p1.preload_all()
		p2.preload_all()
		p1.play("hurt")
		if order == 0:
			p1.free()
			p2.free()
		else:
			p2.free()
			p1.free()
	await get_tree().create_timer(3.0).timeout
	for mu in ["lia", "aurora", "irene", "selene"]:
		var bad := []
		for an in DB.sprites[mu].anims.keys():
			if an == "idle":
				continue
			var stt := ResourceLoader.load_threaded_get_status("res://assets/sprites/%s_%s.webp" % [mu, an])
			if stt != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				bad.append("%s=%d" % [an, stt])
		check(bad.is_empty(), "%s: ninguna hoja queda retenida en el cargador %s" % [mu, str(bad)])
	var owners = (load("res://scripts/ui/muse_sprite.gd") as GDScript).get("_owners")   # tolerante: las versiones antiguas no lo tienen
	var orphans = (load("res://scripts/ui/muse_sprite.gd") as GDScript).get("_orphans")
	check(owners == null or owners.is_empty(), "sin dueños de carga tras liberar todo")
	check(orphans == null or orphans.is_empty(), "sin cargas huérfanas pendientes de recoger")
	print("RESULTADO: %d ok, %d fallan" % [ok, fail])
	get_tree().quit(1 if fail > 0 else 0)
