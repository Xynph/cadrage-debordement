#!/usr/bin/env bash
# Temporaire : captures du début de carrière (retiré avant la relecture).
export CD_GODOT_SELF_TEST=0 CD_GODOT_GUIDE_MODULE_TEST=1 CD_NODE_EXECUTABLE=$(which node) CD_HARNAIS_PRESSE_ARRIVEE=1
export CD_GODOT_DATA_DIR="$(mktemp -d)" OUT="$1"
xvfb-run -a -s "-screen 0 2560x1440x24" "${CD_GODOT_EXECUTABLE:-$CD_GODOT_EXE}" --rendering-method gl_compatibility --audio-driver Dummy --windowed --resolution 1920x1080 --path native/godot --script "$PWD/scripts/tmp-cap-debut.gd"
