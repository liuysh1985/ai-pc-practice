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
| **Image** | `ghcr.io/gufo-org/toolboxes/gufo-runtime:0.37.0` |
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
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.37.0 \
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
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.37.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/qwen38-flash-next/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf \
  --speculative mtp \
  --mtp-model /models/qwen38-flash-next/MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf \
  --context 131072 \
  --cache-ram-bytes 17179869184
```

### Qwen4-35B-A3B (with MTP speculative decoding)

```bash
docker run --name "gufo-qwen4-35b-a3b" -d --rm \
  -u 1000:1000 \
  --device /dev/kfd \
  --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  -p 8080:8080 \
  -v $HOME/LLM_Practice/models:/models:ro \
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.40.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/qwen4-35b-a3b/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf \
  --speculative mtp \
  --mtp-model /models/qwen4-35b-a3b/MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf \
  --context 1048576 \
  --mmproj /models/qwen4-35b-a3b/mmproj-BF16.gguf \
  -j 2 \
  --cache-ram-bytes 17179869184 # 16GB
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
  ghcr.io/gufo-org/toolboxes/gufo-runtime:0.37.0 \
  gufo serve --host 0.0.0.0 --port 8080 llm \
  --model /models/Inkling-2-Mini-UD-Q4_K_XL.gguf \
  --speculative dspark \
  --dspark-model /models/dspark-Inkling-2-Mini-Q8_0.gguf \
  --context 131072 \
  --cache-ram-bytes 17179869184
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

Combined footprint is roughly 45–55 GB unified memory (Q4 weights + drafts + q8_0 KV cache) — fits the GTT setup (~110 GB `ttm.pages_limit`).

---

## Quick comparison

| Server | Port | Speculative | Best for |
|--------|------|-------------|----------|
| llama.cpp | 8080 | MTP | Qwen3.6-35B-A3B, Qwen4-35B-A3B, general purpose |
| Halogen Flash | 8731 | — (native) | Qwen3.8 Flash Next, vision + text |
| Gufo | 8080 | dflash2 / MTP | Qwen3.8-27B, Qwen4-35B-A3B, multi-model swapping |
| Strata Engine | 8080 | — | Hy4-Flash-Strata |
