#!/usr/bin/env bash
# tools/port_map.sh - One-command CS:S -> TF2 Porter + FastDL .bz2 Deployer
set -euo pipefail

# ==============================================================================
# EDIT THESE 3 VPS PATHS ONLY IF YOUR SERVER FOLDERS ARE NAMED DIFFERENTLY
# ==============================================================================
CSS_VPK="$HOME/css_assets/cstrike/cstrike_pak_dir.vpk"
TF2_DIR="$HOME/tf2server/tf"
FASTDL_MAPS_DIR="/var/www/fastdl/tf/maps"
# ==============================================================================

if [ "$#" -lt 1 ]; then
    echo "Usage: bash tools/port_map.sh <path/to/ze_mapname.bsp> [--no-fall-dmg]"
    exit 1
fi

INPUT_BSP="$1"
shift

if [ ! -f "$INPUT_BSP" ]; then
    echo "[!] Input map not found: $INPUT_BSP"
    exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE}")/.." && pwd)"
VENV_DIR="$REPO_ROOT/.venv"
RAW_NAME="$(basename "$INPUT_BSP" .bsp)"
OUT_NAME="${RAW_NAME}_tf2"

# 1. Auto-setup Python venv + vpk library on first run
if [ ! -x "$VENV_DIR/bin/python" ]; then
    echo "[*] Creating Python virtual environment in $VENV_DIR..."
    python3 -m venv "$VENV_DIR"
    "$VENV_DIR/bin/pip" install --upgrade pip vpk
fi

# 2. Verify CS:S VPK & TF2 server paths exist
if [ ! -f "$CSS_VPK" ]; then
    echo "[!] CS:S VPK not found at: $CSS_VPK"
    echo "    Run this once first:"
    echo "    steamcmd +force_install_dir \"$HOME/css_assets\" +login anonymous +app_update 232330 validate +quit"
    exit 1
fi

if [ ! -d "$TF2_DIR/maps" ]; then
    echo "[!] TF2 maps folder not found at: $TF2_DIR/maps"
    echo "    Edit TF2_DIR at the top of tools/port_map.sh to match your srcds tf/ path."
    exit 1
fi

REPO_CFG_DIR="$REPO_ROOT/addons/sourcemod/configs/redline_ze/maps"
SERVER_CFG_DIR="$TF2_DIR/addons/sourcemod/configs/redline_ze/maps"
OUT_BSP="$TF2_DIR/maps/${OUT_NAME}.bsp"

mkdir -p "$REPO_CFG_DIR" "$SERVER_CFG_DIR"

# 3. Run the binary porter + generate MapProfile .cfg into repo
"$VENV_DIR/bin/python" "$REPO_ROOT/tools/css2tf2_porter.py" "$INPUT_BSP" \
    -o "$OUT_BSP" \
    --css-assets "$CSS_VPK" \
    --cfg-out "$REPO_CFG_DIR" \
    "$@"

# 4. Copy generated .cfg to live TF2 server
cp -f "$REPO_CFG_DIR/${OUT_NAME}.cfg" "$SERVER_CFG_DIR/${OUT_NAME}.cfg"
echo "[+] Installed live MapProfile -> $SERVER_CFG_DIR/${OUT_NAME}.cfg"

# 5. Compress .bsp.bz2 for Nginx FastDL (if FastDL folder exists)
if [ -d "$FASTDL_MAPS_DIR" ]; then
    echo "[*] Compressing ${OUT_NAME}.bsp.bz2 for Nginx FastDL..."
    bzip2 -k9f "$OUT_BSP"
    mv -f "${OUT_BSP}.bz2" "$FASTDL_MAPS_DIR/${OUT_NAME}.bsp.bz2"
    chmod 644 "$FASTDL_MAPS_DIR/${OUT_NAME}.bsp.bz2"
    echo "[+] FastDL ready -> $FASTDL_MAPS_DIR/${OUT_NAME}.bsp.bz2"
else
    echo "[!] Skipped FastDL .bz2 (FASTDL_MAPS_DIR '$FASTDL_MAPS_DIR' not found; update path in tools/port_map.sh)"
fi

echo ""
echo "[DONE] Test in TF2 server console with: sm_map ${OUT_NAME}"
