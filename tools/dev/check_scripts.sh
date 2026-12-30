#!/bin/bash
# Importa el proyecto y muestra los errores de guion. Sale con 1 si hay alguno (para no lanzar pruebas que no cargan).
cd "$(dirname "$0")/../.." || exit 1
out=$(timeout 100 ./Godot_v4.7.2-stable_win64.exe --headless --path . --import 2>&1 | grep -A2 "SCRIPT ERROR" | head -12)
[ -z "$out" ] || { echo "$out"; exit 1; }
