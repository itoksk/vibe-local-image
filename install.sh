#!/bin/bash
# install.sh — vibe-local image add-on installer (macOS / Linux)
#
# Adds a `generate_image` tool to an EXISTING vibe-local install, with zero
# changes to vibe-local's core. It drops a small MCP server into
# ~/.local/lib/vibe-local-image and registers it in ~/.config/vibe-local/mcp.json,
# which vibe-local auto-discovers on its next launch.
#
#   curl -fsSL https://raw.githubusercontent.com/itoksk/vibe-local-image/main/install.sh | bash
#
# NOTE: This project is NOT affiliated with, endorsed by, or associated with
# Google or Anthropic. It calls a PAID cloud API (Gemini Image). Have a
# GEMINI_API_KEY ready: https://aistudio.google.com/apikey

set -uo pipefail

REPO_RAW="${VIBE_IMAGE_RAW:-https://raw.githubusercontent.com/itoksk/vibe-local-image/main}"
LIB_DIR="${HOME}/.local/lib/vibe-local-image"
CONFIG_DIR="${HOME}/.config/vibe-local"
MCP_JSON="${CONFIG_DIR}/mcp.json"
SERVER="${LIB_DIR}/nanobanana_mcp.py"

BOLD=$'\033[1m'; DIM=$'\033[2m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; RED=$'\033[31m'; NC=$'\033[0m'

say()  { echo -e "$1"; }
ok()   { echo -e "  ${GREEN}✓${NC} $1"; }
warn() { echo -e "  ${YELLOW}!${NC} $1"; }
die()  { echo -e "  ${RED}✗${NC} $1"; exit 1; }

say "${BOLD}vibe-local image add-on — Nano Banana (Gemini Image)${NC}"

# 1. Python 3 ------------------------------------------------------------------
if ! command -v python3 >/dev/null 2>&1; then
    die "python3 not found. Install Python 3 first (vibe-local needs it too)."
fi
ok "python3 $(python3 --version 2>/dev/null | awk '{print $2}')"

# 2. Warn if vibe-local config dir is missing (add-on, not standalone) ---------
if [ ! -d "$CONFIG_DIR" ]; then
    warn "no ${CONFIG_DIR} yet — is vibe-local installed? Creating it anyway."
fi
mkdir -p "$LIB_DIR"    || die "could not create $LIB_DIR"
mkdir -p "$CONFIG_DIR" || die "could not create $CONFIG_DIR"

# 3. Place the MCP server ------------------------------------------------------
SCRIPT_SRC=""
# When run from a local clone, copy the adjacent file; else fetch from GitHub.
if [ -n "${BASH_SOURCE:-}" ] && [ -f "$(dirname "${BASH_SOURCE[0]}")/nanobanana_mcp.py" ]; then
    SCRIPT_SRC="$(dirname "${BASH_SOURCE[0]}")/nanobanana_mcp.py"
fi
if [ -n "$SCRIPT_SRC" ]; then
    cp "$SCRIPT_SRC" "$SERVER" || die "could not copy server file"
    ok "installed server (from local clone) -> $SERVER"
else
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "${REPO_RAW}/nanobanana_mcp.py" -o "$SERVER" || die "download failed: ${REPO_RAW}/nanobanana_mcp.py"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$SERVER" "${REPO_RAW}/nanobanana_mcp.py" || die "download failed"
    else
        die "need curl or wget to download the server"
    fi
    ok "installed server -> $SERVER"
fi

# Syntax-check the server before wiring it up
if ! python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$SERVER" 2>/dev/null; then
    die "server file failed a Python syntax check — aborting"
fi

# 4. Dependency: google-genai --------------------------------------------------
if python3 -c "import google.genai" >/dev/null 2>&1; then
    ok "google-genai already available"
else
    warn "installing google-genai (pip --user)…"
    if python3 -m pip install --user -q google-genai >/dev/null 2>&1; then
        ok "google-genai installed"
    else
        warn "could not auto-install google-genai. Run this yourself:"
        say  "      ${DIM}python3 -m pip install --user google-genai${NC}"
    fi
fi

# 5. Register in mcp.json (merge, don't clobber) -------------------------------
KEY_ENV="${GEMINI_API_KEY:-}"
python3 - "$MCP_JSON" "$SERVER" "$KEY_ENV" <<'PY'
import json, os, sys
mcp_path, server, key = sys.argv[1], sys.argv[2], sys.argv[3]
data = {}
if os.path.isfile(mcp_path):
    try:
        with open(mcp_path, encoding="utf-8") as f:
            data = json.load(f)
        if not isinstance(data, dict):
            data = {}
    except Exception:
        data = {}
data.setdefault("mcpServers", {})
entry = {"command": "python3", "args": [server], "env": {}}
# If a key is already exported, bake it in so vibe-local works from any shell.
if key:
    entry["env"]["GEMINI_API_KEY"] = key
data["mcpServers"]["nanobanana"] = entry
with open(mcp_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
print("baked-key" if key else "no-key")
PY
RC=$?
[ $RC -eq 0 ] || die "failed to update $MCP_JSON"
ok "registered 'nanobanana' in $MCP_JSON"

# 6. Next steps ----------------------------------------------------------------
say ""
say "${GREEN}${BOLD}Done.${NC} The 'generate_image' tool is wired up."
say ""
if [ -z "$KEY_ENV" ]; then
    say "${BOLD}One more step — set your Gemini API key:${NC}"
    say "  Get a free key: ${DIM}https://aistudio.google.com/apikey${NC}"
    say "  Then add to your shell rc (~/.zshrc or ~/.bashrc):"
    say "      ${DIM}export GEMINI_API_KEY=\"your-key-here\"${NC}"
    say "  …and open a new terminal (or re-run this installer after exporting"
    say "  the key, to bake it into mcp.json)."
else
    say "Your GEMINI_API_KEY was detected and saved into mcp.json."
fi
say ""
say "Now relaunch ${BOLD}vibe-local${NC} and try in chat:"
say "  ${DIM}「夜のラーメン屋を16:9で描いて」 / \"draw a neon ramen shop at night, 16:9\"${NC}"
say ""
say "${DIM}Tip: each generation calls a paid API; vibe-local will ask before every call.${NC}"
