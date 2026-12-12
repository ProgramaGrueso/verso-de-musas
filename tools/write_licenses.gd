extends SceneTree
## Escribe THIRD_PARTY_LICENSES.txt (licencia de Godot, sus componentes y las fuentes del juego).
## Uso: godot --headless --path . --script tools/write_licenses.gd -- <ruta de salida>

const FONTS := [
	["Cinzel", "Copyright 2020 The Cinzel Project Authors", "OFL-1.1"],
	["Noto Sans", "Copyright 2022 The Noto Project Authors", "OFL-1.1"],
	["Noto Color Emoji", "Copyright 2021 Google Inc.", "OFL-1.1"],
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "THIRD_PARTY_LICENSES.txt"
	var t := "Verso de Musas · licencias de terceros / third-party licenses\n"
	t += "=".repeat(70) + "\n\n"
	t += "Godot Engine (https://godotengine.org)\n\n" + Engine.get_license_text() + "\n\n"
	t += "=".repeat(70) + "\nComponentes de Godot / Godot components\n" + "=".repeat(70) + "\n\n"
	var used := {}
	for c in Engine.get_copyright_info():
		t += "- %s\n" % c.get("name", "")
		for part in c.get("parts", []):
			for cr in part.get("copyright", []):
				t += "    © %s\n" % cr
			var lic := str(part.get("license", ""))
			t += "    License: %s\n" % lic
			for l in lic.replace("(", " ").replace(")", " ").replace(" or ", " ").replace(" and ", " ").split(" ", false):
				used[l] = true
		t += "\n"
	t += "=".repeat(70) + "\nTipografías / Fonts\n" + "=".repeat(70) + "\n\n"
	for f in FONTS:
		t += "- %s · %s · %s\n" % f
	used["OFL-1.1"] = true
	t += "- DejaVu Sans · Bitstream Vera / Arev (ver abajo)\n\n"
	var info := Engine.get_license_info()
	for l in used.keys():
		if info.has(l):
			t += "=".repeat(70) + "\n" + l + "\n" + "=".repeat(70) + "\n\n" + str(info[l]) + "\n\n"
	var dv := FileAccess.get_file_as_string("res://assets/fonts/DejaVuSans.LICENSE.txt")
	if dv != "":
		t += "=".repeat(70) + "\nDejaVu Sans\n" + "=".repeat(70) + "\n\n" + dv + "\n"
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		push_error("no se pudo escribir " + out)
		quit(1)
		return
	f.store_string(t)
	f.close()
	print("licencias: ", out)
	quit(0)
