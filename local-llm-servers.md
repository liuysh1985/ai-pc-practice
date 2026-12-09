# Local LLM Servers

Reference for running local LLM inference servers on the Strix Halo 395 mini PC. All servers run via Docker.

> **Group IDs** on this host: `video: 44`, `render: 990` (may differ per machine).
> **Models directory:** `$HOME/LLM_Practice/models/`

---

## llama.cpp (ggml)

| | |
|---|---|
| **Repo** | https://github.com/ggml-org/llama.cpp |
| **Image** | `ghcr.io/ggml-org/llama.cpp:server-vulkan` |
| **Port** | 8080 |

**Run Qwen3.6-35B-A3B:**

```bash
# No reasoning
docker run --name "llama-qwen36-35b-a3b" -d --rm \
  --memory="64g" \
  --memory-swap="64g" \
  --device=/dev/dri \
  --group-add 44 --group-add 990 \
  -v $HOME/LLM_Practice/models/qwen36-35b-a3b:/models:ro \
  -p 8080:8080 \
  ghcr.io/ggml-org/llama.cpp:server-vulkan \
  -m /models/Qwen3.6-35B-A3B-UD-Q4_K_XL.gguf \
  --alias Qwen3.6-35B-A3B \
  --reasoning-budget 0 \
  -ngl 99 \
  -fa on \
  -c 65536 \
  -ctk q8_0 -ctv q8_0 \
  --spec-type draft-mtp \
  --spec-draft-n-max 2 \
  --temp 0.6 --top-p 0.95 --top-k 20 --min-p 0.0 \
  --host 0.0.0.0 --port 8080
```

**Run Qwen4-35B-A3B:**

```bash
# No reasoning
docker run --name "llama-qwen4-35b-a3b" -d --rm \
  --memory="96g" \
  --memory-swap="96g" \
  --device=/dev/dri \
  --group-add 44 --group-add 990 \
  -v $HOME/LLM_Practice/models/qwen4-35b-a3b:/models:ro \
  -p 8080:8080 \
  ghcr.io/ggml-org/llama.cpp:server-vulkan \
  -m /models/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf \
  --ple /models/engram/Qwen4-35B-A3B-engram-IQ4_NL.gguf_file \
  -md /models/MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf \
  --alias Qwen4-35B-A3B \
  --reasoning-budget 0 \
  -ngld 99 -ngl 99 \
  -fa on -lm none \
  -c 1048576 -np 2 \
  -b 4096 -ub 1024 \
  -ctk q8_0 -ctv q8_0 \
  --spec-type draft-mtp \
  --spec-draft-n-max 2 \
  --temp 0.7 --top-p 0.95 --top-k 20 --min-p 0.0 \
  --host 0.0.0.0 --port 8080
```

---

## Halogen Flash Server

| | |
|---|---|
| **Repo** | https://github.com/peonist-ai/halogen-flash-server |
| **Image** | `ghcr.io/peonist-ai/halogen-flash-server:0.19.1` |
| **Docs** | https://github.com/peonist-ai/halogen-flash-server/tree/main/docs |
| **Port** | 8731 |

**Run:**

```bash
docker run --name "halogen-qwen38-fn" -d --rm -p 8731:8731 \
  --device /dev/kfd --device /dev/dri --group-add 44 --group-add 990 \
  --ipc=host --ulimit memlock=-1:-1 \
  -e HALOGEN_CHECKPOINT=/models/qwen38-flash-next-v2.hgn \
  -e HALOGEN_VISION_TOWER=/models/qwen38-flash-next-vision.hgn \
  -e HALOGEN_DOWNLOAD=0 \
  -v $HOME/LLM_Practice/models/halogen-qwen3.8-v2:/models:ro \
  ghcr.io/peonist-ai/halogen-flash-server:0.19.1
```

---

## Gufo Server

| | |
|---|---|
| **Repo** | https://github.com/gufo-org/gufo |
| **Image** | `ghcr.io/gufo-org/toolboxes/gufo-runtime:0.41.0` |
| **Docs** | https://github.com/gufo-org/gufo/tree/main/docs |
| **Port** | 8080 |

### Qwen3.8-27B (with dflash2 speculative decoding)

```bash
docker run --name "gufo-qwen38-27b" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.41.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/qwen38-27b/Qwen3.8-27B-UD-Q4_K_XL.gguf \
  --speculative dflash2 \
  --dflash-model /models/qwen38-27b-dflash2/Qwen3.8-27B-DFlash2-Q4_K_M.gguf
```

### Qwen3.8-Flash-Next (with MTP speculative decoding)

```bash
docker run --name "gufo-qwen38-fn" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.41.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/qwen38-flash-next/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf \
  --speculative mtp \
  --mtp-model /models/qwen38-flash-next/MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf \
  --context 131072 -j 2
```

### Qwen4-35B-A3B (with MTP speculative decoding)

```bash
# UD-Q4_K_Xl
docker run --name "gufo-qwen4-35b-a3b-q4" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.41.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/qwen4-35b-a3b/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf \
  --speculative mtp \
  --mtp-model /models/qwen4-35b-a3b/MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf \
  --context 1048576 \
  --mmproj /models/qwen4-35b-a3b/mmproj-BF16.gguf \
  -j 2

# Q8_0
docker run --name "gufo-qwen4-35b-a3b-q8" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.41.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/qwen4-35b-a3b/Q8_0/Qwen4-35B-A3B-Q8_0-00001-of-00002.gguf \
  --speculative mtp \
  --mtp-model /models/qwen4-35b-a3b/MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf \
  --context 1048576 \
  --mmproj /models/qwen4-35b-a3b/mmproj-BF16.gguf \
  -j 2
```

### Inkling 2 Mini

```bash
docker run --name "inkling-2-mini" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models/inkling-2-mini:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.41.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/Inkling-2-Mini-UD-Q4_K_XL.gguf \
  --speculative dspark \
  --dspark-model /models/dspark-Inkling-2-Mini-Q8_0.gguf \
  --context 131072 \
  --cache-ram-bytes 17179869184
```

### DeepSeek v4.1 Flash 1017

Run via the wrapper (single-model quick start): `./start-gufo.sh deepseek-v41`. The manual equivalent:

```bash
docker run --name "gufo-deepseek-v41" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models/deepseek-v41-flash-1017:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.41.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/UD-IQ2_XXS/DeepSeek-V4.1-Flash-1017-UD-IQ2_XXS-00001-of-00006.gguf \
  --speculative dspark \
  --dspark-model /models/DeepSeek-V4.1-Flash-1017-DSpark-draft-Q2K-Q4K.gguf \
  --context 131072 -j 1 \
  --mmproj /models/mmproj-BF16.gguf \
  --expert-cache-bytes 75161927680 \
  --cache-ram-bytes 12884901888
```

---

## Strata Engine

| | |
|---|---|
| **Repo** | https://github.com/Niko1221/Strata |
| **Image** | `ghcr.io/niko1221/strata:0.2.22-rocm-gfx1151` |
| **Docs** | https://github.com/Niko1221/Strata/blob/main/docs/DOCKER.md |
| **Port** | 8080 |

**Run Hy4-Flash-Strata (SQ-96):**

```bash
docker run --name "hy4-flash-strata" -d --rm \
  --device /dev/kfd --device /dev/dri --group-add 44 --group-add 990 \
  -p 127.0.0.1:8080:8080 \
  --ulimit memlock=-1:-1 \
  --shm-size 2g \
  --stop-timeout 120 \
  -v strata-data:/data \
  -v $HOME/LLM_Practice/models/strata-engine/Hy4-Flash-Strata:/models:ro \
  -e FAMILY=hy4-flash \
  -e MODEL=SQ-96 \
  -e MODEL_PATH=/models \
  -e API_KEY=$(openssl rand -hex 24) \
  ghcr.io/niko1221/strata:0.2.22-rocm-gfx1151
```

---

## Running two models together

`servers/docker-compose.yml` + `servers/start-two.sh` run **Qwen3.8-27B (Gufo)** and **Qwen3.6-35B-A3B (llama.cpp)** at the same time. Both containers listen on 8080 internally; host ports are split:

| Model | Server | Host port |
|-------|--------|-----------|
| Qwen3.8-27B | Gufo | 58080 |
| Qwen3.6-35B-A3B | llama.cpp | 58081 |

```bash
cd servers
./start-two.sh          # start both + wait for /health
./start-two.sh status   # docker compose ps
./start-two.sh logs     # follow logs
./start-two.sh stop     # docker compose down
```

> ⚠️ The `llama` provider in `opencode.jsonc` must point at **58081** (not 58080) while both run, or it will hit Gufo's Qwen3.8-27B.

> ⚠️ This setup publishes the 27B on host **:58080**, which conflicts with the DNAT rule (`:58080 → :8080`) used by the [quick-start setup](#quick-start-one-gufo-model-at-a-time) — incoming traffic to 58080 gets redirected to 8080 instead. Remove/pause the DNAT rule while running the two-model setup.

Combined footprint is roughly 45–55 GB unified memory (Q4 weights + drafts + q8_0 KV cache) — fits the GTT setup (~110 GB `ttm.pages_limit`).

---

## Quick start: one Gufo model at a time

`servers/docker-compose-gufo.yml` + `servers/start-gufo.sh` start a single Gufo-served model on host port **:8080**. The `gufo` provider in `opencode.jsonc` keeps pointing at **:58080**, which a host DNAT rule forwards to :8080 — no client config changes needed. The host has 128 GB RAM, so models run one at a time; starting one automatically stops any container named `gufo-*` (this also covers `start-two.sh`'s `gufo-qwen38-27b` and older manual `docker run` containers).

| Command | Model | Image | Min free memory (at startup) |
|---------|-------|-------|-----------------|
| `./start-gufo.sh` | Qwen4-35B-A3B **Q8_0** (default) | gufo-runtime:0.41.0 | ~64 GiB |
| `./start-gufo.sh qwen4 q4` | Qwen4-35B-A3B Q4_K_XL | gufo-runtime:0.41.0 | ~48 GiB |
| `./start-gufo.sh qwen38-fn` | Qwen3.8-Flash-Next | gufo-runtime:0.41.0 | ~88 GiB |
| `./start-gufo.sh deepseek-v41` | DeepSeek v4.1 Flash 1017 (UD-IQ2_XXS + dspark) | gufo-runtime:0.41.0 | ~100 GiB |

```bash
cd servers
./start-gufo.sh           # start default (Qwen4-35B-A3B Q8_0) + wait for /health
./start-gufo.sh status    # docker compose ps
./start-gufo.sh logs      # follow logs
./start-gufo.sh stop      # remove the running gufo container
```

Notes:
- Only containers named `gufo-*` are stopped automatically; if another container holds :8080 the script exits with an error instead of killing it.
- The `video`/`render` group IDs are resolved dynamically (`getent group`) and passed to compose, so it also works on hosts where the GIDs differ from 44/990.
- No `--cache-ram-bytes` on any service: gufo sizes the KV cache automatically from the host's available memory (by default it takes half of what is free at model load, up to 32 GiB — on a tight host it settles much lower; the startup log reports the budget). Before starting, `MemAvailable` from `/proc/meminfo` is checked against the minimum above; the script aborts when free memory is too low. Override with `NEED_GIB=<gib>`, skip with `SKIP_MEM_CHECK=1`.
- **Monitor memory with the host's `free`/`/proc/meminfo`, not `docker stats`** — on Strix Halo the model weights and KV live in GTT/TTM buffers allocated by the kernel amdgpu driver, so they don't count in a container's process RSS and `docker stats` undercounts badly. To measure the model's real footprint, read GTT usage (`rocm-smi --showmeminfo vram` or `/sys/class/drm/card*/device/mem_info_gtt_used`): **qwen4 Q8_0 settles at ~50 GiB GTT right after startup** (≈ 37 GiB weights + KV/state buffers). Note the OS sees ~120 GiB, not 128: the 8 GiB BIOS UMA VRAM carve-out is not in MemTotal. The model's own footprint ≈ used memory minus normal OS overhead.
- **qwen38-fn is heavy — and grows after use:** Qwen3.8-Flash-Next (UD-Q4_K_XL + MTP, 128K context × 2 sessions) has an **88 GiB startup floor**. MTP reserves ~27.5 KiB per token of context capacity at startup but only commits pages as conversations touch them, and the lookup/ngram structures build up during use — measured steady state after a conversation is **~16 GiB available** out of the ~120 GiB the OS sees (model footprint ≈ 100 GiB once OS overhead is subtracted). That is expected behavior, not a leak. The script aborts when `MemAvailable` is below 88 GiB; if you need headroom for other workloads on this host, lower `--context` or pin `--cache-ram-bytes` explicitly in the compose file.
- opencode model IDs served on :8080, reached by clients via DNAT :58080 (already registered in `opencode.jsonc`): `gufo/Qwen4-35B-A3B`, `gufo/qwen3.8-flash-next`.
- **deepseek-v41** is not yet registered in `opencode.jsonc`, and its `~100 GiB` minimum is an estimate (expert cache 60 GiB + cache-ram 12 GiB + draft/mmproj/overhead) — update it from the startup log after the first measured run (`NEED_GIB=…` overrides).

---

## Quick comparison

| Server | Port | Speculative | Best for |
|--------|------|-------------|----------|
| llama.cpp | 8080 | MTP | Qwen3.6-35B-A3B, Qwen4-35B-A3B, general purpose |
| Halogen Flash | 8731 | — (native) | Qwen3.8 Flash Next, vision + text |
| Gufo | 8080 | dflash2 / MTP | Qwen3.8-27B, Qwen4-35B-A3B, multi-model swapping |
| Strata Engine | 8080 | — | Hy4-Flash-Strata |
