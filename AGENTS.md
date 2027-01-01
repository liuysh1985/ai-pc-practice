# AGENTS.md

**Repo:** Local LLM practice & reference for the AMD Strix Halo 395 mini PC (`192.168.34.66`, 128 GB unified memory, gfx1151). Mostly markdown, plus the helpers that actually run the models — `servers/docker-compose-gufo.yml` + `servers/start-gufo.sh`, and the ComfyUI image build in `docker/comfyUI/`.

**Rules for changes:**

- Nothing here runs on the machine editing it. Commands and paths target the host (Ubuntu, `$HOME/LLM_Practice/`), so validate locally with `bash -n servers/start-gufo.sh` and `VIDEO_GID=44 RENDER_GID=990 docker compose -f servers/docker-compose-gufo.yml --profile <model> config` (the GIDs are required by the compose file; any numeric value parses), and treat real verification as happening on the mini PC.
- Keep commands copy-pasteable exactly as written, including `\` line continuations, and mark anything the reader must substitute as `<placeholder>`.
- Never invent values. GiB memory floors, ports, group IDs, image tags and model file paths are measured here — reuse them verbatim, or state plainly that a figure is unverified.

## Key facts

- **Models live at:** `$HOME/LLM_Practice/models/` on the host
- **Python venv:** `$HOME/LLM_Practice/py3-venv` (HuggingFace CLI, modelscope, aria2)
- **Scripts dir:** `$HOME/LLM_Practice/scripts/` (hfd mirror script)
- **Open WebUI data:** `$HOME/LLM_Practice/openweb-ui` (signing key: `$HOME/LLM_Practice/.openwebui_secret_key`)
- **Host IP:** `192.168.34.66` (the mini PC)

## Server quick reference

All servers in `local-llm-servers.md`.

| Server | Port | Image |
|--------|------|-------|
| llama.cpp | 8080 | `ghcr.io/ggml-org/llama.cpp:server-vulkan` |
| Halogen Flash | 8731 | `ghcr.io/peonist-ai/halogen-flash-server:0.19.1` |
| Gufo | 8080 | `ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0` |
| Gufo Image | 8081 | `ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0` |
| Strata Engine | 8080 | `ghcr.io/niko1221/strata:0.2.22-rocm-gfx1151` |
| Open WebUI (chat UI) | 3000 | `ghcr.io/open-webui/open-webui:0.14.0` |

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
| DeepSeek v4.1 Flash 1214 | `models/deepseek-v41-flash-1214/` | dspark |
| Hy4-Flash-Strata | `models/strata-engine/Hy4-Flash-Strata/` | — |
| Qwen4-35B-A3B | `models/qwen4-35b-a3b/` | — |
| NemoChonk-Nano-95B-A7B | `models/nemochonk-nano-95b-a7b/` | — |
| Qwen-Image-2.1-Turbo | `models/qwen-image-2.1-turbo/` | — |

## Common gotchas

- **`local-llm-servers.md` is a run log, not duplication:** every model there records the manual `docker run` used while testing it. Do not delete those blocks once a model is promoted — compose is the live config, the doc is the record. Promoted models are the ones with a profile in `servers/docker-compose-gufo.yml`; the rest (e.g. Inkling 2 Mini) are manual-only. When a promoted model's flags change, update the compose service and its doc block in the same commit.
- **VRAM/GTT setup** is non-trivial: 1GB UMA in BIOS + `ttm.pages_limit=30146560` kernel param. See `system-setup.md`.
- **Desktop disabled by default** (`multi-user.target`). Start with `sudo systemctl start gdm3`.
- **Docker needs device access:** `--device /dev/kfd --device /dev/dri --group-add 44 --group-add 990 --ulimit memlock=-1`.
- **Memory monitoring:** use host `free`/`/proc/meminfo` — GTT/TTM (GPU) allocations don't show in `docker stats` (process RSS). `rocm-smi --showmeminfo vram` for the GPU-side view.
- **Gufo memory grows during use:** context memory is reserved at startup but committed lazily; qwen38-fn memory growth is expected, not a leak. The earlier ~16 GiB free / ~100 GiB footprint measurements predate the current 1 GiB UMA / 115 GiB GTT setup; re-measure on the host (see `local-llm-servers.md`).
- **Model download from China:** use `hfd` (hf-mirror.com) alias, not `hf` directly.
- **Docker Compose:** `servers/docker-compose-gufo.yml` + `servers/start-gufo.sh` run one Gufo LLM on host :8080 at a time (clients use :58080, DNAT'd to :8080; default: Qwen4-35B-A3B Q8_0; `qwen4 q4` / `qwen38-27b` / `qwen38-fn` / `deepseek-v41` / `nemochonk-nano` for others). Any model arg also takes `--enable-image` to start Qwen Image on host :8081 (container :8080), and `--ui` to start persistent Open WebUI (:3000, container `open-webui` — NOT `gufo-*`, so it survives stop/model switches; `ui-stop` removes it). The wrapper resolves video/render GIDs dynamically, checks free memory before start (including the optional image), and stops any `gufo-*` container first, including `gufo-qwen-image` on stop/model switches. Single servers still run via `docker run`.
