# ai-pc-practice

Hands-on reference for running local LLMs on an AMD Strix Halo 395 mini PC (128 GB unified memory) — notes plus the scripts that run the models.

## Quick start

```bash
cd servers
./start-gufo.sh           # start one Gufo model on :8080 and wait for /health
./start-gufo.sh status    # what is running
./start-gufo.sh stop      # remove it
```

Clients reach it on `:58080`, DNAT'd to `:8080`. Everything else — llama.cpp, Halogen Flash, Strata, manual `docker run` per model — is in [Local LLM Servers](local-llm-servers.md).

## Contents

| Path | What's there |
|------|--------------|
| **[system-setup.md](system-setup.md)** | Ubuntu, Docker CE, VRAM/GTT config, headless toggle, `amdgpu_top` |
| **[ubuntu-desktop.md](ubuntu-desktop.md)** | DMS + Niri desktop install on the same host |
| **[download-models.md](download-models.md)** | HuggingFace CLI + `hfd` mirror, per-model download commands |
| **[local-llm-servers.md](local-llm-servers.md)** | Run command for every model on every server, recorded as tested |
| **[benchmark.md](benchmark.md)** | Benchmark tools and usage |
| **[comfyUI.md](comfyUI.md)** | Upstream ComfyUI repo and docs links |
| **`servers/`** | `start-gufo.sh` + `docker-compose-gufo.yml` — one Gufo model at a time (`qwen4` q4/q8, `qwen38-27b`, `qwen38-fn`, `deepseek-v41`) |
| **`docker/comfyUI/`** | ROCm ComfyUI image build + compose, listening on `:8188` |
| **[AGENTS.md](AGENTS.md)** | Repo conventions and gotchas for agents editing this repo |
