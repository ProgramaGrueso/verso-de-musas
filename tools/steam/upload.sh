#!/bin/sh
# Construye Windows + Linux y los sube a Steam con steamcmd (sin publicar: SetLive vacío en app_build.vdf).
# Uso: STEAM_USER=tu_usuario tools/steam/upload.sh
# Requiere steamcmd en el PATH y haber rellenado los IDs de tools/steam/scripts/*.vdf.
set -eu
cd "$(dirname "$0")/../.."
: "${STEAM_USER:?define STEAM_USER con tu cuenta de Steamworks}"
grep -q '"0000000"' tools/steam/scripts/app_build.vdf && { echo "Rellena el App ID y los depots en tools/steam/scripts/*.vdf" >&2; exit 1; }
grep -q '^app_id=480$' project.godot && { echo "Pon tu App ID en project.godot ([steam] app_id) antes de subir" >&2; exit 1; }
tools/build_release.sh all release
steamcmd +login "$STEAM_USER" +run_app_build "$(pwd)/tools/steam/scripts/app_build.vdf" +quit
