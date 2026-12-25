#!/usr/bin/env bash
# Gera os programas para Linux, Windows e navegador em build/ (fora do Git).
# Exige os modelos de exportação da mesma versão do Godot.
# Uso: tools/exportar.sh   (GODOT=/caminho/do/godot para outro binário)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.godot_projects/Godot_v4.8-stable_linux.x86_64}"
version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
log="$(mktemp)"
trap 'rm -f "$log"' EXIT

rm -rf build
mkdir -p build/linux build/windows build/web
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
for target in Linux:linux/EpiPixel.x86_64 Windows:windows/EpiPixel.exe Web:web/index.html; do
	echo "Gerando ${target%%:*}..."
	"$GODOT" --headless --path . --export-release "${target%%:*}" "build/${target#*:}" >"$log" 2>&1 || { cat "$log" >&2; exit 1; }
	if grep -qE "^(SCRIPT )?ERROR" "$log" || [ ! -s "build/${target#*:}" ]; then
		cat "$log" >&2
		exit 1
	fi
done
"$GODOT" --headless --path . -s res://tools/licencas.gd -- "$PWD/build/LICENCAS.txt" >/dev/null
for dir in linux windows web; do
	cp build/LICENCAS.txt "build/$dir/"
	(cd build && zip -qr "EpiPixel-$version-$dir.zip" "$dir")
done
rm build/LICENCAS.txt
ls -lh build/*.zip
