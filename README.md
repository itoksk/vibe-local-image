# vibe-local-image

> **vibe-local に「画像生成ツール」を後付けするアドオン** — Nano Banana (Gemini Image) 版
> An add-on that gives **vibe-local** an image-generation tool, powered by Google **Nano Banana (Gemini Image)**.

[日本語](#日本語) | [やさしい にほんご](#やさしい-にほんご) | [English](#english)

> **Not affiliated** with Google or Anthropic. This is a non-profit research /
> education utility for the Canadian Academy summer AI course. It calls a
> **paid** cloud API (Gemini Image) — each generation costs a small amount.

<p align="center">
  <img src="examples/demo-robot-mascot.png" width="320" alt="Example output: a friendly robot mascot waving">
  <br>
  <em>Generated from vibe-local chat — prompt: "a friendly round robot mascot waving hello, flat vector illustration, simple, plain white background" (flash, 1:1, 1K)</em>
</p>

---

## 日本語

[vibe-local](https://github.com/itoksk/vibe-local-private) は、Ollama 上のローカルLLMで動く**オフラインのAIコーディング・エージェント**です。テキストは得意ですが、**画像は作れません**（Gemma/Qwen は言語モデルだから）。

このアドオンは、vibe-local **本体を一切書き換えずに**、チャットから呼べる `generate_image` ツールを足します。仕組みは vibe-local がもともと持っている **MCP（Model Context Protocol）自動読み込み**。小さな MCP サーバを置いて `mcp.json` に登録するだけなので、**vibe-local を入れ直す必要はありません**。

### 必要なもの

- **vibe-local がインストール済み**であること（[itoksk/vibe-local-private](https://github.com/itoksk/vibe-local-private)）
- **Python 3**（vibe-local と同じものでOK）
- **Gemini API キー**（無料で作れます → https://aistudio.google.com/apikey ）

### インストール

```bash
curl -fsSL https://raw.githubusercontent.com/itoksk/vibe-local-image/main/install.sh | bash
```

Windows（PowerShell）:

```powershell
irm https://raw.githubusercontent.com/itoksk/vibe-local-image/main/install.ps1 | iex
```

インストーラがやること:
1. MCP サーバ `nanobanana_mcp.py` を `~/.local/lib/vibe-local-image/` に置く
2. 依存パッケージ `google-genai` を入れる（`pip install --user`）
3. `~/.config/vibe-local/mcp.json` に `nanobanana` を**追記**（既存設定は壊しません）

### APIキーを設定

シェルの設定ファイル（`~/.zshrc` など）に:

```bash
export GEMINI_API_KEY="あなたのキー"
```

を書いて、新しいターミナルを開いてください。
（キーを export した状態でインストーラをもう一度走らせると、`mcp.json` に直接書き込まれ、どのシェルからでも動くようになります。）

### 使い方

`vibe-local` を**起動し直す**と、エージェントが `mcp_nanobanana_generate_image` を使えるようになります。チャットでこう言うだけ:

> 夜のラーメン屋を水彩風で、16:9 で描いて

> さっきの写真の背景を夕焼けの海に変えて（`reference_images` に画像パスを渡せば img2img / 編集）

生成した画像は `./generated_images/` に PNG で保存され、パスが返ります。`gemma4:e2b` はマルチモーダルなので、**作った画像をそのまま読ませて講評・再生成**まで一連でできます。

> **課金注意**: 生成のたびに有料APIを呼びます（Pro / 4K は高め）。vibe-local は実行前に**毎回確認**するので、料金が不安なときは止められます。授業では安い **flash** を基本に。

### ツールの引数

| 引数 | 既定 | 説明 |
|---|---|---|
| `prompt` | （必須） | 何を描くか。自然文の一文が効く。否定は `Avoid: ...` と書く |
| `model` | `flash` | `flash`=速い/安い、`pro`=高画質・4K・文字に強い |
| `aspect_ratio` | `1:1` | `16:9` `9:16` `4:3` `3:4` `3:2` `2:3` `21:9` |
| `resolution` | `2K` | `1K` / `2K` / `4K` |
| `count` | `1` | 1〜4枚（各枚が有料コール） |
| `reference_images` | なし | 編集/合成したい画像のローカルパス配列（img2img） |
| `output_dir` | `generated_images` | 保存先 |

### アンインストール

```bash
rm -rf ~/.local/lib/vibe-local-image
# ~/.config/vibe-local/mcp.json の "nanobanana" エントリを消す
```

---

## やさしい にほんご

vibe-local は、パソコンの中だけで うごく AI です。文（ぶん）を つくるのは とくいですが、**絵（え）は つくれません**。

この ついか で、vibe-local に「**絵を つくる どうぐ**」を つけます。vibe-local 本体（ほんたい）は **そのまま** で、入れ直（いれなお）しは いりません。

つかうもの: vibe-local（もう入っている）、Python 3、**Gemini の API キー**（むりょうで つくれる → https://aistudio.google.com/apikey ）。

入れかた:

```bash
curl -fsSL https://raw.githubusercontent.com/itoksk/vibe-local-image/main/install.sh | bash
```

キーを きめる:

```bash
export GEMINI_API_KEY="あなたの キー"
```

そのあと vibe-local を もう一度 ひらいて、こう 話しかけます:

> 「ねこの 絵を 16:9 で かいて」

絵は `generated_images` フォルダに ほぞんされます。

> **おかね注意**: 絵を つくるたびに、すこし おかねが かかります。vibe-local は つくる前に **かならず きいて** くれます。

---

## English

[vibe-local](https://github.com/itoksk/vibe-local-private) is an **offline AI
coding agent** running local LLMs on Ollama. It is great with text but **cannot
make images** — Gemma/Qwen are language models.

This add-on gives vibe-local a chat-callable `generate_image` tool **without
modifying vibe-local's core**, by riding on vibe-local's built-in **MCP
auto-discovery**. It drops a tiny MCP server and registers it in `mcp.json`, so
**you do not reinstall vibe-local**.

### Requirements

- **vibe-local already installed** ([itoksk/vibe-local-private](https://github.com/itoksk/vibe-local-private))
- **Python 3** (the same one vibe-local uses is fine)
- **A Gemini API key** (free: https://aistudio.google.com/apikey)

### Install

```bash
curl -fsSL https://raw.githubusercontent.com/itoksk/vibe-local-image/main/install.sh | bash
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/itoksk/vibe-local-image/main/install.ps1 | iex
```

The installer drops `nanobanana_mcp.py` into `~/.local/lib/vibe-local-image/`,
installs `google-genai`, and **merges** a `nanobanana` entry into
`~/.config/vibe-local/mcp.json` (existing servers are preserved).

### Set your key

```bash
export GEMINI_API_KEY="your-key-here"
```

Open a new terminal (or re-run the installer with the key exported to bake it
into `mcp.json`).

### Use

Relaunch `vibe-local`; the agent now has `mcp_nanobanana_generate_image`. In
chat just say *"draw a neon ramen shop at night, watercolor, 16:9"*, or pass
`reference_images` (local paths) to edit/compose existing images (img2img).
PNGs are saved to `./generated_images/`. Since `gemma4:e2b` is multimodal, you
can have it look at the result and iterate.

> **Cost**: every generation calls a **paid** API (Pro / 4K cost more).
> vibe-local asks for confirmation **before each call**. Default to `flash`.

### Models

| key | model id | notes |
|---|---|---|
| `flash` | `gemini-3.1-flash-image` | Nano Banana — fast / cheap (default) |
| `pro` | `gemini-3-pro-image-preview` | Nano Banana Pro — up to 4K, text-in-image |

### Uninstall

```bash
rm -rf ~/.local/lib/vibe-local-image
# remove the "nanobanana" entry from ~/.config/vibe-local/mcp.json
```

---

## Examples / 例

Just talk to vibe-local in plain language — it picks the arguments for you.

| You say in chat | What the agent calls |
|---|---|
| 「夜のラーメン屋を水彩風で、16:9 で描いて」 | `generate_image(prompt="a cozy ramen shop on a rainy night, neon signs, watercolor", aspect_ratio="16:9")` |
| "a stoic robot barista on Mars, cinematic, 3D" | `generate_image(prompt="...", model="pro", resolution="4K")` |
| 「猫を4枚、いろんなポーズで」 | `generate_image(prompt="a cat in various poses", count=4)` |
| "make a clean logo with the text BONSAI, flat" | `generate_image(prompt="...", model="pro")`  *(Pro is best at text in images)* |
| 「./me.png の背景を夕焼けの海に変えて」 | `generate_image(prompt="change the background to a sunset beach, keep the subject", reference_images=["./me.png"])` |

Prompt tips (Nano Banana is a *thinking* image model — one clear sentence beats tag soup):

- Say **who / where / what light / what art style** in one sentence.
- For negatives, write **`Avoid: ...`** inside the prompt (there is no separate negative field).
- Use **flash + 1K/2K** for drafts; switch to **pro + 4K** only for finals (it costs more).
- **reference_images** = edit / compose existing pictures (img2img). No mask needed — just describe the change.

### Rules to teach (image-gen responsibility)

- No real people's **faces or names** (portrait rights).
- Don't recreate existing **copyrighted characters**.
- No deepfakes; don't pass AI images off as hand-drawn.
- When sharing, credit *"Generated with Nano Banana (Gemini)"*. Outputs carry Google's **SynthID** watermark.

---

## How it works

```
vibe-local (unchanged)
   └─ reads ~/.config/vibe-local/mcp.json on launch
        └─ spawns:  python3 ~/.local/lib/vibe-local-image/nanobanana_mcp.py
             └─ JSON-RPC 2.0 over stdio  →  tool: generate_image
                  └─ Google Gemini Image API  →  PNG in ./generated_images
```

MCP tools are automatically placed in vibe-local's **ASK** permission tier, so
each generation requires explicit confirmation — your safeguard against
runaway API spend.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `GEMINI_API_KEY is not set` | `export GEMINI_API_KEY="..."` then open a **new** terminal — or re-run the installer with the key exported to bake it into `mcp.json` |
| Tool never appears in vibe-local | Fully quit and relaunch vibe-local; it reads `mcp.json` only at startup. Run vibe-local with `--debug` to see `MCP 'nanobanana': N tools registered` |
| `google-genai not installed` | `python3 -m pip install --user google-genai` (the same `python3` vibe-local launches) |
| "no image (safety block)" | Rephrase the prompt; avoid real faces / copyrighted characters |
| Costs adding up | Stay on `flash` at `1K`/`2K`; reserve `pro` + `4K` for finals |
| MCP server failed to start | Check `python3 nanobanana_mcp.py` runs; confirm the path in `mcp.json` is correct |

## License

MIT — see [LICENSE](LICENSE).
