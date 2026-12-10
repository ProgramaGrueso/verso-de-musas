extends Node
## Carga en segundo plano de las hojas de MuseSprite: pedir una animación antes de que termine de cargar no da
## error ni textura vacía, y liberar la musa con cargas pendientes no rompe nada.
## Uso: godot --headless --path . res://tests/muse_async_test.tscn

var ok := 0
var fail := 0


func check(cond: bool, label: String) -> void:
	if cond:
		ok += 1
	else:
		fail += 1
		print("FALLA ", label)


func _ready() -> void:
	for mu in DB.sprites.keys():
		var s := MuseSprite.new(mu, 273.0)
		add_child(s)
		check(s._tex_rect.texture != null, "%s: idle con textura" % mu)
		s.preload_all()
		check(s._pending.size() == s.m.anims.size() - 1, "%s: hojas pedidas en segundo plano" % mu)
		# se pide la animación sin esperar: debe bloquear lo justo y dibujar un fotograma válido
		for a in ["attack", "attack_heavy", "cast", "hurt", "die"]:
			s.play(a)
			var t: Texture2D = s._tex_rect.texture
			check(t != null and t is AtlasTexture and t.atlas != null, "%s/%s: textura no vacía nada más pedirla" % [mu, a])
			check(t.get_width() > 0 and t.get_height() > 0, "%s/%s: tamaño de fotograma" % [mu, a])
			for i in 3:
				s._step()
				check(s._tex_rect.texture != null and s._tex_rect.texture.atlas != null, "%s/%s: fotograma %d" % [mu, a, i])
			s.dead = false
			s.anim = "idle"
			s._last_anim = ""
		s.queue_free()
	await get_tree().process_frame
	# salir con cargas pendientes: se libera antes de que acaben
	for mu in DB.sprites.keys():
		var s2 := MuseSprite.new(mu, 273.0)
		add_child(s2)
		s2.preload_all()
		s2.free()
	for i in 30:
		await get_tree().process_frame
	# y volver a entrar al mismo combate: las hojas ya pedidas se sirven sin error
	var s3 := MuseSprite.new("zafiro", 273.0)
	add_child(s3)
	s3.preload_all()
	s3.play("attack_heavy")
	check(s3._tex_rect.texture != null and s3._tex_rect.texture.atlas != null, "reentrada tras liberar con cargas pendientes")
	print("RESULTADO: %d ok, %d fallan" % [ok, fail])
	get_tree().quit(1 if fail > 0 else 0)
