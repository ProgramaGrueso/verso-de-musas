#!/bin/sh
# Build Linux de Verso de Musas (preset "Linux" de export_presets.cfg) en export/linux/.
# Uso: tools/build_linux.sh [release|debug]
# Sin plantillas linux_*.x86_64 de Godot 4.7.2 exporta solo el .pck (se ejecuta con
# `godot --main-pack export/linux/VersoDeMusas.pck`).
set -eu
cd "$(dirname "$0")/.."
MODE="${1:-release}"
OUT=export/linux
TPL="$HOME/.local/share/godot/export_templates/4.7.2.stable/linux_${MODE}.x86_64"
mkdir -p "$OUT"
# Los .import no están en git: una copia antigua conserva los ajustes con los que se importó y el .pck sale distinto.
# Se igualan a importer_defaults de project.godot (calidad general) más estas excepciones de peso; Godot reimporta
# solo lo que cambia. Los originales de assets/ no se tocan: el recorte y la calidad se aplican al importar.
#   cartas  : lado mayor 400 px (se ven como mucho a ~345 px a 1080p; el original mide 560x424)
#   iconos  : lado mayor 176 px (el mayor se pinta a 112 -> 168 px a 1080p; el original mide 192)
#   fondos de evento/favor y mapas: calidad 0,6 (paisajes sin caras, ya escalados 1,5x a 1080p)
#   sprites, retratos, finales, lore y la interfaz de las musas: calidad general sin recorte
# assets/ui/*_button.png no se usa en ningún sitio y se excluye en export_presets.cfg.
Q=$(sed -n 's|^"compress/lossy_quality": *\([0-9.]*\).*|\1|p' project.godot)
test -n "$Q"
# setp <carpeta> <clave> <valor>: fija clave=valor en los .import de la carpeta; CHANGED=1 si alguno cambió
CHANGED=0
setp() {
	for f in $(grep -rl --include='*.import' "^$2=" "$1" 2>/dev/null); do
		grep -qx "$2=$3" "$f" || { sed -i "s|^$2=.*|$2=$3|" "$f"; CHANGED=1; }
	done
}
apply_import_params() {
	for d in assets/*/; do
		case "$d" in
			assets/bg/|assets/map/) setp "$d" compress/lossy_quality 0.6 ;;
			*) setp "$d" compress/lossy_quality "$Q" ;;
		esac
	done
	setp assets/cards process/size_limit 400
	setp assets/icons process/size_limit 176
}
apply_import_params
godot --headless --path . --import >/dev/null 2>&1 || true
# en un clon limpio los .import nacen en la importación anterior: se aplican ahora y se reimporta lo que cambie
CHANGED=0
apply_import_params
if [ "$CHANGED" = 1 ]; then godot --headless --path . --import >/dev/null 2>&1 || true; fi
if [ -f "$TPL" ]; then
	godot --headless --path . "--export-$MODE" "Linux" "$OUT/VersoDeMusas.x86_64"
	test -x "$OUT/VersoDeMusas.x86_64"
else
	echo "AVISO: falta $TPL; exporto solo el .pck" >&2
	godot --headless --path . --export-pack "Linux" "$OUT/VersoDeMusas.pck"
fi
test -s "$OUT/VersoDeMusas.pck"
# humo: arranca el paquete exportado sin ventana y falla si hay SCRIPT ERROR
LOG=$(mktemp)
XDG_DATA_HOME=$(mktemp -d) timeout 120 godot --headless --main-pack "$OUT/VersoDeMusas.pck" --quit-after 600 >"$LOG" 2>&1 || true
if grep -q "SCRIPT ERROR" "$LOG"; then cat "$LOG"; exit 1; fi
echo "OK: $OUT"
ls -la "$OUT"
