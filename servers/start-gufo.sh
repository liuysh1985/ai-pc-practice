#!/usr/bin/env bash
# Start one Gufo LLM on :8080; --enable-image also starts Qwen Image on :8081.
# LLM models run one at a time. opencode clients keep using :58080, which is
# DNAT'd to :8080 on this host.
#
# Starting a model first stops any container named gufo-* (including older
# manual docker-run containers such as gufo-qwen38-27b).
# Containers that are NOT named gufo-* are never touched; if one of them
# holds :8080 or :8081 the script exits with an error instead.
#
# The video/render group IDs are resolved from the host (getent) and passed
# to compose as VIDEO_GID/RENDER_GID — they vary per machine.
#
# Before starting, MemAvailable from /proc/meminfo is checked against a rough
# per-model minimum (weights + draft + overhead + a usable cache floor); the
# script aborts if free memory is too low. KV cache is auto-sized by gufo
# from available memory (no --cache-ram-bytes).
# Override the minimum with NEED_GIB=<gib>, or skip with SKIP_MEM_CHECK=1.
#
# Open WebUI (--ui): persistent chat UI container "open-webui" on host :3000,
# pointed at whichever model is on :8080 (via host.docker.internal). It is not
# named gufo-*, so nothing here stops it except "ui-stop". Data persists in
# $HOME/LLM_Practice/openweb-ui; the JWT signing key is generated once at
# $HOME/LLM_Practice/.openwebui_secret_key and exported as WEBUI_SECRET_KEY.
# Starting with --ui raises the memory floor by UI_NEED_GIB (6 GiB — unmeasured
# estimate for the UI process + the bge-m3 embedding model's RSS).
#
# Qwen Image (--enable-image): also start gufo-qwen-image on host :8081
# (container :8080). It is a gufo-* container, so stop/model switches remove
# it too. IMAGE_NEED_GIB is the provided 35 GiB requirement.
#
# Usage:
#   ./start-gufo.sh              start Qwen4-35B-A3B Q8_0 (default)
#   ./start-gufo.sh qwen4 q4     start Qwen4-35B-A3B Q4_K_XL
#   ./start-gufo.sh qwen4 q8     start Qwen4-35B-A3B Q8_0
#   ./start-gufo.sh qwen38-27b   start Qwen3.8-27B (UD-Q4_K_XL + dflash2)
#   ./start-gufo.sh qwen38-fn    start Qwen3.8-Flash-Next
#   ./start-gufo.sh deepseek-v41  start DeepSeek v4.1 Flash 1214 (UD-IQ2_XXS + dspark)
#   ./start-gufo.sh nemochonk-nano  start NemoChonk-Nano-95B-A7B (UD-Q4_K_XL + mtp)
#   ./start-gufo.sh qwen4 --enable-image
#                                start default model + Qwen Image on :8081
#                                (--enable-image works with any model, any arg order)
#   ./start-gufo.sh qwen4 --ui   start default model + Open WebUI on :3000
#                                (--ui works with any model, any arg order)
#   ./start-gufo.sh stop         stop the running gufo container
#   ./start-gufo.sh ui-stop      stop Open WebUI (stop/model switches leave it up)
#   ./start-gufo.sh logs         follow logs
#   ./start-gufo.sh status       show container status
set -euo pipefail

cd "$(dirname "$0")"

COMPOSE_FILE="docker-compose-gufo.yml"
# Every compose profile, so logs/status/ps see all services.
PROFILES=(--profile qwen38-27b --profile qwen38-fn --profile qwen4 --profile deepseek-v41 --profile nemochonk-nano --profile qwen-image --profile webui)
PORT=8080   # host port gufo publishes; opencode clients hit :58080 (DNAT -> :8080)
IMAGE_PORT=8081           # host port for optional Qwen Image (container listens on 8080)
IMAGE_CONTAINER="gufo-qwen-image"
IMAGE_PROFILE="qwen-image"
IMAGE_NEED_GIB=35         # required free memory for Qwen Image
UI_PORT=3000              # host port Open WebUI publishes (container listens on 8080 inside)
UI_CONTAINER="open-webui" # deliberately NOT gufo-*: survives stop/model switches
UI_NEED_GIB=6             # extra free-memory floor with --ui (UI + bge-m3 RSS; unmeasured)

die() { echo "error: $*" >&2; exit 1; }

compose() { docker compose -f "$COMPOSE_FILE" "$@"; }

if [[ -z "${HOME:-}" ]]; then
  die "HOME is not set; compose mounts \$HOME/LLM_Practice/models"
fi
MODELS="$HOME/LLM_Practice/models"

# Remove every container whose name contains "gufo-" (running or not).
stop_gufo() {
  local names
  names=$(docker ps -a --filter "name=gufo-" --format '{{.Names}}') || true
  [[ -z "$names" ]] && return 0
  echo "Stopping gufo container(s): $(echo "$names" | paste -sd' ' -)"
  echo "$names" | xargs docker rm -f > /dev/null
  # Give TTM/GPU memory a moment to be released, so the memory check right
  # after a model switch sees accurate MemAvailable.
  sleep 3
}

# Refuse to start if a non-gufo container still holds the requested port.
check_port_free() {
  local port=$1 owner
  owner=$(docker ps --filter "publish=$port" --format '{{.Names}}')
  [[ -z "$owner" ]] && return 0
  die "port $port is still held by '$owner' (not a gufo-* container — stop it manually)"
}

require_files() {
  local f missing=0
  for f in "$@"; do
    [[ -e "$f" ]] || { echo "  missing: $f" >&2; missing=1; }
  done
  [[ $missing -eq 0 ]] || die "required model files not found"
}

# Look up a host group's GID (works on any machine; not hardcoded to 44/990).
resolve_gid() {
  local gid
  gid=$(getent group "$1" 2>/dev/null | cut -d: -f3 || true)
  [[ "$gid" =~ ^[0-9]+$ ]] || die "cannot resolve GID of group '$1' on this host"
  echo "$gid"
}

resolve_gids() {
  local video render
  video=$(resolve_gid video)
  render=$(resolve_gid render)
  export VIDEO_GID="$video" RENDER_GID="$render"
  echo "GPU access groups: video=$video render=$render"
}

# Available system memory in GiB (MemAvailable = truly free + reclaimable).
mem_available_gib() {
  awk '/^MemAvailable:/ { printf "%d", $2 / 1024 / 1024; exit }' /proc/meminfo
}

# Abort if free memory is below the model's estimated requirement.
check_memory() {
  local need=$1 avail
  if [[ -n "${NEED_GIB:-}" ]]; then need=$NEED_GIB; fi
  if [[ -n "${SKIP_MEM_CHECK:-}" ]]; then
    echo "warning: SKIP_MEM_CHECK set — skipping memory check" >&2
    return 0
  fi
  if [[ ! -r /proc/meminfo ]]; then
    echo "warning: /proc/meminfo not readable — skipping memory check" >&2
    return 0
  fi
  avail=$(mem_available_gib)
  echo "Free memory: ${avail} GiB available, ${need} GiB needed"
  if (( avail < need )); then
    die "not enough free memory for $container: ${avail} GiB available < ${need} GiB needed — free memory first ($0 stop)"
  fi
}

# Set up what the Open WebUI service needs (only with --ui):
# - data dir owned by the invoking user (compose would create it as root);
# - a stable JWT signing key so recreated containers don't log everyone out
#   (kept OUTSIDE the bind mount so it never mixes with Open WebUI's own files);
# - host :3000 free (an already-running open-webui is fine — up -d is idempotent).
prepare_ui() {
  mkdir -p "$HOME/LLM_Practice/openweb-ui"

  local keyfile="$HOME/LLM_Practice/.openwebui_secret_key"
  if [[ ! -s "$keyfile" ]]; then
    (umask 077; openssl rand -hex 32 > "$keyfile") || die "cannot write $keyfile (openssl rand failed)"
    echo "Generated Open WebUI signing key: $keyfile"
  fi
  export WEBUI_SECRET_KEY
  WEBUI_SECRET_KEY=$(<"$keyfile")

  local owner
  owner=$(docker ps --filter "publish=$UI_PORT" --format '{{.Names}}')
  if [[ -n "$owner" && "$owner" != "$UI_CONTAINER" ]]; then
    die "port $UI_PORT is held by '$owner' (not '$UI_CONTAINER' — stop it manually or remap it in $COMPOSE_FILE)"
  fi
}

# Strip --ui and --enable-image from anywhere in the arguments; the model/quant
# parsing below only sees the remaining positional args (any flag order works).
with_ui=0
with_image=0
_args=()
for _a in "$@"; do
  case "$_a" in
    --ui)           with_ui=1 ;;
    --enable-image) with_image=1 ;;
    *)              _args+=("$_a") ;;
  esac
done
set -- ${_args[@]+"${_args[@]}"}

model="${1:-qwen4}"

# stop only removes containers by name — no compose (and no GIDs) needed
if [[ "$model" == "stop" ]]; then
  stop_gufo
  exit 0
fi

# ui-stop only removes the persistent Open WebUI container
if [[ "$model" == "ui-stop" ]]; then
  if docker rm -f "$UI_CONTAINER" > /dev/null 2>&1; then
    echo "Stopped $UI_CONTAINER"
  else
    echo "$UI_CONTAINER not running"
  fi
  exit 0
fi

# compose parsing requires VIDEO_GID/RENDER_GID (also for logs/status)
resolve_gids

case "$model" in
  logs)
    exec compose "${PROFILES[@]}" logs -f "${@:2}"
    ;;
  status)
    exec compose "${PROFILES[@]}" ps
    ;;
esac

case "$model" in
  qwen38-27b)
    [[ $# -le 1 ]] || die "$model takes no extra arguments (got: ${*:2})"
    profile="qwen38-27b"
    container="gufo-qwen38-27b"
    opencode_model="gufo/Qwen3.8-27B"
    need_gib=40   # estimate: ~16 GiB weights + ~4 GiB dflash2 draft + overhead + cache floor
    require_files \
      "$MODELS/qwen38-27b/Qwen3.8-27B-UD-Q4_K_XL.gguf" \
      "$MODELS/qwen38-27b-dflash2/Qwen3.8-27B-DFlash2-Q4_K_M.gguf"
    ;;
  qwen38-fn)
    [[ $# -le 1 ]] || die "$model takes no extra arguments (got: ${*:2})"
    profile="qwen38-fn"
    container="gufo-qwen38-fn"
    opencode_model="gufo/qwen3.8-flash-next"
    need_gib=88   # qwen38-fn hard floor: weights + MTP + overhead (ngram table loads on demand)
    require_files \
      "$MODELS/qwen38-flash-next/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf" \
      "$MODELS/qwen38-flash-next/MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf"
    ;;
  qwen4)
    case "${2:-q8}" in
      q4)
        export QWEN4_QUANT="UD-Q4_K_XL"
        need_gib=48   # min free: weights + MTP draft + overhead + cache floor
        ;;
      q8)
        export QWEN4_QUANT="Q8_0"
        need_gib=64   # min free: weights + MTP draft + overhead + cache floor
        ;;
      *)  die "unknown quantization '${2}' for qwen4 (expected q4 or q8)" ;;
    esac
    profile="qwen4"
    container="gufo-qwen4"
    opencode_model="gufo/Qwen4-35B-A3B"
    require_files \
      "$MODELS/qwen4-35b-a3b/$QWEN4_QUANT/Qwen4-35B-A3B-$QWEN4_QUANT-00001-of-00002.gguf" \
      "$MODELS/qwen4-35b-a3b/MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf" \
      "$MODELS/qwen4-35b-a3b/mmproj-BF16.gguf"
    ;;
  deepseek-v41)
    [[ $# -le 1 ]] || die "$model takes no extra arguments (got: ${*:2})"
    profile="deepseek-v41"
    container="gufo-deepseek-v41"
    opencode_model="gufo/DeepSeek-V4.1-Flash-1214"
    need_gib=100  # required free memory floor (expert cache 90 GiB pinned, + draft/mmproj/overhead; KV auto-sized from the remainder — re-confirm from the startup log on the first measured run)
    require_files \
      "$MODELS/deepseek-v41-flash-1214/UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00001-of-00006.gguf" \
      "$MODELS/deepseek-v41-flash-1214/DeepSeek-V4.1-Flash-1214-DSpark-draft-Q2K-Q4K.gguf" \
      "$MODELS/deepseek-v41-flash-1214/mmproj-BF16.gguf"
    ;;
  nemochonk-nano)
    [[ $# -le 1 ]] || die "$model takes no extra arguments (got: ${*:2})"
    profile="nemochonk-nano"
    container="gufo-nemochonk-nano"
    opencode_model="gufo/NemoChonk-Nano-95B-A7B"
    need_gib=80   # required free memory; 115 GiB with --enable-image, 121 GiB with --ui too
    require_files \
      "$MODELS/nemochonk-nano-95b-a7b/UD-Q4_K_XL/NemoChonk-Nano-95B-A7B-Preview-UD-Q4_K_XL-00001-of-00002.gguf" \
      "$MODELS/nemochonk-nano-95b-a7b/mtp-NemoChonk-Nano-95B-A7B-Preview-Q8_0.gguf" \
      "$MODELS/nemochonk-nano-95b-a7b/mmproj-BF16.gguf"
    ;;
  *)
    die "unknown model '$model' (expected: qwen38-27b, qwen38-fn, qwen4, deepseek-v41, nemochonk-nano, stop, ui-stop, logs, status)"
    ;;
esac

if (( with_image )); then
  require_files "$MODELS/qwen-image-2.1-turbo/model_index.json"
fi

stop_gufo
check_port_free "$PORT"
if (( with_image )); then
  check_port_free "$IMAGE_PORT"
  # Include the required image memory in the combined startup floor.
  need_gib=$((need_gib + IMAGE_NEED_GIB))
fi
if (( with_ui )); then
  prepare_ui
  # UI + bge-m3 embedding model add a few GiB of RSS (unmeasured)
  need_gib=$((need_gib + UI_NEED_GIB))
fi
check_memory "$need_gib"

up_profiles=(--profile "$profile")
if (( with_image )); then up_profiles+=(--profile "$IMAGE_PROFILE"); fi
if (( with_ui )); then up_profiles+=(--profile webui); fi

echo "Starting $container on :$PORT (model load can take a few minutes)..."
if (( with_image )); then
  echo "Starting $IMAGE_CONTAINER on :$IMAGE_PORT..."
fi
compose "${up_profiles[@]}" up -d

wait_ready() {
  local target_container=${1:-$container} target_port=${2:-$PORT} i state
  for i in $(seq 1 180); do   # up to 15 min — model load can take a few minutes
    if curl -fsS -o /dev/null --max-time 2 "http://localhost:$target_port/health" 2>/dev/null; then
      echo "  ✓ $target_container ready on :$target_port"
      return 0
    fi
    state=$(docker inspect -f '{{.State.Status}}' "$target_container" 2>/dev/null || true)
    if [[ "$state" == "exited" || "$state" == "dead" ]]; then
      echo "  ✗ $target_container $state — check: $0 logs" >&2
      return 1
    fi
    sleep 5
  done
  echo "  ! $target_container not answering /health on :$target_port after 15 min — check: $0 logs" >&2
  return 1
}

wait_ui() {
  local i
  for i in $(seq 1 60); do   # up to 600 s — first start downloads bge-m3 (~2.2 GB) via hf-mirror
    if curl -fsS -o /dev/null --max-time 2 "http://localhost:$UI_PORT/health" 2>/dev/null; then
      echo "  ✓ $UI_CONTAINER ready on :$UI_PORT"
      return 0
    fi
    sleep 10
  done
  echo "  ! $UI_CONTAINER not answering /health after 600 s — check: $0 logs" >&2
  return 1
}

rc=0
wait_ready || rc=1
if (( with_image )) && [[ $rc -eq 0 ]]; then
  wait_ready "$IMAGE_CONTAINER" "$IMAGE_PORT" || rc=1
fi
if (( with_ui )) && [[ $rc -eq 0 ]]; then
  wait_ui || rc=1
fi

echo
compose "${PROFILES[@]}" ps

if [[ $rc -eq 0 ]]; then
  host=$(hostname -I 2>/dev/null | awk '{print $1}' || echo localhost)
  echo
  echo "Model up:"
  echo "  http://$host:$PORT"
  echo "  opencode model: $opencode_model (client URL uses DNAT :58080 -> :$PORT)"
  if (( with_image )); then
    echo "  Qwen Image: http://$host:$IMAGE_PORT"
  fi
  if (( with_ui )); then
    echo "Open WebUI: http://$host:$UI_PORT (talks to the model currently on :$PORT;"
    echo "  refresh the page after switching models; stop it with: $0 ui-stop)"
  fi
fi

exit $rc