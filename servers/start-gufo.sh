#!/usr/bin/env bash
# Start ONE gufo-served model on :8080 (the host has 128 GB RAM, so models
# run one at a time). opencode clients keep using :58080, which is DNAT'd
# to :8080 on this host.
#
# Starting a model first stops any container named gufo-* (including older
# manual docker-run containers such as gufo-qwen38-27b).
# Containers that are NOT named gufo-* are never touched; if one of them
# holds :8080 the script exits with an error instead.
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
# Usage:
#   ./start-gufo.sh              start Qwen4-35B-A3B Q8_0 (default)
#   ./start-gufo.sh qwen4 q4     start Qwen4-35B-A3B Q4_K_XL
#   ./start-gufo.sh qwen4 q8     start Qwen4-35B-A3B Q8_0
#   ./start-gufo.sh qwen38-27b   start Qwen3.8-27B (UD-Q4_K_XL + dflash2)
#   ./start-gufo.sh qwen38-fn    start Qwen3.8-Flash-Next
#   ./start-gufo.sh deepseek-v41  start DeepSeek v4.1 Flash 1017 (UD-IQ2_XXS + dspark)
#   ./start-gufo.sh stop         stop the running gufo container
#   ./start-gufo.sh logs         follow logs
#   ./start-gufo.sh status       show container status
set -euo pipefail

cd "$(dirname "$0")"

COMPOSE_FILE="docker-compose-gufo.yml"
# Every compose profile, so logs/status/ps see all services.
PROFILES=(--profile qwen38-27b --profile qwen38-fn --profile qwen4 --profile deepseek-v41)
PORT=8080   # host port gufo publishes; opencode clients hit :58080 (DNAT -> :8080)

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

# Refuse to start if a non-gufo container still holds the port.
check_port_free() {
  local owner
  owner=$(docker ps --filter "publish=$PORT" --format '{{.Names}}')
  [[ -z "$owner" ]] && return 0
  die "port $PORT is still held by '$owner' (not a gufo-* container — stop it manually)"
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

model="${1:-qwen4}"

# stop only removes containers by name — no compose (and no GIDs) needed
if [[ "$model" == "stop" ]]; then
  stop_gufo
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
    opencode_model="gufo/DeepSeek-V4.1-Flash-1017"
    need_gib=100  # required free memory floor (expert cache 70 GiB + cache-ram 12 GiB = 82 GiB pinned, + draft/mmproj/overhead)
    require_files \
      "$MODELS/deepseek-v41-flash-1017/UD-IQ2_XXS/DeepSeek-V4.1-Flash-1017-UD-IQ2_XXS-00001-of-00006.gguf" \
      "$MODELS/deepseek-v41-flash-1017/DeepSeek-V4.1-Flash-1017-DSpark-draft-Q2K-Q4K.gguf" \
      "$MODELS/deepseek-v41-flash-1017/mmproj-BF16.gguf"
    ;;
  *)
    die "unknown model '$model' (expected: qwen38-27b, qwen38-fn, qwen4, deepseek-v41, stop, logs, status)"
    ;;
esac

stop_gufo
check_port_free
check_memory "$need_gib"

echo "Starting $container on :$PORT (model load can take a few minutes)..."
compose --profile "$profile" up -d

wait_ready() {
  local i state
  for i in $(seq 1 180); do   # up to 15 min — Qwen4 with 1M context loads slowly
    if curl -fsS -o /dev/null --max-time 2 "http://localhost:$PORT/health" 2>/dev/null; then
      echo "  ✓ $container ready on :$PORT"
      return 0
    fi
    state=$(docker inspect -f '{{.State.Status}}' "$container" 2>/dev/null || true)
    if [[ "$state" == "exited" || "$state" == "dead" ]]; then
      echo "  ✗ $container $state — check: $0 logs" >&2
      return 1
    fi
    sleep 5
  done
  echo "  ! $container not answering /health after 15 min — check: $0 logs" >&2
  return 1
}

rc=0
wait_ready || rc=1

echo
compose "${PROFILES[@]}" ps

if [[ $rc -eq 0 ]]; then
  echo
  echo "Model up:"
  echo "  http://$(hostname -I 2>/dev/null | awk '{print $1}' || echo localhost):$PORT"
  echo "  opencode model: $opencode_model (client URL uses DNAT :58080 -> :$PORT)"
fi

exit $rc