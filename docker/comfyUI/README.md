# ComfyUI on AMD Strix Halo (ROCm)

Runs [ComfyUI](https://github.com/Comfy-Org/ComfyUI) on the mini PC's integrated
AMD GPU via ROCm, using a pinned base image and the host's 128 GB unified memory.

## Files

- `Dockerfile` — builds the `comfyui:v0.46.3-rocm10.2` image (pinned ComfyUI
  version `v0.46.3`, base `rocm/pytorch:rocm10.2.0_ubuntu26.04_py3.14_pytorch_release_2.15.0`).
- `docker-compose.yml` — container definition: device access, ports, volumes,
  `.env`, and the command line.

## Prerequisites

- Docker with `--device /dev/kfd --device /dev/dri`, group-add `44` (video) and
  `990` (render), and `ulimit memlock=-1` (see `AGENTS.md` for the full host-side setup).
- An environment file at `$HOME/LLM_Practice/comfyUI/.env` (referenced by the
  compose `env_file`). Copy the template and fill in your Hugging Face token:

  ```bash
  mkdir -p $HOME/LLM_Practice/comfyUI
  cp docker/comfyUI/.env.template $HOME/LLM_Practice/comfyUI/.env
  # edit .env and replace HF_TOKEN= with your token
  ```

  The compose file also injects `HIP_VISIBLE_DEVICES`, `HSA_ENABLE_SDMA`,
  `PYTORCH_HIP_ALLOC_CONF` and `TORCH_SHOW_CPP_STACKTRACES` directly.

## Build

```bash
cd docker/comfyUI
docker build -t comfyui:v0.46.3-rocm10.2 .
```

## Run

```bash
cd docker/comfyUI
docker compose up -d
```

ComfyUI listens on `0.0.0.0:8188` (`--listen 0.0.0.0 --port 8188 --highvram`).

## Volumes

Host paths are bind-mounted into the container:

| Host path | Container path | Purpose |
|---|---|---|
| `$HOME/LLM_Practice/comfyUI/models` | `/workspace/ComfyUI/models` | Checkpoints, LoRAs, etc. |
| `$HOME/LLM_Practice/comfyUI/output` | `/workspace/ComfyUI/output` | Generated outputs |
| `$HOME/LLM_Practice/comfyUI/input` | `/workspace/ComfyUI/input` | Uploaded input images/videos |
| `$HOME/LLM_Practice/comfyUI/user` | `/workspace/ComfyUI/user` | ComfyUI user settings |
| `$HOME/LLM_Practice/comfyUI/custom_nodes` | `/workspace/ComfyUI/custom_nodes` | Custom nodes (persisted on host) |
| `$HOME/LLM_Practice/comfyUI/python_pkgs` | `/usr/local/lib/python3.14/dist-packages` | Persisted pip packages |

⚠️ **Important:** `custom_nodes` and `python_pkgs` are mounted as bind volumes,
which shadow the `ComfyUI-Manager` clone and the pip-installed packages baked
into the image at build time. They are intended to persist across rebuilds, but
that means the image's baked-in content is invisible unless the host
directories contain equivalent packages.

Until `$HOME/LLM_Practice/comfyUI/python_pkgs` is seeded with packages
equivalent to the image's, run the image without those two mounts:

```bash
docker run --rm -p 8188:8188 \
  --device /dev/kfd --device /dev/dri \
  --group-add 44 --group-add 990 \
  --ulimit memlock=-1 \
  comfyui:v0.46.3-rocm10.2
```

Alternatively, seed the host directories from the image and then run via compose.

## Troubleshooting

- **GPU not visible / slow startup** — check group IDs (`video: 44`, `render:
  990`), `/dev/kfd` + `/dev/dri` access, and `ulimit memlock`.
- **Crashes / freezes** — uncomment the debug env vars in `docker-compose.yml`
  (`GPU_MAX_HW_QUEUES=1`, `TORCH_CUDNN_ENABLED=0`, `HIP_LAUNCH_BLOCKING=1`)
  and recreate the container.
- **Memory pressure** — `mem_limit: 112g` / `memswap_limit: 112g` in
  `docker-compose.yml` (no swap). These are container limits; the host GTT limit
  is configured separately in `system-setup.md` (~115 GiB with the current
  `pages_limit`). Re-check the container limit after changing GTT. `--highvram`
  is set in the image `CMD` and the compose `command`.

## Notes

- `ARG COMFYUI_VERSION=v0.46.3` can be overridden at build time with
  `--build-arg COMFYUI_VERSION=<tag>`.
- `torch`/`torchvision`/`torchaudio` are deliberately not re-installed; the
  base image provides ROCm-compatible builds. The `grep` filter in the
  `Dockerfile` keeps the same intent for the rest of `requirements.txt`.
