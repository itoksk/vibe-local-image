# install.ps1 — vibe-local image add-on installer (Windows / PowerShell)
#
# Adds a `generate_image` tool to an EXISTING vibe-local install with zero
# changes to vibe-local's core. Drops an MCP server into
# %LOCALAPPDATA%\vibe-local-image and registers it in
# %LOCALAPPDATA%\vibe-local\mcp.json, which vibe-local auto-discovers on its
# next launch. (vibe-local uses LOCALAPPDATA for its config on Windows.)
#
#   irm https://raw.githubusercontent.com/itoksk/vibe-local-image/main/install.ps1 | iex
#
# NOTE: Not affiliated with Google or Anthropic. Calls a PAID cloud API
# (Gemini Image). Have a GEMINI_API_KEY ready: https://aistudio.google.com/apikey

$ErrorActionPreference = "Stop"

$RepoRaw   = if ($env:VIBE_IMAGE_RAW) { $env:VIBE_IMAGE_RAW } else { "https://raw.githubusercontent.com/itoksk/vibe-local-image/main" }
$AppData   = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $env:USERPROFILE "AppData\Local" }
$LibDir    = Join-Path $AppData "vibe-local-image"
$ConfigDir = Join-Path $AppData "vibe-local"
$McpJson   = Join-Path $ConfigDir "mcp.json"
$Server    = Join-Path $LibDir "nanobanana_mcp.py"

function Ok($m)   { Write-Host "  [OK] $m"   -ForegroundColor Green }
function Warn($m) { Write-Host "  [!]  $m"   -ForegroundColor Yellow }
function Die($m)  { Write-Host "  [x]  $m"   -ForegroundColor Red; exit 1 }

Write-Host "vibe-local image add-on - Nano Banana (Gemini Image)" -ForegroundColor Cyan

# 1. Python -------------------------------------------------------------------
$py = (Get-Command python -ErrorAction SilentlyContinue) ?? (Get-Command python3 -ErrorAction SilentlyContinue)
if (-not $py) { Die "python not found. Install Python 3 first (vibe-local needs it too)." }
$pyExe = $py.Source
Ok "python $((& $pyExe --version 2>&1) -replace 'Python ','')"

# 2. Dirs ---------------------------------------------------------------------
if (-not (Test-Path $ConfigDir)) { Warn "no $ConfigDir yet - is vibe-local installed? Creating it anyway." }
New-Item -ItemType Directory -Force -Path $LibDir    | Out-Null
New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null

# 3. Place the MCP server -----------------------------------------------------
$localSrc = Join-Path $PSScriptRoot "nanobanana_mcp.py"
if (Test-Path $localSrc) {
    Copy-Item $localSrc $Server -Force
    Ok "installed server (from local clone) -> $Server"
} else {
    Invoke-WebRequest -UseBasicParsing -Uri "$RepoRaw/nanobanana_mcp.py" -OutFile $Server
    Ok "installed server -> $Server"
}

# Syntax check
& $pyExe -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" $Server
if ($LASTEXITCODE -ne 0) { Die "server file failed a Python syntax check - aborting" }

# 4. Dependency: google-genai -------------------------------------------------
& $pyExe -c "import google.genai" 2>$null
if ($LASTEXITCODE -eq 0) {
    Ok "google-genai already available"
} else {
    Warn "installing google-genai (pip --user)..."
    & $pyExe -m pip install --user -q google-genai
    if ($LASTEXITCODE -eq 0) { Ok "google-genai installed" }
    else { Warn "could not auto-install. Run: python -m pip install --user google-genai" }
}

# 5. Register in mcp.json (merge) ---------------------------------------------
$keyEnv = if ($env:GEMINI_API_KEY) { $env:GEMINI_API_KEY } else { "" }
$mergeScript = @'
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
entry = {"command": sys.executable, "args": [server], "env": {}}
if key:
    entry["env"]["GEMINI_API_KEY"] = key
data["mcpServers"]["nanobanana"] = entry
with open(mcp_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
print("baked-key" if key else "no-key")
'@
$tmp = New-TemporaryFile
Set-Content -Path $tmp -Value $mergeScript -Encoding UTF8
& $pyExe $tmp $McpJson $Server $keyEnv
$rc = $LASTEXITCODE
Remove-Item $tmp -Force
if ($rc -ne 0) { Die "failed to update $McpJson" }
Ok "registered 'nanobanana' in $McpJson"

# 6. Next steps ---------------------------------------------------------------
Write-Host ""
Write-Host "Done. The 'generate_image' tool is wired up." -ForegroundColor Green
Write-Host ""
if (-not $keyEnv) {
    Write-Host "One more step - set your Gemini API key:"
    Write-Host "  Get a free key: https://aistudio.google.com/apikey"
    Write-Host '  setx GEMINI_API_KEY "your-key-here"'
    Write-Host "  (open a new terminal, or re-run this installer to bake it into mcp.json)"
} else {
    Write-Host "Your GEMINI_API_KEY was detected and saved into mcp.json."
}
Write-Host ""
Write-Host "Now relaunch vibe-local and try: 'draw a neon ramen shop at night, 16:9'"
Write-Host "Tip: each generation calls a paid API; vibe-local asks before every call."
