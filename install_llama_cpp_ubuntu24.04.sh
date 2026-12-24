#!/usr/bin/env bash
set -Eeuo pipefail
# Never exit silently: say which line / command failed.
trap 'rc=$?; echo "ERROR: ${BASH_SOURCE[0]##*/} line $LINENO: \"$BASH_COMMAND\" failed (exit $rc)." >&2' ERR

echo "
 _____             _         _    _          _
|     |___ ___ ___| |_ ___ _| |  | |_ _ _   |_|
|   --|  _| -_| .'|  _| -_| . |  | . | | |   _
|_____|_| |___|__,|_| |___|___|  |___|_  |  |_|
                                     |___|

 _____ _       _     _           _              _____    __    _____
|     | |_ ___|_|___| |_ ___ ___| |_ ___ ___   |     |__|  |  |   __|___ ___ _ _
|   --|   |  _| |_ -|  _| . | . |   | -_|  _|  | | | |  |  |  |  |  |  _| .'| | |
|_____|_|_|_| |_|___|_| |___|  _|_|_|___|_|    |_|_|_|_____|  |_____|_| |__,|_  |
                            |_|                                             |___|


Version:  0.0.17
Last Updated:  12/24/2026

What's new in 0.0.17:
    New command: llama-enable [--no-start] <name> - undoes llama-remove: turns
    autostart back on and starts the model (--no-start: autostart only). It also
    undoes a takeover by install_ai_ubuntu_llama_ccp.sh, which masks the
    llama@<name> unit (systemd: 'Unit ... is masked') and moves its config to
    /etc/llama.cpp/models/taken-over/: the config is moved back and the unit
    unmasked. With no name it lists the models that don't start at boot.
    llama-start / llama-autostart now say when a unit is masked and how to undo it.

What's new in 0.0.16:
    Added glimmer15-30b (unsloth/Muse-Glimmer-1.5-30B-GGUF, UD-Q4_K_XL, ~15 GiB,
    port 10027): Meta's 30B dense model, text + images, with Meta's recommended
    sampling (--temp 1.0 --top-p 0.95 --top-k 64) and the Q8_0 vision
    projector (~2 GiB, /opt/ai/models/mmproj/).
        - Reasoning effort defaults to xhigh. For faster answers, add
          --chat-template-kwargs '{"reasoning_effort":"medium"}' to
          /etc/llama.cpp/models/glimmer15-30b.conf (or set reasoning_effort per
          request; low / medium / high / xhigh).
        - Image input needs llama.cpp from 2026-12-18 or newer (PR #35153).
          On an older build, answer y to the llama.cpp upgrade (or use --upgrade-llama).

What's new in 0.0.15:
    Added Qwen4 / Unsloth MTP (Multi-Token Prediction) speedup patch (~15-20%
    faster generation):
        - Existing qwen4-35b-a3b installs are patched in-place via Unsloth's
          MTP/graft_mtp.py (~0.5 GB byte-range patch instead of re-downloading
          the ~23 GiB shard 1) if not already patched.
        - Enables --spec-type draft-mtp --spec-draft-n-max 2 in
          /etc/llama.cpp/models/qwen4-35b-a3b.conf when llama-server supports it
          (add '# no-mtp' to that .conf to opt out).
    Bug fixes & hardening:
        - Fixed pipefail crash on Intel Vulkan GPUs (missing amdgpu sysfs files)
          and guarded non-numeric nvidia-smi memory values.
        - Multi-shard models (qwen4-35b-a3b) now count all shards in size/RAM
          totals after download.
        - llama-stop now also stops legacy llama-*.service units so systemd
          doesn't respawn them.
        - ufw allow rules are inserted before any existing deny rule; nvtop is
          now optional; llama-guard / llama-status handle --flag=val and exited
          PIDs cleanly.

What's new in 0.0.14:
    Upgrades are no longer automatic. Each run checks GitHub / Hugging Face and,
    if something is newer, shows it and asks (default: No):
        llama.cpp: installed vs latest build (bNNNN + commit) and the list of
                   commits in between (the changelog), then 'Upgrade? [y/N]'
        models:    which downloaded models have newer files, then 'Download? [y/N]'
    Options:  --upgrade-all      llama.cpp + all models, no questions
              --upgrade-llama    --upgrade-models    --no-upgrade    --help
    New command: llama-remove [--purge] <name> - stop a model and turn off its
    autostart (also the other installer's llama-<name>.service units).

What's new in 0.0.13:
    The models menu is now three questions over one numbered list, instead of
    a question per model:
        1) Download which models?     (size, and whether it's already on disk)
        2) Run which models now?      (memory for models shown at the top)
        3) Start which models on boot?
    Answer with the numbers, comma or space separated (e.g. 1,3 5), or all /
    none; Enter takes the default shown. After downloading, ALL running models
    are stopped (also manual ones and the other installer's llama-<name>
    units) and only the step-2 models are started.
    New: RUN_MODELS= and BOOT_MODELS= answer steps 2 and 3 without asking.

What's new in 0.0.12:
    Added two small models:
        qwen3-1.7b          unsloth/Qwen3-1.7B-GGUF (Q8_0, ~1.7 GB, port 10032)
                            Thinking is OFF by default (--reasoning-budget 0);
                            remove that from /etc/llama.cpp/models/qwen3-1.7b.conf
                            and llama-start qwen3-1.7b to let it reason again.
        qwen3-rerank-0.6b   Qwen3-Reranker-0.6B for RAG (port 10039, /v1/rerank).
                            Qwen/Qwen3-Reranker-0.6B has no GGUF, so this uses
                            ggml-org/Qwen3-Reranker-0.6B-Q8_0-GGUF (same model, Q8_0).

What's new in 0.0.11:
    A model is never run twice. Every server now starts through llama-guard
    (the same one install_ai_ubuntu_llama_ccp.sh uses): if that model is
    already running anywhere - another installer's unit, a manual start, a
    different quant of it - the new copy refuses to start (once, no restart
    loop). The installer and llama-start also refuse when the port is taken.
        llama-guard dups                  list models running more than once
        sudo llama-guard stop-dups        keep one copy of each, stop the rest
    qwen4-35b-a3b moved to port 10038 (10026 is gemma4-26b-a4b in the other installer).

What's new in 0.0.10:
    Added qwen4-35b-a3b (unsloth/Qwen4-35B-A3B-GGUF, UD-Q4_K_XL, ~36 GB in 2 files,
    port 10038), next to qwen36-35b-a3b (port 10021). See 'Install + run' below.

Supported:  Ubuntu 24.04 LTS and Ubuntu 26.04 LTS

Install (-4 = IPv4, so a host with broken IPv6 doesn't hang):
    wget -4 https://raw.githubusercontent.com/c2theg/ai/refs/heads/main/install_llama_cpp_ubuntu24.04.sh && chmod +x install_llama_cpp_ubuntu24.04.sh

Usage:
    sudo ./install_llama_cpp_ubuntu24.04.sh

    Run it again at any time to update GPU drivers/tools and CUDA. A newer
    llama.cpp or newer model files are shown (with the changelog) and only
    installed if you answer y - or run with --upgrade-all to take everything.
    It shows all models in one numbered list and asks three questions:
        1) Download which models?        2) Run which models now?
        3) Start which models on boot?
    Answer with numbers, comma or space separated (e.g. 1,3 5), all or none.
    Downloaded models are checked for updates (asked, default No). Then every running
    model is stopped and only the ones from question 2 are started.

# Start / stop / status (model servers run as systemd units llama@<name>):
    llama-start  qwen3-embed-4b      # start one (or: llama-start all)
    llama-stop   qwen3-embed-4b      # stop one  (or: llama-stop  -> stops ALL)
    llama-status                     # state, port, health, RAM/GPU memory per server
    llama-logs   qwen3-embed-4b      # follow logs
    llama-autostart qwen3-embed-4b on|off   # start at boot or not
    llama-remove qwen3-embed-4b      # stop + no autostart (also old llama-<name>.service units)
    llama-remove --purge qwen3-embed-4b     # ...and delete its config (model file is kept)
    llama-enable qwen3-embed-4b      # undo llama-remove: autostart on + start (--no-start: autostart only)

# Install + run one model, e.g. qwen4-35b-a3b (Qwen4-35B-A3B, UD-Q4_K_XL, ~36 GB):
    sudo MODELS=qwen4-35b-a3b ./install_llama_cpp_ubuntu24.04.sh
        # downloads both files to /opt/ai/models/
        #   Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf  (~23 GiB)
        #   Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf  (~11 GiB)
        # then sets it up as llama@qwen4-35b-a3b, starts it and turns on autostart
        # (unless RUN_MODELS / BOOT_MODELS say otherwise). Models that were running
        # before are started again too; all others are stopped.
        # Several at once: MODELS=qwen3-embed-4b,qwen4-35b-a3b
        # Or run without MODELS and enter its number in question 1.
        # Needs ~39 GB of RAM + GPU memory (model + 3 GB for context).
    llama-start  qwen4-35b-a3b       # start it (if stopped)
    llama-status                     # wait until it shows healthy
    curl http://localhost:10038/v1/chat/completions -H 'Content-Type: application/json' \\
        -d '{\"model\": \"qwen4-35b-a3b\", \"messages\": [{\"role\": \"user\", \"content\": \"Hello\"}]}'
        # OpenAI-compatible API; web chat UI at http://<this-host>:10038/
    llama-autostart qwen4-35b-a3b off  # don't start it at boot

# Model configs (one per server, edit then: llama-start <name> again):
    /etc/llama.cpp/models/<name>.conf
    /etc/llama.cpp/global.conf       # host / extra args applied to every server

# Environment (all optional):
    BACKEND=cpu|cuda|vulkan    Override GPU auto-detection
    MODELS=all|none|name,name  Question 1 - which models to download, without
                               asking (names or list numbers).
    RUN_MODELS=all|none|name,name   Question 2 - which models to run now. Default:
                               the ones running now + new downloads.
    BOOT_MODELS=all|none|name,name  Question 3 - which start on boot. Default: the
                               ones on now + new downloads.
                               Without a terminal the defaults are used.
    <NAME>_FILE=file.gguf      Force a quant, e.g. QWEN38_27B_FILE=Qwen3.8-27B-UD-Q4_K_S.gguf
    HF_TOKEN=hf_...            Hugging Face token (only for rate limits / gated repos)
    FORCE_REBUILD=1            Rebuild llama.cpp even if it is up to date
    CUDA_REPO=ubuntu2404       Use another NVIDIA CUDA repo than this release's
                               (e.g. when NVIDIA has no repo for it yet)
    LUNARG_SDK=auto|1|0        Vulkan: use the LunarG SDK's glslc + headers when the
                               system ones are too old for all llama.cpp features
    MESA_PPA=1                 Vulkan/AMD on 24.04: upgrade an old Mesa (< 25) from
                               ppa:kisak/kisak-mesa without asking
    IPV4_ONLY=auto|1|0         Use IPv4 only for apt / git / curl / wget. auto (default)
                               turns it on when IPv6 is configured but doesn't work

    UPGRADE_LLAMA=ask|1|0      ask (default) / upgrade llama.cpp without asking / never
    UPGRADE_MODELS=ask|1|0     same for newer model files (--upgrade-all sets both to 1)

    llama.cpp tracks the upstream master commit; an upgrade is offered when
    GitHub has a newer one. It is rebuilt when the commit or the
    compiler / CUDA / glslc / Vulkan header versions changed.

"
# ============================================================
# llama.cpp installer - generic Ubuntu 24.04 / 26.04
#
# Detects the hardware and builds llama.cpp for it:
#   NVIDIA GPU         -> CUDA     (driver, CUDA toolkit, nvtop, nvidia-smi)
#   AMD / Intel GPU    -> Vulkan   (Mesa RADV/ANV, nvtop, radeontop / intel_gpu_top)
#   No usable GPU      -> CPU only
#   AMD XDNA / Intel NPU are detected and reported, but llama.cpp can't use them.
#
# Then offers to download + install + autostart:
#   qwen3-embed-4b     Qwen/Qwen3-Embedding-4B-GGUF          (embeddings, port 10030)
#   qwen3-rerank-0.6b  ggml-org/Qwen3-Reranker-0.6B-Q8_0-GGUF (reranker,  port 10039)
#   qwen3-1.7b         unsloth/Qwen3-1.7B-GGUF               (chat, thinking off, port 10032)
#   qwen36-35b-a3b     unsloth/Qwen3.6-35B-A3B-GGUF          (chat MoE,   port 10021)
#   qwen4-35b-a3b      unsloth/Qwen4-35B-A3B-GGUF            (chat MoE,   port 10038)
#   nemotron-bolt-e4b  nvidia/NVIDIA-Nemotron-3.5-Bolt-E4B-4GB (chat,     port 10022)
#   qwen38-27b         unsloth/Qwen3.8-27B-GGUF              (chat,       port 10020)
#   gemma4-26b-a4b     unsloth/gemma-4-26B-A4B-it-qat-GGUF   (chat MoE,   port 10023)
#   inkling2-mini      unsloth/Inkling-2-Mini-GGUF           (chat MoE + images, port 10024)
#   gemma4-e4b         unsloth/gemma-4-E4B-it-qat-GGUF       (chat + images,     port 10025)
#   glimmer15-30b      unsloth/Muse-Glimmer-1.5-30B-GGUF     (chat + images,     port 10027)
#
# Paths:
#   Source:   /opt/llama.cpp
#   Binaries: /usr/local/bin/llama-*
#   Models:   /opt/ai/models/*.gguf
#             /opt/ai/models/mmproj/<name>-*.gguf  (vision projectors)
#   Configs:  /etc/llama.cpp/
#   Runs as:  system user "llama"
# ============================================================

LLAMA_DIR="/opt/llama.cpp"
LLAMA_REPO="https://github.com/ggml-org/llama.cpp.git"
MODEL_DIR="/opt/ai/models"
CONF_ROOT="/etc/llama.cpp"
CONF_DIR="$CONF_ROOT/models"
SERVICE_USER="llama"
SERVICE_HOME="/var/lib/llama"
FORCE_REBUILD="${FORCE_REBUILD:-0}"
# ask = show what's new and ask (default No); 1 = upgrade without asking; 0 = never
UPGRADE_LLAMA="${UPGRADE_LLAMA:-ask}"
UPGRADE_MODELS="${UPGRADE_MODELS:-ask}"

usage() {
    cat <<'USAGE'
Usage: sudo ./install_llama_cpp_ubuntu24.04.sh [options]
  (no options)       install / repair; if a newer llama.cpp or newer model files
                     exist, show what changed and ask before upgrading (default: No)
  --upgrade-all      upgrade llama.cpp and every downloaded model without asking
  --upgrade-llama    upgrade llama.cpp without asking
  --upgrade-models   update every downloaded model without asking
  --no-upgrade       don't upgrade anything and don't ask
  -h, --help         this help
Env equivalents: UPGRADE_LLAMA=ask|1|0  UPGRADE_MODELS=ask|1|0
USAGE
}
for opt in "$@"; do
    case "$opt" in
        --upgrade-all)    UPGRADE_LLAMA=1; UPGRADE_MODELS=1 ;;
        --upgrade-llama)  UPGRADE_LLAMA=1 ;;
        --upgrade-models) UPGRADE_MODELS=1 ;;
        --no-upgrade)     UPGRADE_LLAMA=0; UPGRADE_MODELS=0 ;;
        -h|--help)        usage; exit 0 ;;
        *) echo "Unknown option: $opt"; echo; usage; exit 2 ;;
    esac
done

export DEBIAN_FRONTEND=noninteractive

# ------------------------------------------------------------
# Helpers
# ------------------------------------------------------------

# ask_yn "question" Y|N  -> returns 0 for yes. Reads from the terminal even
# when the script itself is piped in; falls back to the default without one.
ask_yn() {
    local prompt="$1" default="$2" answer hint="[y/N]"
    [[ "$default" == "Y" ]] && hint="[Y/n]"
    if { : </dev/tty; } 2>/dev/null; then
        read -rp "$prompt $hint " answer </dev/tty || answer=""
    else
        answer=""
    fi
    answer="${answer:-$default}"
    [[ "$answer" =~ ^[Yy] ]]
}

# apt_optional pkg...  -- install packages that may not exist on every release
apt_optional() {
    local p
    for p in "$@"; do
        if apt-cache show "$p" >/dev/null 2>&1; then
            apt-get install -y "$p" || echo "WARNING: could not install $p"
        else
            echo "NOTE: package $p not available, skipping."
        fi
    done
}

# upgrade_installed regex  -- upgrade every installed package whose name matches
upgrade_installed() {
    local pkgs
    pkgs=$(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 2>/dev/null |
        awk -v re="$1" '$1 == "ii" && $2 ~ re { print $2 }')
    # shellcheck disable=SC2086
    [[ -n "$pkgs" ]] && apt-get install -y --only-upgrade $pkgs
    return 0
}

hf_curl() {
    if [[ -n "${HF_TOKEN:-}" ]]; then
        curl -H "Authorization: Bearer $HF_TOKEN" "$@"
    else
        curl "$@"
    fi
}

# wait_healthy <port> <seconds> [unit]  -- wait for llama-server to finish loading
# (gives up early when the unit has failed, e.g. llama-guard refused a duplicate)
wait_healthy() {
    local port="$1" timeout="$2" unit="${3:-}" i
    for ((i = 0; i < timeout; i += 3)); do
        curl -fs -m 2 "http://127.0.0.1:$port/health" >/dev/null 2>&1 && return 0
        [[ -n "$unit" ]] && systemctl is-failed --quiet "$unit" && return 1
        sleep 3
    done
    return 1
}

echo
echo "=============================================="
echo " llama.cpp installer - Ubuntu 24.04 / 26.04"
echo " CPU / NVIDIA CUDA / AMD + Intel Vulkan"
echo "=============================================="
echo

# ------------------------------------------------------------
# Must run as root
# ------------------------------------------------------------

if [[ "$EUID" -ne 0 ]]; then
    echo "ERROR: Run this script with sudo:"
    echo
    echo "  sudo $0"
    echo
    exit 1
fi

# ------------------------------------------------------------
# System information
# ------------------------------------------------------------

echo "[1/10] System information"
echo "------------------------------------------------------------"

# shellcheck disable=SC1091
. /etc/os-release
echo "OS:      $PRETTY_NAME"
echo "Kernel:  $(uname -r)"
echo "Arch:    $(uname -m)"
echo "CPU:     $(lscpu | sed -n 's/^Model name:[[:space:]]*//p' | head -1) ($(nproc) threads)"

SUPPORTED_RELEASES="24.04 26.04"
if [[ "${ID:-}" != "ubuntu" || " $SUPPORTED_RELEASES " != *" ${VERSION_ID:-} "* ]]; then
    echo
    echo "WARNING: This script supports Ubuntu $SUPPORTED_RELEASES (found ${PRETTY_NAME:-unknown})."
    ask_yn "Continue anyway?" N || exit 1
fi

# ------------------------------------------------------------
# IPv4-only mode
#
# A host with an IPv6 address but no working IPv6 route makes apt, git,
# curl and wget hang trying the IPv6 addresses of GitHub / Hugging Face /
# the Ubuntu mirrors. IPV4_ONLY=auto (default) tests IPv6 and, if it
# doesn't work, makes this run use IPv4:
#   - apt:        /etc/apt/apt.conf.d/99llama-force-ipv4 (Acquire::ForceIPv4)
#   - git etc.:   a "prefer IPv4" precedence line in /etc/gai.conf
#   - curl/wget:  called with -4
# The apt + gai.conf changes are marked, and removed again on a later run
# once IPv6 works (or with IPV4_ONLY=0).
# ------------------------------------------------------------

IPV4_ONLY="${IPV4_ONLY:-auto}"
APT_IPV4_CONF="/etc/apt/apt.conf.d/99llama-force-ipv4"
GAI_MARK="# llama.cpp installer: prefer IPv4 (IPV4_ONLY)"

# ipv6_works  -- an IPv6 default route exists and an HTTPS connection over it succeeds
ipv6_works() {
    ip -6 route show default 2>/dev/null | grep -q . || return 1
    if command -v curl >/dev/null 2>&1; then
        curl -6 -sS -m 6 -o /dev/null https://raw.githubusercontent.com/ 2>/dev/null
    elif command -v wget >/dev/null 2>&1; then
        # any HTTP response (even an error status) means the connection worked
        local wrc=0
        wget -6 -q -T 6 -t 1 -O /dev/null https://raw.githubusercontent.com/ 2>/dev/null || wrc=$?
        (( wrc != 4 ))
    else
        return 0
    fi
}

USE_IPV4=0
case "$IPV4_ONLY" in
    1) USE_IPV4=1 ;;
    0) USE_IPV4=0 ;;
    *) if ip -6 route show default 2>/dev/null | grep -q . && ! ipv6_works; then
           USE_IPV4=1
       fi ;;
esac

echo
if (( USE_IPV4 )); then
    echo "Network: IPv4 only (IPV4_ONLY=$IPV4_ONLY) - apt, git, curl and wget will use IPv4."
    echo 'Acquire::ForceIPv4 "true";  // added by the llama.cpp installer (IPV4_ONLY)' >"$APT_IPV4_CONF"
    if ! grep -qF "$GAI_MARK" /etc/gai.conf 2>/dev/null; then
        printf '%s\nprecedence ::ffff:0:0/96  100\n' "$GAI_MARK" >>/etc/gai.conf
    fi
    curl() { command curl -4 "$@"; }
    wget() { command wget -4 "$@"; }
else
    echo "Network: IPv4 + IPv6."
    # Undo an IPv4-only setup from an earlier run.
    rm -f "$APT_IPV4_CONF"
    if grep -qF "$GAI_MARK" /etc/gai.conf 2>/dev/null; then
        # drop the marker line and the precedence line after it; cat > keeps perms
        gai_new="$(awk -v m="$GAI_MARK" '$0 == m { skip = 1; next } skip { skip = 0; next } { print }' /etc/gai.conf)"
        printf '%s\n' "$gai_new" >/etc/gai.conf
        echo "Removed the IPv4 preference from /etc/gai.conf (IPv6 works again)."
    fi
fi

# Release-specific names, e.g. 26.04 -> ubuntu2604 / linux-generic-hwe-26.04
UBUNTU_VER="${VERSION_ID:-24.04}"
CUDA_REPO="${CUDA_REPO:-ubuntu${UBUNTU_VER//./}}"
HWE_PKG="linux-generic-hwe-${UBUNTU_VER}"

ARCH="$(uname -m)"
case "$ARCH" in
    x86_64)  CUDA_REPO_ARCH="x86_64" ;;
    aarch64) CUDA_REPO_ARCH="sbsa" ;;
    *)       CUDA_REPO_ARCH="" ;;
esac

# ------------------------------------------------------------
# Base packages (installing again upgrades them to the latest)
# ------------------------------------------------------------

echo
echo "[2/10] Installing / updating base packages"
echo "------------------------------------------------------------"

apt-get update
apt-get install -y software-properties-common
add-apt-repository -y universe >/dev/null
apt-get update

apt-get install -y \
    git \
    build-essential \
    cmake \
    ninja-build \
    ccache \
    pkg-config \
    curl \
    wget \
    jq \
    pciutils \
    libssl-dev \
    libcurl4-openssl-dev \
    ca-certificates \
    gnupg

# Nice-to-have monitoring tools (names can differ between releases)
apt_optional htop btop lm-sensors

# ------------------------------------------------------------
# Detect accelerators
# ------------------------------------------------------------

echo
echo "[3/10] Detecting GPUs / NPUs"
echo "------------------------------------------------------------"

# Display controllers: VGA [0300], 3D [0302], Display [0380]
GPU_LINES=$(lspci -nn | grep -E '\[03(00|02|80)\]' || true)
HAS_NVIDIA=0; HAS_AMD_GPU=0; HAS_INTEL_GPU=0
grep -q '\[10de:' <<<"$GPU_LINES" && HAS_NVIDIA=1
grep -q '\[1002:' <<<"$GPU_LINES" && HAS_AMD_GPU=1
grep -q '\[8086:' <<<"$GPU_LINES" && HAS_INTEL_GPU=1

# NPUs: AMD XDNA (Ryzen AI) and Intel NPU (Core Ultra)
NPU_LINES=$(lspci -nn | grep -Ei '\[1022:(1502|17f0)\]|\[8086:(7d1d|643e|ad1d|b03e|fd3e)\]' || true)

echo "${GPU_LINES:-No GPUs found.}"
[[ -n "$NPU_LINES" ]] && echo "$NPU_LINES"
echo

# NVIDIA wins when present: building Vulkan as well would make llama.cpp
# split models across the dGPU and a (much slower) iGPU.
if [[ -n "${BACKEND:-}" ]]; then
    echo "BACKEND=$BACKEND set in the environment."
elif [[ "$HAS_NVIDIA" == "1" ]]; then
    BACKEND="cuda"
elif [[ "$HAS_AMD_GPU" == "1" || "$HAS_INTEL_GPU" == "1" ]]; then
    BACKEND="vulkan"
else
    BACKEND="cpu"
fi

case "$BACKEND" in
    cuda|vulkan|cpu) ;;
    *) echo "ERROR: BACKEND must be cpu, cuda or vulkan (got '$BACKEND')."; exit 1 ;;
esac

echo "Backend: $BACKEND"
if [[ "$BACKEND" == "vulkan" && "$HAS_INTEL_GPU" == "1" && "$HAS_AMD_GPU" == "0" ]]; then
    echo "NOTE: Only an Intel GPU was found. Small integrated GPUs can be slower"
    echo "      than the CPU; re-run with BACKEND=cpu if that's the case here."
fi
if [[ -n "$NPU_LINES" ]]; then
    echo "NOTE: An NPU was detected. llama.cpp does not use NPUs; models run on"
    echo "      the $BACKEND backend."
fi

# ------------------------------------------------------------
# Platform packages
# ------------------------------------------------------------

echo
echo "[4/10] Installing / updating $BACKEND platform packages"
echo "------------------------------------------------------------"

if [[ "$BACKEND" == "cuda" ]]; then

    # Driver: install the recommended one the first time, then keep the
    # installed branch up to date on later runs.
    if ! command -v nvidia-smi >/dev/null 2>&1 || ! nvidia-smi >/dev/null 2>&1; then
        echo "No working NVIDIA driver found. Installing the recommended driver..."
        apt-get install -y ubuntu-drivers-common
        ubuntu-drivers devices || true
        ubuntu-drivers install
        echo
        echo "=============================================="
        echo " NVIDIA driver installed. Reboot, then run this"
        echo " script again to finish:"
        echo
        echo "   sudo reboot"
        echo "   sudo $0"
        echo "=============================================="
        exit 0
    fi
    upgrade_installed '^(nvidia-|libnvidia-)'

    # CUDA toolkit from NVIDIA's repo (toolkit only, never the "cuda"
    # meta-package, which would also replace the driver).
    if [[ -z "$CUDA_REPO_ARCH" ]]; then
        echo "ERROR: No CUDA repository for architecture $ARCH."
        exit 1
    fi
    # Use NVIDIA's repo for this release (ubuntu2404 / ubuntu2604). The keyring
    # package creates /etc/apt/sources.list.d/cuda-<repo>-<arch>.list, so a
    # missing list file means it's a first install or the OS was upgraded
    # (e.g. 24.04 -> 26.04) and the repo has to be switched over.
    CUDA_REPO_URL="https://developer.download.nvidia.com/compute/cuda/repos/${CUDA_REPO}/${CUDA_REPO_ARCH}"
    CUDA_LIST="/etc/apt/sources.list.d/cuda-${CUDA_REPO}-${CUDA_REPO_ARCH}.list"
    CUDA_FROM_NVIDIA=1
    if [[ ! -f "$CUDA_LIST" ]]; then
        CUDA_KEYRING="$(mktemp --suffix=.deb)"
        if wget -q "$CUDA_REPO_URL/cuda-keyring_1.1-1_all.deb" -O "$CUDA_KEYRING"; then
            # Drop repo lists left over from another Ubuntu release.
            for f in /etc/apt/sources.list.d/cuda-ubuntu*.list; do
                [[ -e "$f" && "$f" != "$CUDA_LIST" ]] && rm -f "$f" && echo "Removed old CUDA repo: $f"
            done
            dpkg -i "$CUDA_KEYRING"
            apt-get update
        else
            CUDA_FROM_NVIDIA=0
        fi
        rm -f "$CUDA_KEYRING"
    fi

    if [[ "$CUDA_FROM_NVIDIA" == "1" ]]; then
        apt-get install -y cuda-toolkit
        apt_optional nvtop
        upgrade_installed '^(cuda-|libcublas|libcudnn|libnccl)'
        CUDA_HOME="/usr/local/cuda"
    else
        # No NVIDIA repo for this release yet: fall back to Ubuntu's own
        # packaged toolkit (may be older, so newest GPUs may be unsupported).
        echo "WARNING: NVIDIA has no CUDA repo at $CUDA_REPO_URL."
        echo "         Using Ubuntu's nvidia-cuda-toolkit instead. To use NVIDIA's"
        echo "         previous-LTS repo, re-run with: sudo CUDA_REPO=ubuntu2404 $0"
        apt-get install -y nvidia-cuda-toolkit
        apt_optional nvtop
        CUDA_HOME="/usr"
        [[ -x /usr/lib/nvidia-cuda-toolkit/bin/nvcc ]] && CUDA_HOME="/usr/lib/nvidia-cuda-toolkit"
    fi
    if [[ ! -x "$CUDA_HOME/bin/nvcc" ]]; then
        echo "ERROR: nvcc not found in $CUDA_HOME/bin after installing the CUDA toolkit."
        exit 1
    fi

    # Newer releases ship a newer GCC than nvcc may accept as host compiler
    # (26.04 has GCC 15). Test it, and fall back to an older g++ if needed.
    CUDA_HOST_CXX=""
    cuda_host_ok() {
        local d rc=0
        d="$(mktemp -d)"
        printf '__global__ void k() {}\nint main() { k<<<1, 1>>>(); return 0; }\n' >"$d/t.cu"
        "$CUDA_HOME/bin/nvcc" ${1:+-ccbin "$1"} -c "$d/t.cu" -o "$d/t.o" >/dev/null 2>&1 || rc=1
        rm -rf "$d"
        return $rc
    }
    if ! cuda_host_ok ""; then
        echo "nvcc does not accept the default g++ ($(g++ -dumpversion)); trying an older one..."
        for v in 14 13 12; do
            apt_optional "g++-$v" >/dev/null
            if command -v "g++-$v" >/dev/null 2>&1 && cuda_host_ok "g++-$v"; then
                CUDA_HOST_CXX="$(command -v "g++-$v")"
                echo "Using $CUDA_HOST_CXX as the CUDA host compiler."
                break
            fi
        done
        if [[ -z "$CUDA_HOST_CXX" ]]; then
            echo "ERROR: nvcc can't compile with any installed g++. Install a CUDA"
            echo "       toolkit that supports g++ $(g++ -dumpversion), or a supported g++."
            exit 1
        fi
    fi

    cat >/etc/profile.d/cuda.sh <<EOF
export CUDA_HOME="$CUDA_HOME"
export PATH="\${CUDA_HOME}/bin:\${PATH}"
EOF
    chmod 644 /etc/profile.d/cuda.sh
    export PATH="$CUDA_HOME/bin:$PATH"
    ldconfig

    # Keep the driver loaded between requests (faster model starts).
    systemctl enable --now nvidia-persistenced >/dev/null 2>&1 || true

    echo
    nvidia-smi
    nvcc --version | tail -2

elif [[ "$BACKEND" == "vulkan" ]]; then

    apt-get install -y \
        libvulkan-dev \
        vulkan-tools \
        mesa-vulkan-drivers \
        glslc \
        spirv-headers
    apt_optional nvtop
    [[ "$HAS_AMD_GPU" == "1" ]] && apt_optional radeontop rocm-smi
    [[ "$HAS_INTEL_GPU" == "1" ]] && apt_optional intel-gpu-tools
    upgrade_installed '^(mesa-|libvulkan|libdrm|linux-firmware)'

    # Newer AMD/Intel GPUs (e.g. Strix Halo, Arc B-series) need kernel 6.11+.
    # 24.04 shipped 6.8, so offer its HWE kernel; 26.04's stock kernel is
    # already new enough. Keep an installed HWE kernel up to date either way.
    KERNEL_MAJOR_MINOR=$(uname -r | awk -F. '{ printf "%d%02d", $1, $2 }')
    if dpkg -s "$HWE_PKG" >/dev/null 2>&1; then
        apt-get install -y "$HWE_PKG"
    elif (( KERNEL_MAJOR_MINOR < 611 )) && apt-cache show "$HWE_PKG" >/dev/null 2>&1; then
        echo
        echo "Running kernel $(uname -r). Recent AMD/Intel GPUs work best with the"
        echo "$UBUNTU_VER HWE kernel (needs a reboot)."
        if ask_yn "Install $HWE_PKG?" Y; then
            apt-get install -y "$HWE_PKG"
        fi
    elif (( KERNEL_MAJOR_MINOR < 611 )); then
        echo "NOTE: kernel $(uname -r) is older than 6.11; recent AMD/Intel GPUs may not work well."
    fi

    echo
    echo "Vulkan devices:"
    VK_SUMMARY="$(vulkaninfo --summary 2>/dev/null || true)"
    if [[ -n "$VK_SUMMARY" ]]; then
        sed -n '/^Devices:/,$p' <<<"$VK_SUMMARY"
    else
        echo "WARNING: vulkaninfo returned an error. The GPU driver may need attention"
        echo "         (a reboot after a kernel/firmware update often fixes this)."
    fi

    # One line per Vulkan device: "<index> <type> <vendorID> <driverVersion>"
    VK_DEVS="$(awk '
        /^GPU[0-9]+:/            { if (idx != "") print idx, type, vendor, drv; idx = substr($1, 4, length($1) - 4); type = vendor = drv = "-" }
        /deviceType[ \t]*=/      { type = $NF }
        /vendorID[ \t]*=/        { vendor = $NF }
        /driverVersion[ \t]*=/   { drv = $NF }
        END                      { if (idx != "") print idx, type, vendor, drv }
    ' <<<"$VK_SUMMARY")"

    # llama.cpp uses ALL discrete + integrated GPUs by default, so a desktop
    # Radeon card would share the model with the (much slower) iGPU in the
    # CPU. When both kinds exist, use only the discrete GPU(s).
    # Override in /etc/llama.cpp/global.conf with GGML_VK_VISIBLE_DEVICES=...
    VK_DISCRETE="$(awk '$2 ~ /DISCRETE/   { printf "%s%s", s, $1; s = "," }' <<<"$VK_DEVS")"
    VK_INTEGRATED="$(awk '$2 ~ /INTEGRATED/ { printf "%s%s", s, $1; s = "," }' <<<"$VK_DEVS")"
    VK_VISIBLE=""
    if [[ -n "$VK_DISCRETE" && -n "$VK_INTEGRATED" ]]; then
        VK_VISIBLE="$VK_DISCRETE"
        echo
        echo "Discrete + integrated GPUs found: llama.cpp will use only discrete Vulkan device(s) $VK_VISIBLE."
    fi

    if [[ "$HAS_AMD_GPU" == "1" ]]; then
        # Mesa RADV version (RADV is the AMD Vulkan driver llama.cpp uses).
        # RDNA3/4 matrix cores and Strix Halo need a recent Mesa (25.0+).
        RADV_VER="$(awk '$3 == "0x1002" { print $4; exit }' <<<"$VK_DEVS")"
        echo
        echo "Mesa RADV driver: ${RADV_VER:-not found}"
        if [[ "$RADV_VER" =~ ^([0-9]+)\. ]] && (( BASH_REMATCH[1] < 25 )); then
            echo "Mesa $RADV_VER is old for llama.cpp on AMD (slower, newer GPUs may be missing features)."
            if [[ "$UBUNTU_VER" == "24.04" ]]; then
                echo "The kisak-mesa PPA has current stable Mesa for 24.04 (third-party, but widely used)."
                if [[ "${MESA_PPA:-0}" == "1" ]] || ask_yn "Add ppa:kisak/kisak-mesa and upgrade Mesa?" N; then
                    add-apt-repository -y ppa:kisak/kisak-mesa
                    apt-get update
                    apt-get install -y mesa-vulkan-drivers libvulkan1
                    upgrade_installed '^(mesa-|libgl1-mesa|libegl-mesa|libglx-mesa|libdrm)'
                    echo "Mesa upgraded: $(vulkaninfo --summary 2>/dev/null | awk '/driverVersion/ { print $NF; exit }')"
                fi
            fi
        fi

        # AMD APUs (Strix Halo, Phoenix, ...): the GPU uses system RAM through
        # GTT, which the kernel caps at ~50% of RAM by default. Raise the cap so
        # big models fit (kernel parameter, takes effect after a reboot).
        if grep -q 'INTEGRATED' <<<"$(awk '$3 == "0x1002"' <<<"$VK_DEVS")" && [[ -z "$VK_DISCRETE" ]]; then
            APU_RAM_MIB=$(awk '/^MemTotal:/ { printf "%d", $2 / 1024 }' /proc/meminfo)
            if (( APU_RAM_MIB >= 65536 )); then
                GTT_TARGET_MIB=$(( APU_RAM_MIB - 8192 ))
            else
                GTT_TARGET_MIB=$(( APU_RAM_MIB * 3 / 4 ))
            fi
            GTT_NOW_MIB=$({ cat /sys/class/drm/card*/device/mem_info_gtt_total 2>/dev/null || true; } |
                awk '{ if ($1 > m) m = $1 } END { printf "%d", m / 1048576 }')
            echo "AMD APU: GPU can address ${GTT_NOW_MIB} MiB of system RAM (GTT)."
            GTT_CFG="/etc/default/grub.d/90-llama-amd-gtt.cfg"
            if (( GTT_NOW_MIB < GTT_TARGET_MIB * 9 / 10 )) && [[ ! -f "$GTT_CFG" ]]; then
                GTT_PAGES=$(( GTT_TARGET_MIB * 256 ))   # 4 KiB pages
                if [[ -d /etc/default/grub.d ]] && command -v update-grub >/dev/null 2>&1; then
                    echo "Raising it to ${GTT_TARGET_MIB} MiB lets much larger models run on the GPU."
                    if ask_yn "Set ttm.pages_limit=$GTT_PAGES on the kernel command line (needs a reboot)?" Y; then
                        cat >"$GTT_CFG" <<EOF
# Added by the llama.cpp installer: let the AMD iGPU use ~${GTT_TARGET_MIB} MiB of RAM (GTT).
GRUB_CMDLINE_LINUX_DEFAULT="\$GRUB_CMDLINE_LINUX_DEFAULT ttm.pages_limit=$GTT_PAGES ttm.page_pool_size=$GTT_PAGES"
EOF
                        update-grub
                        touch /var/run/reboot-required
                    fi
                else
                    echo "To let larger models run on the GPU, add this kernel parameter and reboot:"
                    echo "  ttm.pages_limit=$GTT_PAGES ttm.page_pool_size=$GTT_PAGES"
                fi
            elif [[ -f "$GTT_CFG" ]]; then
                echo "GTT limit is set in $GTT_CFG (reboot if it isn't active yet)."
            fi
        fi
    fi

else

    echo "CPU only - nothing extra to install."

fi

# ------------------------------------------------------------
# Service user + directories
# ------------------------------------------------------------

echo
echo "[5/10] Creating service user and directories"
echo "------------------------------------------------------------"

if ! id "$SERVICE_USER" >/dev/null 2>&1; then
    useradd --system --home-dir "$SERVICE_HOME" --create-home \
        --shell /usr/sbin/nologin "$SERVICE_USER"
fi
# /dev/dri and /dev/kfd access for AMD/Intel GPUs
for g in video render; do
    getent group "$g" >/dev/null && usermod -aG "$g" "$SERVICE_USER"
done

mkdir -p "$MODEL_DIR" "$CONF_DIR" "$SERVICE_HOME"
chown "$SERVICE_USER:$SERVICE_USER" "$SERVICE_HOME"
chmod 755 "$MODEL_DIR"

# ------------------------------------------------------------
# Clone / update llama.cpp
# ------------------------------------------------------------

echo
echo "[6/10] Checking for a newer llama.cpp"
echo "------------------------------------------------------------"

GH_API="https://api.github.com/repos/ggml-org/llama.cpp"
# build_number <sha>  -- the bNNNN number (= commit count) GitHub reports for a commit
build_number() {
    curl -fsI -m 10 "$GH_API/commits?sha=$1&per_page=1" 2>/dev/null |
        sed -nE 's/^link:.*[?&]page=([0-9]+)>; rel="last".*/\1/Ip' | tr -d '\r' || true
}
# show_changelog <old sha> <new sha>  -- one line per commit, newest first
show_changelog() {
    local json total shown
    json="$(curl -fsL -m 20 "$GH_API/compare/$1...$2" 2>/dev/null || true)"
    total="$(jq -r '.ahead_by // empty' <<<"$json" 2>/dev/null || true)"
    if [[ -z "$total" ]]; then
        echo "  (changelog unavailable - GitHub API unreachable or rate-limited)"
    else
        shown=40
        echo "  $total new commit(s):"
        jq -r '.commits | reverse | .[] | "    \(.sha[0:7])  \(.commit.author.date[0:10])  \(.commit.message | split("\n")[0])"' \
            <<<"$json" 2>/dev/null | head -n "$shown" || true
        (( total > shown )) && echo "    ... and $(( total - shown )) more"
    fi
    echo "  Full list: https://github.com/ggml-org/llama.cpp/compare/${1:0:7}...${2:0:7}"
    echo "  Releases:  https://github.com/ggml-org/llama.cpp/releases"
}

# Tracks the newest master commit (newer than the latest bNNNN release tag).
# A shallow fetch + hard reset to FETCH_HEAD can't get stuck on an old
# commit, a stale remote-tracking ref, local edits, or a moved repo URL.
UPSTREAM_SHA="$(git ls-remote "$LLAMA_REPO" refs/heads/master 2>/dev/null | awk '{ print $1 }' || true)"
DO_FETCH=1
if [[ -d "$LLAMA_DIR/.git" && -x /usr/local/bin/llama-server ]]; then
    CUR_SHA="$(git -C "$LLAMA_DIR" rev-parse HEAD 2>/dev/null || true)"
    CUR_BUILD="$(llama-server --version 2>&1 | sed -nE 's/^version: ([0-9]+).*/\1/p' | head -1 || true)"
    [[ "$CUR_BUILD" =~ ^[0-9]+$ && "$CUR_BUILD" != "1" ]] || CUR_BUILD="$(build_number "$CUR_SHA")"
    echo "Installed: b${CUR_BUILD:-?}  (${CUR_SHA:0:7}, $(git -C "$LLAMA_DIR" log -1 --format='%cd' --date=short 2>/dev/null || echo '?'))"
    if [[ -z "$UPSTREAM_SHA" ]]; then
        echo "Could not reach GitHub - keeping the installed llama.cpp."
        DO_FETCH=0
    elif [[ "$UPSTREAM_SHA" == "$CUR_SHA" ]]; then
        echo "Latest:    same - llama.cpp is up to date."
        DO_FETCH=0
    else
        NEW_BUILD="$(build_number "$UPSTREAM_SHA")"
        echo "Latest:    b${NEW_BUILD:-?}  (${UPSTREAM_SHA:0:7})"
        echo
        show_changelog "$CUR_SHA" "$UPSTREAM_SHA"
        echo
        case "$UPGRADE_LLAMA" in
            1) echo "Upgrading llama.cpp (--upgrade-llama / --upgrade-all)." ;;
            0) echo "Not upgrading llama.cpp (--no-upgrade)."; DO_FETCH=0 ;;
            *) if ask_yn "Upgrade llama.cpp b${CUR_BUILD:-?} -> b${NEW_BUILD:-?} now? (rebuilds; restart models after)" N; then
                   echo "Upgrading llama.cpp."
               else
                   echo "Keeping b${CUR_BUILD:-?}. Upgrade later with: sudo $0 --upgrade-llama"
                   DO_FETCH=0
               fi ;;
        esac
    fi
fi

if (( ! DO_FETCH )); then
    :   # keep the current source tree (the build step below only rebuilds on toolchain changes)
elif [[ -d "$LLAMA_DIR/.git" ]]; then
    git -C "$LLAMA_DIR" remote set-url origin "$LLAMA_REPO"
    if git -C "$LLAMA_DIR" fetch --depth=1 origin master; then
        git -C "$LLAMA_DIR" reset --hard FETCH_HEAD
    elif [[ -x /usr/local/bin/llama-server ]]; then
        echo "WARNING: could not reach GitHub - keeping the current llama.cpp build."
    else
        echo "ERROR: could not fetch llama.cpp and no build is installed."; exit 1
    fi
else
    rm -rf "$LLAMA_DIR"
    git clone --depth=1 --branch master "$LLAMA_REPO" "$LLAMA_DIR"
fi
LLAMA_SHA="$(git -C "$LLAMA_DIR" rev-parse HEAD)"
LLAMA_COMMIT="${LLAMA_SHA:0:7}"
echo "llama.cpp commit: $LLAMA_COMMIT  ($(git -C "$LLAMA_DIR" log -1 --format='%cd' --date=iso))"
if [[ -n "$UPSTREAM_SHA" && "$UPSTREAM_SHA" == "$LLAMA_SHA" ]]; then
    echo "Verified: matches the latest upstream master."
elif [[ -n "$UPSTREAM_SHA" ]] && (( DO_FETCH )); then
    echo "WARNING: upstream master is ${UPSTREAM_SHA:0:7}, but the source is at $LLAMA_COMMIT."
fi

# The shallow clone has no history, so llama.cpp would report "version: 1".
# Ask GitHub for the real commit count (= the bNNNN build number).
LLAMA_BUILD_NUMBER="$(build_number "$LLAMA_SHA")"
[[ "$LLAMA_BUILD_NUMBER" =~ ^[0-9]+$ ]] && echo "llama.cpp build:  b$LLAMA_BUILD_NUMBER" || LLAMA_BUILD_NUMBER=""

# ------------------------------------------------------------
# Build llama.cpp (only when the source or backend changed)
# ------------------------------------------------------------

echo
echo "[7/10] Building llama.cpp ($BACKEND)"
echo "------------------------------------------------------------"

# Static binaries so a rebuild can't break servers that are running.
CMAKE_ARGS=(
    -G Ninja
    -DCMAKE_BUILD_TYPE=Release
    -DBUILD_SHARED_LIBS=OFF
    -DLLAMA_BUILD_TESTS=OFF
)

# llama.cpp's AVX code assumes AVX2 + FMA + F16C come with it. Older x86 CPUs
# that have AVX but not the rest (Sandy/Ivy Bridge Xeons, early AMD FX) fail
# to compile with -march=native, so build those for SSE 4.2 instead.
CPU_FLAGS=" $(grep -m1 '^flags' /proc/cpuinfo | cut -d: -f2) "
if [[ "$ARCH" == "x86_64" && "$CPU_FLAGS" == *" avx "* ]] &&
   [[ "$CPU_FLAGS" != *" avx2 "* || "$CPU_FLAGS" != *" fma "* || "$CPU_FLAGS" != *" f16c "* ]]; then
    echo "CPU has AVX without AVX2/FMA/F16C - building for SSE 4.2 (llama.cpp's AVX-only path doesn't compile)."
    CMAKE_ARGS+=(-DGGML_NATIVE=OFF -DGGML_SSE42=ON -DGGML_AVX=OFF -DGGML_AVX2=OFF
                 -DGGML_FMA=OFF -DGGML_F16C=OFF -DGGML_BMI2=OFF)
else
    CMAKE_ARGS+=(-DGGML_NATIVE=ON)
fi

case "$BACKEND" in
    cuda)   CMAKE_ARGS+=(-DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=native
                         -DCMAKE_CUDA_COMPILER="$CUDA_HOME/bin/nvcc")
            [[ -n "$CUDA_HOST_CXX" ]] && CMAKE_ARGS+=(-DCMAKE_CUDA_HOST_COMPILER="$CUDA_HOST_CXX") ;;
    vulkan) CMAKE_ARGS+=(-DGGML_VULKAN=ON) ;;
esac

# ---- Vulkan: make sure every shader feature llama.cpp has gets built ----
# llama.cpp silently drops features (coopmat matrix cores on RDNA3/4,
# integer dot, bf16, fp8/fp4) when glslc or the Vulkan headers are too old.
# Ubuntu 24.04's are; then the newest LunarG Vulkan SDK is used for glslc +
# headers only (the system Vulkan loader and Mesa RADV still run it).
#   LUNARG_SDK=auto (default) | 1 (always) | 0 (never)
VK_SDK_ROOT="/opt/vulkan-sdk"
LUNARG_SDK="${LUNARG_SDK:-auto}"
if [[ "$BACKEND" == "vulkan" ]]; then
    VK_MISSING=()
    VK_TESTS="$LLAMA_DIR/ggml/src/ggml-vulkan/vulkan-shaders/feature-tests"
    for t in "$VK_TESTS"/*.comp; do
        [[ -e "$t" ]] || continue
        [[ "$(basename "$t")" == coopmat2* ]] && continue   # NVIDIA-only
        glslc -o /dev/null -fshader-stage=compute --target-env=vulkan1.3 "$t" >/dev/null 2>&1 ||
            VK_MISSING+=("$(basename "$t" .comp)")
    done
    grep -q 'VK_KHR_shader_bfloat16' /usr/include/vulkan/vulkan_core.h 2>/dev/null ||
        VK_MISSING+=("vulkan-headers")

    if [[ "$LUNARG_SDK" == "1" || ( "$LUNARG_SDK" == "auto" && ${#VK_MISSING[@]} -gt 0 ) ]]; then
        echo "System glslc / Vulkan headers lack: ${VK_MISSING[*]:-nothing (LUNARG_SDK=1)}"
        if [[ "$ARCH" != "x86_64" ]]; then
            echo "WARNING: the LunarG SDK is x86_64 only; building with the system toolchain"
            echo "         (those Vulkan features will be disabled)."
        else
            VK_SDK_VER="$(curl -fsS -m 15 https://vulkan.lunarg.com/sdk/latest/linux.txt 2>/dev/null | tr -d '[:space:]' || true)"
            if [[ "$VK_SDK_VER" =~ ^[0-9.]+$ && ! -x "$VK_SDK_ROOT/$VK_SDK_VER/x86_64/bin/glslc" ]]; then
                echo "Downloading LunarG Vulkan SDK $VK_SDK_VER (~350 MB, one time per version)..."
                VK_TMP="$(mktemp -d)"
                if curl -fL --retry 5 -o "$VK_TMP/sdk.tar.xz" \
                        "https://sdk.lunarg.com/sdk/download/$VK_SDK_VER/linux/vulkan_sdk.tar.xz" &&
                   tar -xJf "$VK_TMP/sdk.tar.xz" -C "$VK_TMP"; then
                    VK_GLSLC_FOUND="$(find "$VK_TMP" -path '*/x86_64/bin/glslc' -type f | head -1)"
                    if [[ -n "$VK_GLSLC_FOUND" ]]; then
                        mkdir -p "$VK_SDK_ROOT"
                        rm -rf "${VK_SDK_ROOT:?}/$VK_SDK_VER"
                        mv "$(dirname "$(dirname "$(dirname "$VK_GLSLC_FOUND")")")" "$VK_SDK_ROOT/$VK_SDK_VER"
                        # keep only the newest SDK
                        for d in "$VK_SDK_ROOT"/*/; do
                            [[ "$(basename "$d")" != "$VK_SDK_VER" ]] && rm -rf "$d"
                        done
                    fi
                else
                    echo "WARNING: Vulkan SDK download failed."
                fi
                rm -rf "$VK_TMP"
            fi
            # Newest installed SDK (also used when lunarg.com can't be reached).
            VK_SDK="$(ls -d "$VK_SDK_ROOT"/*/x86_64 2>/dev/null | sort -V | tail -1 || true)"
            # The SDK's glslc must actually run here (glibc / libstdc++ / arch).
            if [[ -n "$VK_SDK" && -x "$VK_SDK/bin/glslc" ]] &&
               ! "$VK_SDK/bin/glslc" --version >/dev/null 2>&1; then
                echo "WARNING: $VK_SDK/bin/glslc does not run on this system:"
                { "$VK_SDK/bin/glslc" --version 2>&1 || true; } | head -3 | sed 's/^/         /'
                echo "         Building with the system glslc (those Vulkan features will be disabled)."
                echo "         To retry with a fresh SDK: sudo rm -rf $VK_SDK_ROOT"
                VK_SDK=""
            fi
            if [[ -n "$VK_SDK" && -x "$VK_SDK/bin/glslc" ]]; then
                echo "Using Vulkan SDK: $VK_SDK"
                CMAKE_ARGS+=(-DVulkan_GLSLC_EXECUTABLE="$VK_SDK/bin/glslc"
                             -DVulkan_INCLUDE_DIR="$VK_SDK/include")
            else
                echo "WARNING: no Vulkan SDK available; those Vulkan features will be disabled."
            fi
        fi
    else
        echo "System glslc and Vulkan headers support all llama.cpp Vulkan features."
    fi
fi

# Toolchain versions: an upgraded compiler / CUDA / glslc / Vulkan headers
# also triggers a rebuild, not just a new llama.cpp commit.
# (each probe is "|| true": a version we can't read must not stop the install)
TOOLCHAIN="gcc-$(gcc -dumpfullversion 2>/dev/null || true)"
if [[ "$BACKEND" == "cuda" ]]; then
    TOOLCHAIN+=" nvcc-$("$CUDA_HOME/bin/nvcc" --version 2>/dev/null | sed -nE 's/.*release ([0-9.]+).*/\1/p' || true)"
fi
if [[ "$BACKEND" == "vulkan" ]]; then
    VK_SDK="${VK_SDK:-}"
    VK_GLSLC_BIN="${VK_SDK:+$VK_SDK/bin/}glslc"
    VK_HDR="${VK_SDK:+$VK_SDK/include}"; VK_HDR="${VK_HDR:-/usr/include}"
    # awk reads all of glslc's output (head -1 could SIGPIPE it under pipefail)
    TOOLCHAIN+=" glslc-$("$VK_GLSLC_BIN" --version 2>/dev/null | awk 'NR == 1 { print $NF }' || true)"
    TOOLCHAIN+=" vkhdr-$(sed -nE 's/^#define VK_HEADER_VERSION ([0-9]+).*/\1/p' "$VK_HDR/vulkan/vulkan_core.h" 2>/dev/null || true)"
fi

STAMP_FILE="$LLAMA_DIR/.install-stamp"
NEW_STAMP="$LLAMA_COMMIT|$TOOLCHAIN|${CMAKE_ARGS[*]}"
OLD_STAMP="$(cat "$STAMP_FILE" 2>/dev/null || true)"
REBUILT=0

if [[ "$FORCE_REBUILD" == "1" || "$NEW_STAMP" != "$OLD_STAMP" || ! -x /usr/local/bin/llama-server ]]; then
    # Different backend/flags/toolchain -> start from a clean build directory.
    if [[ "${OLD_STAMP#*|}" != "${NEW_STAMP#*|}" ]]; then
        rm -rf "$LLAMA_DIR/build"
    fi

    # Build number is passed outside CMAKE_ARGS so it doesn't force clean builds.
    cmake -S "$LLAMA_DIR" -B "$LLAMA_DIR/build" "${CMAKE_ARGS[@]}" \
        ${LLAMA_BUILD_NUMBER:+-DLLAMA_BUILD_NUMBER="$LLAMA_BUILD_NUMBER"} \
        -DLLAMA_BUILD_COMMIT="$LLAMA_COMMIT" | tee "$LLAMA_DIR/.cmake-configure.log"
    if [[ "$BACKEND" == "vulkan" ]]; then
        echo
        echo "Vulkan shader features compiled in:"
        grep -E 'supported by glslc' "$LLAMA_DIR/.cmake-configure.log" | grep -v -i coopmat2 | sed 's/^-- /  /' || true
    fi
    cmake --build "$LLAMA_DIR/build" --parallel "$(nproc)"

    # Copy then rename, so binaries in use are replaced, not overwritten.
    for f in "$LLAMA_DIR"/build/bin/llama-*; do
        [[ -f "$f" && -x "$f" ]] || continue
        name="$(basename "$f")"
        install -m 755 "$f" "/usr/local/bin/.$name.new"
        mv -f "/usr/local/bin/.$name.new" "/usr/local/bin/$name"
    done
    ln -sf /usr/local/bin/llama-cli /usr/local/bin/llama

    echo "$NEW_STAMP" >"$STAMP_FILE"
    REBUILT=1
else
    echo "Already up to date ($LLAMA_COMMIT) - skipping build (FORCE_REBUILD=1 to force)."
fi

echo
llama-server --version 2>&1 | tail -n 3 || true

# Confirm llama.cpp itself can use the GPU, as the service user (this also
# catches missing video/render group access) with the same device selection.
if [[ "$BACKEND" != "cpu" ]]; then
    echo
    echo "GPU devices seen by llama.cpp (as user $SERVICE_USER):"
    DEV_OUT="$(runuser -u "$SERVICE_USER" -- env HOME="$SERVICE_HOME" \
        ${VK_VISIBLE:+GGML_VK_VISIBLE_DEVICES="$VK_VISIBLE"} \
        /usr/local/bin/llama-server -v --list-devices 2>&1 || true)"
    # -v adds the ggml_vulkan line per device: fp16/bf16/int dot/matrix cores
    grep -E 'ggml_vulkan: [0-9]+ =|^  (Vulkan|CUDA)[0-9]+:|  Device [0-9]+:' <<<"$DEV_OUT" |
        sed -E 's/^.*(ggml_vulkan:)/\1/; s/^/  /' || true
    BACKEND_TAG="Vulkan"; [[ "$BACKEND" == "cuda" ]] && BACKEND_TAG="CUDA"
    if ! grep -qE "^ *${BACKEND_TAG}[0-9]+:" <<<"$DEV_OUT"; then
        echo "WARNING: llama.cpp found no $BACKEND_TAG device - models will run on the CPU."
        echo "         Try a reboot (new kernel/driver/groups), then re-run this script."
        echo "         Full output: sudo -u $SERVICE_USER llama-server --list-devices"
    elif [[ "$BACKEND" == "vulkan" && "$HAS_AMD_GPU" == "1" ]] && grep -q 'matrix cores: none' <<<"$DEV_OUT"; then
        echo "NOTE: 'matrix cores: none' is expected on RDNA1/2 and older; RDNA3/4"
        echo "      (RX 7000/9000, Strix Halo) should show KHR_coopmat with a current Mesa."
    fi
fi

# ------------------------------------------------------------
# systemd template unit + start/stop/status commands
# ------------------------------------------------------------

echo
echo "[8/10] Installing systemd unit and llama-* commands"
echo "------------------------------------------------------------"

if [[ ! -f "$CONF_ROOT/global.conf" ]]; then
    cat >"$CONF_ROOT/global.conf" <<'EOF'
# Applied to every llama@<name> server.
# LLAMA_HOST   interface to listen on (0.0.0.0 = all; firewall limits it to LAN + Tailscale)
# GLOBAL_ARGS  extra llama-server arguments, e.g. require an API key:
#              GLOBAL_ARGS="--api-key-file /etc/llama.cpp/api-keys"
LLAMA_HOST=0.0.0.0
GLOBAL_ARGS=""
EOF
fi

# Managed by this script on every run (Vulkan device choice, see step 4).
# To override, set GGML_VK_VISIBLE_DEVICES in global.conf (loaded after this).
{
    echo "# Generated by the llama.cpp installer - overwritten on every run."
    echo "# Override in $CONF_ROOT/global.conf instead."
    if [[ "$BACKEND" == "vulkan" && -n "${VK_VISIBLE:-}" ]]; then
        echo "GGML_VK_VISIBLE_DEVICES=$VK_VISIBLE"
    fi
} >"$CONF_ROOT/backend.conf"

# llama-guard: refuse to start a second llama-server for a model that is
# already running (any installer, any unit, manual starts, other quants).
# SHARED with install_ai_ubuntu_llama_ccp.sh - keep the two copies identical,
# whichever installer ran last wrote /usr/local/bin/llama-guard.
cat >/usr/local/bin/llama-guard <<'EOF'
#!/usr/bin/env bash
# llama-guard key <model.gguf>         print the model's identity key
# llama-guard check <model.gguf>       list servers already running it; exit 1 if any
# llama-guard exec llama-server ...    check the -m/--model argument, then exec the command
#                                      (exit 75 = duplicate; the units use RestartPreventExitStatus=75)
# llama-guard dups                     list models that run more than once; exit 1 if any
# llama-guard stop-dups [--dry-run]    keep one copy of each model, stop the rest. Kept: a copy run by an
#                                      enabled systemd unit, then any unit, then manual; ties -> oldest.
set -uo pipefail
DUP_EXIT=75

key() {
    local k new
    k="$(basename -- "$1")"; k="${k,,}"; k="${k%.gguf}"
    k="$(sed -E 's/-[0-9]{5}-of-[0-9]{5}$//' <<<"$k")"
    while :; do
        new="$(sed -E 's/[-_.](ud|qat|i?q[0-9][a-z0-9_]*|bf16|f16|f32|mxfp4[a-z0-9_]*)$//' <<<"$k")"
        [[ "$new" == "$k" ]] && break
        k="$new"
    done
    echo "$k"
}

# arg <option...> -- value of the first matching option in the global ARGS array
arg() {
    local i o
    for (( i = 0; i < ${#ARGS[@]}; i++ )); do
        for o in "$@"; do
            if [[ "${ARGS[$i]}" == "$o" && $((i + 1)) -lt ${#ARGS[@]} ]]; then
                echo "${ARGS[$((i + 1))]}"; return
            elif [[ "${ARGS[$i]}" == "$o="* ]]; then
                echo "${ARGS[$i]#*=}"; return
            fi
        done
    done
}

# One line per running llama-server: "<pid> <port> <alias> <key> <model path>"
servers() {
    local pid m
    for pid in $(pgrep -x llama-server); do
        [[ "$pid" == "$$" ]] && continue
        mapfile -d '' -t ARGS < "/proc/$pid/cmdline" 2>/dev/null || continue
        m="$(arg -m --model)"
        [[ -n "$m" ]] || continue
        # "-" for a missing port/alias keeps the columns aligned for awk/read
        printf '%s %s %s %s %s\n' "$pid" "$(p="$(arg --port)"; echo "${p:--}")" "$(a="$(arg -a --alias)"; echo "${a:--}")" "$(key "$m")" "$m"
    done
}

# Claims: "llama-guard exec" leaves $CLAIM_DIR/<key>.<pid> behind. The PID stays the same through the
# exec, so the claim lives as long as the server. It catches a copy that has passed the check but whose
# process is not yet visible as llama-server (two units of one model starting together at boot).
CLAIM_DIR=/run/llama-guard
claims() { # key -> "<pid> - - <key> (starting)" for each live claim that is not us
    local f pid
    [[ -d "$CLAIM_DIR" ]] || return 0
    for f in "$CLAIM_DIR/$1".*; do
        [[ -e "$f" ]] || continue
        pid="${f##*.}"
        [[ "$pid" =~ ^[0-9]+$ && "$pid" != "$$" ]] || continue
        if [[ -d "/proc/$pid" ]] && { [[ "$(cat "/proc/$pid/comm" 2>/dev/null)" == llama-server ]] \
                || tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q llama-guard; }; then
            echo "$pid - - $1 (starting)"
        else
            rm -f "$f" 2>/dev/null   # stale (may belong to another user: then it stays until reboot)
        fi
    done
}

# Print the servers already running the model's key; return 1 if there are any.
running_as() {
    local k hits
    k="$(key "$1")"
    hits="$(servers | awk -v k="$k" '$4 == k')"
    # a claim whose PID is already listed as a running server is the same copy
    hits="$(printf '%s\n%s\n' "$hits" "$(claims "$k")" | awk 'NF && !seen[$1]++')"
    [[ -z "$hits" ]] && return 0
    echo "$hits"
    return 1
}

refuse() { # model, hits
    {
        echo "llama-guard: $(basename -- "$1") is already being served:"
        awk '{ printf "  PID %-8s port %-6s alias %-20s %s\n", $1, $2, $3, $5 }' <<<"$2"
        echo "Not starting a second copy (it would double the memory use). Stop the other one first"
        echo "(llama-stop <alias>, sudo systemctl stop llama-<alias>, or kill <PID>), or set LLAMA_ALLOW_DUP=1."
    } >&2
}

# System unit that runs <pid>, or nothing for a manual / nohup / tmux start. Template units
# (llama@x.service, from install_llama_cpp_ubuntu24.04.sh) sit one level deeper, in
# system.slice/system-llama.slice/, so ask ps first and accept any depth under system.slice.
# user@<uid>.service is a login's user manager (tmux, user units): that counts as manual.
unit_of() {
    local u
    u="$(ps -o unit= -p "$1" 2>/dev/null | awk 'NF { print $1 }')"
    [[ -z "$u" || "$u" == "-" ]] && \
        u="$(sed -nE 's#^[0-9]+:[^:]*:/system\.slice/(.*/)?([^/]+\.service)$#\2#p' "/proc/$1/cgroup" 2>/dev/null | head -1)"
    [[ "$u" == *.service && "$u" != user@*.service ]] && echo "$u"
}
started_at() { awk -F') ' '{ split($2, a, " "); print a[20] }' "/proc/$1/stat" 2>/dev/null; }   # clock ticks since boot
gone() { local t; for t in $(seq 1 "${2:-20}"); do [[ -d "/proc/$1" ]] || return 0; sleep 0.5; done; return 1; }

stop_one() { # pid unit
    if [[ -n "$2" ]]; then
        sudo systemctl stop "$2" && echo "  stopped $2 (PID $1)"
        if systemctl is-enabled --quiet "$2" 2>/dev/null; then
            echo "    note: $2 is still enabled at boot -> sudo systemctl disable $2"
        fi
        return 0
    fi
    kill "$1" 2>/dev/null || sudo kill "$1" || return 1
    if ! gone "$1" 20; then kill -9 "$1" 2>/dev/null || sudo kill -9 "$1"; fi
    echo "  stopped manual PID $1"
}

stop_dups() { # [--dry-run]
    local dry="${1:-}" lines k pid port alias rest unit score start best bscore bstart n=0
    lines="$(servers)"
    for k in $(awk '{ n[$4]++ } END { for (k in n) if (n[k] > 1) print k }' <<<"$lines"); do
        best="" bscore=-1 bstart=0
        while read -r pid port alias _ rest; do
            unit="$(unit_of "$pid")"; start="$(started_at "$pid")"; start="${start:-0}"
            if   [[ -n "$unit" ]] && systemctl is-enabled --quiet "$unit" 2>/dev/null; then score=3
            elif [[ -n "$unit" ]]; then score=2
            else score=1; fi
            if (( score > bscore || (score == bscore && start < bstart) )); then
                best="$pid" bscore="$score" bstart="$start"
            fi
        done < <(awk -v k="$k" '$4 == k' <<<"$lines")
        echo "$k:"
        while read -r pid port alias _ rest; do
            unit="$(unit_of "$pid")"
            if [[ "$pid" == "$best" ]]; then
                printf "  keep  PID %-8s port %-6s alias %-20s %s\n" "$pid" "$port" "$alias" "${unit:-manual}"
            elif [[ "$dry" == "--dry-run" ]]; then
                printf "  stop  PID %-8s port %-6s alias %-20s %s  (dry run)\n" "$pid" "$port" "$alias" "${unit:-manual}"
            else
                printf "  stop  PID %-8s port %-6s alias %-20s %s\n" "$pid" "$port" "$alias" "${unit:-manual}"
                stop_one "$pid" "$unit" && n=$((n + 1))
            fi
        done < <(awk -v k="$k" '$4 == k' <<<"$lines")
    done
    [[ -z "$best" ]] && echo "No duplicate models running."
    [[ "$dry" == "--dry-run" || "$n" == "0" ]] || echo "Stopped $n duplicate(s). Point clients at the kept ports."
    return 0
}

case "${1:-}" in
    key)   [[ -n "${2:-}" ]] || exit 2; key "$2" ;;
    check)
        [[ -n "${2:-}" ]] || exit 2
        [[ "${LLAMA_ALLOW_DUP:-0}" == "1" ]] && exit 0
        hits="$(running_as "$2")" && exit 0
        refuse "$2" "$hits"; exit 1 ;;
    exec)
        shift
        [[ $# -gt 0 ]] || exit 2
        ARGS=("$@"); m="$(arg -m --model)"
        if [[ -n "$m" && "${LLAMA_ALLOW_DUP:-0}" != "1" ]]; then
            # One check at a time, so two starts of the same model can't both pass.
            # (read-only fd: flock works on it, and the lock file may belong to root)
            if [[ -r "$CLAIM_DIR/.lock" ]] && exec 9<"$CLAIM_DIR/.lock"; then flock -w 60 9 || true; fi
            hits="$(running_as "$m")" || { refuse "$m" "$hits"; exit "$DUP_EXIT"; }
            [[ -w "$CLAIM_DIR" ]] && { : > "$CLAIM_DIR/$(key "$m").$$"; } 2>/dev/null
            { flock -u 9; exec 9<&-; } 2>/dev/null
        fi
        exec "$@" ;;
    dups)
        out="$(servers | awk '{ n[$4]++; l[$4] = l[$4] sprintf("    PID %-8s port %-6s alias %s\n", $1, $2, $3) }
            END { for (k in n) if (n[k] > 1) printf "  %s  (%d copies)\n%s", k, n[k], l[k] }')"
        [[ -z "$out" ]] && exit 0
        echo "$out"; exit 1 ;;
    stop-dups)
        stop_dups "${2:-}"; exit $? ;;
    *)     sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
EOF
chmod 755 /usr/local/bin/llama-guard
# Claim dir + lock (tmpfs, recreated at boot); same as the other installer.
cat >/etc/tmpfiles.d/llama-guard.conf <<'EOF'
d /run/llama-guard       1777 root root -
f /run/llama-guard/.lock 0644 root root -
EOF
systemd-tmpfiles --create /etc/tmpfiles.d/llama-guard.conf

cat >/etc/systemd/system/llama@.service <<EOF
[Unit]
Description=llama.cpp server (%i)
After=network-online.target
Wants=network-online.target
ConditionPathExists=$CONF_DIR/%i.conf

[Service]
Type=simple
User=$SERVICE_USER
Group=$SERVICE_USER
Environment=HOME=$SERVICE_HOME
Environment=LLAMA_HOST=0.0.0.0
EnvironmentFile=-$CONF_ROOT/backend.conf
EnvironmentFile=-$CONF_ROOT/global.conf
EnvironmentFile=$CONF_DIR/%i.conf
# llama-guard exits 75 when this model already runs elsewhere: fail once, no retry loop.
ExecStart=/usr/local/bin/llama-guard exec /usr/local/bin/llama-server -m \${MODEL} --alias \${ALIAS} --host \${LLAMA_HOST} --port \${PORT} \$ARGS \$GLOBAL_ARGS
Restart=on-failure
RestartSec=10
RestartPreventExitStatus=75
LimitMEMLOCK=infinity

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload

# llama-start <name>|all
cat >/usr/local/bin/llama-start <<'EOF'
#!/usr/bin/env bash
# Usage: llama-start <name> [name...]   start model server(s)
#        llama-start all                 start every configured model
# Configs: /etc/llama.cpp/models/<name>.conf  (unit: llama@<name>.service)
set -uo pipefail
CONF_DIR=/etc/llama.cpp/models
SUDO=""; [[ $EUID -ne 0 ]] && SUDO=sudo

configured() { for f in "$CONF_DIR"/*.conf; do [[ -e "$f" ]] && basename "$f" .conf; done; }

if [[ $# -eq 0 ]]; then
    echo "Usage: llama-start <name>|all"
    echo "Configured models:"
    configured | sed 's/^/  /'
    exit 1
fi

names=("$@")
[[ "$1" == "all" ]] && mapfile -t names < <(configured)

for n in "${names[@]}"; do
    conf="$CONF_DIR/$n.conf"
    if [[ ! -f "$conf" ]]; then
        echo "No config for '$n' ($conf)"
        continue
    fi
    port=$(sed -n 's/^PORT=//p' "$conf" | tr -d '"')
    model=$(sed -n 's/^MODEL=//p' "$conf" | tr -d '"')
    # A running one is just restarted (so edited configs take effect). A stopped
    # one must not duplicate a model that is already served, or take a used port.
    if ! systemctl is-active --quiet "llama@$n.service"; then
        if [[ -n "$model" ]] && ! llama-guard check "$model"; then
            echo "Not starting llama@$n."; continue
        fi
        owner=$($SUDO ss -Hltnp "sport = :$port" 2>/dev/null | sed -nE 's/.*users:\(\("([^"]+)",pid=([0-9]+).*/\1 (pid \2)/p' | head -1)
        if [[ -n "$owner" ]]; then
            echo "Not starting llama@$n: port $port is in use by $owner."; continue
        fi
    fi
    if [[ "$(systemctl is-enabled "llama@$n.service" 2>/dev/null)" == masked* ]]; then
        echo "Not starting llama@$n: the unit is masked (install_ai_ubuntu_llama_ccp.sh masks units it takes over)."
        echo "  Undo: llama-enable $n"; continue
    fi
    $SUDO systemctl reset-failed "llama@$n.service" 2>/dev/null
    $SUDO systemctl restart "llama@$n.service" &&
        echo "Started llama@$n  ->  http://127.0.0.1:$port   (loading: llama-status / llama-logs $n)"
done
EOF

# llama-stop [name|all]
cat >/usr/local/bin/llama-stop <<'EOF'
#!/usr/bin/env bash
# Usage: llama-stop          stop every llama-server (systemd units + manual)
#        llama-stop <name>   stop only that model server
set -uo pipefail
SUDO=""; [[ $EUID -ne 0 ]] && SUDO=sudo

if [[ $# -eq 0 || "$1" == "all" ]]; then
    units=$(systemctl list-units 'llama@*.service' 'llama-*.service' --state=active --no-legend --plain 2>/dev/null |
        awk '$1 != "llama-watchdog.service" { print $1 }')
    # shellcheck disable=SC2086
    [[ -n "$units" ]] && $SUDO systemctl stop $units && echo "Stopped: $units"
    $SUDO pkill -x llama-server && echo "Stopped manually started llama-server processes."
else
    for n in "$@"; do
        $SUDO systemctl stop "llama@$n.service" 2>/dev/null && echo "Stopped llama@$n"
        $SUDO systemctl stop "llama-$n.service" 2>/dev/null && echo "Stopped llama-$n"
        $SUDO pkill -f -- "(--alias|-a)[= ]$n( |,|$)" && echo "Stopped manual instance with alias $n."
    done
fi
exit 0
EOF

# llama-autostart <name> on|off
cat >/usr/local/bin/llama-autostart <<'EOF'
#!/usr/bin/env bash
# Usage: llama-autostart <name> on|off   start (or not) at boot
set -uo pipefail
SUDO=""; [[ $EUID -ne 0 ]] && SUDO=sudo
if [[ $# -ne 2 ]]; then echo "Usage: llama-autostart <name> on|off"; exit 1; fi
if [[ "$2" == on && "$(systemctl is-enabled "llama@$1.service" 2>/dev/null)" == masked* ]]; then
    echo "llama@$1 is masked (install_ai_ubuntu_llama_ccp.sh took it over). Undo: llama-enable --no-start $1"; exit 1
fi
case "$2" in
    on)  $SUDO systemctl enable  "llama@$1.service" ;;
    off) $SUDO systemctl disable "llama@$1.service" ;;
    *)   echo "Usage: llama-autostart <name> on|off"; exit 1 ;;
esac
EOF

# llama-remove <name>... [--purge]
cat >/usr/local/bin/llama-remove <<'EOF'
#!/usr/bin/env bash
# Usage: llama-remove <name> [name...]           stop it and turn off autostart at boot
#        llama-remove --purge <name> [name...]   also delete its config, so llama-start all /
#                                                llama-status no longer list it (model files are kept)
# Handles both unit styles: llama@<name>.service (this installer) and
# llama-<name>.service (older install_ai_ubuntu_llama_ccp.sh). Both start at boot
# when enabled, and fight over the same ports - disable the one you don't want.
set -uo pipefail
CONF_DIR=/etc/llama.cpp/models
SUDO=""; [[ $EUID -ne 0 ]] && SUDO=sudo
PURGE=0
names=()
for a in "$@"; do
    case "$a" in
        --purge) PURGE=1 ;;
        -h|--help) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) names+=("${a%.service}") ;;
    esac
done
if (( ${#names[@]} == 0 )); then
    sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'
    echo
    echo "Enabled at boot now:"
    systemctl list-unit-files 'llama@*.service' 'llama-*.service' --state=enabled --no-legend 2>/dev/null |
        awk '$1 != "llama@.service" && $1 != "llama-watchdog.service" { print "  " $1 }'
    exit 1
fi

unit_exists() { [[ -n "$(systemctl list-unit-files "$1" --no-legend 2>/dev/null)" ]] || [[ -f "/etc/systemd/system/$1" ]]; }

rc=0
for n in "${names[@]}"; do
    n="${n#llama@}"; n="${n#llama-}"
    found=0
    for unit in "llama@$n.service" "llama-$n.service"; do
        if [[ "$unit" == llama@* ]]; then
            [[ -f "$CONF_DIR/$n.conf" ]] || systemctl is-enabled --quiet "$unit" 2>/dev/null || continue
        else
            unit_exists "$unit" || continue
        fi
        found=1
        $SUDO systemctl disable --now "$unit" >/dev/null 2>&1
        $SUDO systemctl reset-failed "$unit" 2>/dev/null
        if systemctl is-enabled --quiet "$unit" 2>/dev/null; then
            echo "WARNING: $unit is still enabled (check: systemctl status $unit)"; rc=1
        else
            echo "Stopped + autostart off: $unit"
        fi
        if (( PURGE )); then
            if [[ "$unit" == llama@* ]]; then
                model=$(sed -n 's/^MODEL=//p' "$CONF_DIR/$n.conf" 2>/dev/null | tr -d '"')
                $SUDO rm -f "$CONF_DIR/$n.conf"
                $SUDO rm -rf "/etc/systemd/system/$unit.d"
                echo "  Deleted $CONF_DIR/$n.conf"
            else
                model=$(sed -nE 's/^ExecStart=.* (-m|--model) ([^ ]+).*/\2/p' "/etc/systemd/system/$unit" 2>/dev/null | head -1)
                $SUDO rm -f "/etc/systemd/system/$unit"
                $SUDO rm -rf "/etc/systemd/system/$unit.d"
                echo "  Deleted /etc/systemd/system/$unit"
            fi
            [[ -n "${model:-}" ]] && echo "  Model file kept: $model  (delete it yourself to free disk)"
        fi
    done
    if (( ! found )); then
        echo "No llama@$n or llama-$n unit found."; rc=1
    fi
done
(( PURGE )) && $SUDO systemctl daemon-reload
exit $rc
EOF

# llama-enable <name>... [--no-start]  (undo llama-remove, or a mask by the other installer)
cat >/usr/local/bin/llama-enable <<'EOF'
#!/usr/bin/env bash
# Usage: llama-enable <name> [name...]             turn autostart back on and start it
#        llama-enable --no-start <name> [name...]  only turn autostart back on
# Undoes llama-remove (not --purge). Also undoes a takeover by install_ai_ubuntu_llama_ccp.sh,
# which masks the llama@<name> unit and moves its config to /etc/llama.cpp/models/taken-over/.
set -uo pipefail
CONF_DIR=/etc/llama.cpp/models
SUDO=""; [[ $EUID -ne 0 ]] && SUDO=sudo
START=1
names=()
for a in "$@"; do
    case "$a" in
        --no-start) START=0 ;;
        -h|--help) sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) a="${a%.service}"; names+=("${a#llama@}") ;;
    esac
done
if (( ${#names[@]} == 0 )); then
    sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'
    echo
    echo "Not started at boot now:"
    for f in "$CONF_DIR"/*.conf "$CONF_DIR"/taken-over/*.conf; do
        [[ -e "$f" ]] || continue
        n=$(basename "$f" .conf)
        if [[ "$f" == */taken-over/* ]]; then
            [[ -f "$CONF_DIR/$n.conf" ]] || printf "  %-20s %s\n" "$n" "taken over by install_ai_ubuntu_llama_ccp.sh"
        else
            st=$(systemctl is-enabled "llama@$n.service" 2>/dev/null)
            [[ "$st" == enabled ]] || printf "  %-20s %s\n" "$n" "${st:-?}"
        fi
    done
    exit 1
fi

getv() { sed -n "s/^$1=//p" "$2" | tr -d '"' | tail -1; }

rc=0
to_start=()
for n in "${names[@]}"; do
    unit="llama@$n.service"
    conf="$CONF_DIR/$n.conf"
    if [[ ! -f "$conf" ]]; then
        if [[ -f "$CONF_DIR/taken-over/$n.conf" ]]; then
            $SUDO mv "$CONF_DIR/taken-over/$n.conf" "$conf" && echo "Restored $conf (from taken-over/)"
        else
            echo "No config for '$n' ($conf) - purged? Re-add it: sudo MODELS=$n ./install_llama_cpp_ubuntu24.04.sh"
            rc=1; continue
        fi
    fi
    model=$(getv MODEL "$conf"); port=$(getv PORT "$conf")
    if [[ -n "$model" && ! -f "$model" ]]; then
        echo "Not enabling llama@$n: model file is missing ($model)."
        echo "  Download it again: sudo MODELS=$n ./install_llama_cpp_ubuntu24.04.sh"
        rc=1; continue
    fi
    if [[ "$(systemctl is-enabled "$unit" 2>/dev/null)" == masked* ]]; then
        if $SUDO systemctl unmask "$unit" >/dev/null 2>&1; then
            echo "Unmasked $unit"
        else
            echo "Could not unmask $unit (check: systemctl status $unit)"; rc=1; continue
        fi
    fi
    if ! $SUDO systemctl enable "$unit" >/dev/null 2>&1; then
        echo "Could not enable $unit (check: systemctl status $unit)"; rc=1; continue
    fi
    echo "Autostart on: $unit"
    # Things that would fight it for the model / port at boot.
    other="llama-$n.service"
    if systemctl is-enabled --quiet "$other" 2>/dev/null || systemctl is-active --quiet "$other" 2>/dev/null; then
        echo "  NOTE: $other (install_ai_ubuntu_llama_ccp.sh) also serves '$n'. Keep one, e.g.:"
        echo "        sudo systemctl disable --now $other"
    fi
    for f in "$CONF_DIR"/*.conf; do
        o=$(basename "$f" .conf)
        [[ "$o" != "$n" && -n "$port" && "$(getv PORT "$f")" == "$port" ]] || continue
        systemctl is-enabled --quiet "llama@$o.service" 2>/dev/null &&
            echo "  NOTE: llama@$o also uses port $port and starts at boot - only one of them can run."
    done
    if systemctl is-active --quiet "$unit"; then
        echo "  Already running."
    else
        to_start+=("$n")
    fi
done
if (( START && ${#to_start[@]} )); then
    llama-start "${to_start[@]}"
elif (( ${#to_start[@]} )); then
    echo "Start now with: llama-start ${to_start[*]}"
fi
exit $rc
EOF

# llama-logs <name>
cat >/usr/local/bin/llama-logs <<'EOF'
#!/usr/bin/env bash
# Usage: llama-logs <name>   follow a model server's log
if [[ $# -ne 1 ]]; then echo "Usage: llama-logs <name>"; exit 1; fi
exec journalctl -u "llama@$1.service" -n 100 -f
EOF

# llama-status
cat >/usr/local/bin/llama-status <<'EOF'
#!/usr/bin/env bash
# State, port, health and memory of every llama-server.
#   RSS = process RAM. GPU = NVIDIA memory, or AMD VRAM + GTT (GPU-visible
#   system RAM, where most of the model lives on an APU). AMD/Intel per-process
#   GPU memory needs root (sudo llama-status).
set -uo pipefail
CONF_DIR=/etc/llama.cpp/models

declare -A NV
if command -v nvidia-smi >/dev/null 2>&1; then
    while IFS=', ' read -r pid mem; do
        [[ "$pid" =~ ^[0-9]+$ ]] && NV[$pid]=$(( ${NV[$pid]:-0} + mem ))
    done < <(nvidia-smi --query-compute-apps=pid,used_memory --format=csv,noheader,nounits 2>/dev/null)
fi

gpu_mib() {
    local pid="$1"
    if [[ -n "${NV[$pid]:-}" ]]; then echo "${NV[$pid]}"; return; fi
    cat /proc/"$pid"/fdinfo/* 2>/dev/null | awk '
        /^drm-client-id:/   { seen = ($2 in ids); ids[$2] = 1; any = 1 }
        /^drm-memory-(vram|gtt):/ { if (!seen) t += $2 }
        END { if (any) printf "%d\n", t / 1024; else print "-" }'
}

rss_mib() { awk '/^VmRSS:/ { printf "%d", $2 / 1024 }' "/proc/$1/status" 2>/dev/null; }

health() {
    local body
    body=$(curl -s -m 2 "http://127.0.0.1:$1/health" 2>/dev/null) || { echo "-"; return; }
    case "$body" in
        *'"ok"'*)  echo "ok" ;;
        *oading*)  echo "loading" ;;
        *)         echo "error" ;;
    esac
}

fmt="%-20s %-10s %-9s %-6s %-8s %-8s %9s %9s\n"
printf "$fmt" NAME STATE AUTOSTART PORT HEALTH PID "RSS MiB" "GPU MiB"
declare -A SHOWN
for conf in "$CONF_DIR"/*.conf; do
    [[ -e "$conf" ]] || continue
    n=$(basename "$conf" .conf)
    port=$(sed -n 's/^PORT=//p' "$conf" | tr -d '"')
    state=$(systemctl is-active "llama@$n.service" 2>/dev/null)
    boot=$(systemctl is-enabled "llama@$n.service" 2>/dev/null)
    pid=$(systemctl show -p MainPID --value "llama@$n.service" 2>/dev/null)
    if [[ "$pid" =~ ^[1-9][0-9]*$ ]]; then
        SHOWN[$pid]=1
        printf "$fmt" "$n" "$state" "${boot:-?}" "$port" "$(health "$port")" "$pid" "$(rss_mib "$pid")" "$(gpu_mib "$pid")"
    else
        printf "$fmt" "$n" "$state" "${boot:-?}" "$port" "-" "-" "-" "-"
    fi
done

# llama-server processes started by hand (not through systemd)
for pid in $(pgrep -x llama-server); do
    [[ -n "${SHOWN[$pid]:-}" ]] && continue
    args=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null) || continue
    port=$(sed -nE 's/.*--port[= ]([0-9]+).*/\1/p' <<<"$args")
    name=$(sed -nE 's/.*(--alias|-a)[= ]([^ ]+).*/\2/p' <<<"$args")
    unit=$(ps -o unit= -p "$pid" 2>/dev/null | awk 'NF && $1 != "-" && $1 !~ /^user@/ { print $1 }')
    boot="-"; [[ -n "$unit" ]] && boot=$(systemctl is-enabled "$unit" 2>/dev/null)
    printf "$fmt" "${name:-?} (${unit:-manual})" "active" "${boot:--}" "${port:-8080}" "$(health "${port:-8080}")" "$pid" "$(rss_mib "$pid")" "$(gpu_mib "$pid")"
done

if command -v llama-guard >/dev/null 2>&1 && ! dups=$(llama-guard dups); then
    echo
    echo "WARNING: the same model is running more than once (double the memory):"
    echo "$dups"
    echo "  Keep one, stop the rest:  sudo llama-guard stop-dups   (preview: --dry-run)"
fi

echo
echo "System memory:"
free -m | awk 'NR == 2 { printf "  RAM  %d / %d MiB used\n", $3, $2 }'

if command -v nvidia-smi >/dev/null 2>&1; then
    echo
    echo "NVIDIA GPUs:"
    nvidia-smi --query-gpu=index,name,memory.used,memory.total,utilization.gpu,temperature.gpu \
        --format=csv,noheader 2>/dev/null | sed 's/^/  /'
fi

for d in /sys/class/drm/card*/device; do
    [[ -r "$d/mem_info_vram_used" ]] || continue
    echo
    echo "AMD GPU $(basename "$(readlink -f "$d")"):"
    awk '
        FILENAME ~ /vram_used/ { vu = $1 } FILENAME ~ /vram_total/ { vt = $1 }
        FILENAME ~ /gtt_used/  { gu = $1 } FILENAME ~ /gtt_total/  { gt = $1 }
        END { printf "  VRAM %d / %d MiB\n  GTT  %d / %d MiB\n", vu/1048576, vt/1048576, gu/1048576, gt/1048576 }
    ' "$d/mem_info_vram_used" "$d/mem_info_vram_total" "$d/mem_info_gtt_used" "$d/mem_info_gtt_total"
done
EOF

chmod 755 /usr/local/bin/llama-start /usr/local/bin/llama-stop /usr/local/bin/llama-status \
          /usr/local/bin/llama-logs /usr/local/bin/llama-autostart /usr/local/bin/llama-remove \
          /usr/local/bin/llama-enable

echo "Installed: llama-start  llama-stop  llama-status  llama-logs  llama-autostart  llama-remove  llama-enable  llama-guard"

# ------------------------------------------------------------
# Models: download + install + autostart
# ------------------------------------------------------------

echo
echo "[9/10] Models"
echo "------------------------------------------------------------"

MODEL_KEYS=(qwen3-embed-4b qwen3-rerank-0.6b qwen3-1.7b qwen36-35b-a3b qwen4-35b-a3b nemotron-bolt-e4b qwen38-27b gemma4-26b-a4b inkling2-mini gemma4-e4b glimmer15-30b)
declare -A M_REPO M_DESC M_PORT M_ARGS M_CANDS M_OVERHEAD M_REMOTE M_EXTRA

M_REPO[qwen3-embed-4b]="Qwen/Qwen3-Embedding-4B-GGUF"
M_DESC[qwen3-embed-4b]="Qwen3-Embedding-4B - embeddings for RAG"
M_PORT[qwen3-embed-4b]=10030
M_ARGS[qwen3-embed-4b]="--embeddings --pooling last -c 8192 -b 8192 -ub 8192"
M_OVERHEAD[qwen3-embed-4b]=1024

# Qwen/Qwen3-Reranker-0.6B is published as safetensors only; llama.cpp needs a
# GGUF, so this is the llama.cpp project's own Q8_0 conversion of it.
# --reranking serves /v1/rerank (and /rerank) with rank pooling.
M_REPO[qwen3-rerank-0.6b]="ggml-org/Qwen3-Reranker-0.6B-Q8_0-GGUF"
M_DESC[qwen3-rerank-0.6b]="Qwen3-Reranker-0.6B - reranker for RAG (scores query/document pairs)"
M_PORT[qwen3-rerank-0.6b]=10039
M_ARGS[qwen3-rerank-0.6b]="--reranking -c 8192 -b 8192 -ub 8192"
M_OVERHEAD[qwen3-rerank-0.6b]=1024

# Thinking off by default: --reasoning-budget 0 renders the Qwen3 template
# with enable_thinking=false. Sampling = Qwen's recommendation for non-thinking.
# Port 10032 + alias qwen3-1.7b match install_ai_ubuntu_llama_ccp.sh, so
# clients work with either installer (llama-guard keeps only one running).
M_REPO[qwen3-1.7b]="unsloth/Qwen3-1.7B-GGUF"
M_DESC[qwen3-1.7b]="Qwen3-1.7B - tiny, fast chat model (thinking off by default)"
M_PORT[qwen3-1.7b]=10032
M_ARGS[qwen3-1.7b]="-c 32768 --jinja --reasoning-budget 0 --temp 0.7 --top-p 0.8 --top-k 20 --min-p 0"
M_OVERHEAD[qwen3-1.7b]=4096       # 32k context KV cache (~3.5 GiB at f16)

M_REPO[qwen36-35b-a3b]="unsloth/Qwen3.6-35B-A3B-GGUF"
M_DESC[qwen36-35b-a3b]="Qwen3.6-35B-A3B - MoE chat/agent model, fast for its size"
M_PORT[qwen36-35b-a3b]=10021
M_ARGS[qwen36-35b-a3b]="-c 32768 --jinja"
M_OVERHEAD[qwen36-35b-a3b]=3072

# Check whether this llama-server build supports Multi-Token Prediction (MTP,
# added in mainline llama.cpp PR #33626 for Qwen4).
LLAMA_HAS_MTP=0
if [[ -x /usr/local/bin/llama-server ]] &&
   { /usr/local/bin/llama-server --help 2>&1 || true; } | grep -q -- '--spec-type'; then
    LLAMA_HAS_MTP=1
fi

# UD-Q4_K_XL is split in two shards in the UD-Q4_K_XL/ folder. llama-server is
# pointed at shard 1 and loads shard 2 from the same directory (M_EXTRA).
# Fresh downloads include Unsloth's embedded MTP head; existing pre-MTP files
# are patched in-place via MTP/graft_mtp.py.
M_REPO[qwen4-35b-a3b]="unsloth/Qwen4-35B-A3B-GGUF"
M_DESC[qwen4-35b-a3b]="Qwen4-35B-A3B - MoE chat/agent model, fast for its size (MTP)"
M_PORT[qwen4-35b-a3b]=10038
M_ARGS[qwen4-35b-a3b]="-c 32768 --jinja"
(( LLAMA_HAS_MTP )) && M_ARGS[qwen4-35b-a3b]="-c 32768 --jinja --spec-type draft-mtp --spec-draft-n-max 2"
M_OVERHEAD[qwen4-35b-a3b]=3072
M_REMOTE[qwen4-35b-a3b]="UD-Q4_K_XL/%s"
M_EXTRA[qwen4-35b-a3b]="UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf|$MODEL_DIR/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"

M_REPO[nemotron-bolt-e4b]="nvidia/NVIDIA-Nemotron-3.5-Bolt-E4B-4GB"
M_DESC[nemotron-bolt-e4b]="Nemotron-3.5-Bolt-E4B - small, fast chat model"
M_PORT[nemotron-bolt-e4b]=10022
M_ARGS[nemotron-bolt-e4b]="-c 32768 --jinja"
M_OVERHEAD[nemotron-bolt-e4b]=2048

M_REPO[qwen38-27b]="unsloth/Qwen3.8-27B-GGUF"
M_DESC[qwen38-27b]="Qwen3.8-27B - dense chat/agent model, best quality, slowest"
M_PORT[qwen38-27b]=10020
M_ARGS[qwen38-27b]="-c 32768 --jinja"
M_OVERHEAD[qwen38-27b]=4096

M_REPO[gemma4-26b-a4b]="unsloth/gemma-4-26B-A4B-it-qat-GGUF"
M_DESC[gemma4-26b-a4b]="Gemma-4-26B-A4B (QAT) - MoE chat model from Google"
M_PORT[gemma4-26b-a4b]=10023
M_ARGS[gemma4-26b-a4b]="-c 32768 --jinja"
M_OVERHEAD[gemma4-26b-a4b]=3072

# Mainline llama.cpp needs the Mainline_Support files (inkling2_loop layout,
# llama.cpp b12611+); the repo-root GGUFs only load in Unsloth's fork. They
# are published as .gguf_file and saved locally as .gguf (see M_REMOTE).
M_REPO[inkling2-mini]="unsloth/Inkling-2-Mini-GGUF"
M_DESC[inkling2-mini]="Inkling-2-Mini (26B, 3.4B active) - MoE chat model, text + images"
M_PORT[inkling2-mini]=10024
M_ARGS[inkling2-mini]="-c 32768 --jinja --temp 1.0 --top-p 1.0 --top-k 0 --min-p 0.0 --mmproj $MODEL_DIR/mmproj/inkling2-mini-mmproj-F16.gguf"
M_OVERHEAD[inkling2-mini]=3712       # KV cache etc. + ~610 MiB vision projector
M_REMOTE[inkling2-mini]="Mainline_Support/%s_file"
M_EXTRA[inkling2-mini]="mmproj-F16.gguf|$MODEL_DIR/mmproj/inkling2-mini-mmproj-F16.gguf"

M_REPO[gemma4-e4b]="unsloth/gemma-4-E4B-it-qat-GGUF"
M_DESC[gemma4-e4b]="Gemma-4-E4B (QAT) - small, fast chat model from Google, text + images"
M_PORT[gemma4-e4b]=10025
M_ARGS[gemma4-e4b]="-c 32768 --jinja --temp 1.0 --top-p 0.95 --top-k 64 --mmproj $MODEL_DIR/mmproj/gemma4-e4b-mmproj-F16.gguf"
M_OVERHEAD[gemma4-e4b]=3072          # KV cache etc. + ~945 MiB vision projector
M_EXTRA[gemma4-e4b]="mmproj-F16.gguf|$MODEL_DIR/mmproj/gemma4-e4b-mmproj-F16.gguf"

# Meta's Muse Glimmer 1.5 (30B dense, text + images). Sampling = Meta's defaults
# from the model card. Reasoning effort defaults to xhigh. To change it, add
# --chat-template-kwargs '{"reasoning_effort":"medium"}' (low|medium|high|xhigh).
# Vision needs llama.cpp with PR #35153 (merged 2026-12-18). Port 10027 is
# unused here and in install_ai_ubuntu_llama_ccp.sh.
M_REPO[glimmer15-30b]="unsloth/Muse-Glimmer-1.5-30B-GGUF"
M_DESC[glimmer15-30b]="Muse-Glimmer-1.5-30B - dense chat/reasoning model from Meta, text + images"
M_PORT[glimmer15-30b]=10027
M_ARGS[glimmer15-30b]="-c 32768 --jinja --temp 1.0 --top-p 0.95 --top-k 64 --mmproj $MODEL_DIR/mmproj/glimmer15-30b-mmproj-Q8_0.gguf"
M_OVERHEAD[glimmer15-30b]=6144       # 32k context KV cache etc. + ~1960 MiB vision projector
M_EXTRA[glimmer15-30b]="mmproj-Muse-Glimmer-1.5-30B-Q8_0.gguf|$MODEL_DIR/mmproj/glimmer15-30b-mmproj-Q8_0.gguf"

# M_REMOTE: printf format turning the local file name into its path in the
# repo (default "%s"). M_EXTRA: extra files the server needs, as
# "repo-path|local-path ..."; downloaded and updated along with the model.

# Candidate files, best first: "file:bytes". The first one that fits in the
# remaining memory is used. Override with <NAME>_FILE (see header).
M_CANDS[qwen3-embed-4b]="Qwen3-Embedding-4B-Q8_0.gguf:4279660224 Qwen3-Embedding-4B-Q4_K_M.gguf:2496703776"
M_CANDS[qwen3-rerank-0.6b]="qwen3-reranker-0.6b-q8_0.gguf:639153184"
M_CANDS[qwen3-1.7b]="Qwen3-1.7B-Q8_0.gguf:1834426944 Qwen3-1.7B-UD-Q4_K_XL.gguf:1132952128 Qwen3-1.7B-Q4_K_M.gguf:1107409472"
M_CANDS[qwen36-35b-a3b]="Qwen3.6-35B-A3B-UD-Q4_K_XL.gguf:22360456160 Qwen3.6-35B-A3B-UD-IQ4_XS.gguf:17730509792 Qwen3.6-35B-A3B-UD-Q3_K_XL.gguf:16845511648 Qwen3.6-35B-A3B-UD-IQ3_XXS.gguf:13211155424"
# qwen4-35b-a3b: size is both shards together (24719106144 + 11520258240).
M_CANDS[qwen4-35b-a3b]="Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf:36239364384"
M_CANDS[nemotron-bolt-e4b]="Nemotron-3.5-Bolt-E4B-Q4_K_M.gguf:6180446208"
M_CANDS[qwen38-27b]="Qwen3.8-27B-UD-Q4_K_XL.gguf:17559178144 Qwen3.8-27B-UD-Q4_K_S.gguf:15358213024 Qwen3.8-27B-UD-IQ4_XS.gguf:14252845984 Qwen3.8-27B-UD-Q3_K_XL.gguf:13146393504"
M_CANDS[gemma4-26b-a4b]="gemma-4-26B-A4B-it-qat-UD-Q4_K_XL.gguf:14249047104"
M_CANDS[inkling2-mini]="Inkling-2-Mini-UD-IQ4_XS.gguf:15733756512"
M_CANDS[gemma4-e4b]="gemma-4-E4B-it-qat-UD-Q4_K_XL.gguf:4215695776 gemma-4-E4B-it-qat-UD-Q2_K_XL.gguf:3219532192"
M_CANDS[glimmer15-30b]="Muse-Glimmer-1.5-30B-UD-Q4_K_XL.gguf:15686273120"

# Memory available to models: system RAM + dedicated GPU memory
# (on an AMD APU the VRAM carve-out is not part of MemTotal), minus 4 GiB for the OS.
RAM_MIB=$(awk '/^MemTotal:/ { printf "%d", $2 / 1024 }' /proc/meminfo)
VRAM_MIB=0
if [[ "$BACKEND" == "cuda" ]]; then
    VRAM_MIB=$({ nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null || true; } |
        awk '$1 ~ /^[0-9]+$/ { s += $1 } END { printf "%d", s }')
elif [[ "$BACKEND" == "vulkan" ]]; then
    VRAM_MIB=$({ cat /sys/class/drm/card*/device/mem_info_vram_total 2>/dev/null || true; } |
        awk '{ s += $1 } END { printf "%d", s / 1048576 }')
fi
REMAINING_MIB=$(( RAM_MIB + VRAM_MIB - 4096 ))
echo "Memory for models: ${RAM_MIB} MiB RAM + ${VRAM_MIB} MiB GPU (minus 4 GiB for the OS)"
echo

# pick_file <key>  -> prints the chosen file name and its size in MiB
pick_file() {
    local key="$1" var cand file bytes mib need smallest=""
    var="$(tr 'a-z.-' 'A-Z__' <<<"$key")_FILE"
    if [[ -n "${!var:-}" ]]; then
        echo "${!var} 0"
        return
    fi
    for cand in ${M_CANDS[$key]}; do
        file="${cand%%:*}"; bytes="${cand##*:}"
        mib=$(( bytes / 1048576 ))
        need=$(( mib + ${M_OVERHEAD[$key]} ))
        if (( need <= REMAINING_MIB )); then
            echo "$file $mib"
            return
        fi
        smallest="$file $mib"
    done
    echo "$smallest"
}

# download_model <repo> <repo path> <local path>
#   -- returns 0 if the file is new or changed, 1 if unchanged, 2 on failure
download_model() {
    local repo="$1" src="$2" dest="$3"
    local url="https://huggingface.co/$repo/resolve/main/$src"
    local file remote_sha local_sha
    file="$(basename "$dest")"
    mkdir -p "$(dirname "$dest")"

    # HF publishes the LFS SHA-256 in x-linked-etag on the (unfollowed) redirect.
    remote_sha=$(hf_curl -sI "$url" | awk 'tolower($1) == "x-linked-etag:" { gsub(/[\r"]/, "", $2); print $2 }' | tail -1)

    if [[ -f "$dest" ]]; then
        if [[ -z "$remote_sha" ]]; then
            echo "  Can't reach Hugging Face; keeping existing $file."
            return 1
        fi
        if [[ ! -f "$dest.sha256" ]]; then
            echo "  Hashing existing $file (one time)..."
            sha256sum "$dest" | awk '{ print $1 }' >"$dest.sha256"
        fi
        if [[ "$(cat "$dest.sha256")" == "$remote_sha" ]]; then
            echo "  $file is up to date."
            return 1
        fi
        echo "  A newer $file is on Hugging Face - downloading."
    fi

    echo "  Downloading $url"
    # .part is kept on failure so the next run resumes where this one stopped.
    if ! hf_curl -fL -C - --retry 10 --retry-delay 5 --retry-all-errors \
        -o "$dest.part" "$url"; then
        echo "  ERROR: download of $file failed."
        return 2
    fi

    if [[ -n "$remote_sha" ]]; then
        echo "  Verifying SHA-256..."
        local_sha=$(sha256sum "$dest.part" | awk '{ print $1 }')
        if [[ "$local_sha" != "$remote_sha" ]]; then
            echo "  ERROR: checksum mismatch for $file; removing the partial download."
            rm -f "$dest.part"
            return 2
        fi
        echo "$remote_sha" >"$dest.sha256"
    fi
    # rename over the old file: running servers keep the old copy until restarted
    mv -f "$dest.part" "$dest"
    chmod 644 "$dest"
    return 0
}

# graft_qwen4_mtp <local_shard1_path>
#   Apply Unsloth's in-place MTP byte-range patch (MTP/graft_mtp.py) to an
#   existing pre-MTP Qwen4-35B-A3B GGUF so we only download ~0.5 GB instead of
#   re-downloading the ~23 GiB shard 1.
#   Returns: 0 = already patched or patched successfully, 1 = could not patch.
graft_qwen4_mtp() {
    local dest="$1" file src url remote_sha pybin venv="$LLAMA_DIR/.mtp-venv" tmp
    file="$(basename "$dest")"
    # shellcheck disable=SC2059
    src="$(printf "${M_REMOTE[qwen4-35b-a3b]:-%s}" "$file")"
    url="https://huggingface.co/${M_REPO[qwen4-35b-a3b]}/resolve/main/$src"

    remote_sha=$(hf_curl -sI -m 20 "$url" 2>/dev/null |
        awk 'tolower($1) == "x-linked-etag:" { gsub(/[\r"]/, "", $2); print $2 }' | tail -1 || true)
    [[ -n "$remote_sha" ]] || { echo "  Can't reach Hugging Face to check Qwen4 MTP patch."; return 1; }

    if [[ ! -f "$dest.sha256" ]]; then
        echo "  Hashing existing $file (one time)..."
        sha256sum "$dest" | awk '{ print $1 }' >"$dest.sha256"
    fi
    if [[ "$(cat "$dest.sha256")" == "$remote_sha" ]]; then
        echo "  Qwen4 MTP patch is already installed."
        return 0
    fi

    echo "  Applying Unsloth Qwen4 MTP patch in-place (MTP/graft_mtp.py)..."
    # Pick a Python with huggingface_hub (<1.0 avoids httpx stream=True breakage).
    pybin=""
    if [[ -x "$venv/bin/python" ]] && "$venv/bin/python" -c 'import huggingface_hub' >/dev/null 2>&1; then
        pybin="$venv/bin/python"
    elif command -v python3 >/dev/null 2>&1 && python3 -c 'import huggingface_hub' >/dev/null 2>&1; then
        pybin="$(command -v python3)"
    else
        apt_optional python3 python3-venv >/dev/null
        if command -v python3 >/dev/null 2>&1 && python3 -m venv "$venv" >/dev/null 2>&1; then
            if "$venv/bin/pip" install --quiet --upgrade "huggingface_hub<1" >/dev/null 2>&1; then
                pybin="$venv/bin/python"
            fi
        fi
    fi
    if [[ -z "$pybin" ]]; then
        echo "  WARNING: Python3 + huggingface_hub unavailable; cannot run graft_mtp.py."
        return 1
    fi

    tmp="$(mktemp -d)"
    if ! hf_curl -fsL --retry 5 -o "$tmp/graft_mtp.py" \
            "https://huggingface.co/${M_REPO[qwen4-35b-a3b]}/resolve/main/MTP/graft_mtp.py"; then
        echo "  WARNING: could not download MTP/graft_mtp.py."
        rm -rf "$tmp"
        return 1
    fi

    # Stop the server before modifying the mmap'd GGUF file in-place.
    if systemctl is-active --quiet "llama@qwen4-35b-a3b.service"; then
        systemctl stop "llama@qwen4-35b-a3b.service" || true
    fi

    local grc=0
    "$pybin" "$tmp/graft_mtp.py" "$dest" || grc=$?
    rm -rf "$tmp"
    if (( grc != 0 )); then
        echo "  WARNING: graft_mtp.py did not patch $file (exit $grc)."
        return 1
    fi

    local new_sha
    new_sha="$(sha256sum "$dest" | awk '{ print $1 }')"
    echo "$new_sha" >"$dest.sha256"
    if [[ "$new_sha" == "$remote_sha" ]]; then
        echo "  Qwen4 MTP patch applied and verified (SHA-256 matches Hugging Face)."
    else
        echo "  Qwen4 MTP patch applied (SHA-256 updated)."
    fi
    return 0
}

# is_candidate <key> <file>  -- the file is one this script manages (can be updated)
is_candidate() {
    local key="$1" file="$2" cand var
    var="$(tr 'a-z.-' 'A-Z__' <<<"$key")_FILE"
    [[ "${!var:-}" == "$file" ]] && return 0
    for cand in ${M_CANDS[$key]}; do
        [[ "${cand%%:*}" == "$file" ]] && return 0
    done
    return 1
}

# find_installed <key>  -> path of the model file already on disk, or nothing.
# 1) the file named in its config, 2) otherwise any known file for it in
# MODEL_DIR (e.g. downloaded by an older script that wrote no config).
find_installed() {
    local key="$1" conf="$CONF_DIR/$1.conf" p var cand
    if [[ -f "$conf" ]]; then
        p="$(sed -n 's/^MODEL=//p' "$conf" | tr -d '"' | head -1)"
        [[ -n "$p" && -f "$p" ]] && { echo "$p"; return; }
    fi
    var="$(tr 'a-z.-' 'A-Z__' <<<"$key")_FILE"
    [[ -n "${!var:-}" && -f "$MODEL_DIR/${!var}" ]] && { echo "$MODEL_DIR/${!var}"; return; }
    for cand in ${M_CANDS[$key]}; do
        [[ -f "$MODEL_DIR/${cand%%:*}" ]] && { echo "$MODEL_DIR/${cand%%:*}"; return; }
    done
    return 0
}

# port_owner <port>  -> what is listening on the port, or nothing
port_owner() {
    ss -Hltnp "sport = :$1" 2>/dev/null | sed -nE 's/.*users:\(\("([^"]+)",pid=([0-9]+).*/\1 (pid \2)/p' | head -1
}

# Servers from the older installer (llama-<name>.service) use the same ports.
LEGACY_UNITS="$(systemctl list-unit-files 'llama-*.service' --no-legend 2>/dev/null | awk '{ print $1 }' | tr '\n' ' ' || true)"
if [[ -n "${LEGACY_UNITS// /}" ]]; then
    echo "NOTE: units from an older installer exist: $LEGACY_UNITS"
    echo "      They use the same ports (10020-10022). Disable the ones you replace:"
    echo "      sudo systemctl disable --now <unit>"
    echo
fi

# ------------------------------------------------------------
# Three questions, asked once each, over one numbered list of all models:
#   1) which models to download   2) which to run now   3) which start at boot
# A model has the same number in all three lists. Answers: numbers and/or
# names, comma or space separated; "all"; "none"; Enter = the default shown.
# MODELS / RUN_MODELS / BOOT_MODELS in the environment answer a question
# without asking; without a terminal the defaults are used.
# Every running model is stopped, then only the step-2 models are started.
# ------------------------------------------------------------

gib() { awk -v m="$1" 'BEGIN { printf "%.1f", m / 1024 }'; }
num_of() { local i; for i in "${!MODEL_KEYS[@]}"; do [[ "${MODEL_KEYS[$i]}" == "$1" ]] && { echo $(( i + 1 )); return 0; }; done; return 0; }
HAVE_TTY=0; { : </dev/tty; } 2>/dev/null && HAVE_TTY=1
MODEL_MEM_MIB=$REMAINING_MIB

# What every model is now: file on disk (or the file a download would get),
# its size, running or not, autostart or not.
declare -A M_PATH M_FILE M_MIB M_STATE M_BOOT
for key in "${MODEL_KEYS[@]}"; do
    p="$(find_installed "$key")"
    if [[ -n "$p" ]]; then
        M_PATH[$key]="$p"; M_FILE[$key]="$(basename "$p")"
        bytes=$(stat -c %s "$p")
        # Include extra shard files in total size (exclude mmproj, already in M_OVERHEAD).
        for extra in ${M_EXTRA[$key]:-}; do
            ep="${extra##*|}"
            [[ "$ep" == *mmproj* || ! -f "$ep" ]] && continue
            bytes=$(( bytes + $(stat -c %s "$ep") ))
        done
        M_MIB[$key]=$(( bytes / 1048576 ))
    else
        read -r f mib < <(pick_file "$key")
        M_PATH[$key]=""; M_FILE[$key]="$f"; M_MIB[$key]="$mib"
    fi
    M_STATE[$key]=stopped; systemctl is-active --quiet "llama@$key.service" && M_STATE[$key]=running
    M_BOOT[$key]=off;      systemctl is-enabled --quiet "llama@$key.service" 2>/dev/null && M_BOOT[$key]=on
done

size_of() { [[ "${M_MIB[$1]}" -gt 0 ]] && echo "$(gib "${M_MIB[$1]}") GiB" || echo "?"; }
need_mib() { echo $(( ${M_MIB[$1]} + ${M_OVERHEAD[$1]} )); }

# parse_models <answer>  -> the chosen keys, one per line, in list order.
# Only keys in ALLOWED (assoc array) may be chosen; returns 1 on bad input.
declare -A ALLOWED
ALLOWED_WHY=""
parse_models() {
    local tok key toks=()
    local -A got=()
    read -ra toks <<<"${1//,/ }"
    for tok in "${toks[@]}"; do
        tok="${tok,,}"
        case "$tok" in
            none) continue ;;
            all)  for key in "${!ALLOWED[@]}"; do got[$key]=1; done; continue ;;
        esac
        if [[ "$tok" =~ ^[0-9]+$ ]] && (( 10#$tok >= 1 && 10#$tok <= ${#MODEL_KEYS[@]} )); then
            key="${MODEL_KEYS[10#$tok - 1]}"
        elif [[ -n "${M_REPO[$tok]:-}" ]]; then
            key="$tok"
        else
            echo "  '$tok' is not a number from the list." >&2
            return 1
        fi
        if [[ -z "${ALLOWED[$key]:-}" ]]; then
            echo "  $(num_of "$key")) $key can't be chosen here: $ALLOWED_WHY" >&2
            return 1
        fi
        got[$key]=1
    done
    for key in "${MODEL_KEYS[@]}"; do
        [[ -n "${got[$key]:-}" ]] && echo "$key"
    done
    return 0
}

# choose <env value> <default keys> <prompt>  -> sets PICK (array of keys)
choose() {
    local envval="$1" default="$2" prompt="$3" answer out="" k nums=""
    for k in $default; do nums+="${nums:+,}$(num_of "$k")"; done
    if [[ -n "$envval" ]]; then
        out="$(parse_models "$envval")" || { echo "ERROR: can't use '$envval' here."; exit 1; }
        echo "$prompt $envval  (from the environment)"
    elif (( ! HAVE_TTY )); then
        out="$(printf '%s\n' $default)"
        echo "$prompt ${nums:-none}  (no terminal - default)"
    else
        while :; do
            read -rp "$prompt [Enter = ${nums:-none}]: " answer </dev/tty || answer=""
            if [[ -z "${answer// /}" ]]; then
                out="$(printf '%s\n' $default)"
                break
            fi
            out="$(parse_models "$answer")" && break
        done
    fi
    PICK=()
    [[ -n "$out" ]] && mapfile -t PICK <<<"$out"
    return 0
}

ROW="  %4s  %-18s %9s  %-22s %s\n"

# ---- Step 1: download ------------------------------------------------
DISK_MIB="$(df -Pm "$MODEL_DIR" 2>/dev/null | awk 'NR == 2 { print $4 }')"
echo "Step 1 of 3 - Download"
echo "  Free disk in $MODEL_DIR: $(gib "${DISK_MIB:-0}") GiB"
echo "  Models already downloaded are checked for updates afterwards (asked, default No)."
echo
printf "$ROW" "#" MODEL SIZE "ON DISK" DESCRIPTION
DEF_DL=""
ALLOWED=(); ALLOWED_WHY=""
for key in "${MODEL_KEYS[@]}"; do
    ALLOWED[$key]=1
    if [[ -n "${M_PATH[$key]}" ]]; then
        status="yes"
    elif [[ -f "$MODEL_DIR/${M_FILE[$key]}.part" ]]; then
        status="partial (resumes)"; DEF_DL+=" $key"
    else
        status="-"
        [[ -f "$CONF_DIR/$key.conf" ]] && DEF_DL+=" $key"   # config left, file deleted
    fi
    printf "$ROW" "$(num_of "$key"))" "$key" "$(size_of "$key")" "$status" "${M_DESC[$key]}"
done
echo
choose "${MODELS:-}" "$DEF_DL" "Download which models?"
declare -A WANT_DL
NEW_MIB=0
for key in "${PICK[@]}"; do
    [[ -n "${M_PATH[$key]}" ]] && continue          # already here (updated anyway)
    WANT_DL[$key]=1
    NEW_MIB=$(( NEW_MIB + ${M_MIB[$key]} ))
done
if [[ -n "${DISK_MIB:-}" ]] && (( NEW_MIB > DISK_MIB )); then
    echo "  WARNING: these downloads need ~$(gib "$NEW_MIB") GiB, only $(gib "$DISK_MIB") GiB is free."
fi
echo

# Models that can be run / started at boot: downloaded, or about to be.
ALLOWED=()
ALLOWED_WHY="it is not downloaded (choose it in step 1)."
AVAIL=()
for key in "${MODEL_KEYS[@]}"; do
    if [[ -n "${M_PATH[$key]}" || -n "${WANT_DL[$key]:-}" ]]; then
        ALLOWED[$key]=1; AVAIL+=("$key")
    fi
done

# ---- Step 2: run now -------------------------------------------------
echo "Step 2 of 3 - Run now"
FREE_NOW_MIB="$(awk '/^MemAvailable:/ { printf "%d", $2 / 1024 }' /proc/meminfo)"
echo "  Memory: RAM $(gib "$RAM_MIB") GiB + GPU $(gib "$VRAM_MIB") GiB - 4 GiB for the OS"
echo "          = $(gib "$MODEL_MEM_MIB") GiB for models   (RAM free right now: $(gib "$FREE_NOW_MIB") GiB)"
echo "  All running models are stopped first; only the ones chosen here are started."
echo
if (( ${#AVAIL[@]} == 0 )); then
    echo "  No models are downloaded or chosen - nothing to run."
    RUN_PICK=(); BOOT_PICK=()
else
    printf "$ROW" "#" MODEL NEEDS "NOW" "PORT"
    DEF_RUN=""
    for key in "${AVAIL[@]}"; do
        now="${M_STATE[$key]}"; [[ -n "${WANT_DL[$key]:-}" ]] && now="new download"
        { [[ "${M_STATE[$key]}" == running ]] || [[ -n "${WANT_DL[$key]:-}" ]]; } && DEF_RUN+=" $key"
        printf "$ROW" "$(num_of "$key"))" "$key" "$(gib "$(need_mib "$key")") GiB" "$now" "${M_PORT[$key]}"
    done
    echo
    while :; do
        choose "${RUN_MODELS:-}" "$DEF_RUN" "Run which models now?"
        RUN_PICK=("${PICK[@]}")
        total=0
        for key in "${RUN_PICK[@]}"; do total=$(( total + $(need_mib "$key") )); done
        echo "  Total: ~$(gib "$total") GiB of $(gib "$MODEL_MEM_MIB") GiB"
        (( total <= MODEL_MEM_MIB )) && break
        echo "  WARNING: that is more memory than this machine has for models."
        [[ -z "${RUN_MODELS:-}" ]] && (( HAVE_TTY )) && ask_yn "  Choose again?" Y && continue
        break
    done
    echo

    # ---- Step 3: start on boot -------------------------------------------
    echo "Step 3 of 3 - Start on boot"
    echo
    printf "$ROW" "#" MODEL NEEDS "BOOT NOW" ""
    DEF_BOOT=""
    for key in "${AVAIL[@]}"; do
        boot="${M_BOOT[$key]}"; [[ -n "${WANT_DL[$key]:-}" ]] && boot="new download"
        { [[ "${M_BOOT[$key]}" == on ]] || [[ -n "${WANT_DL[$key]:-}" ]]; } && DEF_BOOT+=" $key"
        printf "$ROW" "$(num_of "$key"))" "$key" "$(gib "$(need_mib "$key")") GiB" "$boot" ""
    done
    echo
    choose "${BOOT_MODELS:-}" "$DEF_BOOT" "Start which models on boot?"
    BOOT_PICK=("${PICK[@]}")
    total=0
    for key in "${BOOT_PICK[@]}"; do total=$(( total + $(need_mib "$key") )); done
    (( total > MODEL_MEM_MIB )) && echo "  WARNING: together they need ~$(gib "$total") GiB; $(gib "$MODEL_MEM_MIB") GiB is available."
    echo
fi
declare -A WANT_RUN WANT_BOOT
for key in "${RUN_PICK[@]}";  do WANT_RUN[$key]=1;  done
for key in "${BOOT_PICK[@]}"; do WANT_BOOT[$key]=1; done

# ---- Check downloaded models for newer files, ask before updating ------
# file_outdated <repo> <repo path> <local path>  -- 0 if Hugging Face has a different file
file_outdated() {
    local url="https://huggingface.co/$1/resolve/main/$2" dest="$3" remote_sha
    [[ -f "$dest" ]] || return 0
    remote_sha=$(hf_curl -sI -m 20 "$url" 2>/dev/null | awk 'tolower($1) == "x-linked-etag:" { gsub(/[\r"]/, "", $2); print $2 }' | tail -1 || true)
    [[ -n "$remote_sha" ]] || return 1             # can't tell: treat as current
    if [[ ! -f "$dest.sha256" ]]; then
        echo "  Hashing existing $(basename "$dest") (one time)..." >&2
        sha256sum "$dest" | awk '{ print $1 }' >"$dest.sha256"
    fi
    [[ "$(cat "$dest.sha256")" != "$remote_sha" ]]
}
# managed <key>  -- an existing model file this script may update
managed() {
    local p="${M_PATH[$1]}"
    [[ -n "$p" ]] && is_candidate "$1" "$(basename "$p")" && [[ "$(dirname "$p")" == "$MODEL_DIR" ]]
}
declare -A WANT_UPD
OUTDATED=()
if [[ "$UPGRADE_MODELS" != "0" ]]; then
    echo "Checking downloaded models for updates..."
    for key in "${AVAIL[@]}"; do
        managed "$key" || continue
        old=0
        # shellcheck disable=SC2059
        if file_outdated "${M_REPO[$key]}" "$(printf "${M_REMOTE[$key]:-%s}" "$(basename "${M_PATH[$key]}")")" "${M_PATH[$key]}"; then
            old=1
        fi
        for extra in ${M_EXTRA[$key]:-}; do
            if [[ -f "${extra##*|}" ]] && file_outdated "${M_REPO[$key]}" "${extra%%|*}" "${extra##*|}"; then old=1; fi
        done
        if (( old )); then OUTDATED+=("$key"); fi
    done
    if (( ${#OUTDATED[@]} == 0 )); then
        echo "  All downloaded models are up to date."
    else
        echo "  Newer files on Hugging Face for:"
        for key in "${OUTDATED[@]}"; do
            printf "    %-18s %9s  https://huggingface.co/%s/commits/main\n" "$key" "$(size_of "$key")" "${M_REPO[$key]}"
        done
        if [[ "$UPGRADE_MODELS" == "1" ]] || ask_yn "  Download these updates now?" N; then
            for key in "${OUTDATED[@]}"; do WANT_UPD[$key]=1; done
        else
            echo "  Keeping the current files. Update later with: sudo $0 --upgrade-models"
        fi
    fi
    echo
fi

# ---- Download / update + configure -----------------------------------
# Running servers keep serving while files download (new files are renamed
# over the old ones); they are all stopped afterwards.
READY=()
for key in "${AVAIL[@]}"; do
    if [[ -n "${M_PATH[$key]}" ]]; then
        model_path="${M_PATH[$key]}"; mode=update
    else
        model_path="$MODEL_DIR/${M_FILE[$key]}"; mode=new
    fi
    file="$(basename "$model_path")"
    echo "== $key"

    rc=0
    if [[ "$mode" == "update" ]] && ! is_candidate "$key" "$file"; then
        echo "  $file is a custom model file - not checked for updates."
        rc=1
    elif [[ "$mode" == "update" && "$(dirname "$model_path")" != "$MODEL_DIR" ]]; then
        echo "  $model_path is outside $MODEL_DIR - not checked for updates."
        rc=1
    elif [[ "$mode" == "update" && "$key" == "qwen4-35b-a3b" ]]; then
        # Try Unsloth's ~0.5 GB in-place MTP patch before falling back to a full
        # ~23 GiB shard-1 re-download.
        if graft_qwen4_mtp "$model_path"; then
            rc=0
        elif [[ -n "${WANT_UPD[$key]:-}" ]]; then
            echo "  Falling back to full download of $file..."
            # shellcheck disable=SC2059
            src="$(printf "${M_REMOTE[$key]:-%s}" "$file")"
            download_model "${M_REPO[$key]}" "$src" "$model_path" || rc=$?
        else
            echo "  Keeping the current file (re-run with --upgrade-models to re-download)."
            rc=1
        fi
    elif [[ "$mode" == "update" && -z "${WANT_UPD[$key]:-}" ]]; then
        if [[ " ${OUTDATED[*]} " == *" $key "* ]]; then
            echo "  Update available - keeping the current file (--upgrade-models to update)."
        else
            echo "  Installed file kept (no update downloaded)."
        fi
        rc=1
    else
        [[ "$mode" == "update" ]] && echo "  Updating..."
        # shellcheck disable=SC2059
        src="$(printf "${M_REMOTE[$key]:-%s}" "$file")"
        download_model "${M_REPO[$key]}" "$src" "$model_path" || rc=$?
    fi
    # Extra files (e.g. vision projector) - only for files this script manages.
    if (( rc != 2 )) && [[ -n "${M_EXTRA[$key]:-}" ]] && is_candidate "$key" "$file"; then
        for extra in ${M_EXTRA[$key]}; do
            # an existing extra file is only replaced when this model's update was accepted
            [[ "$mode" == "update" && -z "${WANT_UPD[$key]:-}" && -f "${extra##*|}" ]] && continue
            xrc=0
            download_model "${M_REPO[$key]}" "${extra%%|*}" "${extra##*|}" || xrc=$?
            if (( xrc == 2 )) && [[ ! -f "${extra##*|}" ]]; then
                rc=2                        # the server can't start without it
            fi
        done
    fi
    if (( rc == 2 )); then
        if [[ "$mode" == "new" ]]; then
            echo "  Skipping $key (download failed). Re-run the script to retry."
            echo
            continue
        fi
        echo "  Update failed - keeping the installed file. Re-run the script to retry."
    fi
    if [[ ! -f "$model_path" ]]; then
        echo "  Skipping $key ($model_path missing)."
        echo
        continue
    fi

    conf="$CONF_DIR/$key.conf"
    # Keep hand edits: only write the config for a new install (or when the
    # config points at a different file than the one just downloaded).
    if [[ ! -f "$conf" ]] || ! grep -qxE "MODEL=\"?$model_path\"?" "$conf"; then
        cat >"$conf" <<EOF
# llama.cpp server config, used by llama@$key.service
# Edit, then apply with: llama-start $key
MODEL=$model_path
ALIAS=$key
PORT=${M_PORT[$key]}
ARGS="${M_ARGS[$key]}"
EOF
        echo "  Wrote service config $conf (unit llama@$key)."
    elif [[ "$key" == "qwen4-35b-a3b" ]]; then
        if (( LLAMA_HAS_MTP )); then
            if ! grep -q -- '--spec-type' "$conf" && ! grep -q '# no-mtp' "$conf"; then
                sed -i -E 's|^ARGS="(.*)"$|ARGS="\1 --spec-type draft-mtp --spec-draft-n-max 2"|' "$conf"
                echo "  Enabled Qwen4 MTP in $conf (--spec-type draft-mtp --spec-draft-n-max 2)."
            fi
        else
            echo "  NOTE: installed llama-server lacks --spec-type (MTP); upgrade llama.cpp (--upgrade-llama) to enable Qwen4 MTP."
        fi
    fi

    # At boot, load chat models after the embedding server, so llama.cpp's
    # automatic GPU fitting sees the memory the embedder already uses.
    if [[ "$key" != "qwen3-embed-4b" ]]; then
        mkdir -p "/etc/systemd/system/llama@$key.service.d"
        cat >"/etc/systemd/system/llama@$key.service.d/order.conf" <<'EOF'
[Unit]
After=llama@qwen3-embed-4b.service
EOF
    fi
    systemctl daemon-reload

    if [[ -n "${WANT_BOOT[$key]:-}" ]]; then
        systemctl enable "llama@$key.service" >/dev/null 2>&1
        echo "  Start on boot: on"
    else
        systemctl disable "llama@$key.service" >/dev/null 2>&1 || true
        echo "  Start on boot: off"
    fi
    READY+=("$key")
    echo
done

# ---- Stop everything, start the step-2 models -------------------------
echo "Stopping all running models..."
STOPPED_ANY=0
STOP_UNITS="$(systemctl list-units 'llama@*.service' 'llama-*.service' --state=active --no-legend --plain 2>/dev/null |
    awk '$1 != "llama-watchdog.service" { print $1 }' | tr '\n' ' ')"
if [[ -n "${STOP_UNITS// /}" ]]; then
    # shellcheck disable=SC2086
    systemctl stop $STOP_UNITS || true
    echo "  Stopped: $STOP_UNITS"
    STOPPED_ANY=1
fi
if pgrep -x llama-server >/dev/null; then
    pkill -x llama-server || true
    for _ in $(seq 1 30); do pgrep -x llama-server >/dev/null || break; sleep 1; done
    pkill -9 -x llama-server 2>/dev/null || true
    echo "  Stopped manually started llama-server processes."
    STOPPED_ANY=1
fi
(( STOPPED_ANY )) || echo "  (none were running)"
echo

STARTED=()
for key in "${READY[@]}"; do
    [[ -n "${WANT_RUN[$key]:-}" ]] || continue
    if owner="$(port_owner "${M_PORT[$key]}")" && [[ -n "$owner" ]]; then
        echo "Not starting $key: port ${M_PORT[$key]} is in use by $owner."
        continue
    fi
    echo "Starting llama@$key (port ${M_PORT[$key]}) ..."
    systemctl reset-failed "llama@$key.service" 2>/dev/null || true
    if ! systemctl start "llama@$key.service"; then
        echo "  WARNING: could not start it - check: llama-logs $key"
        continue
    fi
    STARTED+=("$key")
    if wait_healthy "${M_PORT[$key]}" 600 "llama@$key.service"; then
        echo "  Ready on port ${M_PORT[$key]}."
    else
        echo "  WARNING: not healthy yet - check: llama-logs $key"
    fi
done
(( ${#STARTED[@]} == 0 )) && echo "No models were started (start one later with: llama-start <name>)."
echo

# Report any model that is still running more than once (e.g. started by hand
# or by another installer while this ran), and how to fix it.
if ! DUPS="$(llama-guard dups)"; then
    echo "WARNING: the same model is running more than once (double the memory):"
    echo "$DUPS"
    echo "  Keep one copy of each, stop the rest:  sudo llama-guard stop-dups   (preview: --dry-run)"
    echo
fi

# ------------------------------------------------------------
# Firewall: allow RFC1918 LAN + Tailscale, block everyone else
#
# llama-server has no auth by default, so binding to 0.0.0.0 is only
# safe if the firewall limits who can reach it.
#   10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16  RFC1918 private LAN
#   100.64.0.0/10                               Tailscale (CGNAT range)
# Rules are scoped to the llama-server port range only and never change
# ufw's default policy or enable it, so SSH access can't be locked out.
# ------------------------------------------------------------

echo
echo "[10/10] Configuring firewall for LAN + Tailscale access"
echo "------------------------------------------------------------"

LLAMA_PORTS="10020:10039"
ALLOWED_CIDRS=(10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 100.64.0.0/10)

if command -v ufw >/dev/null 2>&1; then
    # Allow rules first: ufw matches top-down, so insert at position 1 when rules
    # already exist so a new allow rule can never land below an existing deny.
    UFW_HAS_RULES=0
    ufw status numbered 2>/dev/null | grep -q '^\[ *1\]' && UFW_HAS_RULES=1
    ufw_allow() {
        if (( UFW_HAS_RULES )); then
            ufw insert 1 allow "$@" >/dev/null
        else
            ufw allow "$@" >/dev/null
            UFW_HAS_RULES=1
        fi
    }
    for cidr in "${ALLOWED_CIDRS[@]}"; do
        ufw_allow from "$cidr" to any port "$LLAMA_PORTS" proto tcp \
            comment "llama-server $cidr"
    done
    # Tailscale interface (also covers IPv6 tailnet addresses).
    ufw_allow in on tailscale0 to any port "$LLAMA_PORTS" proto tcp \
        comment "llama-server tailscale0"
    # Everyone else is denied on these ports.
    ufw deny "$LLAMA_PORTS"/tcp comment "llama-server deny public" >/dev/null

    if ufw status | grep -q "^Status: active"; then
        echo "ufw is active; rules applied for ports $LLAMA_PORTS."
    else
        echo "WARNING: ufw is installed but INACTIVE, so these rules are not enforced yet."
        echo "llama-server on 0.0.0.0 is reachable from any network this host is on."
        echo "Enable it once you've confirmed SSH is allowed:"
        echo "  sudo ufw allow OpenSSH && sudo ufw enable"
    fi
else
    echo "WARNING: ufw not found; no firewall rules were added."
    echo "llama-server on 0.0.0.0 is reachable from any network this host is on."
    echo "Install ufw (sudo apt-get install ufw) and re-run this script."
fi

# ------------------------------------------------------------
# Finished
# ------------------------------------------------------------

HOST_IP="$(hostname -I | awk '{print $1}')"

BUILD_NOTE=""; (( REBUILT )) && BUILD_NOTE=", rebuilt"
echo
echo "=============================================="
echo " llama.cpp is installed ($BACKEND, $LLAMA_COMMIT$BUILD_NOTE)"
echo "=============================================="
echo
echo "Source:   $LLAMA_DIR"
echo "Models:   $MODEL_DIR"
echo "Configs:  $CONF_DIR"
echo
llama-status || true
echo
echo "----------------------------------------------"
echo "Commands"
echo "----------------------------------------------"
echo "  llama-start <name>|all        start / restart (applies config edits)"
echo "  llama-stop  [name]            stop one, or all when no name is given"
echo "  llama-status                  state, health, memory"
echo "  llama-logs  <name>            follow the log"
echo "  llama-autostart <name> on|off start at boot or not"
echo "  llama-remove [--purge] <name> stop + never autostart (--purge: delete its config too)"
echo "  llama-enable [--no-start] <name>  undo llama-remove / a mask: autostart on + start"
if [[ "$BACKEND" == "cuda" ]]; then
    echo "  nvidia-smi / nvtop            GPU usage"
elif [[ "$BACKEND" == "vulkan" ]]; then
    echo "  nvtop / radeontop / intel_gpu_top   GPU usage"
fi
echo
echo "Add your own model: copy a .conf in $CONF_DIR, change MODEL/ALIAS/PORT"
echo "(use 10020-10039 for LAN access), then: llama-start <name>"
echo
echo "----------------------------------------------"
echo "Test commands for the running models"
echo "(OpenAI-compatible API; model name = alias)"
echo "----------------------------------------------"
HOST_IP="${HOST_IP:-127.0.0.1}"
# If global.conf requires an API key, add: -H 'Authorization: Bearer <key>'
NEED_KEY=0
grep -qE '^GLOBAL_ARGS=.*--api-key' "$CONF_ROOT/global.conf" 2>/dev/null && NEED_KEY=1
AUTH_LINE=""
(( NEED_KEY )) && AUTH_LINE="    -H 'Authorization: Bearer <your-api-key>' \\"

TESTED=0
for conf in "$CONF_DIR"/*.conf; do
    [[ -e "$conf" ]] || continue
    name=$(basename "$conf" .conf)
    systemctl is-active --quiet "llama@$name.service" || continue
    port=$(sed -n 's/^PORT=//p' "$conf" | tr -d '"')
    alias=$(sed -n 's/^ALIAS=//p' "$conf" | tr -d '"')
    alias="${alias:-$name}"
    args=$(sed -n 's/^ARGS=//p' "$conf")
    TESTED=1

    echo
    if [[ "$args" == *--embedding* ]]; then
        echo "# $alias  (embeddings, port $port)"
        echo "curl -s http://$HOST_IP:$port/v1/embeddings \\"
        echo "    -H 'Content-Type: application/json' \\"
        [[ -n "$AUTH_LINE" ]] && echo "$AUTH_LINE"
        echo "    -d '{\"model\":\"$alias\",\"input\":\"Hello world\"}' | jq '.data[0].embedding | length'"
        echo "# (Qwen3-Embedding: prefix queries, not documents, with"
        echo "#  \"Instruct: <task>\\nQuery: <text>\" for best retrieval.)"
    elif [[ "$args" == *--rerank* ]]; then
        echo "# $alias  (reranker, port $port)"
        echo "curl -s http://$HOST_IP:$port/v1/rerank \\"
        echo "    -H 'Content-Type: application/json' \\"
        [[ -n "$AUTH_LINE" ]] && echo "$AUTH_LINE"
        echo "    -d '{\"model\":\"$alias\",\"query\":\"What is a panda?\",\"documents\":[\"hi\",\"The giant panda is a bear native to China.\"]}' \\"
        echo "    | jq '.results'"
    else
        echo "# $alias  (chat, port $port)"
        echo "curl -s http://$HOST_IP:$port/v1/chat/completions \\"
        echo "    -H 'Content-Type: application/json' \\"
        [[ -n "$AUTH_LINE" ]] && echo "$AUTH_LINE"
        echo "    -d '{\"model\":\"$alias\",\"messages\":[{\"role\":\"user\",\"content\":\"Say hello in one short sentence.\"}],\"max_tokens\":256,\"chat_template_kwargs\":{\"enable_thinking\":false}}' \\"
        echo "    | jq -r '.choices[0].message.content'"
    fi
done

if (( TESTED )); then
    echo
    echo "# Thinking models: drop \"chat_template_kwargs\" to let them reason first."
    echo "# List what a server exposes:  curl -s http://$HOST_IP:<port>/v1/models | jq"
else
    echo
    echo "No model servers are running. Start one with: llama-start <name>|all"
fi
command -v tailscale >/dev/null 2>&1 && echo "Tailscale IP: $(tailscale ip -4 2>/dev/null | head -1)" || true

if [[ -f /var/run/reboot-required ]]; then
    echo
    echo "*** A reboot is required to finish driver/kernel updates: sudo reboot ***"
fi
echo
