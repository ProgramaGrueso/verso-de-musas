extends Node
## Puente con Steam (logros, presencia, Steam Deck e idioma). Opcional: solo actúa si el build lleva la extensión
## GodotSteam (addons/godotsteam, ver STEAM.md). Sin ella —editor, tests, itch.io, web— todo es un no-op y el juego
## funciona igual: los logros siguen guardándose en Meta.data.ach y la nube la hace Steam Auto-Cloud sobre user://.
##
## Nunca se llama a `Steam.x()` directamente: el singleton se busca con Engine.get_singleton y los métodos se invocan
## con call(), así el script compila aunque la extensión no esté instalada.

## App ID de Steamworks. Se lee de project.godot (`steam/app_id`); 480 (Spacewar) sirve para probar sin App ID propio.
const DEFAULT_APP_ID := 480
## Nombre de API de un logro en Steamworks: ACH_ + id en mayúsculas (tools/steam/achievements.csv los lista).
const ACH_PREFIX := "ACH_"

var steam: Object = null      # singleton «Steam» de GodotSteam o null
var active := false           # Steam inicializado y con usuario
var on_deck := false          # Steam Deck (por Steam o por la variable de entorno SteamDeck=1)
var overlay_open := false
var _pending_store := false
var _store_timer := 0.0

signal overlay_toggled(open: bool)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	on_deck = OS.get_environment("SteamDeck") == "1"
	if OS.has_feature("web") or OS.get_environment("VDM_NO_STEAM") == "1":
		return
	if not Engine.has_singleton("Steam"):
		return
	steam = Engine.get_singleton("Steam")
	var app_id := int(ProjectSettings.get_setting("steam/app_id", DEFAULT_APP_ID))
	var ok := false
	if steam.has_method("steamInitEx"):
		var r = steam.call("steamInitEx", app_id, false)
		ok = r is Dictionary and int(r.get("status", 1)) == 0
		if not ok:
			push_warning("Steam no disponible: %s" % str(r))
	elif steam.has_method("steamInit"):
		var r = steam.call("steamInit")
		ok = r is Dictionary and int(r.get("status", 0)) == 1
	if not ok:
		steam = null
		return
	active = true
	if steam.has_method("isSteamRunningOnSteamDeck") and bool(steam.call("isSteamRunningOnSteamDeck")):
		on_deck = true
	if steam.has_signal("overlay_toggled"):
		steam.connect("overlay_toggled", _on_overlay)
	_connect_meta.call_deferred()


func _connect_meta() -> void:
	if not active:
		return
	Meta.achieved.connect(func(a): unlock(str(a.get("id", ""))))
	sync_achievements()


func _process(dt: float) -> void:
	if not active:
		return
	steam.call("run_callbacks")
	if _pending_store:
		_store_timer -= dt
		if _store_timer <= 0.0:
			_pending_store = false
			steam.call("storeStats")


func _exit_tree() -> void:
	if active:
		if _pending_store:
			steam.call("storeStats")
		if steam.has_method("steamShutdown"):
			steam.call("steamShutdown")
		active = false


# ---------- Logros ----------
## Marca un logro en Steam. El guardado de stats se agrupa (0,5 s) para no llamar a storeStats en ráfaga.
func unlock(id: String) -> void:
	if not active or id == "":
		return
	var api := ACH_PREFIX + id.to_upper()
	var cur = steam.call("getAchievement", api)
	if cur is Dictionary and bool(cur.get("achieved", false)):
		return
	steam.call("setAchievement", api)
	_pending_store = true
	_store_timer = 0.5


## Sube a Steam los logros ya conseguidos en el guardado local (quien jugó antes de tener Steam, otro PC, etc.).
func sync_achievements() -> void:
	if not active:
		return
	var ach = Meta.data.get("ach", {})
	if ach is Dictionary:
		for id in ach.keys():
			unlock(str(id))


## Solo para pruebas internas: borra los logros de Steam (no los locales).
func reset_achievements() -> void:
	if active and steam.has_method("resetAllStats"):
		steam.call("resetAllStats", true)
		steam.call("storeStats")


# ---------- Presencia (lo que ven tus amigos) ----------
## clave «steam_display» = token de localización definido en tools/steam/rich_presence_*.vdf.
func presence(token: String, vars: Dictionary = {}) -> void:
	if not active:
		return
	for k in vars.keys():
		steam.call("setRichPresence", str(k), str(vars[k]))
	steam.call("setRichPresence", "steam_display", token)


# ---------- Varios ----------
## Idioma de Steam para el primer arranque («es»/«en») o "" si no hay Steam.
func game_language() -> String:
	if not active or not steam.has_method("getCurrentGameLanguage"):
		return ""
	var l := str(steam.call("getCurrentGameLanguage"))
	if l in ["spanish", "latam"]:
		return "es"
	return "en" if l != "" else ""


func _on_overlay(open: bool, _user_initiated: bool = false, _app_id: int = 0) -> void:
	overlay_open = open
	overlay_toggled.emit(open)
