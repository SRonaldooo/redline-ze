#!/usr/bin/env bash
# tools/port_map.sh - One-command CS:S Map Downloader + TF2 Porter + FastDL Deployer
set -euo pipefail

# ==============================================================================
# LIVE UBUNTU VPS PATHS
# ==============================================================================
CSS_VPK="$HOME/css_assets/cstrike/cstrike_pak_dir.vpk"
RAW_MAPS_DIR="$HOME/raw_css_maps"
TF2_DIR="$HOME/tf2server/tf"
FASTDL_MAPS_DIR="/var/www/html/tf/maps"
# ==============================================================================

if [ "$#" -lt 1 ]; then
    echo "Usage:"
    echo "  bash tools/port_map.sh <ze_mapname>            # Auto-downloads from CS:S mirrors & ports"
    echo "  bash tools/port_map.sh <path/to/ze_map.bsp>    # Ports an existing local .bsp"
    echo "Optional flags after map: --scale 0.75 --no-fall-dmg"
    exit 1
fi

ARG_MAP="$1"
shift

mkdir -p "$RAW_MAPS_DIR"

# Accept either a local file path OR a bare CS:S map name (auto-downloads .bsp.bz2!)
if [ -f "$ARG_MAP" ]; then
    INPUT_BSP="$ARG_MAP"
else
    CLEAN_NAME="$(basename "$ARG_MAP")"
    CLEAN_NAME="${CLEAN_NAME%.bz2}"
    CLEAN_NAME="${CLEAN_NAME%.bsp}"
    INPUT_BSP="$RAW_MAPS_DIR/${CLEAN_NAME}.bsp"

    if [ ! -f "$INPUT_BSP" ]; then
        BZ2_TMP="$RAW_MAPS_DIR/${CLEAN_NAME}.bsp.bz2"
        echo "[*] Downloading ${CLEAN_NAME}.bsp.bz2 from CS:S FastDL mirrors..."
        if ! curl -fL "https://main.fastdl.me/maps/${CLEAN_NAME}.bsp.bz2" -o "$BZ2_TMP" && \
           ! curl -fL "http://fastdl.unloze.com/css_ze/maps/${CLEAN_NAME}.bsp.bz2" -o "$BZ2_TMP"; then
            rm -f "$BZ2_TMP"
            echo "[!] Could not find '${CLEAN_NAME}.bsp.bz2' on public mirrors. Check exact CS:S map name!"
            exit 1
        fi
        echo "[*] Extracting ${CLEAN_NAME}.bsp..."
        bunzip2 -f "$BZ2_TMP"
    fi
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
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
    exit 1
fi

if [ ! -d "$TF2_DIR/maps" ]; then
    echo "[!] TF2 maps folder not found at: $TF2_DIR/maps"
    exit 1
fi

if [ -d "$REPO_ROOT/configs/redline_ze/maps" ]; then
    REPO_CFG_DIR="$REPO_ROOT/configs/redline_ze/maps"
else
    REPO_CFG_DIR="$REPO_ROOT/addons/sourcemod/configs/redline_ze/maps"
fi

SERVER_CFG_DIR="$TF2_DIR/addons/sourcemod/configs/redline_ze/maps"
OUT_BSP="$TF2_DIR/maps/${OUT_NAME}.bsp"

mkdir -p "$REPO_CFG_DIR" "$SERVER_CFG_DIR"

# 3. Run binary porter + generate MapProfile .cfg
"$VENV_DIR/bin/python" "$REPO_ROOT/tools/css2tf2_porter.py" "$INPUT_BSP" \
    -o "$OUT_BSP" \
    --css-assets "$CSS_VPK" \
    --cfg-out "$REPO_CFG_DIR" \
    "$@"

# 4. Copy generated .cfg to live TF2 server
cp -f "$REPO_CFG_DIR/${OUT_NAME}.cfg" "$SERVER_CFG_DIR/${OUT_NAME}.cfg"
echo "[+] Installed live MapProfile -> $SERVER_CFG_DIR/${OUT_NAME}.cfg"

# 5. Compress .bsp.bz2 for Nginx FastDL
if [ -d "$FASTDL_MAPS_DIR" ]; then
    echo "[*] Compressing ${OUT_NAME}.bsp.bz2 for Nginx FastDL..."
    bzip2 -k9f "$OUT_BSP"
    if [ "${OUT_BSP}.bz2" != "$FASTDL_MAPS_DIR/${OUT_NAME}.bsp.bz2" ]; then
        mv -f "${OUT_BSP}.bz2" "$FASTDL_MAPS_DIR/${OUT_NAME}.bsp.bz2"
    fi
    chmod 644 "$FASTDL_MAPS_DIR/${OUT_NAME}.bsp.bz2"
    echo "[+] FastDL ready -> $FASTDL_MAPS_DIR/${OUT_NAME}.bsp.bz2"
else
    echo "[!] Skipped FastDL .bz2 (FASTDL_MAPS_DIR '$FASTDL_MAPS_DIR' not found)"
fi

echo ""
echo "[DONE] Load in TF2 server console with: sm_map ${OUT_NAME}"
