#!/usr/bin/env bash
set -euo pipefail

SPCOMP="${SPCOMP_PATH:-spcomp64}"
OUT_DIR="addons/sourcemod/plugins"
mkdir -p "$OUT_DIR"

for sp in addons/sourcemod/scripting/rlze_*.sp; do
  name=$(basename "$sp" .sp)
  echo "-> Building ${name}.smx"
  "$SPCOMP" "$sp" -i"addons/sourcemod/scripting/include" -o"${OUT_DIR}/${name}.smx"
done
echo "All Redline ZE modules compiled into ${OUT_DIR}/"
