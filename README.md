<p align="center">
  <img src="assets/rslama-logo.png" alt="rslama logo" width="128" height="128" />
</p>

<h1 align="center">rslama</h1>

<p align="center">
  <strong>Native Rust Desktop AI App &amp; Ollama-Compatible CLI — Powered by <a href="https://github.com/XsoraS/llama.rs">llama.rs</a></strong>
</p>
<p align="center">
  <a href="https://github.com/XsoraS/rslama/releases"><img src="https://img.shields.io/badge/release-v1.1.5-f97316?style=flat-square" alt="Release v1.1.5" /></a>
  <a href="https://github.com/XsoraS/llama.rs"><img src="https://img.shields.io/badge/engine-llama.rs-111111?style=flat-square" alt="Engine: llama.rs" /></a>
  <img src="https://img.shields.io/badge/platforms-Windows%20%7C%20macOS%20%7C%20Linux-3b82f6?style=flat-square" alt="Platforms" />
  <img src="https://img.shields.io/badge/rust-1.80+-dea584?style=flat-square" alt="Rust" />
</p>
<p align="center">
<img width="1363" height="717" alt="image" src="https://github.com/user-attachments/assets/eabbc623-6439-4a20-a129-9cbc8e63ce57" />
<img width="745" height="394" alt="image" src="https://github.com/user-attachments/assets/88721255-41e2-4cc8-a659-68f1fabc7b1a" />
</p>

---

## Overview

**rslama** is a fast, zero-bloat local AI desktop application and Ollama-compatible terminal CLI written in **pure Rust**.

It is built on top of **[llama.rs](https://github.com/XsoraS/llama.rs)** — our high-performance Rust + CUDA GGUF inference engine and universal API gateway. Together, `rslama` and `llama.rs` give you a complete, private, single-binary local AI stack with **zero Docker, zero Python, and zero Electron bloat**:

```
┌────────────────────────────────────────────────────────────────────┐
│  rslama-app (Native Rust Desktop Window · Frameless · System Tray) │
│  rslama     (Ollama-Compatible CLI: run, pull, bench, compare ...) │
└─────────────────────────────────┬──────────────────────────────────┘
                                  │ HTTP / SSE / NDJSON (TCP_NODELAY)
                                  ▼
┌────────────────────────────────────────────────────────────────────┐
│  llama.rs   (https://github.com/XsoraS/llama.rs)                   │
│  • Universal Gateway: OpenAI / Anthropic (/v1/messages) / Ollama   │
│  • Asymmetric TurboQuant KV Cache (q8_0/q4_0) & WDDM VRAM Guard    │
│  • 0.8B CPU Sidecar (0 MB VRAM): live thought titles, routing,     │
│    query rewriting, JSON repair & rolling context compression      │
│  • Built-in SearXNG-style Meta-Search, Pure-Rust BM25 RAG & Skills │
└────────────────────────────────────────────────────────────────────┘
```

---

## Key Features

### 1. Native Rust Desktop App (`rslama-app`)
- **Frameless OLED Dark UI** built with `tao` + `wry` (uses native OS WebView — ~3 MB binary instead of 200 MB Electron).
- **System Tray Support:** Closing the window hides `rslama` to the tray while keeping your local model warm in VRAM; left-click restores instantly, right-click lets you open or stop the background server.
- **Zero Connection Errors:** Launches with a built-in native splash screen and automatically starts the `llama.rs` backend silently in the background.
- **Cryptographic Per-Chat URLs:** Every conversation lives at `/chat/<uuid-v4>`.

### 2. Deep Reasoning, Agentic Coding & Slash Commands
- **6-Level Thinking Effort Slider:** `Off` → `Low` → `Medium` → `High` → `Max` → **`UltraCode`** (with real token-level hard thinking budgets).
- **Thinking Language Control:** Reason internally in `English` (maximum accuracy & stability on quantized models) while answering in the user's language, or switch to `Auto`.
- **Execution Modes:** `Request Review` (approve every tool), `Default` (ask before sensitive file/shell ops), `Auto`, and `Turbo`.
- **Built-in Slash Commands (Desktop App & CLI):**
  - `/ultracode <task>` (or mention `ultracode` / `ultrathink`) — Principal systems engineer mode (Max thinking, low-temp code rigor, zero placeholders).
  - `/humanizer <text>` — Natural, human-sounding writing with zero AI clichés.
  - `/goal <objective>` — Deep autonomous goal mode.
  - `/plan <task>` — Structured architecture & step-by-step plan before coding.
  - `/skill <github-url>` — Install reusable Markdown skills directly from GitHub (`https://github.com/user/repo` or `blob/.../SKILL.md`).
  - `/compact` — Compress older chat history into a dense summary using the 0.8B CPU sidecar.
  - `/search <query>` — Query the built-in parallel meta-search engine (Wikipedia TR/EN + DuckDuckGo + Hacker News, or your own `SEARXNG_URL`).
  - `/bench` & `/clear` — Instant speed benchmark or fresh chat.

### 3. Performance & VRAM Efficiency (via `llama.rs`)
- **Windows WDDM Auto-Fit VRAM Guard:** Measures free VRAM and GGUF layer dimensions at startup, reserving a safety margin to prevent shared-memory spills.
- **KV Cache Profiles:** `--kv-profile auto | turboquant (q8_0/q4_0) | ultra (q4_0/q4_0) | balanced (q8_0/q8_0) | f16` — all hot-reloadable directly from the Settings panel (along with GPU Layers, Draft Max, and Context Size).
- **Zero-Copy Streaming Proxy & Slot Affinity:** `TCP_NODELAY`, minimal `Cow<'a, str>` SSE→NDJSON parsing, `--cache-reuse 256`, and sticky `id_slot` prompt caching.
- **Claude Code & Cursor Bridge:** One-flag `--claude` preset exposes `/v1/messages` with `cache_control` mapped directly to local KV slots.

### 4. Security-First Local Architecture
- **No Shell RCE in `calc`:** Pure-Rust recursive-descent arithmetic evaluator.
- **Sandboxed File Tools & RAG:** `read_file`, `list_dir`, `write_file`, and local BM25 RAG are strictly jailed to the workspace root.
- **SSRF Guard:** `web_fetch` and `/skill` block loopback, private RFC1918, link-local, cloud metadata (`169.254.169.254`), and `file://` URLs.
- **Unsafe Tools Off by Default:** `run_shell` and `code_interpreter` require explicit `--allow-unsafe-tools`.
- **HTTP Hardening:** Strict CSP, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, Host/Origin DNS-rebinding & CSRF protection, 4 MB body limit, and optional constant-time `--api-key`.

---

## Installation (Windows, macOS & Linux)

The installers select the highest stable version number published by both projects with a package for your platform. They install `rslama`, `rslama-app` and `llama-rs` together. For private GitHub releases, set `GH_TOKEN` or `GITHUB_TOKEN` with read access to both repositories.

### Windows (x64)

Double-click `rslama-setup-win64.cmd`, then open **rslama** from the Start menu. For private releases, the Windows installer can also use your existing GitHub sign-in through Git. Run `rslama-setup-win64.cmd /online` to download both packages even beside a local kit. The managed inference backend also uses `llama-server.exe` and its DLLs in `%LOCALAPPDATA%\rslama\bin` and a local GGUF model. The installer registers the shortcut and adds the installation directory to your user PATH. To use a local kit, keep `install.ps1`, the launcher and both versioned Win64 ZIPs in the same folder.

### Linux (x64) and macOS (Apple Silicon)

Linux desktop binaries require GTK 3 and WebKitGTK 4.1 at runtime. On Ubuntu 24.04 the WebKit package is `libwebkit2gtk-4.1-0`. Run `bash install.sh`. The installer uses curl, tar and Perl, and installs into `~/.local/bin`. Run `~/.local/bin/rslama-app` to open the app. With local release archives, use `bash install.sh --package-dir DIRECTORY`.

### Build from source on macOS (Apple Silicon & Intel)
Build from source using Rust (`1.80+`):
```bash
git clone https://github.com/XsoraS/llama.rs.git
cd llama.rs
cargo build --release --bins
sudo cp target/release/llama-rs target/release/rslama target/release/rslama-app /usr/local/bin/
```
Launch:
```bash
rslama-app
# or CLI:
rslama run <model-name>
```

### Linux (x86_64 / ARM64)
1. Install WebKitGTK / GTK3 build dependencies (required for the native desktop window `rslama-app`):
   - **Ubuntu / Debian:**
     ```bash
     sudo apt update && sudo apt install -y build-essential pkg-config libgtk-3-dev libwebkit2gtk-4.1-dev libayatana-appindicator3-dev libssl-dev
     ```
   - **Fedora:**
     ```bash
     sudo dnf install -y gtk3-devel webkit2gtk4.1-devel libappindicator-gtk3-devel openssl-devel
     ```
   - **Arch Linux:**
     ```bash
     sudo pacman -S --needed base-devel gtk3 webkit2gtk-4.1 libappindicator-gtk3 openssl
     ```
2. Build and install:
   ```bash
   git clone https://github.com/XsoraS/llama.rs.git
   cd llama.rs
   cargo build --release --bins
   sudo cp target/release/llama-rs target/release/rslama target/release/rslama-app /usr/local/bin/
   ```

---

## Quick Start & CLI Reference

### Pull a GGUF Model from Hugging Face
```bash
rslama pull hf.co/unsloth/Qwen3-14B-GGUF:Q4_K_M
```

### Launch the Native Desktop App
```bash
rslama-app
# or via CLI:
rslama app
```

### Interactive Terminal Chat
```bash
rslama run qwen3:14b
```
Inside `rslama run`, you can use:
- `/ultracode <task>`, `/goal <task>`, `/plan <task>`
- `/search <query>`, `/compact`, `/thinking on|off`
- `/add <file>`, `/git`, `/model <name>`, `/save chat.md`, `/clear`, `/bye`

### Benchmark & Side-by-Side Model Comparison
```bash
# Single model TTFT, prefill tok/s, decode tok/s
rslama bench Next-3-Pro-Q2_K

# Side-by-side table comparing two models/quants on the same prompt
rslama compare Next-3-Pro-Q2_K qwen3:14b "Write a lock-free ring buffer in Rust"
```

### All CLI Commands
| Command | Description |
|---|---|
| `rslama-app` / `rslama app` | Launch the native Rust desktop app (with System Tray) |
| `rslama run <model>` | Start interactive terminal chat |
| `rslama pull <spec>` | Download & register a GGUF model from Hugging Face |
| `rslama list` | List all local `rslama` + Ollama GGUF models |
| `rslama ps` | Show currently loaded models and VRAM usage |
| `rslama bench <model>` | Run live TTFT & tok/s benchmark |
| `rslama compare <m1> <m2> <prompt>` | Compare two models side-by-side in an aligned table |
| `rslama show <model>` | Inspect GGUF metadata and quantization details |
| `rslama stop <model>` / `rslama rm <model>` | Unload or remove a model |
| `rslama serve` | Start the underlying `llama.rs` universal API server |

---

## Claude Code & Cursor Integration

Start the engine with `--claude` (enabled automatically by `rslama-app`):
```powershell
# PowerShell
$env:ANTHROPIC_BASE_URL="http://127.0.0.1:8080"
$env:ANTHROPIC_API_KEY="local-rslama"
claude
```
```bash
# Bash / Zsh
ANTHROPIC_BASE_URL=http://127.0.0.1:8080 ANTHROPIC_API_KEY=local-rslama claude
```

---

## Related Project

- **[llama.rs](https://github.com/XsoraS/llama.rs)** — The Rust + CUDA GGUF inference engine, universal API gateway, WDDM VRAM Guard, 0.8B CPU sidecar, and built-in SearXNG/BM25 RAG backend that powers `rslama`.

---

## License

MIT License — Created by [XsoraS](https://github.com/XsoraS).
