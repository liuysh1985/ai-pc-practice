# AGENTS.md

**Repo:** Local LLM practice & reference on AMD Strix Halo 395 mini PC. Docs-only — no code, no build, no tests.

## Key facts

- **Models live at:** `$HOME/LLM_Practice/models/` on the host
- **Python venv:** `$HOME/LLM_Practice/py3-venv` (HuggingFace CLI, aria2)
- **Scripts dir:** `$HOME/LLM_Practice/scripts/` (hfd mirror script)
- **Host IP:** `192.168.34.66` (the mini PC)

## Server quick reference

All servers in `local-llm-servers.md`.

| Server | Port | Image |
|--------|------|-------|
| llama.cpp | 8080 | `ghcr.io/ggml-org/llama.cpp:server-vulkan` |
| Halogen Flash | 8731 | `ghcr.io/peonist-ai/halogen-flash-server:0.19.1` |
| Gufo | 8080 | `ghcr.io/gufo-org/toolboxes/gufo-runtime:0.41.0` |
| Strata Engine | 8080 | `ghcr.io/niko1221/strata:0.2.22-rocm-gfx1151` |

Group IDs on the host: `video: 44`, `render: 990` (may vary per machine).

## Models & their locations

| Model | Path | Speculative |
|-------|------|-------------|
| Halogen Qwen3.8 Flash Next (v2) | `models/halogen-qwen3.8-v2/` | — |
| Qwen3.8-27B (UD) | `models/qwen38-27b/` | dflash2 |
| Qwen3.8-27B (DFlash2) | `models/qwen38-27b-dflash2/` | — |
| Qwen3.8-Flash-Next (GGUF) | `models/qwen38-flash-next/` | MTP |
| Qwen3.6-35B-A3B | `models/qwen36-35b-a3b/` | MTP |
| Inkling 2 Mini | `models/inkling-2-mini/` | dspark |
| DeepSeek v4.1 Flash 1017 | `models/deepseek-v41-flash-1017/` | dspark |
| Hy4-Flash-Strata | `models/strata-engine/Hy4-Flash-Strata/` | — |
| Qwen4-35B-A3B | `models/qwen4-35b-a3b/` | MTP |

## OpenCode providers (opencode.jsonc)

- `llama` → `192.168.34.66:58081` (default model: Qwen3.6-35B-A3B)
- `halogen` → `192.168.34.66:58731` (Qwen3.8 Flash Next)
- `gufo` → `192.168.34.66:58080` (DNAT → host :8080; Qwen3.8 27B / Flash Next / Qwen4-35B-A3B, reasoning models)

## Common gotchas

- **VRAM/GTT setup** is non-trivial: 8GB UMA in BIOS + `ttm.pages_limit=28835840` kernel param. See `system-setup.md`.
- **Desktop disabled by default** (`multi-user.target`). Start with `sudo systemctl start gdm3`.
- **Docker needs device access:** `--device /dev/kfd --device /dev/dri --group-add 44 --group-add 990 --ulimit memlock=-1`.
- **Memory monitoring:** use host `free`/`/proc/meminfo` — GTT/TTM (GPU) allocations don't show in `docker stats` (process RSS). `rocm-smi --showmeminfo vram` for the GPU-side view.
- **Gufo memory grows during use:** context memory is reserved at startup but committed lazily; qwen38-fn settles at ~16 GiB free after conversations (model ≈ 100 GiB of the 120 GiB the OS sees — the 8 GiB UMA carve-out is not in MemTotal) — expected, not a leak (see `local-llm-servers.md`).
- **Model download from China:** use `hfd` (hf-mirror.com) alias, not `hf` directly.
- **Docker Compose:** `servers/docker-compose.yml` + `servers/start-two.sh` run Qwen3.8-27B (gufo, :58080) and Qwen3.6-35B-A3B (llama.cpp, :58081) together. `servers/docker-compose-gufo.yml` + `servers/start-gufo.sh` run ONE gufo model on host :8080 at a time (clients use :58080, DNAT'd to :8080; default: Qwen4-35B-A3B Q8_0; `qwen4 q4` / `qwen38-fn` / `deepseek-v41` for others) — resolves video/render GIDs dynamically, checks free memory before start, stops any `gufo-*` container first. Single servers still run via `docker run`.
