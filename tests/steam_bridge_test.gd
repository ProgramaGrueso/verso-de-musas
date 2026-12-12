extends Node
## Puente de Steam (scripts/core/steam_bridge.gd) contra un Steam simulado: sin la extensión no hace nada; con ella
## inicializa, sube los logros locales, marca los nuevos sin repetir, agrupa storeStats, fija la presencia y traduce
## el idioma de Steam. También comprueba que tools/steam/achievements.csv lista todos los logros de data/progress.json.
## Uso: XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/steam_bridge_test.tscn

const Bridge := preload("res://scripts/core/steam_bridge.gd")
var ok := 0
var fail := 0


class FakeSteam extends Object:
	var calls: Array = []
	var ach := {}
	var lang := "latam"
	signal overlay_toggled(active: bool, user_initiated: bool, app_id: int)
	func steamInitEx(app_id: int, _embed: bool) -> Dictionary:
		calls.append(["init", app_id])
		return {"status": 0, "verbal": "ok"}
	func run_callbacks() -> void:
		pass
	func isSteamRunningOnSteamDeck() -> bool:
		return true
	func getAchievement(n: String) -> Dictionary:
		return {"ret": true, "achieved": ach.has(n)}
	func setAchievement(n: String) -> bool:
		ach[n] = true
		calls.append(["set", n])
		return true
	func storeStats() -> bool:
		calls.append(["store"])
		return true
	func setRichPresence(k: String, v: String) -> bool:
		calls.append(["rp", k, v])
		return true
	func getCurrentGameLanguage() -> String:
		return lang
	func steamShutdown() -> void:
		calls.append(["shutdown"])
	func count(kind: String) -> int:
		var n := 0
		for c in calls:
			if c[0] == kind:
				n += 1
		return n


func check(cond: bool, label: String) -> void:
	if cond:
		ok += 1
		print("ok   ", label)
	else:
		fail += 1
		print("FALLA ", label)


func _ready() -> void:
	# 1) sin extensión: el autoload queda inactivo y las llamadas no fallan
	var auto := get_node("/root/SteamBridge")
	check(not auto.active, "sin GodotSteam el puente está inactivo")
	auto.unlock("primer_jefe")
	auto.presence("#Menu")
	check(auto.game_language() == "", "sin Steam no hay idioma de Steam")

	# 2) con un Steam simulado
	var fake := FakeSteam.new()
	Engine.register_singleton("Steam", fake)
	Meta.data["ach"] = {"primer_jefe": 1, "acto2": 2}
	var b: Node = Bridge.new()
	add_child(b)
	await get_tree().process_frame
	await get_tree().process_frame
	check(b.active, "con Steam el puente se activa")
	check(b.on_deck, "detecta Steam Deck")
	check(fake.calls[0] == ["init", int(ProjectSettings.get_setting("steam/app_id", 480))], "steamInitEx con el App ID de project.godot")
	check(fake.ach.has("ACH_PRIMER_JEFE") and fake.ach.has("ACH_ACTO2"), "sube los logros locales al arrancar")
	var sets := fake.count("set")
	b.unlock("primer_jefe")
	check(fake.count("set") == sets, "no repite un logro ya marcado")
	Meta.achieved.emit({"id": "nm1"})
	check(fake.ach.has("ACH_NM1"), "Meta.achieved marca el logro en Steam")
	check(fake.count("store") == 0, "storeStats se agrupa (aún no)")
	await get_tree().create_timer(0.7).timeout
	check(fake.count("store") == 1, "storeStats una sola vez tras la ráfaga")
	b.presence("#InRun", {"muse": "Lia", "act": "2"})
	check(["rp", "muse", "Lia"] in fake.calls and ["rp", "steam_display", "#InRun"] in fake.calls, "presencia con variables y token")
	check(b.game_language() == "es", "latam -> es")
	fake.lang = "english"
	check(b.game_language() == "en", "english -> en")
	fake.lang = "german"
	check(b.game_language() == "en", "otro idioma -> en")
	b.queue_free()
	await get_tree().process_frame
	check(fake.count("shutdown") == 1, "steamShutdown al salir")
	Engine.unregister_singleton("Steam")

	# 3) la lista de logros para Steamworks está completa
	var csv := FileAccess.get_file_as_string("res://tools/steam/achievements.csv")
	for a in Progress.achievements():
		check(csv.contains(Bridge.ACH_PREFIX + str(a.id).to_upper() + ","), "achievements.csv tiene " + str(a.id))

	print("RESULTADO: %d ok, %d fallan" % [ok, fail])
	fake.free()
	get_tree().quit(1 if fail > 0 else 0)
