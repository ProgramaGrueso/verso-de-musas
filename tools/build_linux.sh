#!/bin/sh
# Compatibilidad: build de Linux. Ver tools/build_release.sh (Windows + Linux para Steam).
# Uso: tools/build_linux.sh [release|debug]
exec "$(dirname "$0")/build_release.sh" linux "${1:-release}"
