#!/usr/bin/env bash
# Roda a suíte de testes headless. Falha se algum teste falhar ou se o
# Godot imprimir um erro de script.
# Uso: tests/run.sh [filtro]   (GODOT=/caminho/do/godot para outro binário)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.godot_projects/Godot_v4.8-stable_linux.x86_64}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
set +e
"$GODOT" --headless --path . -s res://tests/run_tests.gd -- "$@" 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
set -e
if grep -qE "SCRIPT ERROR|^ERROR:|Parse Error|Failed to load script" "$log"; then
	echo "Erros de script detectados na saída." >&2
	exit 1
fi
exit "$status"
