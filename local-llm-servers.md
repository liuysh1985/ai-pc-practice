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
| **Image** | `ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0` |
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
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/qwen38-27b/Qwen3.8-27B-UD-Q4_K_XL.gguf \
  --speculative dflash2 \
  --dflash-model /models/qwen38-27b-dflash2/Qwen3.8-27B-DFlash2-Q4_K_M.gguf \
  --context 131072 -j 2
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
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/qwen38-flash-next/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf \
  --speculative mtp \
  --mtp-model /models/qwen38-flash-next/MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf \
  --context 262144 -j 2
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
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0 \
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
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0 \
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

### DeepSeek v4.1 Flash 1214

```bash
docker run --name "gufo-deepseek-v41" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models/deepseek-v41-flash-1214:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00001-of-00006.gguf \
  --speculative dspark \
  --dspark-model /models/DeepSeek-V4.1-Flash-1214-DSpark-draft-Q2K-Q4K.gguf \
  --context 131072 -j 1 \
  --mmproj /models/mmproj-BF16.gguf \
  --expert-cache-bytes 96636764160
```

### NemoChonk-Nano-95B-A7B

```bash
docker run --name "gufo-nemochonk-nano" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models/nemochonk-nano-95b-a7b:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/UD-Q4_K_XL/NemoChonk-Nano-95B-A7B-Preview-UD-Q4_K_XL-00001-of-00002.gguf \
  --speculative mtp \
  --mtp-model /models/mtp-NemoChonk-Nano-95B-A7B-Preview-Q8_0.gguf \
  --mmproj /models/mmproj-BF16.gguf \
  -j 2
```

### Qwen Image 2.1 Turbo

```bash
docker run --name "gufo-qwen-image" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8081:8080 \
  -e GUFO_MODELS_DIR=/models \
  -v $HOME/LLM_Practice/models:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.46.0 \
  gufo serve --host 0.0.0.0 --port 8080 image \
  --model /models/qwen-image-2.1-turbo
```

---

## Strata Engine

| | |
|---|---|
| **Repo** | https://github.com/Niko1221/Strata |
| **Image** | `ghcr.io/niko1221/strata:0.2.22-rocm-gfx1151` |
| **Docs** | https://github.com/Niko1221/Strata/blob/main/docs/DOCKER.md |
| **Port** | 8080 |


---

## Quick start: one Gufo LLM at a time

`servers/docker-compose-gufo.yml` + `servers/start-gufo.sh` start one Gufo LLM on host port **:8080**. With `--enable-image`, it also starts Qwen Image on host port **:8081** (container :8080). Clients keep hitting **:58080**, which a host DNAT rule forwards to :8080. LLM models run one at a time; the optional image server can run alongside them, subject to available memory. Starting one automatically stops any container named `gufo-*`, including `gufo-qwen-image` (this also covers the manual runs above and older manual `docker run` containers).

| Command | Model | Image | Min free memory (at startup) |
|---------|-------|-------|-----------------|
| `./start-gufo.sh` | Qwen4-35B-A3B **Q8_0** (default) | gufo-runtime:0.46.0 | ~64 GiB |
| `./start-gufo.sh qwen4 q4` | Qwen4-35B-A3B Q4_K_XL | gufo-runtime:0.46.0 | ~48 GiB |
| `./start-gufo.sh qwen38-27b` | Qwen3.8-27B (UD-Q4_K_XL + dflash2) | gufo-runtime:0.46.0 | ~40 GiB |
| `./start-gufo.sh qwen38-fn` | Qwen3.8-Flash-Next | gufo-runtime:0.46.0 | ~88 GiB |
| `./start-gufo.sh deepseek-v41` | DeepSeek v4.1 Flash 1214 (UD-IQ2_XXS + dspark) | gufo-runtime:0.46.0 | ~100 GiB |
| `./start-gufo.sh nemochonk-nano` | NemoChonk-Nano-95B-A7B (UD-Q4_K_XL + mtp) | gufo-runtime:0.46.0 | 80 GiB |

```bash
cd servers
./start-gufo.sh             # start default (Qwen4-35B-A3B Q8_0) + wait for /health
./start-gufo.sh qwen4 --enable-image  # ...plus Qwen Image on :8081
./start-gufo.sh qwen4 --ui  # ...plus Open WebUI on :3000 (--ui works with any model)
./start-gufo.sh status      # docker compose ps
./start-gufo.sh logs        # follow logs
./start-gufo.sh stop        # remove the running gufo container
./start-gufo.sh ui-stop     # remove the Open WebUI container
```

Notes:
- Only containers named `gufo-*` are stopped automatically, including `gufo-qwen-image`; if another container holds :8080 or :8081 the script exits with an error instead of killing it.
- The `video`/`render` group IDs are resolved dynamically (`getent group`) and passed to compose, so it also works on hosts where the GIDs differ from 44/990.
- No `--cache-ram-bytes` on any service: gufo sizes the KV cache automatically from the host's available memory (by default it takes half of what is free at model load, up to 32 GiB — on a tight host it settles much lower; the startup log reports the budget). Before starting, `MemAvailable` from `/proc/meminfo` is checked against the minimum above; the script aborts when free memory is too low. Override with `NEED_GIB=<gib>`, skip with `SKIP_MEM_CHECK=1`.
- `--enable-image` adds the provided **35 GiB** Qwen Image requirement to the selected LLM's startup floor (`IMAGE_NEED_GIB` in the script). Thus NemoChonk Nano + Qwen Image requires **115 GiB**, or **121 GiB** with `--ui` as well. `NEED_GIB=…` overrides the total and `SKIP_MEM_CHECK=1` skips the check.
- **Monitor memory with the host's `free`/`/proc/meminfo`, not `docker stats`** — on Strix Halo the model weights and KV live in GTT/TTM buffers allocated by the kernel amdgpu driver, so they don't count in a container's process RSS and `docker stats` undercounts badly. To measure the model's real footprint, read GTT usage (`rocm-smi --showmeminfo vram` or `/sys/class/drm/card*/device/mem_info_gtt_used`): **qwen4 Q8_0 settles at ~50 GiB GTT right after startup** (≈ 37 GiB weights + KV/state buffers). Note the OS sees ~120 GiB, not 128: the 8 GiB BIOS UMA VRAM carve-out is not in MemTotal. The model's own footprint ≈ used memory minus normal OS overhead.
- **qwen38-fn is heavy — and grows after use:** Qwen3.8-Flash-Next (UD-Q4_K_XL + MTP, 128K context × 2 sessions) has an **88 GiB startup floor**. MTP reserves ~27.5 KiB per token of context capacity at startup but only commits pages as conversations touch them, and the lookup/ngram structures build up during use — measured steady state after a conversation is **~16 GiB available** out of the ~120 GiB the OS sees (model footprint ≈ 100 GiB once OS overhead is subtracted). That is expected behavior, not a leak. The script aborts when `MemAvailable` is below 88 GiB; if you need headroom for other workloads on this host, lower `--context` or pin `--cache-ram-bytes` explicitly in the compose file.
- Served on :8080 as `gufo/Qwen4-35B-A3B` and `gufo/qwen3.8-flash-next` (clients reach them via DNAT :58080).
- **qwen38-27b** is served as `gufo/Qwen3.8-27B`; its `~40 GiB` minimum is an estimate (~16 GiB weights + ~4 GiB dflash2 draft + overhead + cache floor) — confirm the served model ID and the KV budget from the startup log, update the floor after the first measured run (`NEED_GIB=…` overrides).
- **deepseek-v41** (`DeepSeek v4.1 Flash 1214`, served ID to confirm from the startup log) has an estimated `~100 GiB` minimum: the 90 GiB expert cache is pinned at startup against the ~120 GiB `MemAvailable` this host ever shows (no `--cache-ram-bytes` — the KV cache is auto-sized from what remains), so the floor leaves only ~20 GiB of slack for the dspark draft, mmproj and overhead — a stray container or a desktop session will abort the start (`NEED_GIB=…` overrides, `SKIP_MEM_CHECK=1` skips). Update it from the startup log after the first measured run.
- **nemochonk-nano** (`NemoChonk-Nano-95B-A7B`) requires **80 GiB**. With `--enable-image`, the required total is **115 GiB**; with `--ui` as well, it is **121 GiB** (`NEED_GIB=…` overrides the total).

### Open WebUI (chat window, `--ui`)

`./start-gufo.sh <model> --ui` additionally starts Open WebUI (`ghcr.io/open-webui/open-webui:0.14.0`, compose profile `webui`) as container `open-webui` on host port **:3000**. Plain CPU workload — no GPU device groups, but with the bge-m3 embedding model loaded it adds a few GiB of RSS next to the model (unmeasured).

- **Persistent by design:** the container is not named `gufo-*`, so `stop` and model switches leave it running; `./start-gufo.sh ui-stop` removes it. First visit to `http://192.168.34.66:3000` creates the admin account.
- **Model-agnostic:** `OPENAI_API_BASE_URL=http://host.docker.internal:8080/v1` points at whichever model is on :8080 — after switching models, refresh the page and the model selector shows the new model.
- **Persistence:** `$HOME/LLM_Practice/openweb-ui` → `/app/backend/data` (chats, users, uploads; never mount all of `/app/backend` — that shadows the image's app code). `start-gufo.sh` creates the dir and a one-time signing key `$HOME/LLM_Practice/.openwebui_secret_key` (exported as `WEBUI_SECRET_KEY`, so recreating the container does not log you out).
- **GFW notes:** `ENABLE_VERSION_UPDATE_CHECK=false` skips the openwebui.com version check; Hugging Face traffic goes through `HF_ENDPOINT=https://hf-mirror.com`.
- **Embedding model:** pinned to `BAAI/bge-m3` via `RAG_EMBEDDING_MODEL` (the default all-MiniLM-L6-v2 is English-centric). The first start downloads it (~2.2 GB, unmeasured on this host) into the persistent data dir; later starts fall back to the local cache. **Changing the model later requires re-embedding any already-imported documents.**
- **Memory floor:** with `--ui` the model's minimum-free-memory check is raised by **6 GiB** (`UI_NEED_GIB` in the script — unmeasured estimate for the UI process + bge-m3 RSS). `NEED_GIB=…` still overrides.

---

## Quick comparison

| Server | Port | Speculative | Best for |
|--------|------|-------------|----------|
| llama.cpp | 8080 | MTP | Qwen3.6-35B-A3B, Qwen4-35B-A3B, general purpose |
| Halogen Flash | 8731 | — (native) | Qwen3.8 Flash Next, vision + text |
| Gufo | 8080 | dflash2 / MTP | Qwen3.8-27B, Qwen4-35B-A3B, multi-model swapping |
| Gufo Image | 8081 | — | Qwen-Image-2.1-Turbo generation/editing (`--enable-image`) |
| Strata Engine | 8080 | — | Hy4-Flash-Strata |
