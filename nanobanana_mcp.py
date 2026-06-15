#!/usr/bin/env python3
"""
nanobanana_mcp.py — vibe-local image-generation add-on (MCP server).

A tiny Model Context Protocol server that gives vibe-local a `generate_image`
tool backed by Google Nano Banana (Gemini Image API). It speaks JSON-RPC 2.0
over stdin/stdout exactly as vibe-local's MCPClient expects, so once it is
registered in ~/.config/vibe-local/mcp.json the agent can generate (and edit)
images from chat — without touching vibe-local's core.

Requires:  pip install google-genai
Requires env:  GEMINI_API_KEY   (free key: https://aistudio.google.com/apikey)

Models (verified against ai.google.dev, 2026-06 — same as the course notebook):
  flash -> gemini-3.1-flash-image       (Nano Banana: fast / cheap, the default)
  pro   -> gemini-3-pro-image-preview   (Nano Banana Pro: up to 4K, text-in-image)

This server prints ONLY JSON-RPC to stdout; all logging goes to stderr, because
vibe-local reads exactly one response line per request.
"""
import sys
import os
import json
import time
import pathlib

NAME = "nanobanana"
VERSION = "0.1.0"
PROTOCOL_VERSION = "2024-11-05"

MODELS = {
    "flash": "gemini-3.1-flash-image",      # Nano Banana — fast / cheap (default)
    "pro":   "gemini-3-pro-image-preview",  # Nano Banana Pro — 4K, text-in-image
}

TOOLS = [
    {
        "name": "generate_image",
        "description": (
            "Generate or edit an image from a natural-language prompt using "
            "Nano Banana (Google Gemini Image API). Saves PNG file(s) under "
            "./generated_images and returns their absolute paths. To edit or "
            "compose existing images (img2img), pass reference_images as a list "
            "of local file paths. For negatives, write 'Avoid: ...' inside the "
            "prompt. NOTE: this calls a paid cloud API — each call costs money "
            "(Pro / 4K costs more). Requires the GEMINI_API_KEY env var."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "prompt": {
                    "type": "string",
                    "description": "What to draw, in natural language. One clear sentence (who / where / what light / what art style) works better than tag soup.",
                },
                "model": {
                    "type": "string",
                    "enum": ["flash", "pro"],
                    "description": "flash = fast & cheap (default). pro = higher quality, up to 4K, good with text in images.",
                },
                "aspect_ratio": {
                    "type": "string",
                    "enum": ["1:1", "16:9", "9:16", "4:3", "3:4", "3:2", "2:3", "21:9"],
                    "description": "Image aspect ratio (default 1:1).",
                },
                "resolution": {
                    "type": "string",
                    "enum": ["1K", "2K", "4K"],
                    "description": "Image size (default 2K). 4K is Pro-only territory and costs more.",
                },
                "count": {
                    "type": "integer",
                    "minimum": 1,
                    "maximum": 4,
                    "description": "How many images to generate (default 1). Each one is a separate paid call.",
                },
                "reference_images": {
                    "type": "array",
                    "items": {"type": "string"},
                    "description": "Optional local image file paths to edit / compose (img2img). No mask needed — describe the edit in the prompt.",
                },
                "output_dir": {
                    "type": "string",
                    "description": "Directory to save into (default: ./generated_images, created if missing).",
                },
            },
            "required": ["prompt"],
        },
    }
]

_MIME_BY_EXT = {
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".webp": "image/webp",
    ".gif": "image/gif",
    ".bmp": "image/bmp",
}


def _log(msg):
    """Diagnostics go to stderr — never stdout (stdout is the JSON-RPC channel)."""
    sys.stderr.write("[nanobanana-mcp] " + str(msg) + "\n")
    sys.stderr.flush()


def _images_from(resp):
    """Pull raw image bytes out of a Gemini generate_content response."""
    out = []
    candidates = getattr(resp, "candidates", None) or []
    for cand in candidates:
        content = getattr(cand, "content", None)
        parts = getattr(content, "parts", None) or []
        for part in parts:
            inline = getattr(part, "inline_data", None)
            data = getattr(inline, "data", None)
            if data:
                out.append(data)  # SDK already decoded base64 -> bytes
    return out


def _load_reference_parts(paths, types):
    """Turn local image paths into Gemini Part objects for img2img."""
    parts = []
    for p in paths:
        fp = pathlib.Path(p).expanduser()
        if not fp.is_file():
            raise FileNotFoundError("reference image not found: " + str(p))
        mime = _MIME_BY_EXT.get(fp.suffix.lower(), "image/png")
        parts.append(types.Part.from_bytes(data=fp.read_bytes(), mime_type=mime))
    return parts


def _generate_image(args):
    """Run one generate_image tool call. Returns a human-readable text result."""
    key = os.environ.get("GEMINI_API_KEY")
    if not key:
        return ("Error: GEMINI_API_KEY is not set. Get a free key at "
                "https://aistudio.google.com/apikey then export it (or store it "
                "in the server's env in ~/.config/vibe-local/mcp.json) and "
                "relaunch vibe-local.")

    try:
        from google import genai
        from google.genai import types
    except ImportError:
        return ("Error: the 'google-genai' package is not installed for this "
                "Python. Run:  python3 -m pip install --user google-genai")

    prompt = (args.get("prompt") or "").strip()
    if not prompt:
        return "Error: 'prompt' is required."

    model_key = (args.get("model") or "flash").lower()
    model_id = MODELS.get(model_key, MODELS["flash"])
    aspect = args.get("aspect_ratio") or "1:1"
    resolution = args.get("resolution") or "2K"
    try:
        count = int(args.get("count", 1))
    except (TypeError, ValueError):
        count = 1
    count = max(1, min(count, 4))
    refs = args.get("reference_images") or []
    out_dir = pathlib.Path(args.get("output_dir") or "generated_images").expanduser()

    client = genai.Client(api_key=key)

    # Build contents: the prompt plus any reference images (img2img / edit).
    contents = [prompt]
    if refs:
        try:
            contents.extend(_load_reference_parts(refs, types))
        except FileNotFoundError as e:
            return "Error: " + str(e)

    # Gemini 3 image models take aspect_ratio + image_size via image_config.
    rich_cfg = types.GenerateContentConfig(
        response_modalities=["TEXT", "IMAGE"],
        image_config=types.ImageConfig(aspect_ratio=aspect, image_size=resolution),
    )
    plain_cfg = types.GenerateContentConfig(response_modalities=["TEXT", "IMAGE"])

    out_dir.mkdir(parents=True, exist_ok=True)
    saved = []
    errors = []
    for i in range(count):
        try:
            try:
                resp = client.models.generate_content(
                    model=model_id, contents=contents, config=rich_cfg)
            except Exception:
                # Some models/edits reject image_config — retry without it.
                resp = client.models.generate_content(
                    model=model_id, contents=contents, config=plain_cfg)
            imgs = _images_from(resp)
            if not imgs:
                errors.append("call %d returned no image (often a safety block — "
                              "rephrase the prompt)" % (i + 1))
                continue
            for data in imgs:
                stamp = time.strftime("%Y%m%d_%H%M%S")
                path = out_dir / ("%s_%03d.png" % (stamp, len(saved) + 1))
                path.write_bytes(data)
                saved.append(str(path.resolve()))
        except Exception as e:  # noqa: BLE001 — surface API errors to the agent
            errors.append("call %d failed: %s" % (i + 1, e))

    lines = []
    if saved:
        lines.append("Generated %d image(s) with %s (%s):" % (len(saved), model_id, model_key))
        lines.extend("  - " + p for p in saved)
        lines.append("Credit when sharing: \"Generated with Nano Banana (Gemini).\" "
                     "Images carry Google's SynthID watermark.")
    if errors:
        lines.append("Problems:")
        lines.extend("  - " + e for e in errors)
    if not lines:
        lines.append("No images were produced.")
    return "\n".join(lines)


# ──────────────────────────────────────────────────────────────────────────────
# JSON-RPC 2.0 over stdio
# ──────────────────────────────────────────────────────────────────────────────

def _send(message):
    sys.stdout.write(json.dumps(message) + "\n")
    sys.stdout.flush()


def _reply(req_id, result=None, error=None):
    msg = {"jsonrpc": "2.0", "id": req_id}
    if error is not None:
        msg["error"] = error
    else:
        msg["result"] = result
    _send(msg)


def _handle(req):
    method = req.get("method")
    req_id = req.get("id")

    # Notifications (no id) get no response — replying would desync the client.
    if req_id is None:
        return

    if method == "initialize":
        _reply(req_id, {
            "protocolVersion": PROTOCOL_VERSION,
            "capabilities": {"tools": {}},
            "serverInfo": {"name": NAME, "version": VERSION},
        })
    elif method == "tools/list":
        _reply(req_id, {"tools": TOOLS})
    elif method == "tools/call":
        params = req.get("params") or {}
        tool_name = params.get("name")
        arguments = params.get("arguments") or {}
        if tool_name != "generate_image":
            _reply(req_id, error={"code": -32602, "message": "unknown tool: %s" % tool_name})
            return
        try:
            text = _generate_image(arguments)
        except Exception as e:  # noqa: BLE001
            text = "Internal error: %s" % e
        _reply(req_id, {"content": [{"type": "text", "text": text}]})
    else:
        _reply(req_id, error={"code": -32601, "message": "method not found: %s" % method})


def main():
    _log("nanobanana MCP server %s starting (models: %s)" % (VERSION, ", ".join(MODELS.values())))
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError:
            _log("ignoring non-JSON line")
            continue
        try:
            _handle(req)
        except Exception as e:  # noqa: BLE001 — keep the server alive
            _log("handler error: %s" % e)
    _log("stdin closed, exiting")


if __name__ == "__main__":
    main()
