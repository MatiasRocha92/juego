#!/bin/bash
# JUG-329: compila la extensión C++ (native/) y deja game/native/juego_native.dll. Con el juego abierto no puede reemplazarla.
# Herramientas (fuera del repositorio): $HERRAMIENTAS_CPP o ~/herramientas-cpp (gcc/, godot-cpp/, venv/, api/).
T=$(cygpath -m "${HERRAMIENTAS_CPP:-$HOME/herramientas-cpp}")
cd "$(dirname "$0")/../../native" || exit 1
export PATH="$(cygpath "$T")/gcc/mingw64/bin:$PATH"
"$T/venv/Scripts/scons" -j10 godot_cpp="$T/godot-cpp" platform=windows arch=x86_64 use_mingw=yes use_static_cpp=yes \
	target=template_release optimize=speed custom_api_file="$T/api/extension_api.json" \
	build_profile="$PWD/build_profile.json" "$@"
