extends Node
## Verifica el onboarding contextual (Fase 2.4): minitutoriales de Cuerda, Orbes, Osty y Calor/Resplandor,
## disparo único con persistencia en Meta.data.seenTut, y «Cómo jugar» con tarjetas de diagrama en ES/EN.

var _ok := 0
var _fail := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_ok += 1
		print("ok   %s" % msg)
	else:
		_fail += 1
		print("FALLA %s" % msg)


func _wait(frames: int = 3) -> void:
	for _i in frames:
		await get_tree().process_frame


func _top_overlay():
	if Main.I == null or Main.I.overlay_host.get_child_count() == 0:
		return null
	return Main.I.overlay_host.get_child(Main.I.overlay_host.get_child_count() - 1)


func _ready() -> void:
	var m: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(m)
	await _wait(4)
	Meta.data["seenTut"] = []

	# 1) Sin tutorial_force en headless, Claudia no abre el tutorial (no interrumpe tests automáticos)
	CombatScreen.tutorial_force = false
	Meta.run = Eng.new_run("claudia", {"seed": 101})
	Nav.combat(["crab"], "normal")
	await _wait(5)
	_check(_top_overlay() == null, "headless sin force: no abre tutorial")
	_check(not Meta.seen_tut("osty"), "headless sin force: no marca osty como visto")

	# 2) Con tutorial_force, Claudia abre el tutorial de Osty al empezar el combate
	CombatScreen.tutorial_force = true
	Nav.combat(["crab"], "normal")
	await _wait(5)
	var ov = _top_overlay()
	_check(ov != null and ov.get_meta("tutorial_id", "") == "osty", "claudia: abre tutorial de Osty")
	_check(Meta.seen_tut("osty"), "claudia: marca osty como visto en Meta")
	if ov != null:
		ov.close(null)
	await _wait(4)
	_check(_top_overlay() == null and not (Main.I.screen as CombatScreen).busy, "claudia: cerrar tutorial libera combate")

	# No vuelve a abrirse una segunda vez
	Nav.combat(["crab"], "normal")
	await _wait(5)
	_check(_top_overlay() == null, "claudia: osty no se repite en el segundo combate")

	# 3) Irene: sin Cuerda no abre todavía; al ganar Cuerda se abre el tutorial de Cuerda
	Meta.run = Eng.new_run("irene", {"seed": 102})
	Meta.run.relics = []   # sin reliquia inicial: empieza el turno con 0 de Cuerda
	Nav.combat(["crab"], "normal")
	await _wait(5)
	_check(_top_overlay() == null, "irene: sin Cuerda no abre tutorial todavía")
	var cs := Main.I.screen as CombatScreen
	Eng.add_status(cs.C, cs.C.pl, "cuerda", 2)
	cs._maybe_tutorial()
	await _wait(4)
	ov = _top_overlay()
	_check(ov != null and ov.get_meta("tutorial_id", "") == "cuerda", "irene: abre tutorial al ganar Cuerda")
	_check(Meta.seen_tut("cuerda"), "irene: marca cuerda como visto")
	if ov != null:
		ov.close(null)
	await _wait(3)

	# 4) Selene: al canalizar un orbe se abre el tutorial de Orbes
	Meta.run = Eng.new_run("selene", {"seed": 103})
	Nav.combat(["crab"], "normal")
	await _wait(5)
	cs = Main.I.screen as CombatScreen
	if _top_overlay() == null:
		Eng.channel_orb(cs.C, "ola")
		cs._maybe_tutorial()
		await _wait(4)
	ov = _top_overlay()
	_check(ov != null and ov.get_meta("tutorial_id", "") == "orbs", "selene: abre tutorial al canalizar orbe")
	_check(Meta.seen_tut("orbs"), "selene: marca orbs como visto")
	if ov != null:
		ov.close(null)
	await _wait(3)

	# 5) Aurora: al ganar Calor se abre el tutorial de Calor y Resplandor
	Meta.run = Eng.new_run("aurora", {"seed": 104})
	Nav.combat(["crab"], "normal")
	await _wait(5)
	cs = Main.I.screen as CombatScreen
	Eng.add_status(cs.C, cs.C.pl, "calor", 1)
	cs._maybe_tutorial()
	await _wait(4)
	ov = _top_overlay()
	_check(ov != null and ov.get_meta("tutorial_id", "") == "calor", "aurora: abre tutorial al ganar Calor")
	_check(Meta.seen_tut("calor"), "aurora: marca calor como visto")
	if ov != null:
		ov.close(null)
	await _wait(3)

	# 6) «Cómo jugar» con tarjetas de diagrama en ES y EN
	for lang in ["es", "en"]:
		Loc.set_lang(lang, Meta.settings)
		Dlg.help()
		await _wait(4)
		ov = _top_overlay()
		_check(ov != null, "help (%s): se abre correctamente" % lang)
		if ov != null:
			ov.close(null)
		await _wait(3)

	Loc.set_lang("es", Meta.settings)
	CombatScreen.tutorial_force = false
	# 7) Regresión: Dlg.upgrade_note nunca debe dejar rutas res:// ni etiquetas [img] en ninguna carta
	var bad_notes := []
	for id in DB.cards.keys():
		var inst := {"id": id, "up": false}
		if not Eng.can_upgrade(inst):
			continue
		var note := Dlg.upgrade_note(inst)
		if note.contains("res://") or note.contains(".webp") or note.contains("[img"):
			bad_notes.append("%s: %s" % [id, note])
	_check(bad_notes.is_empty(), "upgrade_note: 0 rutas res:// en todas las cartas (%d fallan)" % bad_notes.size())
	var ext_note := Dlg.upgrade_note({"id": "aurora_transcendence", "up": false})
	_check(ext_note.contains("⚡") and not ext_note.contains("res://"), "upgrade_note(Éxtasis Solar): '%s'" % ext_note)
	print("RESULTADO: %d ok, %d fallan" % [_ok, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
