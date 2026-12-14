#!/usr/bin/env bash
# ==============================================================================
#  install_ai_ubuntu_llama_ccp.sh
#  Christopher Gray  |  Version: 0.3.6  |  Updated: 12/13/2026
#
#  ONE llama.cpp installer for Ubuntu / Debian (incl. Raspberry Pi OS 64-bit).
#  Merges and replaces:
#    install_llama_cpp.sh                        (generic NVIDIA/AMD/CPU   v0.1.7)
#    install_llama_cpp_amd_strix_ubuntu26.04.sh  (Strix Halo / Vulkan      v0.0.9)
#    install_llama_cpp_nvidia_ubuntu_24.04.sh    (RTX 5080 / CUDA          v0.0.5)
#    llamacpp_install_dgx.sh                     (DGX Spark GB10 + NeMo ASR v0.1.0)
#
#  Platform (auto-detected)                 Backend  Notes
#  ---------------------------------------  -------  ----------------------------------
#  NVIDIA DGX Spark (GB10, aarch64)         CUDA     sm_121, unified memory, opt. NeMo ASR
#  NVIDIA RTX 2070 ... RTX 5080 (+ others)  CUDA     Turing sm_75 -> Blackwell sm_120
#  AMD Strix Halo (Ryzen AI Max / Max+)     Vulkan   Mesa RADV, model lives in GTT memory
#  AMD Ryzen AI 9 HX (PRO) 370              Vulkan   Radeon 890M (RDNA 3.5), Mesa >= 24.1
#  AMD Ryzen 6000 mini PC (6900HX etc.)     Vulkan   Radeon 680M (RDNA 2)
#  Intel Core i7 / other x86 CPUs           CPU      native AVX2/AVX-512 (Arc/Xe: --backend vulkan)
#  Raspberry Pi 4 / 5 (64-bit OS)           CPU      ARM NEON, fewer build jobs, small context
#  Anything without a usable GPU            CPU      native build for this CPU
#
#  Update yourself:
#    curl -fsSL -o 'install_ai_ubuntu_llama_ccp.sh' 'https://raw.githubusercontent.com/c2theg/ai/refs/heads/main/install_ai_ubuntu_llama_ccp.sh' && chmod u+x install_ai_ubuntu_llama_ccp.sh
#
#  Usage (run as your NORMAL user; it uses sudo where needed):
#    ./install_ai_ubuntu_llama_ccp.sh                  install + build. Re-runs skip the build.
#    ./install_ai_ubuntu_llama_ccp.sh --update         pull the latest llama.cpp and rebuild
#    ./install_ai_ubuntu_llama_ccp.sh --download       also download models: menu (no terminal: the suggested one)
#    ./install_ai_ubuntu_llama_ccp.sh --model qwen4-35b-a3b,qwen3-embed-4b   download these catalog models
#    ./install_ai_ubuntu_llama_ccp.sh --asr            (NVIDIA) also set up NeMo ASR in Docker
#    ./install_ai_ubuntu_llama_ccp.sh --backend vulkan force a backend (cuda | vulkan | cpu)
#    ./install_ai_ubuntu_llama_ccp.sh --detect         show what was detected, change nothing
#    ./install_ai_ubuntu_llama_ccp.sh --list-models    show the model catalog
#    ./install_ai_ubuntu_llama_ccp.sh --health         probe running servers (10020-10049)
#    ./install_ai_ubuntu_llama_ccp.sh --start          model selector only (same as llama-start)
#    ./install_ai_ubuntu_llama_ccp.sh --boot           boot-set selector only (same as llama-boot)
#    ./install_ai_ubuntu_llama_ccp.sh --no-menu        don't show the selector at the end
#    ./install_ai_ubuntu_llama_ccp.sh --asr-start | --asr-stop
#
#  Environment overrides:
#    MODEL_DIR=/opt/ai/models   LLAMA_DIR=~/llama.cpp   LOG_DIR=/var/log/ai
#    LLAMA_REF=b6500            pin a llama.cpp tag/commit (default: latest master)
#    PLATFORM=rpi|cpu|...       skip detection (see --detect for names)
#    CTX=8192 NGL=0 JOBS=2      context size, GPU layers, parallel build jobs
#    CUDA_ARCH=86               CUDA arch (default: native GPU; 121 on DGX Spark)
#    LLM_REPO=org/repo LLM_FILE=x.gguf LLM_ALIAS=name LLM_PORT=10020   custom --download
#    HF_TOKEN=...               for gated Hugging Face repos
#    BOOT_UNITS="qwen4-35b-a3b" systemd units to enable at boot (default: none; use llama-boot)
#    NO_UPGRADE=1  NO_FIREWALL=1  ALLOW_CUDA_132=1  NO_WATCHDOG=1
#    EMBED_UB=4096 EMBED_NP=1 EMBED_CTX=8192 EMBED_FA=on EMBED_SLEEP=1800   embedding server batch / slots / idle sleep
#                               (default: never sleeps) (Vulkan defaults shown;
#                               CUDA/CPU default to 8192 / 2 / 16384). Re-run the installer, then restart the unit.
#
#  After install:
#    ./download_llama_cpp_models.sh /opt/ai/models   download the model set (the installer
#                                  prints this as the NEXT STEP), then re-run this installer
#                                  (fast: skips the build) to create a systemd unit per model
#    ~/run-llama.sh                pick a model, chat in the terminal
#    ~/llama-server.sh             pick a model, OpenAI-compatible server on :10020
#    llama-add-service <alias> <model.gguf> <port> [flags]   create a systemd unit
#    sudo systemctl start llama-<alias>    |  journal: tail -f /var/log/ai/llama-<alias>.log
#    llama-stop [alias]            stop all / one llama-server (units + manual)
#    llama-watchdog [--list|--dry-run]  restarts a llama-server whose GPU device was lost or ran out of memory (runs
#                                  every minute from llama-watchdog.timer; log: /var/log/ai/llama-watchdog.log)
#    llama-status                  per-instance GPU / VRAM / GTT / RAM use (+ duplicate-model warning)
#    llama-test [alias...]         send "hi" to every running model: OK / SLOW / LOADING / BUSY (overloaded) /
#                                  TIMEOUT / ERROR / CRASHED / FAILED, + memory pressure and the log lines of each test
#    llama-restart [alias...]      restart every model being served (running, starting or failed; units + manual),
#                                  stopping all first, then starting one at a time. --list, -y, --test
#    llama-guard check <model.gguf>  is this model already served? (units, llama-start and
#                                  ~/llama-server.sh and a hand-typed llama-server refuse a 2nd copy;
#                                  LLAMA_ALLOW_DUP=1 overrides)
#    llama-status --stop-dups [--yes]  stop the extra copies (keeps the enabled-unit copy, else oldest;
#                                  --dry-run shows the plan only)
#    Models, in three separate steps:
#    llama-download [name...]      1. menu: tick catalog models, Enter downloads them + creates their units
#                                     (not started, not enabled). --list: sizes and what is on disk
#    llama-start [alias...]        2. menu: tick the models to run NOW, Enter starts/stops them, shows ports
#                                     (shown at the end of every interactive run; never changes the boot set)
#    llama-boot [alias...]         3. menu: tick the models to start at BOOT, Enter enables/disables them
#                                     (never starts or stops anything; --off <alias>, --none, --list;
#                                     refuses two copies of one model, flags the other installer's llama@ units)
#
#  Ports 10020-10049 are opened to RFC1918 LAN + Tailscale only (ufw).
#
# ── Changelog ─────────────────────────────────────────────────────────────────
# v0.3.2  12/13/2026 New llama-test: sends "hi" (PROMPT=...) to every running model, one at a time (chat models
#                    via /v1/chat/completions, embedding models via /v1/embeddings) and tells overload from
#                    breakage: shows GTT / VRAM / RAM / swap use and recent kernel OOM / amdgpu errors first, the
#                    busy slots before each request, and the error lines the server logged during it. Exit 1 if
#                    any model is not OK. New llama-restart: restarts all models being served (or the ones named),
#                    hand-started servers too (same command line, environment and log); stops everything first,
#                    then starts one at a time waiting for /health, and resets llama-watchdog's log offset so old
#                    errors don't trigger a second restart. --test runs llama-test afterwards.
#                    Removed catalog model qwen-35b-a3b (Qwen3.6-35B-A3B-UD-Q4_K_XL, :10024). Suggested model is now
#                    qwen-35b-a3b-q6 on Strix Halo, qwen3-30b-a3b on 24 GB NVIDIA / 64 GB AMD APU / 48 GB CPU boxes.
#                    New catalog model qwen4-35b-a3b on :10026 (unsloth/Qwen4-35B-A3B-GGUF, UD-Q4_K_XL in 2 files,
#                    ~36 GB) with MTP speculative decoding: -md mtp-Qwen4-35B-A3B-Q4_K.gguf --spec-type draft-mtp
#                    --spec-draft-n-max 3 (draft head from the repo's MTP/ folder, downloaded with it). llama-download
#                    handles models of several files (CATALOG_FILES). llama-add-service drops -md if the head is
#                    missing (built-in MTP layer) and all MTP flags on a llama.cpp without --spec-type. Port range
#                    is now 10020-10049 (ufw rules for 10020-10039 are replaced). mtp-*/dflash-* files get no unit.
#                    Removed catalog models qwen-9b (Qwen3.5-9B), qwen-27b (Qwen3.8-27B), gemma4-26b-a4b
#                    (gemma-4-26B-A4B-it-UD-Q4_K_XL) and gemma4-31b (gemma-4-31B-it-qat). Suggested model on an
#                    8-11 GB NVIDIA card is now qwen3-4b, on 12-23 GB gemma4-12b; on a 24-63 GB AMD APU gemma4-12b.
#                    Every model silently ran on the CPU on a Strix Halo: AMD's amdgpu-install 6.4 put its older
#                    libdrm_amdgpu (/opt/amdgpu) ahead of Ubuntu 26.04's, and Mesa 26.2 RADV fails with it
#                    ("amdgpu_query_sw_info ... failed", only llvmpipe). The installer now detects that and, when the
#                    distro's libdrm is proven to fix it, moves /etc/ld.so.conf.d/*amdgpu* to /root/amdgpu-ldconf-backup
#                    (NO_LIBDRM_FIX=1 only warns). llama-status warns when servers use no GPU memory.
#                    llama-restart / llama-test now handle the other installer's llama@<name> units (port from
#                    /etc/llama.cpp/models/<name>.conf, errors from the journal) instead of reporting a false UP,
#                    report crash loops, and llama-test tests rerankers via /v1/rerank.
#                    One owner per model: REMOVED_MODELS never get a unit again (a re-run removes theirs and offers to
#                    delete the files); a file another unit already serves gets no auto-named second unit, and old
#                    auto-named duplicates / units whose file is gone are removed. The other installer's running or
#                    boot-enabled llama@<name> units are taken over (asks; TAKEOVER=1/0): llama-<name> keeps the
#                    name and port, the llama@ unit is disabled. Fixes llama-start showing them "stopped".
#                    Taken-over llama@ units are also masked and their config moved to /etc/llama.cpp/models/taken-over/,
#                    so they can never run next to ours. qwen4-35b-a3b moved to :10026 (the old llama@qwen4-35b-a3b
#                    port; :10040 is no longer used). llama-restart never restarts both llama-<x> and llama@<x>.
#                    Qwen4 failed on this installer's build ("unknown pre-tokenizer type: 'qwen4'": it was older than
#                    the other installer's /opt/llama.cpp). CATALOG_NEEDS: a model on disk that the build can't load
#                    makes the installer update + rebuild instead of skipping. llama-start / llama-restart say so.
# v0.3.1  11/17/2026 Download, start and boot are three separate steps. New llama-download (menu or names:
#                    download catalog models with sizes + free-space check, create their units, start
#                    nothing). llama-start only starts/stops now (no more "also at boot?" question). New
#                    llama-boot (symlink to llama-start) only enables/disables units, refuses two copies of
#                    one model in the boot set and flags enabled llama@ units of the other installer for the
#                    same model. --download opens the llama-download menu; --model takes a,b,c; --boot.
#                    A download no longer enables its unit at boot (BOOT_UNITS still does). llama-status
#                    --stop-dups now recognises template units (llama@x.service) as units, not manual.
# v0.3.0  11/17/2026 No more duplicate copies of a model. Strix Halo ran every model twice (systemd units on
#                    10021/10023/10030 + leftover manual servers on 10024-10026): ~47 GB of extra GTT, RAM
#                    full, swap full. New llama-guard compares the model being started with EVERY running
#                    llama-server (any installer, manual or unit; quant suffix ignored, so Q4_K_XL vs qat
#                    is the same model) and refuses a second copy. Units start through it
#                    (RestartPreventExitStatus=75, so a refused unit fails once instead of looping),
#                    llama-start skips duplicates (also two of the same model in one selection),
#                    ~/llama-server.sh uses it, and llama-status prints a DUPLICATE MODELS warning.
#                    LLAMA_ALLOW_DUP=1 overrides. Re-run the installer to rewrite the units.
#                    llama-status --stop-dups [--yes] / --dry-run stops the copies already running: keeps
#                    the one run by an enabled unit (then any unit, then the oldest), systemctl-stops or
#                    kills the rest. /usr/local/bin/llama-server is now a wrapper through llama-guard (real
#                    binary: /usr/local/lib/llama/llama-server), so hand-typed starts are refused too, and
#                    a lock + /run/llama-guard claim files stop two units of one model racing at boot.
# v0.2.0  9/28/2026  Merged the four platform installers. Platform detection for
#                    DGX Spark, RTX, Strix Halo, Ryzen AI 300, Ryzen 6000 APUs,
#                    Intel, Raspberry Pi, CPU-only. Debian support. CUDA toolkit
#                    matched to the driver, sbsa repo on aarch64. Vulkan -> CPU
#                    fallback. curl-based HF downloads (no pip). llama-add-service.
# v0.2.7  10/15/2026 The real cause of the embedding failures, from dmesg: "amdgpu: Not enough memory for command
#                    submission!" / "amdgpu_vm_validate() failed": the GPU's memory (GTT, shared RAM) was
#                    exhausted by the models loaded at once, and llama.cpp reported it as ErrorDeviceLost.
#                    (1) qwen3-embed-4b no longer sleeps (EMBED_SLEEP=<s> to restore): a sleeping model must
#                    win its memory back at wake-up, which is when it failed. (2) llama-watchdog also restarts
#                    on out-of-device-memory errors and logs GTT/VRAM use when it acts. (3) The Vulkan
#                    embedding micro-batch/slot reduction from v0.2.6 stays (smaller compute buffer and KV).
#                    The lasting fix for an overcommitted GPU is fewer models awake at once, or a larger GTT
#                    (ttm.pages_limit, see the Strix Halo tip at the end of the install): check llama-status.
# v0.2.6  10/15/2026 Embedding servers kept dying with "vk::Queue::submit: ErrorDeviceLost" (Vulkan):
#                    the process stays up but fails every request, so Restart=on-failure never
#                    helped. (1) Vulkan embedding defaults to a 4096-token micro-batch and one slot
#                    (EMBED_UB / EMBED_NP / EMBED_CTX / EMBED_FA override). (2) New llama-watchdog
#                    (+ systemd timer, NO_WATCHDOG=1 skips it) restarts a unit whose log shows a lost
#                    device, at most 3 times an hour per unit. Re-run this installer to rewrite the
#                    units, then: sudo systemctl restart llama-qwen3-embed-4b
# ==============================================================================

set -Eeuo pipefail

SCRIPT_VERSION="0.3.2"
SCRIPT_UPDATED="12/13/2026"
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_NAME="$(basename "$SCRIPT_PATH")"

# ── Logging ───────────────────────────────────────────────────────────────────
c_g=$'\033[32m'; c_y=$'\033[33m'; c_r=$'\033[31m'; c_b=$'\033[36m'; c_0=$'\033[0m'
log()  { printf '%s[*]%s %s\n' "$c_b" "$c_0" "$*"; }
ok()   { printf '%s[+]%s %s\n' "$c_g" "$c_0" "$*"; }
warn() { printf '%s[!]%s %s\n' "$c_y" "$c_0" "$*" >&2; }
err()  { printf '%s[x]%s %s\n' "$c_r" "$c_0" "$*" >&2; }
die()  { err "$*"; exit 1; }
trap 'err "Failed at line $LINENO: $BASH_COMMAND"' ERR

STEP=0; STEPS=11
step() { STEP=$((STEP + 1)); echo; echo "${c_b}[$STEP/$STEPS] $*${c_0}"; echo "------------------------------------------------------------"; }

banner() {
    cat <<BANNER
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

Version:  ${SCRIPT_VERSION}
Last Updated:  ${SCRIPT_UPDATED}
BANNER
}

usage() { sed -n '2,/^# ── Changelog/p' "$SCRIPT_PATH" | sed '$d' | sed 's/^# \{0,1\}//'; }

# ── Arguments ─────────────────────────────────────────────────────────────────
ORIG_ARGS=("$@")
ACTION="install"
DO_DOWNLOAD="${DO_DOWNLOAD:-0}"
DO_ASR="${DO_ASR:-0}"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --download)      DO_DOWNLOAD=1 ;;
        --model)         LLM_MODEL="${2:?--model needs a catalog name}"; DO_DOWNLOAD=1; shift ;;
        --model=*)       LLM_MODEL="${1#*=}"; DO_DOWNLOAD=1 ;;
        --asr)           DO_ASR=1 ;;
        --update)        UPDATE=1 ;;
        --backend)       BACKEND="${2:?--backend needs cuda|vulkan|cpu}"; shift ;;
        --backend=*)     BACKEND="${1#*=}" ;;
        --no-firewall)   NO_FIREWALL=1 ;;
        --no-upgrade)    NO_UPGRADE=1 ;;
        --detect)        ACTION="detect" ;;
        --list-models)   ACTION="list-models" ;;
        --health)        ACTION="health" ;;
        --asr-start)     ACTION="asr-start" ;;
        --asr-stop)      ACTION="asr-stop" ;;
        --start)         ACTION="start" ;;
        --boot)          ACTION="boot" ;;
        --no-menu)       NO_MENU=1 ;;
        -h|--help)       ACTION="help" ;;
        *) die "Unknown option: $1 (see --help)" ;;
    esac
    shift
done

if [[ "$ACTION" == "help" ]]; then usage; exit 0; fi

# ── Must run as a normal user (re-exec if started via sudo) ──────────────────
PASS_VARS=(UPDATE BACKEND PLATFORM LLAMA_DIR LLAMA_REF MODEL_DIR AI_DIR ASR_DIR LOG_DIR
           BOOT_UNITS NO_FIREWALL NO_UPGRADE JOBS CTX NGL CUDA_ARCH ALLOW_CUDA_132
           LLM_MODEL LLM_REPO LLM_FILE LLM_ALIAS LLM_PORT HF_TOKEN
           ASR_IMAGE ASR_PORT ASR_BIND DO_DOWNLOAD DO_ASR NO_MENU DOWNLOADER)
if [[ "${EUID}" -eq 0 ]]; then
    if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
        envs=()
        for v in "${PASS_VARS[@]}"; do [[ -n "${!v+x}" ]] && envs+=("$v=${!v}"); done
        exec sudo -u "${SUDO_USER}" -H env "${envs[@]}" "$SCRIPT_PATH" "${ORIG_ARGS[@]}"
    fi
    die "Run this as your normal user (it uses sudo where needed), not as root."
fi
command -v sudo >/dev/null 2>&1 || die "sudo is not installed. As root: apt-get install sudo && usermod -aG sudo $(id -un)"

# ── Config ────────────────────────────────────────────────────────────────────
RUN_USER="$(id -un)"
RUN_HOME="$HOME"
AI_DIR="${AI_DIR:-/opt/ai}"
MODEL_DIR="${MODEL_DIR:-$AI_DIR/models}"
ASR_DIR="${ASR_DIR:-$AI_DIR/asr}"
LOG_DIR="${LOG_DIR:-/var/log/ai}"
LLAMA_DIR="${LLAMA_DIR:-$RUN_HOME/llama.cpp}"
LLAMA_REPO="https://github.com/ggml-org/llama.cpp.git"
LLAMA_REF="${LLAMA_REF:-}"
UPDATE="${UPDATE:-0}"
SERVER_PORT=10020
LLAMA_PORTS="10020:10049"
LLAMA_PORTS_OLD="10020:10039"   # before v0.3.2: its ufw rules are replaced
BUILD_TARGETS=(llama-cli llama-server llama-bench llama-quantize)

# NeMo ASR (from the DGX script). llama.cpp cannot run ASR: this is a Docker service.
ASR_REPO="${ASR_REPO:-nvidia/nemotron-3.5-asr-streaming-0.6b}"
ASR_FILE="${ASR_FILE:-nemotron-3.5-asr-streaming-0.6b.nemo}"
ASR_IMAGE="${ASR_IMAGE:-nvcr.io/nvidia/nemo:25.09}"   # must be an arm64 tag on DGX Spark
ASR_PORT="${ASR_PORT:-10030}"
ASR_BIND="${ASR_BIND:-0.0.0.0}"
ASR_CONTAINER="${ASR_CONTAINER:-nemo-asr}"

# ── Small helpers ─────────────────────────────────────────────────────────────
apt_get() { sudo env DEBIAN_FRONTEND=noninteractive apt-get "$@"; }

# Install only the packages this release actually has (names differ across
# Ubuntu / Debian / Raspberry Pi OS versions).
apt_install() {
    local want=() p
    for p in "$@"; do
        if apt-cache show "$p" >/dev/null 2>&1; then want+=("$p"); else warn "Package '$p' not available on this OS - skipping."; fi
    done
    if [[ ${#want[@]} -gt 0 ]]; then apt_get install -y --no-install-recommends "${want[@]}"; fi
}

# ver_ge 12.8 12.4  -> true
ver_ge() { [[ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -1)" == "$2" ]]; }

have() { command -v "$1" >/dev/null 2>&1; }

# ==============================================================================
#  Platform detection
# ==============================================================================
fmt_bytes() { # bytes -> "16.0 GB" / "512 MB"
    awk -v b="$1" 'BEGIN { if (b >= 1073741824) printf "%.1f GB", b / 1073741824; else printf "%d MB", b / 1048576 }'
}

# VRAM_INFO: one entry per GPU. Integrated GPUs use system RAM, so their
# dedicated carve-out is small; the GTT pool (shared RAM) is what Vulkan can use.
detect_vram() {
    VRAM_INFO=()
    local line name mib dev vendor vram gtt
    if have nvidia-smi && nvidia-smi >/dev/null 2>&1; then
        while IFS=, read -r name mib; do
            name="${name## }"; mib="$(tr -dc '0-9' <<<"$mib")"
            if [[ -n "$mib" ]]; then
                VRAM_INFO+=("$(fmt_bytes $((mib * 1048576)))  ($name)")
            else
                VRAM_INFO+=("unified with system RAM, ${MEM_GB} GB  ($name)")
            fi
        done < <(nvidia-smi --query-gpu=name,memory.total --format=csv,noheader,nounits 2>/dev/null)
    fi
    for dev in /sys/class/drm/card[0-9]*/device; do
        [[ "$dev" == */card*-*/device ]] && continue      # connectors, not GPUs
        vendor="$(cat "$dev/vendor" 2>/dev/null || true)"
        case "$vendor" in
            0x1002)
                vram="$(cat "$dev/mem_info_vram_total" 2>/dev/null || true)"
                gtt="$(cat "$dev/mem_info_gtt_total" 2>/dev/null || true)"
                [[ -n "$vram" ]] || { VRAM_INFO+=("unknown  (AMD GPU)"); continue; }
                if [[ -n "$gtt" && "$vram" -lt 4294967296 ]]; then
                    VRAM_INFO+=("$(fmt_bytes "$vram") dedicated + $(fmt_bytes "$gtt") shared (GTT)  (AMD iGPU)")
                else
                    VRAM_INFO+=("$(fmt_bytes "$vram")  (AMD GPU)")
                fi
                ;;
            0x8086) VRAM_INFO+=("shared with system RAM  (Intel GPU)") ;;
        esac
    done
    return 0
}

detect_platform() {
    [[ -r /etc/os-release ]] || die "/etc/os-release missing: unsupported OS."
    # shellcheck disable=SC1091
    . /etc/os-release
    OS_ID="${ID:-unknown}"; OS_LIKE="${ID_LIKE:-}"; OS_VER="${VERSION_ID:-}"; OS_NAME="${PRETTY_NAME:-$OS_ID}"
    case " $OS_ID $OS_LIKE " in
        *" ubuntu "*|*" debian "*|*" raspbian "*) ;;
        *) die "Unsupported OS '$OS_NAME'. This installer supports Ubuntu and Debian (incl. Raspberry Pi OS)." ;;
    esac

    ARCH="$(uname -m)"
    NPROC="$(nproc)"
    PHYS_CORES="$(lscpu -p=CORE,SOCKET 2>/dev/null | grep -v '^#' | sort -u | wc -l || true)"
    [[ "$PHYS_CORES" -ge 1 ]] || PHYS_CORES="$NPROC"
    MEM_GB="$(awk '/^MemTotal:/ { printf "%d", ($2 / 1048576) + 0.5 }' /proc/meminfo)"
    CPU_MODEL="$(lscpu 2>/dev/null | awk -F: '/^Model name/ { sub(/^[ \t]+/, "", $2); print $2; exit }' || true)"
    CPU_MODEL="${CPU_MODEL:-unknown}"
    PI_MODEL=""
    [[ -r /proc/device-tree/model ]] && PI_MODEL="$(tr -d '\0' < /proc/device-tree/model || true)"

    # GPU vendors from sysfs PCI ids (no extra packages needed).
    HAS_NVIDIA=0; HAS_AMD=0; HAS_INTEL_GPU=0
    local v
    for v in /sys/class/drm/card*/device/vendor; do
        [[ -r "$v" ]] || continue
        case "$(cat "$v")" in
            0x10de) HAS_NVIDIA=1 ;;
            0x1002) HAS_AMD=1 ;;
            0x8086) HAS_INTEL_GPU=1 ;;
        esac
    done
    have nvidia-smi && HAS_NVIDIA=1

    NV_NAME=""; NV_VRAM_MB=""; NV_CC=""; DRV_CUDA=""
    if have nvidia-smi && nvidia-smi >/dev/null 2>&1; then
        NV_NAME="$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -1)"
        NV_VRAM_MB="$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -1 | tr -dc '0-9')"
        NV_CC="$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader 2>/dev/null | head -1 | tr -d ' ')"
        DRV_CUDA="$(nvidia-smi 2>/dev/null | grep -oE 'CUDA Version: *[0-9]+\.[0-9]+' | grep -oE '[0-9]+\.[0-9]+' | head -1 || true)"
    fi
    detect_vram

    local cpu_lc="${CPU_MODEL,,}"
    if [[ -n "${PLATFORM:-}" ]]; then
        :   # forced by the user
    elif [[ "$PI_MODEL" == *"Raspberry Pi"* ]]; then
        PLATFORM="rpi"
    elif [[ "$HAS_NVIDIA" == "1" ]]; then
        if [[ "$NV_NAME" == *GB10* || -f /etc/dgx-release || ( "$ARCH" == "aarch64" && "$MEM_GB" -ge 100 ) ]]; then
            PLATFORM="dgx-spark"
        else
            PLATFORM="nvidia"
        fi
    elif [[ "$cpu_lc" == *"ryzen ai max"* ]]; then
        PLATFORM="strix-halo"
    elif [[ "$cpu_lc" == *"ryzen ai"* ]]; then
        PLATFORM="amd-ryzen-ai"
    elif [[ "$HAS_AMD" == "1" ]]; then
        PLATFORM="amd-gpu"          # Ryzen 6000/7000/8000 APUs (680M/780M) or a discrete Radeon
    elif [[ "$cpu_lc" == *intel* ]]; then
        PLATFORM="intel"
    else
        PLATFORM="cpu"
    fi

    case "$PLATFORM" in
        dgx-spark)    PLATFORM_LABEL="NVIDIA DGX Spark (${NV_NAME:-GB10})" ;;
        nvidia)       PLATFORM_LABEL="NVIDIA GPU (${NV_NAME:-driver not loaded})" ;;
        strix-halo)   PLATFORM_LABEL="AMD Strix Halo ($CPU_MODEL)" ;;
        amd-ryzen-ai) PLATFORM_LABEL="AMD Ryzen AI ($CPU_MODEL)" ;;
        amd-gpu)      PLATFORM_LABEL="AMD Radeon / APU ($CPU_MODEL)" ;;
        intel)        PLATFORM_LABEL="Intel CPU ($CPU_MODEL)" ;;
        rpi)          PLATFORM_LABEL="$PI_MODEL" ;;
        cpu)          PLATFORM_LABEL="CPU only ($CPU_MODEL)" ;;
        *) die "PLATFORM must be dgx-spark|nvidia|strix-halo|amd-ryzen-ai|amd-gpu|intel|rpi|cpu (got '$PLATFORM')." ;;
    esac

    # Backend per platform (BACKEND env / --backend wins).
    if [[ -z "${BACKEND:-}" ]]; then
        case "$PLATFORM" in
            dgx-spark|nvidia)                BACKEND="cuda" ;;
            strix-halo|amd-ryzen-ai|amd-gpu) BACKEND="vulkan" ;;
            *)                               BACKEND="cpu" ;;
        esac
    fi
    set_backend "$BACKEND"

    # Runtime defaults: GPU layers, context, threads.
    local vram_gb=$(( ${NV_VRAM_MB:-0} / 1024 ))
    if [[ "$BACKEND" == "cpu" ]]; then
        NGL_DEF=0
        THREADS_DEF="$PHYS_CORES"
        if [[ "$PLATFORM" == "rpi" ]]; then CTX_DEF=4096; else CTX_DEF=8192; fi
    else
        NGL_DEF=999
        THREADS_DEF=4                 # the GPU does the work; leave CPU for other services
        case "$PLATFORM" in
            dgx-spark|strix-halo) CTX_DEF=32768 ;;
            nvidia) if [[ "$vram_gb" -ge 12 ]]; then CTX_DEF=32768; else CTX_DEF=16384; fi ;;
            *)      CTX_DEF=16384 ;;
        esac
    fi
    NGL="${NGL:-$NGL_DEF}"
    CTX="${CTX:-$CTX_DEF}"
    THREADS="${THREADS:-$THREADS_DEF}"

    # Parallel build jobs: nvcc needs ~2 GB per job, gcc ~1 GB. Avoids OOM on a Pi / 16 GB box.
    if [[ -z "${JOBS:-}" ]]; then
        local per=1; [[ "$BACKEND" == "cuda" ]] && per=2
        JOBS=$(( MEM_GB / per )); [[ "$JOBS" -ge 1 ]] || JOBS=1
        [[ "$JOBS" -le "$NPROC" ]] || JOBS="$NPROC"
    fi

    # DGX OS ships its own tested driver/CUDA stack; don't apt-upgrade it by default.
    if [[ -z "${NO_UPGRADE:-}" && "$PLATFORM" == "dgx-spark" ]]; then NO_UPGRADE=1; fi
    NO_UPGRADE="${NO_UPGRADE:-0}"

    # GB10 / Blackwell compute capability (from the DGX script). Elsewhere llama.cpp detects it.
    if [[ -z "${CUDA_ARCH:-}" && "$PLATFORM" == "dgx-spark" ]]; then CUDA_ARCH=121; fi
    CUDA_ARCH="${CUDA_ARCH:-}"
}

set_backend() {
    BACKEND="$1"
    case "$BACKEND" in
        cuda)   BACKEND_LABEL="NVIDIA / CUDA" ;;
        vulkan) BACKEND_LABEL="GPU / Vulkan" ;;
        cpu)    BACKEND_LABEL="CPU only" ;;
        *) die "BACKEND must be 'cuda', 'vulkan' or 'cpu' (got '$BACKEND')." ;;
    esac
}

show_detection() {
    echo "  OS        : $OS_NAME ($ARCH)"
    echo "  CPU       : $CPU_MODEL  (${PHYS_CORES} cores / ${NPROC} threads)"
    echo "  RAM       : ${MEM_GB} GB"
    if [[ "$ARCH" == "x86_64" ]]; then
        local simd; simd="$(grep -m1 -oE 'avx512f|avx2' /proc/cpuinfo | head -1 || true)"
        echo "  SIMD      : ${simd:-no AVX2 (slow CPU inference)}"
        if avx_incomplete; then
            echo "  SIMD      : AVX without F16C/FMA - building without AVX (VM? set the CPU type to 'host')"
        fi
    fi
    [[ -n "$NV_NAME" ]]  && echo "  NVIDIA    : $NV_NAME  (VRAM ${NV_VRAM_MB:-n/a} MiB, compute ${NV_CC:-?}, driver CUDA ${DRV_CUDA:-?})"
    [[ "$HAS_AMD" == "1" ]] && echo "  AMD GPU   : present (PCI 1002)"
    [[ "$HAS_INTEL_GPU" == "1" ]] && echo "  Intel GPU : present (PCI 8086)"
    local vi
    if [[ ${#VRAM_INFO[@]} -eq 0 ]]; then
        echo "  VRAM      : none detected"
    else
        for vi in "${VRAM_INFO[@]}"; do echo "  VRAM      : $vi"; done
    fi
    echo "  Platform  : $PLATFORM  -> $PLATFORM_LABEL"
    echo "  Backend   : $BACKEND_LABEL"
    echo "  Defaults  : -ngl $NGL  -c $CTX  -t $THREADS   (build jobs: $JOBS)"
    echo "  Source    : $LLAMA_DIR${LLAMA_REF:+ @ $LLAMA_REF}"
    echo "  Models    : $MODEL_DIR"
    return 0
}

# ==============================================================================
#  Model catalog
#  name | file | HF repo (empty = no default download) | mmproj file in repo (empty = text only; all are) | port | kind | per-model flags
#  Ports 10022-10028 match the earlier installers so existing clients keep working.
# ==============================================================================
KV_Q8="-ctk q8_0 -ctv q8_0"   # halves KV memory; slowed the 9B's prompt processing ~3x, so not used there
# Same as:  llama-cli -hf unsloth/Qwen3.6-35B-A3B-MTP-GGUF:UD-Q4_K_M --no-mmproj <these flags>   (text only)
QWEN36_MTP="-c 8192 -t 8 -ngl 8 -ctk q4_0 -ctv q4_0 -fa on -lm mmap --temp 0.7 --top-p 0.9"
GEMMA4_SMALL="--temp 1.0 --top-p 0.95 --top-k 64 --sleep-idle-seconds 600"
QWEN3_SMALL="--temp 0.6 --top-p 0.95 --top-k 20 --sleep-idle-seconds 600"
# qwen3-embed-4b has NO --sleep-idle-seconds on purpose (EMBED_SLEEP=<seconds> adds one): clients embed all day, and
# a sleeping model has to get its memory back when it wakes. On a GPU shared by several big models that is exactly
# when amdgpu answers "Not enough memory for command submission" and llama-server reports ErrorDeviceLost.
# Qwen4 MTP (multi-token prediction) speculative decoding, per unsloth/Qwen4-35B-A3B-GGUF MTP/README.md:
#   llama-server -hf unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL -md MTP/mtp-Qwen4-35B-A3B-Q4_K.gguf --spec-type draft-mtp --spec-draft-n-max 3
# The mtp-*.gguf is only the MTP layer (a draft head). Every Qwen4 quant has one built in too, so without the file the
# same flags still work: llama-add-service drops -md when the file is missing, and all MTP flags when this llama.cpp
# build has no --spec-type (update with --update). The gain comes from draft tokens 2 and 3, so n-max >= 2.
QWEN4_MTP="-md $MODEL_DIR/mtp-Qwen4-35B-A3B-Q4_K.gguf --spec-type draft-mtp --spec-draft-n-max 3"
CATALOG=(
    "qwen3-0.6b|Qwen3-0.6B-Q4_K_M.gguf|unsloth/Qwen3-0.6B-GGUF||10031|chat|$QWEN3_SMALL"
    "qwen3-1.7b|Qwen3-1.7B-Q4_K_M.gguf|unsloth/Qwen3-1.7B-GGUF||10032|chat|$QWEN3_SMALL"
    "qwen3-4b|Qwen3-4B-Q4_K_M.gguf|unsloth/Qwen3-4B-GGUF||10033|chat|$QWEN3_SMALL"
    # MTP build, tuned for a small-VRAM APU (e.g. Ryzen 9 6900HX): 8 layers on the GPU, rest in RAM.
    "qwen-35b-a3b-mtp|Qwen3.6-35B-A3B-UD-Q4_K_M.gguf|unsloth/Qwen3.6-35B-A3B-MTP-GGUF||10029|chat|$QWEN36_MTP --sleep-idle-seconds 1800"
    "qwen-35b-a3b-q6|Qwen3.6-35B-A3B-UD-Q6_K.gguf|unsloth/Qwen3.6-35B-A3B-GGUF||10028|chat|$KV_Q8 --sleep-idle-seconds 1800 --temp 0.7 --top-p 0.8 --top-k 20 --reasoning-budget 0"
    "qwen3-30b-a3b|Qwen3-30B-A3B-Q4_K_S.gguf|unsloth/Qwen3-30B-A3B-GGUF||10037|chat|$KV_Q8 --sleep-idle-seconds 1800 --temp 0.6 --top-p 0.95 --top-k 20"
    "gemma4-e2b|gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf|unsloth/gemma-4-E2B-it-qat-GGUF||10034|chat|$GEMMA4_SMALL"
    "gemma4-e4b|gemma-4-E4B-it-qat-UD-Q4_K_XL.gguf|unsloth/gemma-4-E4B-it-qat-GGUF||10035|chat|$GEMMA4_SMALL"
    "gemma4-12b|gemma-4-12B-it-qat-UD-Q4_K_XL.gguf|unsloth/gemma-4-12B-it-qat-GGUF||10036|chat|$KV_Q8 --sleep-idle-seconds 600 --temp 1.0 --top-p 0.95 --top-k 64"
    "qwen3-embed-4b|Qwen3-Embedding-4B-Q8_0.gguf|Qwen/Qwen3-Embedding-4B-GGUF||10025|embed|"
    # Qwen4 MoE (35B, 3B active), ~36 GB in 2 files + Unsloth's 1.6 GB MTP draft head (see QWEN4_MTP above).
    # :10026 = the port the other installer's llama@qwen4-35b-a3b used, so its clients keep working after the takeover.
    "qwen4-35b-a3b|Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf|unsloth/Qwen4-35B-A3B-GGUF||10026|chat|-c 32768 $QWEN4_MTP"
)
# Models that need a newer llama.cpp than older builds have: a string the build must contain (its llama library
# names the model's tokenizer / architecture). When such a model is on disk and the build lacks the string, the
# installer rebuilds llama.cpp (latest master) instead of "Skipping (already built)".
declare -A CATALOG_NEEDS=(
    [qwen4-35b-a3b]="qwen4"      # pre-tokenizer 'qwen4'; older builds: "unknown pre-tokenizer type: 'qwen4'"
)
# Models made of several files: every file's path in the HF repo (downloaded to MODEL_DIR/<file name>).
# The first is the model (= its catalog file); later parts of a split model and draft heads follow.
# A draft head (MTP/...) is optional: if it fails to download, the model runs on its built-in MTP layer.
declare -A CATALOG_FILES=(
    [qwen4-35b-a3b]="UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf MTP/mtp-Qwen4-35B-A3B-Q4_K.gguf"
)

catalog_get() { # name -> sets C_NAME C_FILE C_REPO C_MMPROJ C_PORT C_KIND C_EXTRA
    local line
    for line in "${CATALOG[@]}"; do
        IFS='|' read -r C_NAME C_FILE C_REPO C_MMPROJ C_PORT C_KIND C_EXTRA <<<"$line"
        [[ "$C_NAME" == "$1" ]] && return 0
    done
    return 1
}

# Local file name for a repo's mmproj (vision projector), unique per model family.
mmproj_local() { local r="${1##*/}"; echo "${r%-GGUF}-$2"; }

# A model that fits this machine, used by --download.
pick_default_model() {
    local vram_gb=$(( ${NV_VRAM_MB:-0} / 1024 ))
    case "$PLATFORM" in
        dgx-spark)  echo "qwen-35b-a3b-q6" ;;
        strix-halo) echo "qwen-35b-a3b-q6" ;;
        nvidia)
            if   [[ "$vram_gb" -ge 24 ]]; then echo "qwen3-30b-a3b"
            elif [[ "$vram_gb" -ge 12 ]]; then echo "gemma4-12b"
            else echo "qwen3-4b"; fi ;;
        amd-ryzen-ai|amd-gpu)
            if   [[ "$MEM_GB" -ge 64 ]]; then echo "qwen3-30b-a3b"
            elif [[ "$MEM_GB" -ge 24 ]]; then echo "gemma4-12b"
            elif [[ "$MEM_GB" -ge 12 ]]; then echo "qwen3-4b"
            else echo "qwen3-1.7b"; fi ;;
        rpi)
            if [[ "$MEM_GB" -ge 6 ]]; then echo "qwen3-1.7b"; else echo "qwen3-0.6b"; fi ;;
        *)  # intel / cpu: MoE (3B active) is usable on a big-RAM CPU box
            if   [[ "$MEM_GB" -ge 48 ]]; then echo "qwen3-30b-a3b"
            elif [[ "$MEM_GB" -ge 16 ]]; then echo "qwen3-4b"
            elif [[ "$MEM_GB" -ge 6  ]]; then echo "qwen3-1.7b"
            else echo "qwen3-0.6b"; fi ;;
    esac
}

list_models() {
    printf "%-17s %-6s %-6s %-9s %s\n" NAME PORT KIND ON-DISK FILE
    local line
    for line in "${CATALOG[@]}"; do
        IFS='|' read -r C_NAME C_FILE C_REPO C_MMPROJ C_PORT C_KIND C_EXTRA <<<"$line"
        local here="no"; [[ -f "$MODEL_DIR/$C_FILE" ]] && here="yes"
        printf "%-17s %-6s %-6s %-9s %s%s\n" "$C_NAME" "$C_PORT" "$C_KIND" "$here" "$C_FILE" "${C_REPO:+  ($C_REPO)}"
    done
    echo
    echo "Suggested for this machine: $(pick_default_model)   ->  $SCRIPT_NAME --model <name>"
}

# ── Hugging Face download (plain curl + resume; no Python / pip needed) ──────
hf_get() { # repo remote_file local_path
    local url="https://huggingface.co/$1/resolve/main/$2" out="$3"
    if [[ -s "$out" ]]; then ok "Already downloaded: $out"; return 0; fi
    local auth=()
    [[ -n "${HF_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer ${HF_TOKEN}")
    log "Downloading $1 :: $2"
    if ! curl -fL --retry 5 --retry-delay 5 -C - "${auth[@]}" -o "$out.part" "$url"; then
        err "Download failed: $url"
        err "Check the repo/file name (or set HF_TOKEN for gated repos). The partial file is kept for resume: $out.part"
        return 1
    fi
    mv "$out.part" "$out"
    if [[ "$out" == *.gguf && "$(head -c4 "$out")" != "GGUF" ]]; then
        rm -f "$out"; err "$url is not a GGUF file (HTML error page?)."; return 1
    fi
    ok "Saved $out ($(du -h "$out" | cut -f1))"
}

# ==============================================================================
#  NeMo ASR (NVIDIA only, Docker) - from llamacpp_install_dgx.sh
# ==============================================================================
docker_cmd() {
    have docker || die "docker is not installed (needed for the NeMo ASR service)."
    if docker info >/dev/null 2>&1; then docker "$@"; else sudo docker "$@"; fi
}

write_asr_server() {
    cat > "$ASR_DIR/asr_server.py" <<'PY'
#!/usr/bin/env python3
"""Minimal NeMo ASR HTTP server. POST an audio file to /transcribe.
Streaming (cache-aware) needs NeMo's streaming API; this exposes batch transcribe,
which is the reliable starting point. Health at /health."""
import os, tempfile, subprocess
from fastapi import FastAPI, UploadFile, File
import uvicorn
import nemo.collections.asr as nemo_asr

MODEL_PATH = os.environ.get("ASR_MODEL", "/models/nemotron-3.5-asr-streaming-0.6b.nemo")
app = FastAPI()
_model = None

def model():
    global _model
    if _model is None:
        _model = nemo_asr.models.ASRModel.restore_from(MODEL_PATH, map_location="cuda")
        _model.eval()
    return _model

@app.get("/health")
def health():
    return {"status": "ok", "model": os.path.basename(MODEL_PATH), "loaded": _model is not None}

@app.post("/transcribe")
async def transcribe(file: UploadFile = File(...)):
    raw = await file.read()
    with tempfile.NamedTemporaryFile(suffix=".in", delete=False) as fin:
        fin.write(raw); src = fin.name
    wav = src + ".wav"
    # normalize to 16 kHz mono PCM for the model
    subprocess.run(["ffmpeg", "-y", "-i", src, "-ar", "16000", "-ac", "1", wav],
                   check=True, capture_output=True)
    out = model().transcribe([wav])
    text = out[0].text if hasattr(out[0], "text") else str(out[0])
    for p in (src, wav):
        try: os.unlink(p)
        except OSError: pass
    return {"text": text}

if __name__ == "__main__":
    model()  # warm load
    uvicorn.run(app, host="0.0.0.0", port=int(os.environ.get("PORT", "8090")))
PY
    ok "Wrote ASR server: $ASR_DIR/asr_server.py"
}

setup_asr() {
    sudo mkdir -p "$ASR_DIR"; sudo chown "$RUN_USER":"$RUN_USER" "$ASR_DIR"
    [[ -n "${HF_TOKEN:-}" ]] || warn "HF_TOKEN not set - the NeMo repo may require accepting terms / auth."
    hf_get "$ASR_REPO" "$ASR_FILE" "$ASR_DIR/$ASR_FILE"
    write_asr_server
    docker_cmd info 2>/dev/null | grep -qi nvidia \
        || warn "Docker has no NVIDIA runtime. Install nvidia-container-toolkit, then: sudo nvidia-ctk runtime configure --runtime=docker && sudo systemctl restart docker"
    log "Pulling NeMo image: $ASR_IMAGE ..."
    docker_cmd pull "$ASR_IMAGE" || warn "docker pull failed - set ASR_IMAGE to a tag for $(uname -m)."
}

start_asr() {
    [[ -f "$ASR_DIR/$ASR_FILE" ]] || die "ASR model missing. Run: $SCRIPT_NAME --asr"
    [[ -f "$ASR_DIR/asr_server.py" ]] || write_asr_server
    if docker_cmd ps --format '{{.Names}}' | grep -qx "$ASR_CONTAINER"; then
        warn "ASR container '$ASR_CONTAINER' already running on :$ASR_PORT."; return 0
    fi
    docker_cmd rm -f "$ASR_CONTAINER" >/dev/null 2>&1 || true
    log "Starting NeMo ASR container on $ASR_BIND:$ASR_PORT ..."
    # --restart unless-stopped: Docker brings it back after a reboot (no systemd unit needed).
    docker_cmd run -d --name "$ASR_CONTAINER" --restart unless-stopped \
        --gpus all --ipc=host \
        -p "$ASR_BIND:$ASR_PORT:8090" \
        -v "$ASR_DIR":/models \
        -e ASR_MODEL="/models/$ASR_FILE" -e PORT=8090 \
        "$ASR_IMAGE" \
        bash -lc "pip install -q fastapi uvicorn python-multipart && python /models/asr_server.py" >/dev/null
    ok "ASR container started - logs: docker logs -f $ASR_CONTAINER"
    warn "Docker-published ports bypass ufw. Set ASR_BIND=<LAN IP> to limit exposure."
}

stop_asr() {
    if docker_cmd rm -f "$ASR_CONTAINER" >/dev/null 2>&1; then ok "Stopped ASR container."; else warn "ASR container not running."; fi
}

health() {
    local p any=0
    for p in $(ss -ltnH 2>/dev/null | awk '{print $4}' | sed 's/.*://' | sort -un); do
        [[ "$p" -ge 10020 && "$p" -le 10049 ]] || continue
        any=1
        if curl -fsS -m 3 "http://127.0.0.1:$p/health" >/dev/null 2>&1; then
            printf '  :%s  %sUP%s\n' "$p" "$c_g" "$c_0"
        else
            printf '  :%s  %sLISTENING, /health not OK (loading or asleep?)%s\n' "$p" "$c_y" "$c_0"
        fi
    done
    [[ "$any" == "1" ]] || echo "  nothing listening on ports 10020-10049"
}

# ==============================================================================
#  CUDA helpers
# ==============================================================================
find_nvcc() {
    # Pick the newest installed toolkit the driver supports; if none qualifies,
    # fall back to the newest one (check_cuda then tries to install a matching one).
    NVCC=""; NVCC_VER=""
    local p v best="" best_ver="" any="" any_ver=""
    for p in /usr/local/cuda/bin/nvcc /usr/local/cuda-*/bin/nvcc "$(command -v nvcc || true)"; do
        [[ -n "$p" && -x "$p" ]] || continue
        v="$("$p" --version 2>/dev/null | grep -oE 'release [0-9]+\.[0-9]+' | awk '{print $2}')"
        [[ -n "$v" ]] || continue
        if [[ -z "$any_ver" ]] || ! ver_ge "$any_ver" "$v"; then any="$p"; any_ver="$v"; fi
        if [[ -z "$DRV_CUDA" ]] || ver_ge "$DRV_CUDA" "$v"; then
            if [[ -z "$best_ver" ]] || ! ver_ge "$best_ver" "$v"; then best="$p"; best_ver="$v"; fi
        fi
    done
    if [[ -n "$best" ]]; then NVCC="$best"; NVCC_VER="$best_ver"
    else NVCC="$any"; NVCC_VER="$any_ver"; fi
    [[ -n "$NVCC" ]] || return 1
    CUDA_HOME="$(dirname "$(dirname "$(readlink -f "$NVCC")")")"
    export CUDA_HOME PATH="$(dirname "$NVCC"):$PATH"
    return 0
}

install_cuda_toolkit() {
    # shellcheck disable=SC1091
    . /etc/os-release
    local distro="" arch kr pkg="cuda-toolkit"
    case "$ID" in
        ubuntu) distro="ubuntu${VERSION_ID//./}" ;;
        debian) distro="debian${VERSION_ID%%.*}" ;;
    esac
    case "$(uname -m)" in
        x86_64)  arch="x86_64" ;;
        aarch64) arch="sbsa" ;;       # server ARM (DGX Spark / Grace); not Jetson
        *)       arch="$(uname -m)" ;;
    esac
    kr="$(mktemp --suffix=.deb)"
    if [[ -n "$distro" ]] && curl -fsSL -o "$kr" \
        "https://developer.download.nvidia.com/compute/cuda/repos/${distro}/${arch}/cuda-keyring_1.1-1_all.deb"; then
        sudo dpkg -i "$kr"
        apt_get update
        # Match the toolkit to what the driver supports; a newer toolkit than the
        # driver builds fine but fails at runtime ("driver version is insufficient").
        if [[ -n "$DRV_CUDA" ]] && apt-cache show "cuda-toolkit-${DRV_CUDA//./-}" >/dev/null 2>&1; then
            pkg="cuda-toolkit-${DRV_CUDA//./-}"
        fi
        # Toolkit only: the "cuda" meta-package can also change the driver.
        log "Installing $pkg from NVIDIA's ${distro}/${arch} repo..."
        apt_get install -y "$pkg"
    else
        warn "No NVIDIA CUDA repo for ${distro:-$ID}/${arch}; trying the distro package nvidia-cuda-toolkit."
        warn "(Debian: needs 'contrib non-free' in sources. It may be too old for RTX 50 / GB10.)"
        apt_install nvidia-cuda-toolkit
    fi
    rm -f "$kr"
}

check_cuda() {
    if ! have nvidia-smi || ! nvidia-smi >/dev/null 2>&1; then
        err "nvidia-smi not found or the NVIDIA driver is not loaded."
        if [[ "$OS_ID" == "ubuntu" || " $OS_LIKE " == *" ubuntu "* ]]; then
            err "Install the driver:  sudo ubuntu-drivers install && sudo reboot"
        else
            err "Debian: enable 'contrib non-free non-free-firmware', then: sudo apt install nvidia-driver firmware-misc-nonfree && sudo reboot"
        fi
        die "Or build without the GPU:  $SCRIPT_NAME --backend cpu"
    fi
    nvidia-smi --query-gpu=name,driver_version,memory.total,compute_cap --format=csv 2>/dev/null \
        || nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv

    if ! find_nvcc; then
        [[ "$ALREADY_BUILT" == "1" ]] && return 0
        log "nvcc not found. Installing the CUDA toolkit..."
        install_cuda_toolkit
        find_nvcc || die "CUDA toolkit installed but nvcc is unavailable. Install it manually and re-run."
    fi
    ok "CUDA toolkit $NVCC_VER at $CUDA_HOME"

    # Toolkit vs GPU generation.
    local cc="${NV_CC//./}"
    if [[ -n "$cc" ]]; then
        if [[ "$cc" -ge 121 ]] && ! ver_ge "$NVCC_VER" 12.9; then
            die "GB10 (sm_121) needs CUDA >= 12.9; found $NVCC_VER."
        elif [[ "$cc" -ge 120 ]] && ! ver_ge "$NVCC_VER" 12.8; then
            die "RTX 50-series (sm_120) needs CUDA >= 12.8; found $NVCC_VER. Remove the old toolkit and re-run."
        elif [[ "$cc" -lt 75 ]] && ver_ge "$NVCC_VER" 13.0; then
            die "CUDA 13 dropped GPUs older than Turing (compute $NV_CC). Install CUDA 12.x."
        fi
    fi
    # Toolkit vs driver: install the toolkit that matches the driver alongside the newer one.
    if [[ -n "$DRV_CUDA" && "$ALREADY_BUILT" != "1" ]] && ! ver_ge "$DRV_CUDA" "$NVCC_VER"; then
        log "Toolkit CUDA $NVCC_VER is newer than the driver supports ($DRV_CUDA). Installing cuda-toolkit-${DRV_CUDA//./-}..."
        install_cuda_toolkit || true
        find_nvcc && ok "Using CUDA toolkit $NVCC_VER at $CUDA_HOME"
    fi
    if [[ -n "$DRV_CUDA" ]] && ! ver_ge "$DRV_CUDA" "$NVCC_VER"; then
        warn "Toolkit CUDA $NVCC_VER is newer than the driver supports ($DRV_CUDA)."
        warn "llama.cpp will fail at runtime. Upgrade the driver, or install cuda-toolkit-${DRV_CUDA//./-}."
    fi
    # KNOWN ISSUE (Jul 2026): Qwen3.6 produces gibberish on CUDA 13.2. NVIDIA is fixing it.
    if [[ "$NVCC_VER" == "13.2" ]]; then
        warn "CUDA 13.2 detected - Qwen3.6 is known to emit GIBBERISH on 13.2. Use 13.1 or 13.3+."
        if [[ "$PLATFORM" == "dgx-spark" && "${ALLOW_CUDA_132:-0}" != "1" ]]; then
            die "Refusing to build on CUDA 13.2 on the DGX Spark (override with ALLOW_CUDA_132=1)."
        fi
    fi

    if [[ "$CUDA_HOME" != "/usr" ]]; then
        sudo tee /etc/profile.d/cuda.sh >/dev/null <<CUDAENV
export CUDA_HOME="${CUDA_HOME}"
export PATH="\${CUDA_HOME}/bin:\${PATH}"
export LD_LIBRARY_PATH="\${CUDA_HOME}/lib64:\${LD_LIBRARY_PATH:-}"
CUDAENV
        sudo chmod 644 /etc/profile.d/cuda.sh
    fi
}

# AMD's amdgpu-install / ROCm packages ship their own (older) libdrm_amdgpu in /opt/amdgpu and list it first in
# /etc/ld.so.conf.d/20-amdgpu.conf, so every program loads it instead of the distro's. A newer Mesa then fails:
#   amdgpu: amdgpu_query_sw_info(amdgpu_sw_info_address_prt_wa_control_bit) failed.
#   radv: failed to query GPU info (VK_ERROR_INITIALIZATION_FAILED)
# Vulkan shows only llvmpipe and llama-server says "no usable GPU found": every model silently runs on the CPU.
# (Seen on Strix Halo, Ubuntu 26.04 + Mesa 26.2 + amdgpu-install 6.4 for 24.04.) The fix: take /opt/amdgpu out of the
# loader path, so the distro's newer libdrm is used; ROCm works with it too. Only done when the distro's copy is
# PROVEN to make the GPU visible. The file is moved to /root/amdgpu-ldconf-backup/ (move it back + ldconfig to undo).
# NO_LIBDRM_FIX=1 only warns. An upgrade of AMD's libdrm-amdgpu-common package may put the file back: re-run this.
fix_amdgpu_libdrm() {
    local first sys_dir conf
    first="$(ldconfig -p 2>/dev/null | awk '/libdrm_amdgpu\.so\.1 / { print $NF; exit }')"
    [[ "$first" == /opt/amdgpu/* ]] || return 0
    vulkaninfo --summary 2>/dev/null | grep 'deviceName' | grep -vqi llvmpipe && return 0     # GPU visible: fine
    sys_dir="/usr/lib/$(uname -m)-linux-gnu"
    [[ -e "$sys_dir/libdrm_amdgpu.so.1" ]] || return 0
    if ! LD_LIBRARY_PATH="$sys_dir" vulkaninfo --summary 2>/dev/null | grep 'deviceName' | grep -vqi llvmpipe; then
        warn "Vulkan sees no GPU, and AMD's /opt/amdgpu libdrm is loaded first, but the distro's copy doesn't help either."
        return 0
    fi
    warn "Vulkan can't use the GPU: AMD's older libdrm_amdgpu ($first) is loaded instead of the distro's, and"
    warn "Mesa fails with it. With the distro's copy the GPU works. Every model would run on the CPU."
    if [[ "${NO_LIBDRM_FIX:-0}" == "1" ]]; then
        warn "Fix (NO_LIBDRM_FIX=1, so not done): sudo mkdir -p /root/amdgpu-ldconf-backup && grep -l /opt/amdgpu /etc/ld.so.conf.d/*.conf | sudo xargs -r mv -t /root/amdgpu-ldconf-backup/ && sudo ldconfig"
        return 0
    fi
    sudo mkdir -p /root/amdgpu-ldconf-backup
    for conf in $(grep -l '/opt/amdgpu' /etc/ld.so.conf.d/*.conf 2>/dev/null); do
        sudo mv "$conf" /root/amdgpu-ldconf-backup/ && log "Moved $conf to /root/amdgpu-ldconf-backup/"
    done
    sudo ldconfig
    if vulkaninfo --summary 2>/dev/null | grep 'deviceName' | grep -vqi llvmpipe; then
        ok "Fixed: Vulkan sees the GPU now. Restart running models: llama-restart -y"
    else
        warn "Moved the /opt/amdgpu loader config but Vulkan still sees no GPU; check: vulkaninfo --summary"
    fi
}

check_vulkan() {
    if ! have vulkaninfo; then
        warn "vulkaninfo missing (sudo apt-get install vulkan-tools)."
        return 0
    fi
    fix_amdgpu_libdrm
    vulkaninfo --summary 2>/dev/null | grep -E 'deviceName|driverName|apiVersion' | sed 's/^/  /' \
        || warn "vulkaninfo returned an error - the GPU/Vulkan driver may need attention."
    if vulkaninfo --summary 2>/dev/null | grep -q 'deviceName' \
       && ! vulkaninfo --summary 2>/dev/null | grep 'deviceName' | grep -vqi llvmpipe; then
        warn "Only the llvmpipe (software) Vulkan device is visible: llama.cpp would run on the CPU."
        warn "If you were just added to 'render', log out/in. Else look at: vulkaninfo --summary 2>&1 | grep -iE 'error|failed'"
    fi

    # Newer iGPUs need a newer Mesa.
    local mesa need=""
    mesa="$(dpkg-query -W -f='${Version}' mesa-vulkan-drivers 2>/dev/null | sed -E 's/^[0-9]+://; s/^([0-9]+\.[0-9]+).*/\1/' || true)"
    case "$PLATFORM" in
        strix-halo)   need="25.0" ;;
        amd-ryzen-ai) need="24.1" ;;
    esac
    if [[ -n "$mesa" && -n "$need" ]] && ! ver_ge "$mesa" "$need"; then
        warn "Mesa $mesa is older than $need, which this GPU needs for good RADV support."
        if [[ "$OS_ID" == "debian" ]]; then
            warn "Debian: sudo apt install -t ${VERSION_CODENAME:-stable}-backports mesa-vulkan-drivers"
        else
            warn "Ubuntu: use the HWE stack or a newer release (24.04.2+ / 26.04)."
        fi
    fi
}

# ==============================================================================
#  Build
# ==============================================================================
# AVX without F16C or FMA: real CPUs never ship that, but VMs with a generic CPU
# type (Proxmox "Common KVM processor") do. llama.cpp assumes AVX2 => FMA and has a
# broken AVX-without-F16C fallback, so -march=native fails in ggml-cpu repack.cpp.
avx_incomplete() {
    grep -qw avx /proc/cpuinfo 2>/dev/null || return 1
    ! grep -qw f16c /proc/cpuinfo 2>/dev/null || ! grep -qw fma /proc/cpuinfo 2>/dev/null
}

cmake_flags_for() { # backend -> CMAKE_BACKEND_FLAGS
    if avx_incomplete; then
        # Portable build without AVX (SSE4.2 if present). Slower CPU math; with a GPU
        # backend and -ngl 999 the GPU does the heavy work anyway.
        local sse42=OFF; grep -qw sse4_2 /proc/cpuinfo && sse42=ON
        CMAKE_BACKEND_FLAGS=(-DGGML_NATIVE=OFF -DGGML_SSE42=$sse42 -DGGML_AVX=OFF -DGGML_AVX2=OFF
                             -DGGML_FMA=OFF -DGGML_F16C=OFF -DGGML_BMI2=OFF -DGGML_AVX512=OFF)
    else
        CMAKE_BACKEND_FLAGS=(-DGGML_NATIVE=ON)
    fi
    case "$1" in
        cuda)
            CMAKE_BACKEND_FLAGS+=(-DGGML_CUDA=ON)
            [[ -n "${NVCC:-}" ]] && CMAKE_BACKEND_FLAGS+=(-DCMAKE_CUDA_COMPILER="$NVCC")
            if [[ -n "$CUDA_ARCH" ]]; then
                CMAKE_BACKEND_FLAGS+=(-DCMAKE_CUDA_ARCHITECTURES="$CUDA_ARCH")
            elif avx_incomplete && [[ -n "$NV_CC" ]]; then
                # GGML_NATIVE=OFF would also drop the "native" CUDA arch for a generic list; pin this GPU.
                CMAKE_BACKEND_FLAGS+=(-DCMAKE_CUDA_ARCHITECTURES="${NV_CC//./}")
            fi
            # All flash-attention KV quant combos (slower build); worth it on the big box.
            [[ "$PLATFORM" == "dgx-spark" ]] && CMAKE_BACKEND_FLAGS+=(-DGGML_CUDA_FA_ALL_QUANTS=ON)
            ;;
        vulkan) CMAKE_BACKEND_FLAGS+=(-DGGML_VULKAN=ON) ;;
        cpu)    ;;
    esac
    return 0
}

build_llama() { # backend
    cmake_flags_for "$1"
    cd "$LLAMA_DIR"
    rm -rf build
    cmake -S . -B build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DLLAMA_BUILD_TESTS=OFF \
        "${CMAKE_BACKEND_FLAGS[@]}" \
    && cmake --build build --parallel "$JOBS" --target "${BUILD_TARGETS[@]}"
}

# ==============================================================================
#  Non-install actions
# ==============================================================================
detect_platform

case "$ACTION" in
    detect)      banner; echo; show_detection; exit 0 ;;
    list-models) list_models; exit 0 ;;
    health)      echo "llama-server ports:"; health
                 echo "ASR (NeMo) :$ASR_PORT"; if curl -fsS -m 3 "http://127.0.0.1:$ASR_PORT/health" >/dev/null 2>&1; then echo "  UP"; else echo "  DOWN"; fi
                 exit 0 ;;
    asr-start)   start_asr; exit 0 ;;
    asr-stop)    stop_asr; exit 0 ;;
    start)       [[ -x /usr/local/bin/llama-start ]] || die "llama-start not installed yet - run the installer first."
                 exec /usr/local/bin/llama-start ;;
    boot)        [[ -x /usr/local/bin/llama-boot ]] || die "llama-boot not installed yet - run the installer first."
                 exec /usr/local/bin/llama-boot ;;
esac

# ==============================================================================
#  Install
# ==============================================================================
# Skip the slow parts (apt upgrade, deps, git pull, rebuild) when llama-server is
# already built for THIS backend. Force with --update / UPDATE=1.
ALREADY_BUILT=0
CACHE="$LLAMA_DIR/build/CMakeCache.txt"
if [[ "$UPDATE" != "1" && -x "$LLAMA_DIR/build/bin/llama-server" && -f "$CACHE" ]]; then
    case "$BACKEND" in
        cuda)   grep -q "^GGML_CUDA:BOOL=ON"   "$CACHE" && ALREADY_BUILT=1 ;;
        vulkan) grep -q "^GGML_VULKAN:BOOL=ON" "$CACHE" && ALREADY_BUILT=1 ;;
        cpu)    grep -Eq "^GGML_(CUDA|VULKAN):BOOL=ON" "$CACHE" || ALREADY_BUILT=1 ;;
    esac
fi
# Built, but too old for a model that is on disk (CATALOG_NEEDS)? Then update + rebuild after all.
TOO_OLD_FOR=""
if [[ "$ALREADY_BUILT" == "1" ]]; then
    for _n in "${!CATALOG_NEEDS[@]}"; do
        catalog_get "$_n" || continue
        [[ -f "$MODEL_DIR/$C_FILE" ]] || continue
        # shellcheck disable=SC2046
        grep -aqs -- "${CATALOG_NEEDS[$_n]}" $(find "$LLAMA_DIR/build" -maxdepth 3 \( -name 'libllama*.so*' -o -path '*/bin/llama-server' \) 2>/dev/null) \
            || TOO_OLD_FOR+="$_n "
    done
    if [[ -n "$TOO_OLD_FOR" ]]; then ALREADY_BUILT=0; UPDATE=1; fi
fi

banner
step "System information"
show_detection
if [[ "$PLATFORM" == "rpi" ]]; then
    [[ "$ARCH" == "aarch64" ]] || warn "32-bit OS ($ARCH). llama.cpp is much slower / may not build. Use Raspberry Pi OS 64-bit."
    pi_ok='Raspberry Pi ([4-9]|Compute Module [4-9])'
    [[ "$PI_MODEL" =~ $pi_ok ]] || warn "Raspberry Pi 4 or newer is recommended (found: $PI_MODEL)."
    [[ "$MEM_GB" -ge 4 ]] || warn "Under 4 GB RAM: stick to 0.6B-1.7B models and consider adding swap for the build."
fi
[[ "$ALREADY_BUILT" == "1" ]] && ok "llama.cpp already built for $BACKEND at $LLAMA_DIR - skipping the build steps (--update to force)."
[[ -n "$TOO_OLD_FOR" ]] && warn "The llama.cpp build at $LLAMA_DIR is too old for: $TOO_OLD_FOR- updating and rebuilding it. Afterwards: llama-restart -y"

# ------------------------------------------------------------------------------
step "Updating the OS"
if [[ "$ALREADY_BUILT" == "1" ]]; then
    echo "Skipping (already built)."
else
    apt_get update
    if [[ "$NO_UPGRADE" == "1" ]]; then
        echo "Skipping apt upgrade (NO_UPGRADE=1${PLATFORM:+ / $PLATFORM})."
    else
        apt_get -y upgrade
    fi
fi

# ------------------------------------------------------------------------------
step "Installing build dependencies"
COMMON_PKGS=(git build-essential cmake ninja-build ccache pkg-config curl
             libssl-dev libcurl4-openssl-dev ca-certificates iproute2)
VULKAN_PKGS=(libvulkan-dev vulkan-tools mesa-vulkan-drivers glslc spirv-headers)
if [[ "$ALREADY_BUILT" == "1" ]]; then
    echo "Skipping (already built)."
else
    apt_install "${COMMON_PKGS[@]}"
    [[ "$BACKEND" == "vulkan" ]] && apt_install "${VULKAN_PKGS[@]}"
    [[ "$DO_ASR" == "1" ]] && apt_install ffmpeg
fi

# ------------------------------------------------------------------------------
step "Checking GPU / driver ($BACKEND_LABEL)"
case "$BACKEND" in
    cuda)   check_cuda ;;
    vulkan) check_vulkan ;;
    cpu)
        echo "Building CPU-only for: $CPU_MODEL"
        [[ "$HAS_INTEL_GPU" == "1" ]] && echo "Intel GPU present. Intel Arc / Xe may be faster with:  $SCRIPT_NAME --backend vulkan"
        [[ "$PLATFORM" == "rpi" ]] && echo "Raspberry Pi: CPU (NEON) is faster than the V3D GPU for LLMs; keep models small (<= 4B)."
        ;;
esac

# ------------------------------------------------------------------------------
step "Creating directories and permissions"
sudo mkdir -p "$MODEL_DIR" "$LOG_DIR"
sudo chown "$RUN_USER":"$RUN_USER" "$MODEL_DIR" "$LOG_DIR"
echo "Models : $MODEL_DIR"
echo "Logs   : $LOG_DIR"

# GPU device access (/dev/dri/renderD*) for Vulkan, both for you and the systemd units.
UNIT_GROUPS=""
if [[ "$BACKEND" == "vulkan" ]]; then
    for g in render video; do
        if getent group "$g" >/dev/null; then
            UNIT_GROUPS+="$g "
            if ! id -nG "$RUN_USER" | tr ' ' '\n' | grep -qx "$g"; then
                sudo usermod -aG "$g" "$RUN_USER"
                warn "Added $RUN_USER to group '$g' - log out and back in for manual runs to see the GPU."
            fi
        fi
    done
fi

# ------------------------------------------------------------------------------
step "Getting llama.cpp"
if [[ "$ALREADY_BUILT" == "1" ]]; then
    echo "Skipping (already built)."
else
    # A checkout left behind by an earlier root run is not writable by us: take it back.
    if [[ -e "$LLAMA_DIR" ]] && sudo find "$LLAMA_DIR" ! -user "$RUN_USER" -print -quit | grep -q .; then
        warn "$LLAMA_DIR has files not owned by $RUN_USER (earlier root run?) - fixing ownership."
        sudo chown -R "$RUN_USER":"$(id -gn)" "$LLAMA_DIR"
    fi
    if [[ ! -d "$LLAMA_DIR/.git" ]]; then
        rm -rf "$LLAMA_DIR"
        git clone --depth=1 "$LLAMA_REPO" "$LLAMA_DIR"
    fi
    if [[ -n "$LLAMA_REF" ]]; then
        git -C "$LLAMA_DIR" fetch --depth=1 origin "$LLAMA_REF"
        git -C "$LLAMA_DIR" reset --hard FETCH_HEAD
    else
        git -C "$LLAMA_DIR" fetch --depth=1 origin master
        git -C "$LLAMA_DIR" reset --hard origin/master
    fi
    echo "llama.cpp commit: $(git -C "$LLAMA_DIR" log -1 --oneline)"
fi

# ------------------------------------------------------------------------------
step "Building llama.cpp ($BACKEND_LABEL, $JOBS jobs)"
if [[ "$ALREADY_BUILT" == "1" ]]; then
    echo "Skipping (already built)."
else
    [[ "$PLATFORM" == "rpi" ]] && echo "This takes 20-60 minutes on a Raspberry Pi."
    if ! build_llama "$BACKEND"; then
        if [[ "$BACKEND" == "vulkan" ]]; then
            warn "Vulkan build failed (old Vulkan headers / glslc on this release?). Falling back to a CPU build."
            set_backend cpu
            NGL=0; THREADS="$PHYS_CORES"; CTX=8192; UNIT_GROUPS=""
            build_llama cpu || die "CPU build failed too - see the errors above."
            warn "Built CPU-only. Re-run with --backend cpu so later runs don't retry Vulkan."
        elif [[ "$BACKEND" == "cuda" ]]; then
            err "CUDA build failed. Common causes:"
            err "  - gcc too new for nvcc: sudo apt install gcc-13 g++-13, then CUDAHOSTCXX=/usr/bin/g++-13 $SCRIPT_NAME --update"
            err "  - toolkit too old for the GPU (see the checks above)"
            die "Or build without the GPU:  $SCRIPT_NAME --backend cpu"
        else
            die "Build failed - see the errors above."
        fi
    fi
fi
[[ -x "$LLAMA_DIR/build/bin/llama-server" ]] || die "Build finished but llama-server is missing."
ok "Built: $LLAMA_DIR/build/bin"

# ------------------------------------------------------------------------------
step "Installing commands and helpers"
BIN_DIR="$LLAMA_DIR/build/bin"
sudo ln -sf "$BIN_DIR/llama-cli" /usr/local/bin/llama
for CMD in llama-cli llama-bench llama-quantize llama-perplexity; do   # llama-server: guarded wrapper, below
    if [[ -x "$BIN_DIR/$CMD" ]]; then
        sudo ln -sf "$BIN_DIR/$CMD" "/usr/local/bin/$CMD"
        echo "Installed: /usr/local/bin/$CMD"
    fi
done

# Interactive pickers. Machine values are baked in; the rest is copied verbatim.
write_picker() { # $1 = output file, $2 = cli | server
    {
        echo '#!/usr/bin/env bash'
        echo "# Generated by $SCRIPT_NAME v$SCRIPT_VERSION for: $PLATFORM_LABEL ($BACKEND_LABEL)"
        echo '# Usage: pick a model from the list, or pass a .gguf path as $1.'
        echo 'set -euo pipefail'
        printf 'MODEL_DIR=%q\nNGL=%q\nCTX=%q\nTHREADS=%q\nBACKEND_LABEL=%q\nPORT=%q\n' \
            "$MODEL_DIR" "$NGL" "$CTX" "$THREADS" "$BACKEND_LABEL" "$SERVER_PORT"
        cat <<'EOF'

if [[ $# -ge 1 ]]; then
    MODEL="$1"
else
    mapfile -t MODELS < <(find "$MODEL_DIR" -maxdepth 1 -type f -iname "*.gguf" ! -iname "*mmproj*" -printf "%f\n" | sort)
    if [[ ${#MODELS[@]} -eq 0 ]]; then
        echo
        echo "No GGUF models found in:"
        echo "  $MODEL_DIR"
        echo
        echo "Copy a .gguf model there (or run the installer with --download) and try again."
        exit 1
    fi
    echo
    echo "Available GGUF models:"
    echo
    for i in "${!MODELS[@]}"; do
        printf "  %2d) %s\n" "$((i + 1))" "${MODELS[$i]}"
    done
    echo
    read -rp "Select model [1-${#MODELS[@]}]: " choice
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || (( choice < 1 || choice > ${#MODELS[@]} )); then
        echo "Invalid selection."
        exit 1
    fi
    MODEL="${MODEL_DIR}/${MODELS[$((choice - 1))]}"
fi

echo
echo "Model   : $MODEL"
echo "Backend : $BACKEND_LABEL  (-ngl $NGL -c $CTX -t $THREADS)"
EOF
        if [[ "$2" == "cli" ]]; then
            cat <<'EOF'
echo
if [[ "${MODEL,,}" == *embed* ]]; then
    echo "That is an embedding model - it cannot chat."
    echo "Serve it with:  ~/llama-server.sh \"$MODEL\""
    echo "then POST text to http://<host>:$PORT/v1/embeddings"
    exit 1
fi
# New llama-cli is chat-only by default; -cnv now belongs to llama-completion.
exec llama-cli -m "$MODEL" -ngl "$NGL" -c "$CTX" -t "$THREADS" -n -1 \
    --temp 0.2 --top-p 0.9 --repeat-penalty 1.1
EOF
        else
            cat <<'EOF'
echo "URL     : http://0.0.0.0:$PORT  (alias 'primary'; LAN / Tailscale only, enforced by ufw)"
echo
MODE_FLAGS=(--jinja)
[[ "${MODEL,,}" == *embed* ]] && MODE_FLAGS=(--embeddings --pooling last -ub 8192 -b 8192)
exec llama-server -m "$MODEL" --alias primary -ngl "$NGL" -c "$CTX" -t "$THREADS" \
    --host 0.0.0.0 --port "$PORT" "${MODE_FLAGS[@]}"
EOF
        fi
    } > "$1"
    chmod +x "$1"
    echo "Installed: $1"
}
write_picker "$RUN_HOME/run-llama.sh"    cli
write_picker "$RUN_HOME/llama-server.sh" server

# Shared flags for every systemd unit. GPU: few CPU threads (the GPU does the work),
# 2 slots so a second request doesn't queue, small host-RAM prompt cache.
# CPU: all physical cores, 1 slot. Confirm --sleep-idle-seconds exists: llama-server --help | grep -i sleep
if [[ "$BACKEND" == "cpu" ]]; then
    COMMON_FLAGS="-ngl 0 -c $CTX -np 1 -fa on --cache-ram 512 -t $THREADS -tb $NPROC --jinja"
    EMBED_FLAGS="-ngl 0 -c 8192 -np 1 -b 8192 -ub 8192 --cache-ram 0 -t $THREADS -tb $NPROC --embeddings --pooling last"
else
    COMMON_FLAGS="-ngl $NGL -c $CTX -np 2 -fa on --cache-ram 1024 -t $THREADS -tb $THREADS --jinja"
    # Embeddings: an input must fit in ONE micro-batch (-b/-ub = longest input in tokens);
    # no big KV cache and no prompt cache needed. Qwen3-Embedding uses last-token pooling.
    # Vulkan on an AMD iGPU (Strix Halo etc.): the GPU's memory is GTT, shared system RAM that EVERY loaded
    # model draws from. When it runs out the kernel logs "amdgpu: Not enough memory for command submission!"
    # and "amdgpu_vm_validate() failed", and llama-server reports "vk::Queue::submit: ErrorDeviceLost" (or
    # OutOfDeviceMemory). The process KEEPS RUNNING and fails every request until it is restarted
    # (llama-watchdog does that). A 8192-token micro-batch also needs a much bigger compute buffer than a
    # 4096 one, and two slots a bigger KV cache, so Vulkan gets 4096 and one slot; CUDA keeps 8192 and two.
    # Inputs longer than the micro-batch are refused, so raise it if you embed long documents.
    # Override: EMBED_UB=8192 EMBED_NP=2 EMBED_CTX=16384 EMBED_FA=on|off EMBED_SLEEP=<seconds>
    # Small NVIDIA cards (< 12 GB, e.g. RTX 2070 8 GB): the 4B Q8 model is ~4.2 GB, 16384 tokens of KV cache for
    # 2 slots ~2.4 GB and an 8192 micro-batch a ~1.4 GB compute buffer, so it dies with "cudaMalloc failed: out of
    # memory" even on an empty card. Use one slot, 8192 context and a 4096 micro-batch (~6 GB total).
    if [[ "$BACKEND" == "vulkan" ]]; then _e_ub=4096; _e_np=1; _e_ctx=8192
    elif [[ "$BACKEND" == "cuda" && "${NV_VRAM_MB:-0}" -gt 0 && "${NV_VRAM_MB:-0}" -lt 12000 ]]; then _e_ub=4096; _e_np=1; _e_ctx=8192
    else _e_ub=8192; _e_np=2; _e_ctx=16384; fi
    EMBED_UB="${EMBED_UB:-$_e_ub}"
    EMBED_FLAGS="-ngl $NGL -c ${EMBED_CTX:-$_e_ctx} -np ${EMBED_NP:-$_e_np} -b $EMBED_UB -ub $EMBED_UB -fa ${EMBED_FA:-on} --cache-ram 0 -t $THREADS -tb $THREADS --embeddings --pooling last"
fi
[[ -n "${EMBED_SLEEP:-}" ]] && EMBED_FLAGS+=" --sleep-idle-seconds $EMBED_SLEEP"
UNIT_ENV=""
if [[ "$BACKEND" == "cuda" && -n "${CUDA_HOME:-}" && -d "${CUDA_HOME}/lib64" ]]; then
    UNIT_ENV="Environment=LD_LIBRARY_PATH=${CUDA_HOME}/lib64"
fi

# llama-guard -- refuse to start a second llama-server for a model that is already running.
# Two copies of the same model (e.g. a systemd unit plus a leftover manual/nohup start on another
# port, or two installers' units) double its GPU/GTT memory and push the box into swap.
# "Same model" = same base name with the quant/shard suffix dropped, so gemma-4-26B-A4B-it-UD-Q4_K_XL
# and gemma-4-26B-A4B-it-qat-Q4_0 count as one. It checks EVERY running llama-server (any binary,
# any installer), not only ours. LLAMA_ALLOW_DUP=1 skips the check.
sudo tee /usr/local/bin/llama-guard >/dev/null <<'EOF'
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
    for (( i = 0; i < ${#ARGS[@]} - 1; i++ )); do
        for o in "$@"; do [[ "${ARGS[$i]}" == "$o" ]] && { echo "${ARGS[$((i + 1))]}"; return; }; done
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
started_at() { awk '{ print $22 }' "/proc/$1/stat" 2>/dev/null; }   # clock ticks since boot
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
sudo chmod +x /usr/local/bin/llama-guard
echo "Installed: /usr/local/bin/llama-guard"

# Claim dir + lock for llama-guard (tmpfs, recreated at every boot). 1777: units and manual starts
# run as different users; each writes its own <key>.<pid> file.
sudo tee /etc/tmpfiles.d/llama-guard.conf >/dev/null <<'TMPF'
d /run/llama-guard       1777 root root -
f /run/llama-guard/.lock 0644 root root -
TMPF
sudo systemd-tmpfiles --create /etc/tmpfiles.d/llama-guard.conf

# The real binary lives behind a fixed path; /usr/local/bin/llama-server becomes a wrapper that goes
# through llama-guard, so a hand-typed "llama-server -m ..." can't start a duplicate either.
# Units call llama-guard + the real binary directly, so they stay guarded even if another installer
# (install_llama_cpp_ubuntu24.04.sh copies its binary over /usr/local/bin/llama-server) replaces the wrapper.
# Running $BIN_DIR/llama-server by its full path still bypasses the guard.
LLAMA_REAL=/usr/local/lib/llama/llama-server
sudo mkdir -p "${LLAMA_REAL%/*}"
sudo ln -sfn "$BIN_DIR/llama-server" "$LLAMA_REAL"
# Write next to it and rename: never write THROUGH an existing symlink (that would overwrite the binary).
printf '#!/bin/sh\n# llama-server wrapper (%s): refuses a 2nd copy of a running model. LLAMA_ALLOW_DUP=1 overrides.\nexec /usr/local/bin/llama-guard exec %s "$@"\n' \
    "$SCRIPT_NAME" "$LLAMA_REAL" | sudo tee /usr/local/bin/.llama-server.new >/dev/null
sudo chmod 755 /usr/local/bin/.llama-server.new
sudo mv -f /usr/local/bin/.llama-server.new /usr/local/bin/llama-server
echo "Installed: /usr/local/bin/llama-server (guarded wrapper -> $LLAMA_REAL)"

# llama-add-service <alias> <model> <port> [flags] -- one systemd unit per model.
{
    echo '#!/usr/bin/env bash'
    echo "# Generated by $SCRIPT_NAME v$SCRIPT_VERSION for: $PLATFORM_LABEL ($BACKEND_LABEL)"
    printf 'RUN_USER=%q\nMODEL_DIR=%q\nLOG_DIR=%q\nDEFAULT_FLAGS=%q\nUNIT_ENV=%q\nUNIT_GROUPS=%q\n' \
        "$RUN_USER" "$MODEL_DIR" "$LOG_DIR" "$COMMON_FLAGS" "$UNIT_ENV" "${UNIT_GROUPS% }"
    cat <<'EOF'
set -euo pipefail
usage() {
    cat <<U
Usage: llama-add-service <alias> <model.gguf> <port> [extra llama-server flags...]
       llama-add-service --remove <alias>
  <model.gguf>  a file in $MODEL_DIR or an absolute path
  env COMMON_FLAGS=...   replaces the shared flags: $DEFAULT_FLAGS
  env MMPROJ=/path.gguf  adds --mmproj (vision)
Creates /etc/systemd/system/llama-<alias>.service. It is NOT started or enabled:
  sudo systemctl start llama-<alias>      sudo systemctl enable llama-<alias>   (boot)
U
}
if [[ "${1:-}" == "--remove" ]]; then
    [[ -n "${2:-}" ]] || { usage; exit 1; }
    sudo systemctl disable --now "llama-$2.service" 2>/dev/null || true
    sudo rm -f "/etc/systemd/system/llama-$2.service" && sudo systemctl daemon-reload
    echo "Removed llama-$2.service"; exit 0
fi
[[ $# -ge 3 ]] || { usage; exit 1; }
name="$1" model="$2" port="$3"; shift 3
[[ "$name" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "ERROR: alias may only contain letters, digits, . _ -"; exit 1; }
[[ "$port" =~ ^[0-9]+$ ]]          || { echo "ERROR: port must be a number"; exit 1; }
[[ "$model" == /* ]] || model="$MODEL_DIR/$model"
[[ -f "$model" ]] || { echo "ERROR: model not found: $model"; exit 1; }
flags="${COMMON_FLAGS:-$DEFAULT_FLAGS}"
[[ -n "${MMPROJ:-}" ]] && flags+=" --mmproj ${MMPROJ}"
[[ $# -gt 0 ]] && flags+=" $*"

# MTP speculative decoding (--spec-type draft-mtp, Qwen4): a build without --spec-type would refuse to start, so drop
# the MTP flags there; and a missing draft-head file (-md) is dropped too: the model's built-in MTP layer is used.
if [[ " $flags " == *" --spec-type "* ]]; then
    help="$(/usr/local/lib/llama/llama-server --help 2>&1 || true)"
    if [[ "$help" != *--spec-type* ]]; then
        flags="$(sed -E 's/(^| )(-md|--model-draft) [^ ]+//; s/(^| )--spec-type [^ ]+//; s/(^| )--spec-draft-n-max [^ ]+//' <<<"$flags")"
        echo "note: this llama.cpp build has no --spec-type, so ${name} runs WITHOUT MTP (update llama.cpp: installer --update, then re-run it)"
    else
        md="$(sed -nE 's/.*(^| )(-md|--model-draft) ([^ ]+).*/\3/p' <<<"$flags")"
        if [[ -n "$md" && ! -f "$md" ]]; then
            flags="$(sed -E 's/(^| )(-md|--model-draft) [^ ]+//' <<<"$flags")"
            echo "note: draft head $md not found, so ${name} uses the MTP layer built into the model"
        fi
        [[ "$help" == *draft-mtp* ]] || echo "note: could not confirm this llama.cpp knows --spec-type draft-mtp; if ${name} fails to start, update llama.cpp"
    fi
fi

# Nice/OOMScoreAdjust: on a shared host the kernel should kill (and systemd restart)
# a llama instance before anything else. MemoryMax is deliberately not set: GPU/GTT
# memory isn't charged to the cgroup, so it wouldn't cap anything useful.
sudo tee "/etc/systemd/system/llama-${name}.service" >/dev/null <<UNIT
[Unit]
Description=llama.cpp server - ${name} (port ${port})
After=network-online.target
Wants=network-online.target

[Service]
User=${RUN_USER}
${UNIT_GROUPS:+SupplementaryGroups=${UNIT_GROUPS}}
${UNIT_ENV}
ExecStart=/usr/local/bin/llama-guard exec /usr/local/lib/llama/llama-server -m ${model} --alias ${name} --host 0.0.0.0 --port ${port} ${flags}
Nice=10
OOMScoreAdjust=500
StandardOutput=append:${LOG_DIR}/llama-${name}.log
StandardError=inherit
Restart=on-failure
RestartSec=5
# 75 = llama-guard found this model already running elsewhere: fail once, don't retry every 5s.
RestartPreventExitStatus=75

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
echo "llama-${name}.service -> :${port}   (sudo systemctl start llama-${name})"
EOF
} | sudo tee /usr/local/bin/llama-add-service >/dev/null
sudo chmod +x /usr/local/bin/llama-add-service
echo "Installed: /usr/local/bin/llama-add-service"

# llama-download -- step 1 of 3: pick catalog models and download them. Each download gets a llama-<name>
# unit that is NOT started and NOT enabled (step 2: llama-start, step 3: llama-boot).
{
    echo '#!/usr/bin/env bash'
    echo "# Generated by $SCRIPT_NAME v$SCRIPT_VERSION for: $PLATFORM_LABEL ($BACKEND_LABEL)"
    printf 'MODEL_DIR=%q\nEMBED_FLAGS=%q\nSUGGESTED=%q\n' "$MODEL_DIR" "$EMBED_FLAGS" "$(pick_default_model)"
    declare -p CATALOG CATALOG_FILES
    cat <<'EOF'
# llama-download               menu: tick catalog models, Enter downloads them
# llama-download <name>...     download these (no menu)
# llama-download --list        catalog, download sizes, what is on disk
# Downloads resume and skip finished files. Each one gets a llama-<name> systemd unit that is NOT started
# and NOT enabled:  llama-start <name>  runs it now,  llama-boot  picks what starts at boot.
# HF_TOKEN=... for gated Hugging Face repos.
set -uo pipefail
c_g=$'\033[32m'; c_y=$'\033[33m'; c_r=$'\033[31m'; c_b=$'\033[36m'; c_d=$'\033[2m'; c_0=$'\033[0m'
auth=(); [[ -n "${HF_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer ${HF_TOKEN}")

human() { awk -v b="$1" 'BEGIN { if (b <= 0) print "?"; else if (b >= 1073741824) printf "%.1fG", b / 1073741824; else printf "%dM", b / 1048576 }'; }
mmproj_local() { local r="${1##*/}"; echo "${r%-GGUF}-$2"; }

NAMES=(); FILES=(); REPOS=(); MMPROJS=(); PORTS=(); KINDS=(); EXTRAS=(); HAVE=(); RSIZE=()
# "<path in repo> <local file name>" for every file of catalog entry $1: one, or several for a split model / draft head.
parts() {
    local r
    if [[ -n "${CATALOG_FILES[${NAMES[$1]}]:-}" ]]; then
        for r in ${CATALOG_FILES[${NAMES[$1]}]}; do echo "$r ${r##*/}"; done
    else
        echo "${FILES[$1]} ${FILES[$1]}"
    fi
}
optional_part() { [[ "$1" == MTP/* || "$1" == mtp-* ]]; }   # a draft head: the model runs without it
load() {
    local line n f r mm p k x have rp lp
    NAMES=(); FILES=(); REPOS=(); MMPROJS=(); PORTS=(); KINDS=(); EXTRAS=(); HAVE=()
    for line in "${CATALOG[@]}"; do
        IFS='|' read -r n f r mm p k x <<<"$line"
        NAMES+=("$n"); FILES+=("$f"); REPOS+=("$r"); MMPROJS+=("$mm"); PORTS+=("$p"); KINDS+=("$k"); EXTRAS+=("$x")
        have=yes
        while read -r rp lp; do [[ -s "$MODEL_DIR/$lp" ]] || have=-; done < <(parts $(( ${#NAMES[@]} - 1 )))
        HAVE+=("$have")
    done
}

# Download sizes, fetched in parallel (HEAD requests; 0 = unknown).
remote_sizes() {
    local tmp i
    tmp="$(mktemp -d)"
    local rp lp k s
    for i in "${!NAMES[@]}"; do
        [[ -n "${REPOS[$i]}" ]] || continue
        k=0
        while read -r rp lp; do
            k=$((k + 1))
            ( curl -sI -m 8 "${auth[@]}" "https://huggingface.co/${REPOS[$i]}/resolve/main/$rp" 2>/dev/null \
                | tr -d '\r' | awk -F': *' 'tolower($1) == "x-linked-size" { print $2; exit }' > "$tmp/$i.$k" ) &
        done < <(parts "$i")
    done
    wait
    RSIZE=()
    for i in "${!NAMES[@]}"; do
        RSIZE[i]=0
        for s in "$tmp/$i".*; do                          # all parts together; one unknown part = unknown
            [[ -f "$s" ]] || continue
            s="$(cat "$s")"
            if [[ "$s" =~ ^[0-9]+$ ]]; then RSIZE[i]=$(( RSIZE[i] + s )); else RSIZE[i]=0; break; fi
        done
        if [[ "${HAVE[$i]}" == "yes" ]]; then
            RSIZE[i]=0
            while read -r rp lp; do RSIZE[i]=$(( RSIZE[i] + $(stat -c%s "$MODEL_DIR/$lp") )); done < <(parts "$i")
        fi
    done
    rm -rf "$tmp"
}
free_bytes() { df -B1 --output=avail "$MODEL_DIR" 2>/dev/null | tail -1 | tr -d ' '; }

draw() {
    local i mark need=0 col
    echo
    echo "${c_b}Model catalog${c_0}  (-> $MODEL_DIR, $(human "$(free_bytes)") free; * = suggested for this machine)"
    printf "  %3s  %-3s  %-18s %-5s  %-5s  %6s  %-7s %s\n" "#" GET NAME PORT KIND SIZE ON-DISK FILE
    for i in "${!NAMES[@]}"; do
        mark="[ ]"
        if [[ "${SEL[$i]:-0}" == "1" ]]; then
            mark="[${c_g}x${c_0}]"; [[ "${HAVE[$i]}" == "yes" ]] || need=$(( need + RSIZE[i] ))
        fi
        if [[ "${HAVE[$i]}" == "yes" ]]; then col="$c_g"; else col="$c_d"; fi
        printf "  %3s  %s  %-18s %-5s  %-5s  %6s  %s%-7s%s %s\n" "$((i + 1))" "$mark" \
            "${NAMES[$i]}$([[ "${NAMES[$i]}" == "$SUGGESTED" ]] && echo '*')" "${PORTS[$i]}" "${KINDS[$i]}" \
            "$(human "${RSIZE[$i]:-0}")" "$col" "${HAVE[$i]}" "$c_0" "${FILES[$i]}"
    done
    echo
    echo "  To download: $(human "$need")   (free: $(human "$(free_bytes)"))"
}

toggle() { # "1 3 5-7", "1,2"
    local tok lo hi n
    for tok in ${1//,/ }; do
        if [[ "$tok" =~ ^([0-9]+)-([0-9]+)$ ]]; then lo="${BASH_REMATCH[1]}"; hi="${BASH_REMATCH[2]}"
        elif [[ "$tok" =~ ^[0-9]+$ ]]; then lo="$tok"; hi="$tok"
        else echo "  ${c_y}ignored '$tok'${c_0}"; continue; fi
        for (( n = lo; n <= hi; n++ )); do
            (( n >= 1 && n <= ${#NAMES[@]} )) && SEL[n - 1]=$(( 1 - ${SEL[n - 1]:-0} ))
        done
    done
}

hf_get() { # repo remote_file local_path
    local url="https://huggingface.co/$1/resolve/main/$2" out="$3"
    if [[ -s "$out" ]]; then echo "  already on disk: $(basename "$out")"; return 0; fi
    echo "  downloading $1 :: $2"
    if ! curl -fL --retry 5 --retry-delay 5 -C - "${auth[@]}" -o "$out.part" "$url"; then
        echo "  ${c_r}download failed: $url${c_0} (partial file kept for resume: $out.part; gated repo? set HF_TOKEN)"
        return 1
    fi
    mv "$out.part" "$out"
    if [[ "$out" == *.gguf && "$(head -c4 "$out")" != "GGUF" ]]; then
        rm -f "$out"; echo "  ${c_r}$url is not a GGUF file (HTML error page?)${c_0}"; return 1
    fi
}

make_unit() { # index -> llama-<name>.service (not started, not enabled)
    local i="$1" mm=""
    if [[ -n "${MMPROJS[$i]}" && -f "$MODEL_DIR/$(mmproj_local "${REPOS[$i]}" "${MMPROJS[$i]}")" ]]; then
        mm="$MODEL_DIR/$(mmproj_local "${REPOS[$i]}" "${MMPROJS[$i]}")"
    fi
    if [[ "${KINDS[$i]}" == "embed" ]]; then
        # shellcheck disable=SC2086
        COMMON_FLAGS="$EMBED_FLAGS" MMPROJ="$mm" llama-add-service "${NAMES[$i]}" "${FILES[$i]}" "${PORTS[$i]}" ${EXTRAS[$i]} | sed 's/^/  /'
    else
        # shellcheck disable=SC2086
        MMPROJ="$mm" llama-add-service "${NAMES[$i]}" "${FILES[$i]}" "${PORTS[$i]}" ${EXTRAS[$i]} | sed 's/^/  /'
    fi
}

download() {
    local i todo=() got=() need=0 free ans ok rp lp
    for i in "${!NAMES[@]}"; do
        [[ "${SEL[$i]:-0}" == "1" ]] || continue
        if [[ -z "${REPOS[$i]}" ]]; then echo "  ${c_y}skip ${NAMES[$i]}: no download source (copy ${FILES[$i]} to $MODEL_DIR)${c_0}"; continue; fi
        todo+=("$i"); [[ "${HAVE[$i]}" == "yes" ]] || need=$(( need + RSIZE[i] ))
    done
    [[ ${#todo[@]} -gt 0 ]] || { echo "  Nothing selected."; return 0; }
    [[ -w "$MODEL_DIR" ]] || { echo "  ${c_r}$MODEL_DIR is not writable by $(id -un)${c_0}"; return 1; }
    free="$(free_bytes)"
    if [[ "$free" =~ ^[0-9]+$ ]] && (( need > free )); then
        echo "  ${c_r}Needs $(human "$need") but only $(human "$free") is free in $MODEL_DIR.${c_0}"
        ans=n; [[ -t 0 ]] && { read -rp "  Download anyway? [y/N] " ans || ans=n; }
        [[ "$ans" =~ ^[Yy] ]] || return 1
    fi
    for i in "${todo[@]}"; do
        echo
        echo "${c_b}${NAMES[$i]}${c_0}"
        ok=1
        while read -r rp lp; do
            if ! hf_get "${REPOS[$i]}" "$rp" "$MODEL_DIR/$lp"; then
                if optional_part "$rp"; then echo "  ${c_y}draft head $lp failed: the model will use its built-in MTP layer${c_0}"
                else ok=0; break; fi
            fi
        done < <(parts "$i")
        [[ "$ok" == "1" ]] || continue
        if [[ -n "${MMPROJS[$i]}" ]]; then
            hf_get "${REPOS[$i]}" "${MMPROJS[$i]}" "$MODEL_DIR/$(mmproj_local "${REPOS[$i]}" "${MMPROJS[$i]}")" \
                || echo "  ${c_y}vision projector failed; the model still works for text${c_0}"
        fi
        make_unit "$i"
        got+=("${NAMES[$i]}")
    done
    echo
    if [[ ${#got[@]} -gt 0 ]]; then
        echo "${c_g}Downloaded: ${got[*]}${c_0}   (units created: not started, not enabled at boot)"
        echo "  Start now:      llama-start ${got[*]}     (or the menu: llama-start)"
        echo "  Start at boot:  llama-boot"
    fi
}

load
SEL=()
case "${1:-}" in
    --list|-l) remote_sizes; draw; exit 0 ;;
    -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac

if [[ $# -gt 0 ]]; then
    for want in "${@//,/ }"; do
        for w in $want; do
            hit=0
            for i in "${!NAMES[@]}"; do [[ "${NAMES[$i]}" == "$w" ]] && { SEL[i]=1; hit=1; }; done
            [[ "$hit" == "1" ]] || echo "  ${c_y}unknown model '$w' (llama-download --list)${c_0}"
        done
    done
    remote_sizes; download; exit $?
fi

[[ -t 0 ]] || { echo "Not a terminal: use  llama-download <name>...  (names: llama-download --list)"; exit 1; }
echo "Checking download sizes..."
remote_sizes
while true; do
    draw
    echo
    echo "  Type numbers to toggle (e.g. 1 3 or 2-4), s = the suggested model, n = none."
    read -rp "  Press Enter to download the selection, q to quit: " ans || exit 0
    case "$ans" in
        "")   break ;;
        q|Q)  exit 0 ;;
        n|N)  SEL=() ;;
        s|S)  for i in "${!NAMES[@]}"; do [[ "${NAMES[$i]}" == "$SUGGESTED" ]] && SEL[i]=1; done ;;
        *)    toggle "$ans" ;;
    esac
done
download
EOF
} | sudo tee /usr/local/bin/llama-download >/dev/null
sudo chmod +x /usr/local/bin/llama-download
echo "Installed: /usr/local/bin/llama-download"

# llama-watchdog -- restart a llama-server whose GPU device was lost. Such a server keeps running and
# fails every request, so systemd's Restart=on-failure never fires; this reads each unit's log instead.
{
    printf '#!/usr/bin/env bash
LOG_DIR=%q
' "$LOG_DIR"
    cat <<'LLAMA_WATCHDOG_EOF'
set -uo pipefail
# llama-watchdog [--dry-run] [--list]
#
# A llama-server whose Vulkan device was lost ("vk::Queue::submit: ErrorDeviceLost") does NOT exit: it keeps
# running and fails every request until it is restarted, so systemd's Restart=on-failure never helps.
# This looks at each running llama-*.service's log and restarts the unit when a lost device or a GPU out-of-memory
# error shows up in it (on an AMD iGPU the kernel says "amdgpu: Not enough memory for command submission").
# It never sends a request to a model (that would wake sleeping models and use the GPU).
#
# Runs every minute from llama-watchdog.timer. Settings in /etc/default/llama-watchdog (optional):
#   WATCHDOG_PATTERN='...'              extended regex of log lines that mean "broken, restart me"
#   WATCHDOG_MAX_RESTARTS_PER_HOUR=3    per unit; past that it logs "giving up" and leaves the unit alone
#   WATCHDOG_HEALTH=1                   also restart a unit whose /health fails 3 runs in a row (off by default:
#                                       a sleeping model may not answer /health, and a restart is disruptive)
#   WATCHDOG_DISABLE="alias1 alias2"    units to leave alone
[[ -r /etc/default/llama-watchdog ]] && . /etc/default/llama-watchdog
: "${LOG_DIR:=/var/log/ai}"
: "${STATE_DIR:=/var/lib/llama-watchdog}"
: "${UNIT_DIR:=/etc/systemd/system}"
DRM_DIR="${DRM_DIR:-/sys/class/drm}"
PATTERN="${WATCHDOG_PATTERN:-ErrorDeviceLost|VK_ERROR_DEVICE_LOST|vk::[A-Za-z:_]*DeviceLost|ErrorOutOfDeviceMemory|vk::[A-Za-z:_]*OutOfDeviceMemory|Not enough memory for command submission|[Dd]evice lost|GPU hang}"
MAX_PER_HOUR="${WATCHDOG_MAX_RESTARTS_PER_HOUR:-3}"
TAIL_LINES="${WATCHDOG_TAIL_LINES:-3000}"
# Lines that mean "the server (re)started or reloaded its model": an error before one of these is history.
START_MARK='server is listening|starting the main loop|load_model: loading model|llama_model_loader: loaded meta data'

DRY=0
LIST=0
for a in "$@"; do
    case "$a" in
        --dry-run) DRY=1 ;;
        --list) LIST=1 ;;
        -h|--help) sed -n '/^# llama-watchdog/,/^#   WATCHDOG_DISABLE/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    esac
done

SUDO=""
[[ "$(id -u)" -eq 0 ]] || SUDO="sudo"
mkdir -p "$STATE_DIR" 2>/dev/null || true
LOG="$LOG_DIR/llama-watchdog.log"

say() {
    local line
    line="$(date '+%F %T') $*"
    printf '%s\n' "$line"
    printf '%s\n' "$line" >>"$LOG" 2>/dev/null || true
}

# One line of GPU memory use (AMD: GTT is shared system RAM, VRAM the carve-out), for the log.
gpu_mem() {
    local d gt gu vt vu
    for d in "$DRM_DIR"/card*/device; do
        [[ -r "$d/mem_info_gtt_total" ]] || continue
        gt="$(cat "$d/mem_info_gtt_total" 2>/dev/null)"
        gu="$(cat "$d/mem_info_gtt_used" 2>/dev/null)"
        vt="$(cat "$d/mem_info_vram_total" 2>/dev/null)"
        vu="$(cat "$d/mem_info_vram_used" 2>/dev/null)"
        awk -v gu="$gu" -v gt="$gt" -v vu="$vu" -v vt="$vt" 'BEGIN { g = 1073741824; printf "GPU memory now: GTT %.1f / %.1f GiB, VRAM %.1f / %.1f GiB", gu / g, gt / g, vu / g, vt / g }'
        return 0
    done
    return 0
}

fsize() { stat -c %s "$1" 2>/dev/null || stat -f %z "$1" 2>/dev/null || echo 0; }

# The error line, if the log has one after the latest (re)start marker. Used the first time a unit is seen.
broken_now() {
    tail -n "$TAIL_LINES" "$1" 2>/dev/null | awk -v pat="$PATTERN" -v mark="$START_MARK" '
        $0 ~ mark { hit = ""; next }
        $0 ~ pat  { hit = $0 }
        END { if (hit != "") print hit }'
}

# The first error line in what the log gained since byte $2.
broken_since() {
    tail -c +"$(($2 + 1))" "$1" 2>/dev/null | grep -Eam1 -e "$PATTERN" || true
}

# Restarts of this unit in the last hour; also prunes the list.
recent_restarts() {
    local f="$STATE_DIR/$1.restarts" now cutoff kept=""
    now="$(date +%s)"
    cutoff=$((now - 3600))
    [[ -f "$f" ]] || { echo 0; return; }
    while read -r t; do
        [[ "$t" =~ ^[0-9]+$ ]] && [[ "$t" -ge "$cutoff" ]] && kept="$kept$t"$'\n'
    done <"$f"
    printf '%s' "$kept" >"$f"
    printf '%s' "$kept" | grep -c . || true
}

restart_unit() { # alias reason
    local alias="$1" reason="$2" n
    n="$(recent_restarts "$alias")"
    if [[ "$n" -ge "$MAX_PER_HOUR" ]]; then
        # Say it once per hour, not every minute.
        local gf="$STATE_DIR/$alias.gaveup" now
        now="$(date +%s)"
        if [[ ! -f "$gf" ]] || [[ $((now - $(cat "$gf" 2>/dev/null || echo 0))) -ge 3600 ]]; then
            mem="$(gpu_mem)"
            say "GIVING UP on llama-$alias: $n restarts in the last hour and it still fails ($reason).${mem:+ $mem.} If the GPU is out of memory, stop a model that is not needed (llama-status shows who uses what); else check: dmesg -T | grep -i -E 'amdgpu|gpu reset'. Then: sudo systemctl restart llama-$alias"
            printf '%s' "$now" >"$gf"
        fi
        return 0
    fi
    if [[ "$DRY" == "1" ]]; then
        say "would restart llama-$alias ($reason)"
        return 0
    fi
    mem="$(gpu_mem)"
    say "restarting llama-$alias: $reason${mem:+ | $mem}"
    if $SUDO systemctl restart "llama-$alias.service"; then
        date +%s >>"$STATE_DIR/$alias.restarts"
        # Everything the log holds now is history; only what it gains from here on counts.
        fsize "$LOG_DIR/llama-$alias.log" >"$STATE_DIR/$alias.offset"
        rm -f "$STATE_DIR/$alias.healthfails" "$STATE_DIR/$alias.gaveup"
    else
        say "restart of llama-$alias FAILED"
    fi
}

units="$(systemctl list-units 'llama-*.service' --state=active --no-legend --plain 2>/dev/null | awk '{print $1}')"
for unit in $units; do
    alias="${unit#llama-}"
    alias="${alias%.service}"
    [[ "$alias" == "watchdog" ]] && continue
    case " ${WATCHDOG_DISABLE:-} " in *" $alias "*) continue ;; esac
    log="$LOG_DIR/llama-$alias.log"
    [[ -f "$log" ]] || continue
    size="$(fsize "$log")"
    off_file="$STATE_DIR/$alias.offset"
    reason=""

    if [[ ! -f "$off_file" ]]; then
        # First time we see this unit: judge by what is in the log now.
        line="$(broken_now "$log")"
        [[ -n "$line" ]] && reason="GPU error: ${line:0:160}"
        offset=0
    else
        offset="$(cat "$off_file" 2>/dev/null || echo 0)"
        [[ "$offset" =~ ^[0-9]+$ ]] || offset=0
        [[ "$offset" -gt "$size" ]] && offset=0 # the log was rotated or truncated
        line="$(broken_since "$log" "$offset")"
        [[ -n "$line" ]] && reason="GPU error: ${line:0:160}"
    fi
    printf '%s' "$size" >"$off_file"

    if [[ -z "$reason" && "${WATCHDOG_HEALTH:-0}" == "1" ]]; then
        port="$(sed -nE 's/^ExecStart=.*--port ([0-9]+).*/\1/p' "$UNIT_DIR/$unit" 2>/dev/null | head -1)"
        hf="$STATE_DIR/$alias.healthfails"
        if [[ -n "$port" ]] && ! curl -fsS -m 5 "http://127.0.0.1:$port/health" >/dev/null 2>&1; then
            fails=$(($(cat "$hf" 2>/dev/null || echo 0) + 1))
            printf '%s' "$fails" >"$hf"
            [[ "$fails" -ge 3 ]] && reason="/health failed $fails runs in a row"
        else
            rm -f "$hf"
        fi
    fi

    if [[ "$LIST" == "1" ]]; then
        if [[ -z "${listed:-}" ]]; then
            mem="$(gpu_mem)"
            [[ -n "$mem" ]] && echo "$mem"
            listed=1
        fi
        printf '%-28s log %s bytes, restarts in the last hour: %s%s\n' "llama-$alias" "$size" "$(recent_restarts "$alias")" "${reason:+  <- $reason}"
        continue
    fi
    [[ -n "$reason" ]] && restart_unit "$alias" "$reason"
done
exit 0
LLAMA_WATCHDOG_EOF
} | sudo tee /usr/local/bin/llama-watchdog >/dev/null
sudo chmod +x /usr/local/bin/llama-watchdog
echo "Installed: /usr/local/bin/llama-watchdog"
if [[ "${NO_WATCHDOG:-0}" == "1" ]]; then
    echo "Skipping the llama watchdog timer (NO_WATCHDOG=1)."
else
    sudo mkdir -p /var/lib/llama-watchdog
    sudo tee /etc/systemd/system/llama-watchdog.service >/dev/null <<'LLAMA_WD_SERVICE'
[Unit]
Description=llama.cpp watchdog - restart llama-server units whose GPU device was lost

[Service]
Type=oneshot
ExecStart=/usr/local/bin/llama-watchdog
Nice=10
LLAMA_WD_SERVICE
    sudo tee /etc/systemd/system/llama-watchdog.timer >/dev/null <<'LLAMA_WD_TIMER'
[Unit]
Description=Run the llama.cpp watchdog every minute

[Timer]
OnBootSec=3min
OnUnitActiveSec=1min
AccuracySec=10s

[Install]
WantedBy=timers.target
LLAMA_WD_TIMER
    sudo systemctl daemon-reload
    if sudo systemctl enable --now llama-watchdog.timer >/dev/null 2>&1; then
        echo "Watchdog on: llama-watchdog.timer checks every minute (log: $LOG_DIR/llama-watchdog.log; llama-watchdog --list)"
    else
        warn "Could not enable llama-watchdog.timer (the watchdog will not run on its own)."
    fi
fi

# llama-stop [alias]  -- stop all instances, or the one with that alias
sudo tee /usr/local/bin/llama-stop >/dev/null <<'EOF'
#!/usr/bin/env bash
# Usage: llama-stop          stop every llama-server (systemd units + manual)
#        llama-stop <alias>  stop only the instance started with --alias <alias>
set -uo pipefail

# PIDs of OUR llama-server only. Ollama's model runner is also named
# "llama-server", so match on the executable path, not the name.
# /usr/local/bin/llama-server is a wrapper script; the binary is behind /usr/local/lib/llama/llama-server.
# (If another installer copied a real binary over the wrapper, match that too.)
LLAMA_BIN="$(readlink -f /usr/local/lib/llama/llama-server 2>/dev/null)"
LLAMA_BIN2="$(readlink -f /usr/local/bin/llama-server)"
mine() {
    local pid exe
    for pid in $(pgrep -x llama-server); do
        exe="$(readlink -f "/proc/$pid/exe" 2>/dev/null)"; exe="${exe% (deleted)}"
        [[ -n "$exe" && ( "$exe" == "$LLAMA_BIN" || "$exe" == "$LLAMA_BIN2" ) ]] && echo "$pid"
    done
}

if [[ $# -eq 0 || "$1" == "all" ]]; then
    units=$(systemctl list-units 'llama-*.service' --no-legend --plain | awk '{print $1}')
    # shellcheck disable=SC2086
    [[ -n "$units" ]] && sudo systemctl stop $units && echo "Stopped: $units"
    pids=$(mine)
    # shellcheck disable=SC2086
    [[ -n "$pids" ]] && kill $pids && echo "Stopped manually started llama-server PIDs: $pids"
else
    sudo systemctl stop "llama-$1.service" 2>/dev/null && echo "Stopped llama-$1.service"
    for pid in $(mine); do
        if tr '\0' ' ' < "/proc/$pid/cmdline" | grep -Eq -- "--alias $1( |,)"; then
            kill "$pid" && echo "Stopped manual instance with alias $1 (PID $pid)."
        fi
    done
fi
exit 0
EOF
sudo chmod +x /usr/local/bin/llama-stop
echo "Installed: /usr/local/bin/llama-stop"

# llama-status  -- per-instance GPU + RAM usage (NVIDIA, AMD or CPU-only)
sudo tee /usr/local/bin/llama-status >/dev/null <<'EOF'
#!/usr/bin/env bash
# Per-process memory of running llama-server instances.
#   NVIDIA: GPU MiB from nvidia-smi (n/a on DGX Spark: unified memory, see RSS).
#   AMD:    VRAM = dedicated carve-out, GTT = GPU-visible system RAM (where most
#           of the model lives on an APU like Strix Halo / 890M / 680M). Read from
#           /proc/<pid>/fdinfo, so run as the same user as the servers (or root).
#   CPU:    RSS only.
# llama-status --stop-dups [--yes]   also stop duplicate copies of a model (asks first; --yes doesn't)
# llama-status --dry-run             show which duplicates --stop-dups would stop

case "${1:-}" in
    --dry-run)
        llama-guard stop-dups --dry-run; echo ;;
    --stop-dups)
        if ! llama-guard dups >/dev/null 2>&1; then
            llama-guard stop-dups --dry-run
            ans=y
            if [[ "${2:-}" != "--yes" && "${2:-}" != "-y" ]]; then
                if [[ -t 0 ]]; then read -rp "Stop the copies marked 'stop'? [y/N] " ans || ans=""
                else echo "Not a terminal: re-run with --stop-dups --yes"; ans=n; fi
            fi
            if [[ "$ans" =~ ^[Yy] ]]; then echo; llama-guard stop-dups; fi
        else
            echo "No duplicate models running."
        fi
        echo ;;
    "") ;;
    *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

# /usr/local/bin/llama-server is a wrapper script; the binary is behind /usr/local/lib/llama/llama-server.
# (If another installer copied a real binary over the wrapper, match that too.)
LLAMA_BIN="$(readlink -f /usr/local/lib/llama/llama-server 2>/dev/null)"
LLAMA_BIN2="$(readlink -f /usr/local/bin/llama-server)"
mine() {
    local pid exe
    for pid in $(pgrep -x llama-server); do
        exe="$(readlink -f "/proc/$pid/exe" 2>/dev/null)"; exe="${exe% (deleted)}"
        [[ -n "$exe" && ( "$exe" == "$LLAMA_BIN" || "$exe" == "$LLAMA_BIN2" ) ]] && echo "$pid"
    done
}
pid_field() { # $1 = pid, $2 = option name -> value
    tr '\0' ' ' < "/proc/$1/cmdline" | sed -nE "s/.*$2 ([^ ]+).*/\1/p"
}
rss_of() { awk '/^VmRSS:/ { printf "%d", $2 / 1024 }' "/proc/$1/status"; }
# Same model served more than once (any llama-server, incl. other installers' units).
dup_report() {
    local d
    d="$(llama-guard dups 2>/dev/null)" && return 0
    echo
    printf '\033[31mDUPLICATE MODELS - each copy uses its own memory; stop the extras (llama-stop <alias> or kill <PID>):\033[0m\n'
    echo "$d"
}
trap dup_report EXIT

if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi >/dev/null 2>&1; then
    printf "%-8s %-7s %-18s %10s %10s\n" PID PORT ALIAS "GPU MiB" "RSS MiB"
    apps=$(nvidia-smi --query-compute-apps=pid,used_memory --format=csv,noheader,nounits 2>/dev/null)
    for pid in $(mine); do
        gpu=$(awk -F', *' -v p="$pid" '$1 == p { if ($2 ~ /^[0-9]+$/) s += $2; else na = 1 } END { if (na) print "n/a"; else print s + 0 }' <<<"$apps")
        printf "%-8s %-7s %-18s %10s %10s\n" "$pid" "$(pid_field "$pid" --port)" "$(pid_field "$pid" --alias)" "$gpu" "$(rss_of "$pid")"
    done
    echo
    echo "Whole GPU (all processes):"
    nvidia-smi --query-gpu=name,memory.used,memory.total --format=csv,noheader | sed 's/^/  /'
    exit 0
fi

AMD=0
for d in /sys/class/drm/card*/device; do [[ -r "$d/mem_info_vram_used" ]] && AMD=1; done

if [[ "$AMD" == "0" ]]; then
    printf "%-8s %-7s %-18s %10s\n" PID PORT ALIAS "RSS MiB"
    for pid in $(mine); do
        printf "%-8s %-7s %-18s %10s\n" "$pid" "$(pid_field "$pid" --port)" "$(pid_field "$pid" --alias)" "$(rss_of "$pid")"
    done
    echo
    free -m | sed 's/^/  /'
    exit 0
fi

printf "%-8s %-7s %-18s %10s %10s %10s\n" PID PORT ALIAS "VRAM MiB" "GTT MiB" "RSS MiB"
n_pids=0; on_gpu=0
for pid in $(mine); do
    read -r vram gtt < <(cat /proc/"$pid"/fdinfo/* 2>/dev/null | awk '
        /^drm-client-id:/ { seen = ($2 in ids); ids[$2] = 1 }
        /^drm-memory-vram:/ { if (!seen) v += $2 }
        /^drm-memory-gtt:/  { if (!seen) g += $2 }
        END { printf "%d %d\n", v / 1024, g / 1024 }')
    printf "%-8s %-7s %-18s %10s %10s %10s\n" "$pid" "$(pid_field "$pid" --port)" "$(pid_field "$pid" --alias)" "${vram:-0}" "${gtt:-0}" "$(rss_of "$pid")"
    n_pids=$((n_pids + 1)); (( ${vram:-0} + ${gtt:-0} > 0 )) && on_gpu=$((on_gpu + 1))
done
if [[ "$(id -u)" -eq 0 && "$n_pids" -gt 0 && "$on_gpu" -lt "$n_pids" ]]; then
    printf '\033[31m%s of %s llama-server(s) use NO GPU memory: they run on the CPU (slow, easily overloaded).\033[0m\n' "$((n_pids - on_gpu))" "$n_pids"
    echo "  Check: llama-server --list-devices   (expect Vulkan0: AMD Radeon ...; '(none)' = Vulkan can't use the GPU)"
    echo "  'amdgpu_query_sw_info ... failed' in its output: AMD's /opt/amdgpu libdrm is in the way - re-run the installer."
fi

echo
echo "Whole GPU (all processes):"
for d in /sys/class/drm/card*/device; do
    [[ -r "$d/mem_info_vram_used" ]] || continue
    awk -v d="$d" '
        FILENAME ~ /vram_used/ { vu = $1 } FILENAME ~ /vram_total/ { vt = $1 }
        FILENAME ~ /gtt_used/  { gu = $1 } FILENAME ~ /gtt_total/  { gt = $1 }
        END { printf "  %s\n    VRAM %d / %d MiB\n    GTT  %d / %d MiB\n", d, vu/1048576, vt/1048576, gu/1048576, gt/1048576 }
    ' "$d/mem_info_vram_used" "$d/mem_info_vram_total" "$d/mem_info_gtt_used" "$d/mem_info_gtt_total"
done
EOF
sudo chmod +x /usr/local/bin/llama-status
echo "Installed: /usr/local/bin/llama-status"

# llama-start -- step 2 of 3: pick which models run NOW (the llama-* systemd units), Enter to apply.
# llama-boot  -- step 3 of 3: same menu, but picks which units start at BOOT (enable/disable only).
#                It is a symlink to llama-start; nothing is started or stopped by it.
sudo tee /usr/local/bin/llama-start >/dev/null <<'EOF'
#!/usr/bin/env bash
# llama-start               interactive selector: toggle models, Enter starts/stops them (boot set untouched)
# llama-start <alias>...    start these (no menu; running models are left alone)
# llama-start --list        just show the table
# WAIT=600 llama-start      seconds to wait for big models to load (default 300)
# llama-boot                interactive selector: toggle which models start at boot (nothing starts now)
# llama-boot <alias>...     add these to the boot set      llama-boot --off <alias>...  remove them
# llama-boot --none         nothing starts at boot         llama-boot --list            show the table
# Download more models first with: llama-download
set -uo pipefail
c_g=$'\033[32m'; c_y=$'\033[33m'; c_r=$'\033[31m'; c_b=$'\033[36m'; c_d=$'\033[2m'; c_0=$'\033[0m'
WAIT="${WAIT:-300}"
MODE=run
if [[ "$(basename "$0")" == "llama-boot" ]]; then MODE=boot; fi
if [[ "${1:-}" == "--boot" ]]; then MODE=boot; shift; fi

human() { awk -v b="$1" 'BEGIN { if (b >= 1073741824) printf "%.1fG", b / 1073741824; else printf "%dM", b / 1048576 }'; }

# Every llama-*.service that runs llama-server (created by the installer / llama-add-service).
load() {
    ALIASES=(); PORTS=(); MODELS=(); SIZES=(); LOGS=(); STATE=(); BOOT=()
    local u a ex m
    for u in /etc/systemd/system/llama-*.service; do
        [[ -f "$u" ]] || continue
        ex="$(sed -n 's/^ExecStart=//p' "$u")"
        [[ "$ex" == *llama-server* ]] || continue
        a="$(basename "$u" .service)"; a="${a#llama-}"
        m="$(sed -nE 's/.* -m ([^ ]+).*/\1/p' <<<"$ex")"
        ALIASES+=("$a")
        PORTS+=("$(sed -nE 's/.*--port ([0-9]+).*/\1/p' <<<"$ex")")
        MODELS+=("$m")
        if [[ "$m" =~ ^(.*)-00001-of-([0-9]{5})\.gguf$ ]]; then   # split model: all parts together
            SIZES+=("$(stat -c%s "${BASH_REMATCH[1]}"-?????-of-"${BASH_REMATCH[2]}".gguf 2>/dev/null | awk '{ s += $1 } END { print s + 0 }')")
        elif [[ -f "$m" ]]; then SIZES+=("$(stat -c%s "$m")"); else SIZES+=(0); fi
        LOGS+=("$(sed -nE 's/^StandardOutput=append://p' "$u")")
        if   systemctl is-active --quiet "llama-$a.service"; then STATE+=(running)
        elif [[ ! -f "$m" ]];                                 then STATE+=(missing)
        elif systemctl is-failed --quiet "llama-$a.service"; then STATE+=(failed)
        else STATE+=(stopped); fi
        if systemctl is-enabled --quiet "llama-$a.service" 2>/dev/null; then BOOT+=(yes); else BOOT+=(-); fi
    done
}

# Memory the models share: NVIDIA VRAM, AMD GTT+VRAM (APUs), else system RAM (CPU, DGX Spark).
budget() {
    local v=0 t d
    if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi >/dev/null 2>&1; then
        v=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | awk '$1 ~ /^[0-9]+$/ { s += $1 } END { print s + 0 }')
        [[ "$v" -gt 0 ]] && { echo "$v GPU memory"; return; }
    fi
    for d in /sys/class/drm/card*/device; do
        [[ -r "$d/mem_info_gtt_total" && -r "$d/mem_info_vram_total" ]] || continue
        t=$(( ($(cat "$d/mem_info_gtt_total") + $(cat "$d/mem_info_vram_total")) / 1048576 ))
        (( t > v )) && v=$t
    done
    [[ "$v" -gt 0 ]] && { echo "$v GPU memory (GTT+VRAM)"; return; }
    echo "$(awk '/^MemTotal:/ { printf "%d", $2 / 1024 }' /proc/meminfo) RAM"
}

draw() {
    local i mark col sel_b=0 b_mb b_label
    echo
    if [[ "$MODE" == "boot" ]]; then
        echo "${c_b}llama.cpp models - start at BOOT${c_0}  (BOOT = enabled now; nothing is started or stopped here)"
    else
        echo "${c_b}llama.cpp models - run NOW${c_0}  (the boot set is not changed here: llama-boot)"
    fi
    printf "  %3s  %-3s  %-8s  %-4s  %-5s  %6s  %-18s %s\n" "#" "$([[ "$MODE" == "boot" ]] && echo SET || echo RUN)" STATUS BOOT PORT SIZE ALIAS MODEL
    for i in "${!ALIASES[@]}"; do
        mark="[ ]"
        if [[ "${SEL[$i]}" == "1" ]]; then mark="[${c_g}x${c_0}]"; sel_b=$(( sel_b + SIZES[i] )); fi
        case "${STATE[$i]}" in
            running) col="$c_g" ;; failed) col="$c_r" ;; missing) col="$c_y" ;; *) col="$c_d" ;;
        esac
        printf "  %3s  %s  %s%-8s%s  %-4s  %-5s  %6s  %-18s %s\n" "$((i + 1))" "$mark" "$col" "${STATE[$i]}" "$c_0" \
            "${BOOT[$i]}" "${PORTS[$i]}" "$(human "${SIZES[$i]}")" "${ALIASES[$i]}" "$(basename "${MODELS[$i]}")"
    done
    read -r b_mb b_label <<<"$(budget)"
    echo
    printf "  Selected: %s of ~%s %s" "$(human "$sel_b")" "$(human $(( b_mb * 1048576 )))" "$b_label"
    if (( sel_b / 1048576 > b_mb * 85 / 100 )); then
        printf "  %s<- probably too much: weights + KV cache won't all fit%s" "$c_r" "$c_0"
    fi
    echo
}

toggle() { # "1 3 5-7", "1,2"
    local tok lo hi n
    for tok in ${1//,/ }; do
        if [[ "$tok" =~ ^([0-9]+)-([0-9]+)$ ]]; then lo="${BASH_REMATCH[1]}"; hi="${BASH_REMATCH[2]}"
        elif [[ "$tok" =~ ^[0-9]+$ ]]; then lo="$tok"; hi="$tok"
        else echo "  ${c_y}ignored '$tok'${c_0}"; continue; fi
        for (( n = lo; n <= hi; n++ )); do
            (( n >= 1 && n <= ${#ALIASES[@]} )) && SEL[n - 1]=$(( 1 - SEL[n - 1] ))
        done
    done
}

wait_up() { # indexes of units just started
    local pending=("$@") next i t0=$SECONDS
    [[ ${#pending[@]} -gt 0 ]] || return 0
    echo
    echo "Waiting for the models to load (up to ${WAIT}s; big models take a minute)..."
    while [[ ${#pending[@]} -gt 0 ]] && (( SECONDS - t0 < WAIT )); do
        next=()
        for i in "${pending[@]}"; do
            if curl -fsS -m 2 "http://127.0.0.1:${PORTS[$i]}/health" >/dev/null 2>&1; then
                printf "  %s%-18s UP%s  :%s  (%ss)\n" "$c_g" "${ALIASES[$i]}" "$c_0" "${PORTS[$i]}" "$(( SECONDS - t0 ))"
            elif ! systemctl is-active --quiet "llama-${ALIASES[$i]}.service"; then
                printf "  %s%-18s FAILED%s  :%s  errors from this start:\n" "$c_r" "${ALIASES[$i]}" "$c_0" "${PORTS[$i]}"
                # The last lines are only "failed to load model ... exiting"; the cause is earlier.
                # The log is appended to, so look at this run only (tail), then keep the error lines.
                [[ -n "${LOGS[$i]}" ]] && tail -n 400 "${LOGS[$i]}" 2>/dev/null \
                    | grep -iE ' E |error|fail|out of memory|unable|invalid|unknown|not within' \
                    | grep -v 'cleaning up' | tail -n 12 | sed 's/^/      /'
                [[ -n "${LOGS[$i]}" ]] && echo "      full log: ${LOGS[$i]}"
                if [[ -n "${LOGS[$i]}" && -n "$(tail -n 400 "${LOGS[$i]}" 2>/dev/null | grep -E 'unknown (pre-tokenizer|model architecture)')" ]]; then
                    echo "      ${c_y}-> this llama.cpp is too old for this model. Update it: install_ai_ubuntu_llama_ccp.sh --update, then start it again${c_0}"
                fi
            else
                next+=("$i")
            fi
        done
        pending=("${next[@]}")
        [[ ${#pending[@]} -gt 0 ]] && sleep 2
    done
    for i in "${pending[@]}"; do
        printf "  %s%-18s still loading%s  :%s  -> tail -f %s\n" "$c_y" "${ALIASES[$i]}" "$c_0" "${PORTS[$i]}" "${LOGS[$i]:-journalctl -u llama-${ALIASES[$i]}}"
    done
}

apply() {
    local i starts=() stops=() started=()
    for i in "${!ALIASES[@]}"; do
        if [[ "${SEL[$i]}" == "1" && "${STATE[$i]}" != "running" ]]; then
            if [[ "${STATE[$i]}" == "missing" ]]; then
                echo "  ${c_y}skip ${ALIASES[$i]}: model file missing (${MODELS[$i]})${c_0}"
            else
                starts+=("$i")
            fi
        elif [[ "${SEL[$i]}" == "0" && "${STATE[$i]}" == "running" ]]; then
            stops+=("$i")
        fi
    done
    if [[ ${#starts[@]} -eq 0 && ${#stops[@]} -eq 0 ]]; then echo "  Nothing to change."; return 0; fi

    # Stop first so their memory is free for what starts next.
    for i in "${stops[@]}"; do
        sudo systemctl stop "llama-${ALIASES[$i]}.service" && echo "  Stopped  ${ALIASES[$i]}  (:${PORTS[$i]})"
    done
    local -A batch=()   # model key -> alias, to catch two units of the same model in one selection
    local k
    for i in "${starts[@]}"; do
        if ss -ltnH "sport = :${PORTS[$i]}" 2>/dev/null | grep -q .; then
            echo "  ${c_y}skip ${ALIASES[$i]}: port ${PORTS[$i]} is already in use (a manual llama-server? try: llama-stop)${c_0}"
            continue
        fi
        if [[ "${LLAMA_ALLOW_DUP:-0}" != "1" ]]; then
            k="$(llama-guard key "${MODELS[$i]}")"
            if [[ -n "${batch[$k]:-}" ]]; then
                echo "  ${c_y}skip ${ALIASES[$i]}: same model as ${batch[$k]}, which is starting now${c_0}"
                continue
            fi
            if ! llama-guard check "${MODELS[$i]}" 2>&1 | sed "s/^/  /"; then
                echo "  ${c_y}skip ${ALIASES[$i]}${c_0}"
                continue
            fi
            batch[$k]="${ALIASES[$i]}"
        fi
        sudo systemctl reset-failed "llama-${ALIASES[$i]}.service" 2>/dev/null
        if sudo systemctl start "llama-${ALIASES[$i]}.service"; then
            echo "  Starting ${ALIASES[$i]}  on port ${PORTS[$i]}"
            started+=("$i")
        fi
    done
    wait_up "${started[@]}"
}

# Boot set = SEL. Only enable/disable: nothing starts or stops now. Two units of the same model
# (same base model, any quant) can't both be enabled: they'd load it twice at every boot.
apply_boot() {
    local i k u inst conf m changed=0
    local -A seen=()
    for i in "${!ALIASES[@]}"; do
        [[ "${SEL[$i]}" == "1" ]] || continue
        k="$(llama-guard key "${MODELS[$i]}")"
        if [[ -n "${seen[$k]:-}" ]]; then
            echo "  ${c_y}not enabling ${ALIASES[$i]}: same model as ${seen[$k]} (only one copy can start at boot)${c_0}"
            SEL[i]=0; continue
        fi
        seen[$k]="${ALIASES[$i]}"
    done
    for i in "${!ALIASES[@]}"; do
        if [[ "${SEL[$i]}" == "1" && "${BOOT[$i]}" != "yes" ]]; then
            sudo systemctl enable "llama-${ALIASES[$i]}.service" >/dev/null 2>&1 \
                && { echo "  ${c_g}boot:    ${ALIASES[$i]}${c_0}"; changed=1; } \
                || echo "  ${c_r}could not enable llama-${ALIASES[$i]}${c_0}"
        elif [[ "${SEL[$i]}" == "0" && "${BOOT[$i]}" == "yes" ]]; then
            sudo systemctl disable "llama-${ALIASES[$i]}.service" >/dev/null 2>&1 \
                && { echo "  no boot: ${ALIASES[$i]}"; changed=1; }
        fi
    done
    [[ "$changed" == "1" ]] || echo "  Boot set unchanged."
    # Units from the other installer (install_llama_cpp_ubuntu24.04.sh: llama@<name>.service with
    # MODEL= in /etc/llama.cpp/models/<name>.conf) that would load one of these models a second time.
    for u in $(systemctl list-unit-files 'llama@*.service' --state=enabled --no-legend 2>/dev/null | awk '{ print $1 }'); do
        inst="${u#llama@}"; inst="${inst%.service}"
        conf="/etc/llama.cpp/models/$inst.conf"
        m="$(sed -nE 's/^MODEL="?([^"]*)"?$/\1/p' "$conf" 2>/dev/null | head -1)"
        k="$(llama-guard key "${m:-$inst}")"
        if [[ -n "${seen[$k]:-}" ]]; then
            echo "  ${c_r}$u (other installer) is ALSO enabled at boot for the same model as ${seen[$k]}.${c_0}"
            echo "      Disable one of them:  sudo systemctl disable $u"
        fi
    done
    echo
    echo "  Nothing was started or stopped. Run models now with: llama-start"
}

show_urls() {
    local i ip ts any=0
    ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
    ts="$(command -v tailscale >/dev/null 2>&1 && tailscale ip -4 2>/dev/null | head -1)"
    for i in "${!ALIASES[@]}"; do
        [[ "${STATE[$i]}" == "running" ]] || continue
        if [[ "$any" == "0" ]]; then echo; echo "${c_b}Running now${c_0}  (OpenAI API; send the alias as \"model\"):"; any=1; fi
        printf "  %-18s port %-5s  http://%s:%s/v1%s\n" "${ALIASES[$i]}" "${PORTS[$i]}" "${ip:-127.0.0.1}" "${PORTS[$i]}" \
            "${ts:+   http://$ts:${PORTS[$i]}/v1}"
    done
    [[ "$any" == "1" ]] || echo "  No models running."
    return 0
}

load
if [[ ${#ALIASES[@]} -eq 0 ]]; then
    echo "No model services yet. Put .gguf files in the models folder, then re-run the installer"
    echo "(it creates a llama-<alias> unit per model), or: llama-add-service <alias> <file.gguf> <port>"
    exit 1
fi
SEL=()
for i in "${!ALIASES[@]}"; do
    if [[ "$MODE" == "boot" ]]; then
        if [[ "${BOOT[$i]}" == "yes" ]]; then SEL+=(1); else SEL+=(0); fi
    elif [[ "${STATE[$i]}" == "running" ]]; then SEL+=(1); else SEL+=(0); fi
done

if [[ "${1:-}" == "--list" ]]; then draw; [[ "$MODE" == "run" ]] && show_urls; exit 0; fi

if [[ "$MODE" == "boot" && $# -gt 0 ]]; then     # llama-boot a b | --off a b | --none
    val=1
    case "$1" in
        --none) for i in "${!ALIASES[@]}"; do SEL[i]=0; done; shift ;;
        --off)  val=0; shift ;;
    esac
    for want in "$@"; do
        hit=0
        for i in "${!ALIASES[@]}"; do [[ "${ALIASES[$i]}" == "$want" ]] && { SEL[i]=$val; hit=1; }; done
        [[ "$hit" == "1" ]] || echo "  ${c_y}unknown alias '$want'${c_0}"
    done
    apply_boot; exit 0
fi

if [[ $# -gt 0 ]]; then            # llama-start qwen4-35b-a3b qwen3-embed-4b
    for want in "$@"; do
        hit=0
        for i in "${!ALIASES[@]}"; do [[ "${ALIASES[$i]}" == "$want" ]] && { SEL[i]=1; hit=1; }; done
        [[ "$hit" == "1" ]] || echo "  ${c_y}unknown alias '$want'${c_0}"
    done
    apply; load; show_urls; exit 0
fi

[[ -t 0 ]] || { draw; echo "Not a terminal: use  llama-start <alias>...  or  llama-boot <alias>..."; exit 1; }

while true; do
    draw
    echo
    echo "  Type numbers to toggle (e.g. 1 3 or 2-4), a = all, n = none."
    if [[ "$MODE" == "boot" ]]; then
        read -rp "  Press Enter to save this as the boot set, q to quit: " ans || exit 0
    else
        read -rp "  Press Enter to start/stop the selection, q to quit: " ans || exit 0
    fi
    case "$ans" in
        "")   break ;;
        q|Q)  exit 0 ;;
        a|A)  for i in "${!ALIASES[@]}"; do SEL[i]=1; done ;;
        n|N)  for i in "${!ALIASES[@]}"; do SEL[i]=0; done ;;
        *)    toggle "$ans" ;;
    esac
done

echo
if [[ "$MODE" == "boot" ]]; then apply_boot; exit 0; fi
apply
load
show_urls
echo
echo "Manage: llama-download (get models) | llama-start (run now) | llama-boot (start at boot) | llama-status | llama-test | llama-restart [alias] | llama-stop [alias]"
exit 0
EOF
sudo chmod +x /usr/local/bin/llama-start
echo "Installed: /usr/local/bin/llama-start"
sudo ln -sfn /usr/local/bin/llama-start /usr/local/bin/llama-boot
echo "Installed: /usr/local/bin/llama-boot (-> llama-start, boot-set mode)"

# llama-test -- send a short prompt ("hi") to every model being served and say, per model, whether it answered,
# is still loading, is busy (overloaded) or is broken. Sequential on purpose: testing all at once adds load.
{
    printf '#!/usr/bin/env bash\nLOG_DIR=%q\n' "$LOG_DIR"
    cat <<'LLAMA_TEST_EOF'
# llama-test                send "hi" to every running llama-server (systemd units + manual) and report each one
# llama-test <alias>...     only these
# llama-test --all          also list units that are stopped or failed (they are not started)
# llama-test -v             also print each reply in full and the log lines the request produced
# Env: PROMPT="hi"  MAX_TOKENS=32  TIMEOUT=180 (seconds per model; a sleeping model loads first)
#      SLOW=30 (seconds; slower answers are marked SLOW)
# Results:
#   OK       answered                         SLOW     answered, but took longer than SLOW seconds
#   LOADING  /health says "Loading model"     BUSY     no answer in TIMEOUT s and every slot was busy: overloaded
#   TIMEOUT  no answer and no slot was busy:  hung (GPU lost?) - see the log lines printed below it
#   ERROR    HTTP error from the server       DOWN     nothing listening on the port
#   CRASHED  the process died during the test FAILED   the unit is in the failed state (not running)
# Exit status: 0 when every model tested is OK or SLOW, else 1.
set -uo pipefail
c_g=$'\033[32m'; c_y=$'\033[33m'; c_r=$'\033[31m'; c_b=$'\033[36m'; c_d=$'\033[2m'; c_0=$'\033[0m'
PROMPT="${PROMPT:-hi}"
MAX_TOKENS="${MAX_TOKENS:-32}"
TIMEOUT="${TIMEOUT:-180}"
SLOW="${SLOW:-30}"
ALL=0; VERBOSE=0; WANT=()
for a in "$@"; do
    case "$a" in
        --all) ALL=1 ;;
        -v|--verbose) VERBOSE=1 ;;
        -h|--help) sed -n '3,/^# Exit status/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) echo "unknown option $a (llama-test --help)"; exit 2 ;;
        *) WANT+=("$a") ;;
    esac
done
# Lines in a server log that mean the GPU / memory gave out (same list as llama-watchdog) or a request failed.
ERR_PAT='ErrorDeviceLost|DEVICE_LOST|DeviceLost|OutOfDeviceMemory|Not enough memory|out of memory|[Dd]evice lost|GPU hang|failed to|error|segfault|Aborted|GGML_ASSERT'
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
have_py=0; command -v python3 >/dev/null 2>&1 && have_py=1

LLAMA_BIN="$(readlink -f /usr/local/lib/llama/llama-server 2>/dev/null)"
LLAMA_BIN2="$(readlink -f /usr/local/bin/llama-server 2>/dev/null)"
mine() {
    local pid exe
    for pid in $(pgrep -x llama-server); do
        exe="$(readlink -f "/proc/$pid/exe" 2>/dev/null)"; exe="${exe% (deleted)}"
        [[ -n "$exe" && ( "$exe" == "$LLAMA_BIN" || "$exe" == "$LLAMA_BIN2" ) ]] && echo "$pid"
    done
}
opt() { sed -nE "s/.*(^| )$2 ([^ ]+).*/\2/p" <<<"$1" | head -1; }   # cmdline, option -> value
fsize() { stat -c %s "$1" 2>/dev/null || echo 0; }
wanted() { [[ ${#WANT[@]} -eq 0 ]] && return 0; local w; for w in "${WANT[@]}"; do [[ "$w" == "$1" ]] && return 0; done; return 1; }
kind_of() { case "$1" in *--embedding*) echo embed ;; *--rerank*) echo rerank ;; *) echo chat ;; esac; }
# Port of a llama unit: a literal --port in ExecStart, else the running process's --port, else PORT= in one of its
# EnvironmentFiles (the other installer's llama@<name> units use --port ${PORT} from /etc/llama.cpp/models/<name>.conf).
port_of_unit() {
    local u="$1" p pid f
    p="$(systemctl show -p ExecStart --value "$u" 2>/dev/null | sed -nE 's/.*--port ([0-9]+).*/\1/p' | head -1)"
    if [[ -z "$p" ]]; then
        pid="$(systemctl show -p MainPID --value "$u" 2>/dev/null)"
        [[ "$pid" =~ ^[1-9][0-9]*$ ]] && p="$(tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null | sed -nE 's/.*--port ([0-9]+).*/\1/p')"
    fi
    if [[ -z "$p" ]]; then
        while read -r f _; do
            f="${f#-}"
            [[ -r "$f" ]] && p="$(sed -nE 's/^PORT="?([0-9]+)"?.*/\1/p' "$f" | tail -1)"
            [[ -n "$p" ]] && break
        done < <(systemctl show -p EnvironmentFiles --value "$u" 2>/dev/null)
    fi
    echo "$p"
}
# Everything that says how a unit runs llama-server: ExecStart, the live command line, its EnvironmentFiles.
unit_text() {
    local u="$1" pid f
    systemctl show -p ExecStart --value "$u" 2>/dev/null | tr '\n' ' '
    pid="$(systemctl show -p MainPID --value "$u" 2>/dev/null)"
    [[ "$pid" =~ ^[1-9][0-9]*$ ]] && tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null
    while read -r f _; do f="${f#-}"; [[ -r "$f" ]] && tr '\n' ' ' <"$f"; done < <(systemctl show -p EnvironmentFiles --value "$u" 2>/dev/null)
}
log_of_unit() { # the file the unit appends to; empty = it logs to the journal
    local lf
    lf="$(systemctl show -p StandardOutput --value "$1" 2>/dev/null)"
    if [[ "$lf" == append:* || "$lf" == file:* ]]; then echo "${lf#*:}"; fi
}
# Recent error lines of a unit: from its log file, else from the journal (optionally since epoch $3).
unit_errors() { # unit logfile [since-epoch] [lines]
    local since=()
    [[ -n "${3:-}" ]] && since=(--since "@$3")
    if [[ -n "$2" ]]; then tail -n 400 "$2" 2>/dev/null
    else journalctl -u "$1" "${since[@]}" -n 400 -o cat --no-pager 2>/dev/null || sudo -n journalctl -u "$1" "${since[@]}" -n 400 -o cat --no-pager 2>/dev/null
    fi | grep -aiE ' E |error|fail|out of memory|unable|invalid|unknown|not within|refus|already being served|no usable GPU|DeviceLost' \
       | grep -av 'cleaning up' | tail -n "${4:-12}"
}

# ---- what is being served --------------------------------------------------------------------------------
# T_* arrays: alias, unit ("" = started by hand), port, kind (chat|embed|rerank), state (unit state or "manual"),
# log file ("" = journal), pid. Units: llama-<alias>.service (this installer) and llama@<alias>.service (the other one).
T_A=(); T_U=(); T_P=(); T_K=(); T_S=(); T_L=(); T_PID=()
seen_ports=" "
units="$( { systemctl list-units 'llama-*.service' 'llama@*.service' --all --no-legend --plain 2>/dev/null | awk '$2 == "loaded" {print $1}'
            for u in /etc/systemd/system/llama-*.service; do [[ -f "$u" ]] && basename "$u"; done; } | sort -u)"
for u in $units; do
    [[ "$u" == llama-watchdog.service ]] && continue
    ex="$(systemctl show -p ExecStart --value "$u" 2>/dev/null)"
    [[ "$ex" == *llama-server* ]] || continue
    a="${u%.service}"; a="${a#llama-}"; a="${a#llama@}"
    wanted "$a" || continue
    st="$(systemctl is-active "$u" 2>/dev/null)"
    [[ "$ALL" == "1" || ${#WANT[@]} -gt 0 || "$st" == "active" || "$st" == "activating" || "$st" == "failed" ]] || continue
    p="$(port_of_unit "$u")"
    T_A+=("$a"); T_U+=("$u"); T_P+=("$p"); T_S+=("$st")
    T_K+=("$(kind_of "$(unit_text "$u")")")
    T_L+=("$(log_of_unit "$u")")
    T_PID+=("$(systemctl show -p MainPID --value "$u" 2>/dev/null)")
    [[ -n "$p" && ( "$st" == "active" || "$st" == "activating" ) ]] && seen_ports+="$p "
done
for pid in $(mine); do                       # started by hand
    grep -qE 'llama[-@][^/]*\.service' "/proc/$pid/cgroup" 2>/dev/null && continue
    cl="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null)"
    p="$(opt "$cl" --port)"; p="${p:-8080}"
    [[ "$seen_ports" == *" $p "* ]] && continue
    a="$(opt "$cl" --alias)"; a="${a:-pid$pid}"
    wanted "$a" || continue
    T_A+=("$a"); T_U+=(""); T_P+=("$p"); T_S+=(manual); T_PID+=("$pid")
    T_K+=("$(kind_of "$cl")")
    lf="$(readlink -f "/proc/$pid/fd/1" 2>/dev/null)"; [[ -f "$lf" ]] || lf=""
    T_L+=("$lf")
    seen_ports+="$p "
done
if [[ ${#T_A[@]} -eq 0 ]]; then
    if [[ ${#WANT[@]} -gt 0 ]]; then echo "No model with alias: ${WANT[*]}  (see: llama-start --list)"
    else echo "No llama-server is running or trying to run.  Start one: llama-start   (or llama-test --all)"; fi
    exit 1
fi

# ---- memory pressure: an overloaded box is the usual reason a model fails -------------------------------
mem_report() {
    local d gu gt avail tot swt swf hot=0
    echo "${c_b}Memory now${c_0}"
    if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi >/dev/null 2>&1; then
        nvidia-smi --query-gpu=name,memory.used,memory.total --format=csv,noheader 2>/dev/null | sed 's/^/  GPU  /'
    fi
    for d in /sys/class/drm/card*/device; do
        [[ -r "$d/mem_info_gtt_total" ]] || continue
        gu="$(cat "$d/mem_info_gtt_used")"; gt="$(cat "$d/mem_info_gtt_total")"
        [[ "$gt" -gt 0 ]] || continue
        printf '  GTT  %.1f / %.1f GiB (%d%%)' "$(awk -v x="$gu" 'BEGIN{print x/1073741824}')" "$(awk -v x="$gt" 'BEGIN{print x/1073741824}')" $(( gu * 100 / gt ))
        if (( gu * 100 / gt >= 90 )); then printf '  %s<- GPU memory nearly full%s' "$c_r" "$c_0"; hot=1; fi
        echo
    done
    avail="$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)"; tot="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
    swt="$(awk '/^SwapTotal:/ {print $2}' /proc/meminfo)"; swf="$(awk '/^SwapFree:/ {print $2}' /proc/meminfo)"
    printf '  RAM  %.1f GiB free of %.1f GiB' "$(awk -v x="$avail" 'BEGIN{print x/1048576}')" "$(awk -v x="$tot" 'BEGIN{print x/1048576}')"
    if (( avail * 100 / tot < 10 )); then printf '  %s<- RAM nearly full%s' "$c_r" "$c_0"; hot=1; fi
    echo
    if [[ "$swt" -gt 0 ]]; then
        printf '  Swap %.1f GiB used of %.1f GiB' "$(awk -v x="$((swt - swf))" 'BEGIN{print x/1048576}')" "$(awk -v x="$swt" 'BEGIN{print x/1048576}')"
        if (( (swt - swf) * 100 / swt >= 50 )); then printf '  %s<- heavy swapping%s' "$c_r" "$c_0"; hot=1; fi
        echo
    fi
    # Kernel messages of the last 30 min (empty if this user may not read the journal: add yourself to 'adm').
    local k
    k="$(journalctl -k -q --no-pager --since -30min 2>/dev/null | grep -iE 'Not enough memory for command submission|amdgpu.*(vm_validate|reset|timeout)|gpu reset|NVRM: Xid|Out of memory: Killed|oom-kill' | tail -n 5)"
    if [[ -n "$k" ]]; then echo "  ${c_r}kernel, last 30 min:${c_0}"; sed 's/^/    /' <<<"$k"; hot=1; fi
    [[ "$hot" == "1" ]] && echo "  ${c_y}The machine is short on memory: failures below are probably overload. llama-status shows who uses what.${c_0}"
    return 0
}

# Busy slots "busy total" from /slots (empty when the server has the endpoint off).
slots() {
    local f="$TMP/slots"
    curl -fsS -m 3 "http://127.0.0.1:$1/slots" -o "$f" 2>/dev/null || return 0
    if [[ "$have_py" == "1" ]]; then
        python3 -I -c 'import json,sys
d=json.load(open(sys.argv[1]))
print(sum(1 for s in d if s.get("is_processing")), len(d))' "$f" 2>/dev/null
    else
        echo "$(grep -o '"is_processing":true' "$f" | wc -l) $(grep -o '"is_processing"' "$f" | wc -l)"
    fi
}

# Reply file -> one-line summary on stdout; exit 0 if it is a real answer.
summarize() {
    if [[ "$have_py" != "1" ]]; then
        grep -q '"embedding"' "$1" && { echo "embedding returned"; return 0; }
        grep -q '"relevance_score"' "$1" && { echo "rerank scores returned"; return 0; }
        grep -q '"choices"' "$1" && { echo "reply received"; return 0; }
        head -c 150 "$1"; return 1
    fi
    python3 -I -c '
import json, sys
try:
    d = json.load(open(sys.argv[1]))
except Exception:
    print("unreadable reply: " + open(sys.argv[1], errors="replace").read(120).replace("\n", " ")); sys.exit(1)
if isinstance(d, dict) and "error" in d:
    e = d["error"]; print("error: " + str(e.get("message") if isinstance(e, dict) else e)[:150]); sys.exit(1)
if isinstance(d, dict) and "results" in d:
    r = d["results"] or []
    best = max(r, key=lambda x: x.get("relevance_score", 0)) if r else {}
    print("rerank, %d scores, best doc #%s" % (len(r), best.get("index"))); sys.exit(0 if r else 1)
if isinstance(d, dict) and "data" in d:
    v = (d["data"] or [{}])[0].get("embedding") or []
    print("embedding, %d dims" % len(v)); sys.exit(0 if v else 1)
c = (d.get("choices") or [{}])[0]
m = c.get("message") or {}
t = (m.get("content") or "").strip(); r = (m.get("reasoning_content") or "").strip()
txt = t or ("(thinking) " + r if r else "")
txt = " ".join(txt.split())
full = len(sys.argv) > 2
s = repr(txt if full else txt[:50]) if txt else "(empty reply, finish=%s)" % c.get("finish_reason")
tm = d.get("timings") or {}
if tm.get("predicted_per_second"): s += "  %.1f tok/s" % tm["predicted_per_second"]
print(s); sys.exit(0 if (t or r or c.get("finish_reason")) else 1)
' "$@"
}

json_str() { if [[ "$have_py" == "1" ]]; then python3 -I -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$1"; else printf '"%s"' "${1//\"/\\\"}"; fi; }

new_log_errors() { # log, offset -> error lines the log gained since offset
    [[ -n "$1" && -r "$1" ]] || return 0
    tail -c +"$(($2 + 1))" "$1" 2>/dev/null | grep -aE -e "$ERR_PAT" | grep -av 'cleaning up' | tail -n "${3:-4}"
}

mem_report
echo
printf "${c_b}Testing %d model(s)${c_0} with %s (timeout %ss each, one at a time)\n" "${#T_A[@]}" "$(json_str "$PROMPT")" "$TIMEOUT"
printf "  %-20s %-5s %-5s %-8s %7s  %s\n" ALIAS PORT KIND RESULT TIME DETAIL
show() { # result colour detail  (uses $a $p $k $t of the model being tested)
    printf "  %-20s %-5s %-5s %s%-8s%s %7s  %s\n" "$a" "$p" "$k" "$2" "$1" "$c_0" "$t" "$3"
}
sumargs=(); [[ "$VERBOSE" == "1" ]] && sumargs=(full)
fails=0; stopped=0; bad=()
for i in "${!T_A[@]}"; do
    a="${T_A[$i]}" u="${T_U[$i]}" p="${T_P[$i]}" k="${T_K[$i]}" st="${T_S[$i]}" lf="${T_L[$i]}" pid="${T_PID[$i]}"
    t="-" extra="" busy="" total="" busy2="" total2=""
    if [[ "$st" == "inactive" ]]; then show STOPPED "$c_d" "not running (${u:+systemctl start $u})"; stopped=$((stopped + 1)); continue; fi
    if [[ "$st" == "failed" ]]; then
        show FAILED "$c_r" "unit failed - last errors (${lf:-journalctl -u $u}):"; fails=$((fails + 1)); bad+=("$a")
        unit_errors "$u" "$lf" "" 6 | sed 's/^/        /'
        continue
    fi
    if [[ "$st" == "activating" && -n "$u" && "$(systemctl show -p SubState --value "$u" 2>/dev/null)" == "auto-restart" ]]; then
        show CRASHED "$c_r" "keeps crashing; systemd restarts it - last errors (${lf:-journalctl -u $u}):"; fails=$((fails + 1)); bad+=("$a")
        unit_errors "$u" "$lf" "" 6 | sed 's/^/        /'
        continue
    fi
    if [[ -z "$p" ]]; then show ERROR "$c_r" "could not tell which port it uses"; fails=$((fails + 1)); bad+=("$a"); continue; fi
    hc="$(curl -sS -m 5 -o "$TMP/health" -w '%{http_code}' "http://127.0.0.1:$p/health" 2>/dev/null)"
    if [[ "$hc" == "000" || -z "$hc" ]]; then
        if [[ "$st" == "activating" ]]; then show LOADING "$c_y" "unit is starting (journalctl -u $u)"
        else show DOWN "$c_r" "nothing answers on :$p"; fi
        fails=$((fails + 1)); bad+=("$a"); continue
    fi
    if [[ "$hc" == "503" ]]; then
        show LOADING "$c_y" "$(grep -o '"message":"[^"]*"' "$TMP/health" | head -1 | cut -d'"' -f4) - try again in a minute"
        fails=$((fails + 1)); bad+=("$a"); continue
    fi
    read -r busy total <<<"$(slots "$p")"
    [[ -n "${total:-}" && "${busy:-0}" -gt 0 ]] && extra="  [${busy}/${total} slots busy before the test]"
    asleep=""
    curl -fsS -m 3 "http://127.0.0.1:$p/props" 2>/dev/null | grep -q '"is_sleeping":true' && asleep="  (was asleep: time includes loading)"

    off="$(fsize "$lf")"
    if [[ "$k" == "embed" ]]; then
        path=/v1/embeddings
        body="{\"model\":$(json_str "$a"),\"input\":$(json_str "$PROMPT")}"
    elif [[ "$k" == "rerank" ]]; then
        path=/v1/rerank
        body="{\"model\":$(json_str "$a"),\"query\":$(json_str "$PROMPT"),\"documents\":[\"hello there\",\"the stock market fell today\"]}"
    else
        path=/v1/chat/completions
        body="{\"model\":$(json_str "$a"),\"messages\":[{\"role\":\"user\",\"content\":$(json_str "$PROMPT")}],\"max_tokens\":$MAX_TOKENS,\"stream\":false}"
    fi
    out="$(curl -sS -m "$TIMEOUT" -o "$TMP/reply" -w '%{http_code} %{time_total}' -H 'Content-Type: application/json' \
        -d "$body" "http://127.0.0.1:$p$path" 2>"$TMP/curlerr")"; rc=$?
    read -r code secs <<<"$out"
    t="$(printf '%.1fs' "${secs:-0}")"
    # Died during the test: its PID is gone, or systemd has a different main PID now (crashed + restarted).
    alive=1
    if [[ -n "$pid" && "$pid" != "0" ]] && [[ ! -d "/proc/$pid" ]]; then alive=0; fi
    if [[ -n "$u" && -n "$pid" && "$pid" != "0" ]] \
        && [[ "$(systemctl show -p MainPID --value "$u" 2>/dev/null)" != "$pid" ]]; then alive=0; fi

    if [[ "$rc" == "0" && "$code" == "200" ]] && s="$(summarize "$TMP/reply" "${sumargs[@]}")"; then
        if awk -v s="${secs:-0}" -v l="$SLOW" 'BEGIN { exit !(s > l) }'; then show SLOW "$c_y" "$s$asleep$extra"
        else show OK "$c_g" "$s$asleep$extra"; fi
    else
        fails=$((fails + 1)); bad+=("$a")
        if [[ "$alive" == "0" ]]; then
            show CRASHED "$c_r" "the server died while answering"
        elif [[ "$rc" == "28" ]]; then
            read -r busy2 total2 <<<"$(slots "$p")"
            if [[ -n "${total:-}" && "${busy:-0}" -ge "${total:-1}" ]]; then
                show BUSY "$c_y" "no answer in ${TIMEOUT}s; all ${total} slots were busy -> overloaded, not broken"
            elif [[ -n "${total2:-}" ]]; then
                show TIMEOUT "$c_r" "no answer in ${TIMEOUT}s (slots busy before: ${busy:-0}/${total:-?}, now: ${busy2:-?}/${total2}) -> hung?"
            else
                show TIMEOUT "$c_r" "no answer in ${TIMEOUT}s -> hung or very overloaded"
            fi
        elif [[ "$rc" != "0" ]]; then
            show ERROR "$c_r" "$(head -c 150 "$TMP/curlerr" | tr '\n' ' ')"
        elif [[ "$code" == "503" ]]; then
            show LOADING "$c_y" "HTTP 503: $(summarize "$TMP/reply")"
        else
            show ERROR "$c_r" "HTTP $code: $(summarize "$TMP/reply")"
        fi
    fi
    # What the server logged while handling the request: GPU / memory errors show up here.
    errs="$(new_log_errors "$lf" "$off" "$([[ $VERBOSE == 1 ]] && echo 20 || echo 4)")"
    if [[ -n "$errs" ]]; then
        echo "        ${c_r}log during the test ($lf):${c_0}"; sed 's/^/          /' <<<"${errs:0:2000}"
    fi
done

echo
tested=$(( ${#T_A[@]} - stopped ))
if [[ "$fails" -eq 0 ]]; then
    echo "${c_g}All $tested running model(s) answered.${c_0}${stopped:+$([[ $stopped -gt 0 ]] && echo "  ($stopped not running, not tested)")}"
    exit 0
fi
echo "${c_r}$fails of $tested running model(s) not OK:${c_0} ${bad[*]}"
echo "  BUSY / LOADING / low memory above = overload: run fewer models at once (llama-start) or wait."
echo "  TIMEOUT / ERROR / CRASHED / FAILED with GPU errors in the log = broken: llama-restart ${bad[*]}"
exit 1
LLAMA_TEST_EOF
} | sudo tee /usr/local/bin/llama-test >/dev/null
sudo chmod +x /usr/local/bin/llama-test
echo "Installed: /usr/local/bin/llama-test"

# llama-restart -- restart every model being served (or trying to be), or the ones named. All are stopped first,
# then started one at a time, each waiting until it answers /health, so they don't all load into memory at once.
{
    printf '#!/usr/bin/env bash\nLOG_DIR=%q\n' "$LOG_DIR"
    cat <<'LLAMA_RESTART_EOF'
# llama-restart              restart every model being served or trying to be: running, starting or failed units
#                            (llama-*.service, llama@*.service) and llama-servers started by hand
# llama-restart <alias>...   restart only these (a stopped unit is started)
# llama-restart --list       show what would be restarted, change nothing
# llama-restart -y           don't ask first
# llama-restart --test       run llama-test on them afterwards
# WAIT=300                   seconds to wait for each model to answer /health
# Everything chosen is stopped first, then started one at a time: loading several models at once is what
# runs a shared GPU (Strix Halo GTT, small VRAM) out of memory. Hand-started servers come back with the same
# command line, environment, working folder and log file.
set -uo pipefail
c_g=$'\033[32m'; c_y=$'\033[33m'; c_r=$'\033[31m'; c_b=$'\033[36m'; c_d=$'\033[2m'; c_0=$'\033[0m'
WAIT="${WAIT:-300}"
WD_STATE=/var/lib/llama-watchdog
LIST=0; YES=0; TEST=0; WANT=()
for a in "$@"; do
    case "$a" in
        --list|--dry-run) LIST=1 ;;
        -y|--yes) YES=1 ;;
        --test) TEST=1 ;;
        -h|--help) sed -n '3,/^# command line/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) echo "unknown option $a (llama-restart --help)"; exit 2 ;;
        *) WANT+=("$a") ;;
    esac
done
SUDO=""; [[ "$(id -u)" -eq 0 ]] || SUDO="sudo"

LLAMA_BIN="$(readlink -f /usr/local/lib/llama/llama-server 2>/dev/null)"
LLAMA_BIN2="$(readlink -f /usr/local/bin/llama-server 2>/dev/null)"
mine() {
    local pid exe
    for pid in $(pgrep -x llama-server); do
        exe="$(readlink -f "/proc/$pid/exe" 2>/dev/null)"; exe="${exe% (deleted)}"
        [[ -n "$exe" && ( "$exe" == "$LLAMA_BIN" || "$exe" == "$LLAMA_BIN2" ) ]] && echo "$pid"
    done
}
opt() { sed -nE "s/.*(^| )$2 ([^ ]+).*/\2/p" <<<"$1" | head -1; }
wanted() { [[ ${#WANT[@]} -eq 0 ]] && return 0; local w; for w in "${WANT[@]}"; do [[ "$w" == "$1" ]] && return 0; done; return 1; }
alias_of_unit() { local a="${1%.service}"; a="${a#llama-}"; echo "${a#llama@}"; }
# Port of a llama unit: a literal --port in ExecStart, else the running process's --port, else PORT= in one of its
# EnvironmentFiles (the other installer's llama@<name> units use --port ${PORT} from /etc/llama.cpp/models/<name>.conf).
port_of_unit() {
    local u="$1" p pid f
    p="$(systemctl show -p ExecStart --value "$u" 2>/dev/null | sed -nE 's/.*--port ([0-9]+).*/\1/p' | head -1)"
    if [[ -z "$p" ]]; then
        pid="$(systemctl show -p MainPID --value "$u" 2>/dev/null)"
        [[ "$pid" =~ ^[1-9][0-9]*$ ]] && p="$(tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null | sed -nE 's/.*--port ([0-9]+).*/\1/p')"
    fi
    if [[ -z "$p" ]]; then
        while read -r f _; do
            f="${f#-}"
            [[ -r "$f" ]] && p="$(sed -nE 's/^PORT="?([0-9]+)"?.*/\1/p' "$f" | tail -1)"
            [[ -n "$p" ]] && break
        done < <(systemctl show -p EnvironmentFiles --value "$u" 2>/dev/null)
    fi
    echo "$p"
}
# Everything that says how a unit runs llama-server: ExecStart, the live command line, its EnvironmentFiles.
unit_text() {
    local u="$1" pid f
    systemctl show -p ExecStart --value "$u" 2>/dev/null | tr '\n' ' '
    pid="$(systemctl show -p MainPID --value "$u" 2>/dev/null)"
    [[ "$pid" =~ ^[1-9][0-9]*$ ]] && tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null
    while read -r f _; do f="${f#-}"; [[ -r "$f" ]] && tr '\n' ' ' <"$f"; done < <(systemctl show -p EnvironmentFiles --value "$u" 2>/dev/null)
}
log_of_unit() { # the file the unit appends to; empty = it logs to the journal
    local lf
    lf="$(systemctl show -p StandardOutput --value "$1" 2>/dev/null)"
    if [[ "$lf" == append:* || "$lf" == file:* ]]; then echo "${lf#*:}"; fi
}
# Recent error lines of a unit: from its log file, else from the journal (optionally since epoch $3).
unit_errors() { # unit logfile [since-epoch] [lines]
    local since=()
    [[ -n "${3:-}" ]] && since=(--since "@$3")
    if [[ -n "$2" ]]; then tail -n 400 "$2" 2>/dev/null
    else journalctl -u "$1" "${since[@]}" -n 400 -o cat --no-pager 2>/dev/null || sudo -n journalctl -u "$1" "${since[@]}" -n 400 -o cat --no-pager 2>/dev/null
    fi | grep -aiE ' E |error|fail|out of memory|unable|invalid|unknown|not within|refus|already being served|no usable GPU|DeviceLost' \
       | grep -av 'cleaning up' | tail -n "${4:-12}"
}

# ---- targets -----------------------------------------------------------------------------------------------
# Units: U_N (unit name), U_A (alias), U_P (port), U_L (log), U_S (state before)
U_N=(); U_A=(); U_P=(); U_L=(); U_S=()
while read -r unit load active _; do
    [[ -n "$unit" && "$unit" != "llama-watchdog.service" && "$load" == "loaded" ]] || continue
    ex="$(systemctl show -p ExecStart --value "$unit" 2>/dev/null)"
    [[ "$ex" == *llama-server* ]] || continue
    a="$(alias_of_unit "$unit")"
    if [[ ${#WANT[@]} -gt 0 ]]; then wanted "$a" || continue
    else case "$active" in active|activating|reloading|failed) ;; *) continue ;; esac; fi
    U_N+=("$unit"); U_A+=("$a"); U_S+=("$active")
    U_P+=("$(port_of_unit "$unit")")
    U_L+=("$(log_of_unit "$unit")")
done < <(systemctl list-units 'llama-*.service' 'llama@*.service' --all --no-legend --plain 2>/dev/null
         # units that exist but were never loaded this boot (only matter when named)
         if [[ ${#WANT[@]} -gt 0 ]]; then
             for w in "${WANT[@]}"; do
                 [[ -f "/etc/systemd/system/llama-$w.service" ]] && ! systemctl list-units "llama-$w.service" --all --no-legend --plain 2>/dev/null | grep -q . \
                     && echo "llama-$w.service loaded inactive dead"
             done
         fi)

# Hand-started servers (not inside a systemd unit): M_PID, M_A, M_P
M_PID=(); M_A=(); M_P=(); M_D=()
for pid in $(mine); do
    grep -qE 'llama[-@][^/]*\.service' "/proc/$pid/cgroup" 2>/dev/null && continue
    cl="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null)"
    a="$(opt "$cl" --alias)"; a="${a:-pid$pid}"
    wanted "$a" || wanted "pid$pid" || continue
    M_PID+=("$pid"); M_A+=("$a"); p="$(opt "$cl" --port)"; M_P+=("${p:-8080}")
done

# Only ever one copy of a model: when llama-<alias> and the other installer's llama@<alias> both exist, ours
# is the one; llama@<alias> is stopped (the installer's takeover disables it for good).
dropped=()
for i in "${!U_N[@]}"; do
    [[ "${U_N[$i]}" == llama@* ]] || continue
    for j in "${!U_N[@]}"; do
        [[ "${U_N[$j]}" == "llama-${U_A[$i]}.service" ]] || continue
        dropped+=("${U_N[$i]}"); unset 'U_N[i]' 'U_A[i]' 'U_P[i]' 'U_L[i]' 'U_S[i]'; break
    done
done
U_N=("${U_N[@]}"); U_A=("${U_A[@]}"); U_P=("${U_P[@]}"); U_L=("${U_L[@]}"); U_S=("${U_S[@]}")
for d in "${dropped[@]}"; do
    echo "  ${c_y}$d is a second copy of llama-$(alias_of_unit "$d"): stopping it instead (re-run the installer to remove it for good)${c_0}"
    [[ "$LIST" == "1" ]] || $SUDO systemctl stop "$d" 2>/dev/null
done

for w in "${WANT[@]}"; do
    hit=0
    for a in "${U_A[@]}" "${M_A[@]}"; do [[ "$a" == "$w" ]] && hit=1; done
    [[ "$hit" == "1" ]] || echo "  ${c_y}unknown alias '$w'${c_0} (llama-start --list shows them)"
done
if [[ $(( ${#U_N[@]} + ${#M_PID[@]} )) -eq 0 ]]; then
    echo "Nothing to restart: no llama-server is running or trying to run.  Start models with: llama-start"
    exit 1
fi

echo "${c_b}To restart${c_0} (stopped first, then started one at a time):"
for i in "${!U_N[@]}"; do printf "  %-20s :%-5s  %-26s %s\n" "${U_A[$i]}" "${U_P[$i]:-?}" "${U_N[$i]}" "${U_S[$i]}"; done
for i in "${!M_PID[@]}"; do printf "  %-20s :%-5s  %-26s %s\n" "${M_A[$i]}" "${M_P[$i]}" "PID ${M_PID[$i]}" "started by hand"; done
[[ "$LIST" == "1" ]] && exit 0
if [[ "$YES" != "1" && -t 0 ]]; then
    read -rp "Restart these? [Y/n] " ans || exit 1
    [[ -z "$ans" || "$ans" =~ ^[Yy] ]] || exit 1
fi

# ---- remember how to relaunch the hand-started ones, then stop everything --------------------------------
rd() { cat "$1" 2>/dev/null || $SUDO cat "$1" 2>/dev/null; }
for i in "${!M_PID[@]}"; do
    pid="${M_PID[$i]}"; d="$(mktemp -d)"
    rd "/proc/$pid/cmdline" >"$d/argv"; rd "/proc/$pid/environ" >"$d/env"
    readlink -f "/proc/$pid/cwd" >"$d/cwd" 2>/dev/null || $SUDO readlink -f "/proc/$pid/cwd" >"$d/cwd"
    lf="$(readlink -f "/proc/$pid/fd/1" 2>/dev/null || $SUDO readlink -f "/proc/$pid/fd/1" 2>/dev/null)"
    [[ -f "$lf" ]] || lf="$LOG_DIR/llama-${M_A[$i]}.log"
    echo "$lf" >"$d/log"
    stat -c %U "/proc/$pid" >"$d/user"
    M_D+=("$d")
done

echo
echo "Stopping..."
if [[ ${#U_N[@]} -gt 0 ]]; then
    $SUDO systemctl stop "${U_N[@]}" && echo "  stopped ${#U_N[@]} unit(s)"
    $SUDO systemctl reset-failed "${U_N[@]}" 2>/dev/null || true   # clear the restart counter of failed ones
fi
for i in "${!M_PID[@]}"; do
    pid="${M_PID[$i]}"
    kill "$pid" 2>/dev/null || $SUDO kill "$pid"
    for _ in $(seq 1 60); do [[ -d "/proc/$pid" ]] || break; sleep 0.5; done
    if [[ -d "/proc/$pid" ]]; then kill -9 "$pid" 2>/dev/null || $SUDO kill -9 "$pid"; sleep 1; fi
    echo "  stopped PID $pid (${M_A[$i]})"
done
sleep 2   # let the driver hand the GPU memory back

# ---- start one at a time -----------------------------------------------------------------------------------
wait_up() { # alias port log unit pid since-epoch -> 0 when /health on its port answers 200
    local a="$1" p="$2" lf="$3" u="$4" pid="$5" since="$6" t0=$SECONDS
    while (( SECONDS - t0 < WAIT )); do
        [[ -z "$p" && -n "$u" ]] && p="$(port_of_unit "$u")"     # template unit: the port shows once it runs
        if [[ -n "$p" ]] && curl -fsS -m 2 "http://127.0.0.1:$p/health" >/dev/null 2>&1; then
            printf "  %s%-20s UP%s  :%s  (%ss)\n" "$c_g" "$a" "$c_0" "$p" "$(( SECONDS - t0 ))"; return 0
        fi
        if { [[ -n "$u" ]] && ! unit_alive "$u"; } || { [[ -z "$u" ]] && ! pid_alive "$pid"; }; then
            printf "  %s%-20s FAILED%s  :%s  errors from this start:\n" "$c_r" "$a" "$c_0" "${p:-?}"
            # The last lines are only "failed to load model ... exiting"; the cause is earlier.
            unit_errors "$u" "$lf" "$since" 12 | sed 's/^/      /'
            echo "      full log: ${lf:-journalctl -u $u}"
            if [[ -n "$(unit_errors "$u" "$lf" "$since" 400 | grep -E 'unknown (pre-tokenizer|model architecture)')" ]]; then
                echo "      ${c_y}-> this llama.cpp is too old for this model. Update it: install_ai_ubuntu_llama_ccp.sh --update${c_0}"
            fi
            return 1
        fi
        sleep 2
    done
    if [[ -z "$p" ]]; then
        printf "  %s%-20s running, but its port is unknown%s  -> %s\n" "$c_y" "$a" "$c_0" "${lf:-journalctl -u $u}"
    else
        printf "  %s%-20s still loading after %ss%s  :%s  -> %s\n" "$c_y" "$a" "$WAIT" "$c_0" "$p" "${lf:+tail -f $lf}${lf:-journalctl -fu $u}"
    fi
    return 1
}
# Alive = running, or still starting. "activating (auto-restart)" means it crashed and systemd will retry: not alive.
unit_alive() {
    local st sub
    st="$(systemctl show -p ActiveState --value "$1" 2>/dev/null)"; sub="$(systemctl show -p SubState --value "$1" 2>/dev/null)"
    [[ "$st" == "active" || ( "$st" == "activating" && "$sub" != "auto-restart" ) ]]
}
pid_alive() { [[ -d "/proc/$1" ]]; }

echo
echo "Starting (up to ${WAIT}s each)..."
bad=()
for i in "${!U_N[@]}"; do
    a="${U_A[$i]}" lf="${U_L[$i]}"
    # Tell llama-watchdog that what the log holds now is history, so old errors don't trigger a 2nd restart.
    if [[ -d "$WD_STATE" && -n "$lf" && "${U_N[$i]}" == llama-* ]]; then
        $SUDO sh -c "stat -c %s '$lf' > '$WD_STATE/$a.offset' 2>/dev/null; rm -f '$WD_STATE/$a.healthfails' '$WD_STATE/$a.gaveup'" 2>/dev/null || true
    fi
    since="$(date +%s)"
    if ! $SUDO systemctl start "${U_N[$i]}"; then
        printf "  %s%-20s FAILED%s  systemctl start %s\n" "$c_r" "$a" "$c_0" "${U_N[$i]}"; bad+=("$a"); continue
    fi
    sleep 1
    wait_up "$a" "${U_P[$i]}" "$lf" "${U_N[$i]}" "" "$since" || bad+=("$a")
done
for i in "${!M_PID[@]}"; do
    d="${M_D[$i]}" a="${M_A[$i]}"
    mapfile -d '' ARGV <"$d/argv"; mapfile -d '' ENVV <"$d/env"
    # Through the wrapper (llama-guard) when the old process ran the real binary.
    [[ -x /usr/local/bin/llama-server && "$(readlink -f "${ARGV[0]}")" == "$LLAMA_BIN" ]] && ARGV[0]=/usr/local/bin/llama-server
    lf="$(cat "$d/log")" who="$(cat "$d/user")" cwd="$(cat "$d/cwd")"
    as=(); [[ "$who" != "$(id -un)" ]] && as=(sudo -u "$who")
    envc=(env); [[ ${#ENVV[@]} -gt 0 ]] && envc=(env -i "${ENVV[@]}")   # its own environment, if we could read it
    { : >>"$lf"; } 2>/dev/null || lf="$HOME/llama-$a.log"
    ( cd "${cwd:-/}" 2>/dev/null || cd /
      "${as[@]}" "${envc[@]}" setsid nohup "${ARGV[@]}" >>"$lf" 2>&1 </dev/null & echo $! >"$d/newpid" )
    sleep 1
    newpid="$(cat "$d/newpid" 2>/dev/null)"
    # setsid may fork: find the server by port if the PID we got is gone.
    if [[ -z "$newpid" ]] || ! pid_alive "$newpid"; then
        for pid in $(mine); do tr '\0' ' ' <"/proc/$pid/cmdline" | grep -qE -- "--port ${M_P[$i]}( |$)" && newpid="$pid"; done
    fi
    echo "  ${a}: relaunched by hand as PID ${newpid:-?} (log: $lf)"
    wait_up "$a" "${M_P[$i]}" "$lf" "" "${newpid:-0}" "" || bad+=("$a")
    rm -rf "$d"
done

echo
if [[ ${#bad[@]} -eq 0 ]]; then echo "${c_g}All restarted.${c_0}"
else echo "${c_r}Not up:${c_0} ${bad[*]}   (llama-status for memory; tail the log shown above)"; fi
if [[ "$TEST" == "1" ]]; then
    echo
    names=()
    for a in "${U_A[@]}" "${M_A[@]}"; do [[ "$a" == pid[0-9]* ]] || names+=("$a"); done   # no --alias: PID changed
    if [[ ${#M_A[@]} -gt 0 && ${#names[@]} -lt $(( ${#U_A[@]} + ${#M_A[@]} )) ]]; then llama-test; else llama-test "${names[@]}"; fi
fi
[[ ${#bad[@]} -eq 0 ]]
LLAMA_RESTART_EOF
} | sudo tee /usr/local/bin/llama-restart >/dev/null
sudo chmod +x /usr/local/bin/llama-restart
echo "Installed: /usr/local/bin/llama-restart"

# Log rotation (nohup / cron / systemd all append here). copytruncate because
# llama-server keeps the file open.
sudo tee /etc/logrotate.d/llama-ai >/dev/null <<LOGROTATE
${LOG_DIR}/*.log {
    weekly
    rotate 4
    maxsize 100M
    compress
    delaycompress
    missingok
    notifempty
    copytruncate
}
LOGROTATE
echo "Installed: /etc/logrotate.d/llama-ai"


# ---- one owner per model ---------------------------------------------------------------------------------------------
# Models taken out of the catalog that should not come back as "other" models either: no unit is ever created for
# these files, a re-run removes their units, and offers to delete the files.
REMOVED_MODELS=(
    gemma-4-26B-A4B-it-UD-Q4_K_XL.gguf
    gemma-4-31B-it-qat-UD-Q4_K_XL.gguf
    Qwen3.8-27B-UD-Q4_K_XL.gguf
    Qwen3.6-35B-A3B-UD-Q4_K_XL.gguf
    Qwen3.5-9B-UD-Q4_K_XL.gguf
)
OLD_CONF_DIR=/etc/llama.cpp/models     # the other installer (install_llama_cpp_ubuntu24.04.sh): llama@<name>.service

model_alias() { local a="${1%.gguf}"; a="${a,,}"; a="$(tr -c 'a-z0-9.\n-' '-' <<<"$a")"; echo "${a//--/-}"; }
is_removed() { local r; for r in "${REMOVED_MODELS[@]}"; do [[ "$1" == "$r" ]] && return 0; done; return 1; }
is_catalog_name() { ( catalog_get "$1" ); }
unit_file() { echo "/etc/systemd/system/llama-$1.service"; }
unit_model() { sed -nE 's/^ExecStart=.* -m ([^ ]+).*/\1/p' "$(unit_file "$1")" 2>/dev/null | head -1 || true; }
unit_port()  { sed -nE 's/^ExecStart=.*--port ([0-9]+).*/\1/p' "$(unit_file "$1")" 2>/dev/null | head -1 || true; }
auto_named() { [[ "$1" == "$(model_alias "$(basename "$(unit_model "$1")")")" ]]; }   # name made from the file name
our_aliases() { # every llama-<alias>.service that runs llama-server
    local u
    for u in /etc/systemd/system/llama-*.service; do
        [[ -f "$u" ]] && grep -q '^ExecStart=.*llama-server' "$u" && { u="${u##*/llama-}"; echo "${u%.service}"; }
    done
    return 0
}
# Our units that serve this model file; catalog and hand-named ones first, auto-named last.
aliases_for_model() {
    local want a m
    [[ -n "$1" ]] || return 0
    want="$(readlink -f "$1" 2>/dev/null || echo "$1")"
    for a in $(our_aliases); do
        m="$(unit_model "$a")"; [[ "$(readlink -f "$m" 2>/dev/null || echo "$m")" == "$want" ]] || continue
        if auto_named "$a"; then echo "2 $a"; elif is_catalog_name "$a"; then echo "0 $a"; else echo "1 $a"; fi
    done | sort | awk '{ print $2 }' || true
}
ports_in_use() { # catalog ports, server + ASR port, every llama-* unit's port, every llama@ config's port
    local line a f
    echo "$SERVER_PORT $ASR_PORT"
    for line in "${CATALOG[@]}"; do IFS='|' read -r _ _ _ _ a _ _ <<<"$line"; echo "$a"; done
    for a in $(our_aliases); do unit_port "$a"; done
    for f in "$OLD_CONF_DIR"/*.conf; do [[ -f "$f" ]] && sed -nE 's/^PORT="?([0-9]+)"?.*/\1/p' "$f"; done
    return 0
}
free_port() { local used p; used=" $(ports_in_use | tr '\n' ' ') "; for p in $(seq 10021 10049); do [[ "$used" == *" $p "* ]] || { echo "$p"; return; }; done; }
add_unit() { # alias model port [flags] -- embedding models get the embedding flags
    local a="$1" m="$2" p="$3"; shift 3
    if [[ "${m,,}" == *embed* ]]; then COMMON_FLAGS="$EMBED_FLAGS" /usr/local/bin/llama-add-service "$a" "$m" "$p" "$@"
    else /usr/local/bin/llama-add-service "$a" "$m" "$p" "$@"; fi || { warn "could not create llama-$a"; return 0; }
}
remove_unit() { # alias [reason]
    if /usr/local/bin/llama-add-service --remove "$1" >/dev/null 2>&1; then echo "  removed llama-$1${2:+  ($2)}"
    else warn "could not remove llama-$1"; fi
    return 0
}

# The other installer's llama@<name> units serving models here: each becomes a llama-<name> unit of this installer
# (same name and port, so clients keep working) and the llama@ unit is stopped and disabled. Two installers serving
# the same models made llama-start show running models as "stopped" and llama-guard refuse to start them.
# Asks first; TAKEOVER=1 = don't ask, TAKEOVER=0 = leave them alone.
conf_get() { sed -nE "s/^$2=\"?([^\"]*)\"?\$/\1/p" "$1" 2>/dev/null | tail -1 || true; }
takeover_old_units() {
    local f n u st en ans names=()
    [[ -d "$OLD_CONF_DIR" ]] || return 0
    for f in "$OLD_CONF_DIR"/*.conf; do
        [[ -f "$f" ]] || continue
        n="$(basename "$f" .conf)"; u="llama@$n.service"
        # is-active / is-enabled exit non-zero for "inactive" / "disabled": not an error here (set -e).
        st="$(systemctl is-active "$u" 2>/dev/null || true)"; en="$(systemctl is-enabled "$u" 2>/dev/null || true)"
        [[ "$st" == active || "$st" == activating || "$st" == failed || "$en" == enabled ]] && names+=("$n")
    done
    [[ ${#names[@]} -gt 0 ]] || return 0
    echo
    echo "The other installer (install_llama_cpp_ubuntu24.04.sh) still runs or boots these models:"
    for n in "${names[@]}"; do
        f="$OLD_CONF_DIR/$n.conf"
        printf "  llama@%-20s :%-5s  %-9s %s\n" "$n" "$(conf_get "$f" PORT)" "$(systemctl is-active "llama@$n.service" 2>/dev/null)" "$(basename "$(conf_get "$f" MODEL)")"
    done
    echo "Two installers serving the same models is why llama-start showed running models as 'stopped' and"
    echo "llama-guard refused to start them. Take them over: each becomes a llama-<name> unit of this installer"
    echo "(same name + port where possible), and its llama@ unit is stopped and disabled."
    [[ "${TAKEOVER:-}" == "0" ]] && return 0
    if [[ "${TAKEOVER:-}" != "1" ]]; then
        if [[ -t 0 ]]; then
            read -rp "Take them over? [Y/n] " ans || ans=n
            [[ -z "$ans" || "$ans" =~ ^[Yy] ]] || { echo "Left alone (TAKEOVER=0 stops this question)."; return 0; }
        else
            warn "Not a terminal: re-run with TAKEOVER=1 to take them over (TAKEOVER=0 to leave them)."; return 0
        fi
    fi
    for n in "${names[@]}"; do takeover_one "$n"; done
    return 0
}
takeover_one() {
    local n="$1" f="$OLD_CONF_DIR/$1.conf" u="llama@$1.service" model port args act=0 ena=0 keep="" a other
    model="$(conf_get "$f" MODEL)"; port="$(conf_get "$f" PORT)"; args="$(conf_get "$f" ARGS)"
    f="$OLD_CONF_DIR/taken-over/$1.conf"     # where the config is after the move below
    [[ "$port" =~ ^[0-9]+$ ]] || port="$(free_port)"
    [[ "$(systemctl is-active "$u" 2>/dev/null || true)" =~ ^(active|activating)$ ]] && act=1
    systemctl is-enabled --quiet "$u" 2>/dev/null && ena=1
    # Gone for good: stopped, disabled, masked (nothing can start it, not even the other installer's tools), and its
    # config moved to $OLD_CONF_DIR/taken-over/ (undo: move it back, systemctl unmask $u).
    sudo systemctl disable --now "$u" >/dev/null 2>&1 || true
    sudo systemctl reset-failed "$u" >/dev/null 2>&1 || true
    sudo systemctl mask "$u" >/dev/null 2>&1 || true
    sudo mkdir -p "$OLD_CONF_DIR/taken-over" && sudo mv -f "$OLD_CONF_DIR/$n.conf" "$OLD_CONF_DIR/taken-over/" || true
    if [[ -z "$model" || ! -f "$model" ]] || is_removed "$(basename "${model:-x}")"; then
        echo "  llama@$n: stopped + disabled ($(basename "${model:-?}") is removed or not on disk)"; return 0
    fi
    # Already one of ours for this file? A catalog / hand-named unit wins; an auto-named one is replaced.
    for a in $(aliases_for_model "$model"); do
        if auto_named "$a" && [[ "$a" != "$n" ]]; then remove_unit "$a" "auto-named copy of $n"; else keep="$a"; break; fi
    done
    if [[ -z "$keep" ]]; then
        keep="$n"
        # Name taken by a unit for another file (e.g. a catalog model): use the file-derived name instead.
        [[ -f "$(unit_file "$n")" ]] && keep="$(model_alias "$(basename "$model")")"
        # Port taken by one of ours: move an auto-named unit away, else take a free port.
        for a in $(our_aliases); do
            [[ "$(unit_port "$a")" == "$port" && "$a" != "$keep" ]] || continue
            if auto_named "$a"; then
                other="$(free_port)"; [[ -n "$other" ]] || continue
                add_unit "$a" "$(unit_model "$a")" "$other" >/dev/null && echo "  llama-$a moved :$port -> :$other (to keep :$port for $n)"
            else
                local was="$port"; port="$(free_port)"; echo "  ${c_y}:$was is used by llama-$a, so $n moves to :$port - update its clients${c_0}"
            fi
        done
        # shellcheck disable=SC2086
        add_unit "$keep" "$model" "$port" $args | sed 's/^/  /'
    else
        [[ "$(unit_port "$keep")" == "$port" ]] || echo "  ${c_y}$n is now served by llama-$keep on :$(unit_port "$keep") (was :$port) - update its clients${c_0}"
        [[ "$keep" == "$n" ]] || echo "  (clients that send model \"$n\" should send \"$keep\")"
    fi
    [[ "$ena" == "1" ]] && sudo systemctl enable "llama-$keep.service" >/dev/null 2>&1
    [[ "$act" == "1" ]] && sudo systemctl start "llama-$keep.service" >/dev/null 2>&1
    echo "  llama@$n -> llama-$keep$([[ $act == 1 ]] && echo ', started')$([[ $ena == 1 ]] && echo ', at boot')"
    return 0
}

# After the units are written: drop units of removed models, auto-named units whose file is gone, and
# auto-named second units for a file another unit already serves. Then offer to delete the removed models' files.
cleanup_units() {
    local a m seen=" " k first files=() sizes=0 ans f
    for a in $(our_aliases); do
        m="$(unit_model "$a")"
        if is_removed "$(basename "$m")"; then remove_unit "$a" "removed model"; continue; fi
        if [[ ! -f "$m" ]] && auto_named "$a" && ! is_catalog_name "$a"; then remove_unit "$a" "model file gone"; continue; fi
    done
    for a in $(our_aliases); do
        m="$(unit_model "$a")"; [[ -n "$m" ]] || continue
        k="$(readlink -f "$m" 2>/dev/null || echo "$m")"
        [[ "$seen" == *" $k "* ]] && continue
        seen+="$k "
        first=""
        for a in $(aliases_for_model "$m"); do
            if [[ -z "$first" ]]; then first="$a"; continue; fi
            if auto_named "$a"; then
                systemctl is-active --quiet "llama-$a.service" && { sudo systemctl stop "llama-$a.service"; sudo systemctl start "llama-$first.service"; }
                remove_unit "$a" "same model as llama-$first"
            else
                warn "llama-$a and llama-$first serve the same file ($(basename "$m")); remove one: llama-add-service --remove <alias>"
            fi
        done
    done
    for f in "${REMOVED_MODELS[@]}"; do
        [[ -f "$MODEL_DIR/$f" ]] || continue
        files+=("$MODEL_DIR/$f"); sizes=$(( sizes + $(stat -c %s "$MODEL_DIR/$f") ))
    done
    [[ ${#files[@]} -gt 0 ]] || return 0
    echo
    echo "Models removed from this installer are still on disk ($(fmt_bytes "$sizes")):"
    printf '  %s\n' "${files[@]}"
    ans=n
    if [[ -t 0 ]]; then read -rp "Delete them? [y/N] " ans || ans=n; fi
    if [[ "$ans" =~ ^[Yy] ]]; then sudo rm -f -- "${files[@]}" && ok "Deleted."
    else echo "  (kept; delete later with: sudo rm ${files[*]})"; fi
    return 0
}

# ------------------------------------------------------------------------------
step "Models and systemd units"
DL_NAME=""
if [[ "$DO_DOWNLOAD" == "1" ]]; then
    if [[ -n "${LLM_REPO:-}" && -n "${LLM_FILE:-}" ]]; then
        # Custom model: becomes the 'primary' style unit on LLM_PORT.
        DL_NAME="${LLM_ALIAS:-$(basename "${LLM_FILE,,}" .gguf)}"
        hf_get "$LLM_REPO" "$LLM_FILE" "$MODEL_DIR/$LLM_FILE" || die "Model download failed."
        /usr/local/bin/llama-add-service "$DL_NAME" "$LLM_FILE" "${LLM_PORT:-$SERVER_PORT}"
    elif [[ -n "${LLM_MODEL:-}" ]]; then                       # --model a,b,c
        for n in ${LLM_MODEL//,/ }; do
            catalog_get "$n" || die "Unknown model '$n'. See: $SCRIPT_NAME --list-models"
        done
        /usr/local/bin/llama-download ${LLM_MODEL//,/ } || warn "Some downloads failed (re-run to resume)."
    elif [[ -t 0 && -t 1 ]]; then                              # --download: pick from the catalog
        /usr/local/bin/llama-download || warn "Some downloads failed (re-run to resume)."
    else                                                       # no terminal: the suggested model
        echo "Model for this machine: $(pick_default_model)"
        /usr/local/bin/llama-download "$(pick_default_model)" || die "Model download failed."
    fi
fi

# One unit per catalog model that is on disk. Installed, NOT started.
echo
echo "systemd units for models found in $MODEL_DIR:"
found=0
for line in "${CATALOG[@]}"; do
    IFS='|' read -r C_NAME C_FILE C_REPO C_MMPROJ C_PORT C_KIND C_EXTRA <<<"$line"
    [[ -f "$MODEL_DIR/$C_FILE" ]] || continue
    found=1
    mm=""
    if [[ -n "$C_MMPROJ" && -f "$MODEL_DIR/$(mmproj_local "$C_REPO" "$C_MMPROJ")" ]]; then
        mm="$MODEL_DIR/$(mmproj_local "$C_REPO" "$C_MMPROJ")"
    fi
    if [[ "$C_KIND" == "embed" ]]; then
        # shellcheck disable=SC2086
        COMMON_FLAGS="$EMBED_FLAGS" MMPROJ="$mm" /usr/local/bin/llama-add-service "$C_NAME" "$C_FILE" "$C_PORT" $C_EXTRA | sed 's/^/  /'
    else
        # shellcheck disable=SC2086
        MMPROJ="$mm" /usr/local/bin/llama-add-service "$C_NAME" "$C_FILE" "$C_PORT" $C_EXTRA | sed 's/^/  /'
    fi
done

takeover_old_units

# Every other GGUF in MODEL_DIR (not in the catalog) gets a unit too, on the next free
# port, so llama-start can offer it. An existing unit keeps its port. Not for removed models (REMOVED_MODELS) or
# a file one of our units already serves (under any name).
used_ports=" $SERVER_PORT $ASR_PORT "
catalog_files=" "
for line in "${CATALOG[@]}"; do
    IFS='|' read -r C_NAME C_FILE C_REPO C_MMPROJ C_PORT C_KIND C_EXTRA <<<"$line"
    used_ports+="$C_PORT "; catalog_files+="$C_FILE "
    for f in ${CATALOG_FILES[$C_NAME]:-}; do catalog_files+="${f##*/} "; done   # shards + draft heads
done
for u in /etc/systemd/system/llama-*.service; do
    [[ -f "$u" ]] && used_ports+="$(sed -nE 's/^ExecStart=.*--port ([0-9]+).*/\1/p' "$u") "
done
for g in "$MODEL_DIR"/*.gguf; do
    [[ -f "$g" ]] || continue
    b="$(basename "$g")"
    [[ "${b,,}" == *mmproj* ]] && continue                                      # vision projector, not a model
    [[ "${b,,}" == mtp-* || "${b,,}" == dflash-* ]] && continue                 # speculative-decoding draft head
    [[ "$b" =~ -[0-9]{5}-of-[0-9]{5}\.gguf$ && ! "$b" =~ -00001-of- ]] && continue  # later parts of a split model
    [[ "$catalog_files" == *" $b "* ]] && continue
    is_removed "$b" && continue
    [[ -n "$(aliases_for_model "$g")" ]] && { found=1; continue; }
    found=1
    a="$(model_alias "$b")"
    port=""
    if [[ -f "/etc/systemd/system/llama-$a.service" ]]; then
        port="$(sed -nE 's/^ExecStart=.*--port ([0-9]+).*/\1/p' "/etc/systemd/system/llama-$a.service")"
    fi
    if [[ -z "$port" ]]; then
        for p in $(seq 10021 10049); do
            [[ "$used_ports" == *" $p "* ]] || { port="$p"; break; }
        done
    fi
    [[ -n "$port" ]] || { warn "No free port in $LLAMA_PORTS for $b - skipped."; continue; }
    used_ports+="$port "
    if [[ "${b,,}" == *embed* ]]; then
        COMMON_FLAGS="$EMBED_FLAGS" /usr/local/bin/llama-add-service "$a" "$b" "$port" | sed 's/^/  /'
    else
        /usr/local/bin/llama-add-service "$a" "$b" "$port" | sed 's/^/  /'
    fi
done
[[ "$found" == "1" ]] || echo "  (none yet - re-run with --download, or add your own: llama-add-service <alias> <file.gguf> <port>)"
cleanup_units

# Boot set: only what BOOT_UNITS names. Downloading a model no longer enables it; pick the boot
# set with llama-boot. systemd rather than cron: units restart on failure, wait for the network
# and can't fight a cron job over a port. Only ENABLED here, not started, so re-running
# the installer never disturbs running servers.
BOOT_UNITS="${BOOT_UNITS:-}"
if [[ -n "$BOOT_UNITS" ]]; then
    echo
    echo "Enabling at boot:"
    for n in $BOOT_UNITS; do
        if sudo systemctl enable "llama-${n}.service" >/dev/null 2>&1; then
            echo "  llama-${n}  (enabled)"
        else
            warn "Could not enable llama-${n} (does the unit exist?)"
        fi
    done
    echo "  Start now:  sudo systemctl start $(for n in $BOOT_UNITS; do printf 'llama-%s ' "$n"; done)"
fi

if [[ "$DO_ASR" == "1" ]]; then
    echo
    if [[ "$BACKEND" == "cuda" ]]; then
        log "Setting up NeMo ASR (Docker, $ASR_REPO)..."
        setup_asr
        start_asr
    else
        warn "--asr needs an NVIDIA GPU (NeMo is CUDA-only). Skipping."
    fi
fi

# ------------------------------------------------------------------------------
# Firewall: allow RFC1918 LAN + Tailscale, block everyone else.
#   llama-server has no auth by default, so 0.0.0.0 is only safe behind a firewall.
#   10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16  RFC1918 private LAN
#   100.64.0.0/10                               Tailscale (CGNAT range)
# Rules are scoped to the llama port range and never change ufw's default policy
# or enable it, so SSH access can't be locked out.
step "Configuring firewall for LAN + Tailscale access"
ALLOWED_CIDRS=(10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 100.64.0.0/10)
if [[ "${NO_FIREWALL:-0}" == "1" ]]; then
    echo "Skipping (NO_FIREWALL=1)."
elif have ufw || [[ -x /usr/sbin/ufw ]]; then
    # The range grew from 10020-10039 to 10020-10049: drop the old rules so ufw keeps one set.
    for cidr in "${ALLOWED_CIDRS[@]}"; do
        sudo ufw delete allow from "$cidr" to any port "$LLAMA_PORTS_OLD" proto tcp >/dev/null 2>&1 || true
    done
    sudo ufw delete allow in on tailscale0 to any port "$LLAMA_PORTS_OLD" proto tcp >/dev/null 2>&1 || true
    sudo ufw delete deny "$LLAMA_PORTS_OLD"/tcp >/dev/null 2>&1 || true
    for cidr in "${ALLOWED_CIDRS[@]}"; do
        sudo ufw allow from "$cidr" to any port "$LLAMA_PORTS" proto tcp comment "llama-server $cidr" >/dev/null
    done
    sudo ufw allow in on tailscale0 to any port "$LLAMA_PORTS" proto tcp comment "llama-server tailscale0" >/dev/null
    sudo ufw deny "$LLAMA_PORTS"/tcp comment "llama-server deny public" >/dev/null
    if sudo ufw status | grep -q "^Status: active"; then
        ok "ufw is active; rules applied for ports $LLAMA_PORTS."
    else
        warn "ufw is installed but INACTIVE, so these rules are not enforced yet."
        warn "Enable it once SSH is allowed:  sudo ufw allow OpenSSH && sudo ufw enable"
    fi
else
    warn "ufw not found; no firewall rules added. llama-server on 0.0.0.0 is reachable from any network."
    warn "Install it (sudo apt-get install ufw) and re-run this script."
fi

# ------------------------------------------------------------------------------
step "Verifying installation"
echo "llama.cpp version:"
llama-cli --version 2>&1 | head -3 || true
echo
echo "Devices visible to llama.cpp:"
llama-cli --list-devices 2>&1 | sed 's/^/  /' || true
[[ "$BACKEND" == "cuda" ]] && { echo; nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv 2>/dev/null || true; }

IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
TS_IP=""; have tailscale && TS_IP="$(tailscale ip -4 2>/dev/null | head -1 || true)"
EX_MODEL="$MODEL_DIR/<model>.gguf"
if [[ -n "${LLM_REPO:-}" && -n "${LLM_FILE:-}" && "$DO_DOWNLOAD" == "1" ]]; then EX_MODEL="$MODEL_DIR/$LLM_FILE"
elif [[ -n "$DL_NAME" ]] && catalog_get "$DL_NAME"; then EX_MODEL="$MODEL_DIR/$C_FILE"; fi

cat <<SUMMARY

==============================================================
 llama.cpp is installed
   Platform : $PLATFORM_LABEL
   Backend  : $BACKEND_LABEL
   Source   : $LLAMA_DIR
   Models   : $MODEL_DIR
   Logs     : $LOG_DIR
==============================================================

Three steps, each separate:
  1. llama-download          tick models from the catalog -> downloaded + unit created (not started)
  2. llama-start             tick models to run NOW (Enter starts/stops; boot set untouched)
  3. llama-boot              tick models to start at BOOT (enable/disable only; nothing starts now)

Chat in the terminal:            ~/run-llama.sh
OpenAI-compatible server (:$SERVER_PORT): ~/llama-server.sh
Reachable from LAN / Tailscale:  http://${IP:-<ip>}:$SERVER_PORT${TS_IP:+   http://$TS_IP:$SERVER_PORT}

Run a server by hand (alias = the "model" name clients send):
  llama-server -m $EX_MODEL --alias my-model --host 0.0.0.0 --port 10021 \\
      -ngl $NGL -c $CTX -t $THREADS --jinja

  # no thinking (Qwen):  add  --reasoning-budget 0
  # in the background:   nohup llama-server ... > $LOG_DIR/llama-my-model.log 2>&1 &

As a service (model stays in memory only while running):
  llama-add-service my-model <file.gguf> 10021   # create
  sudo systemctl start  llama-my-model           # start      (stop | enable = boot | disable)
  tail -f $LOG_DIR/llama-my-model.log            # logs (rotated weekly)
  llama-stop [alias]                             # stop all / one (units + manual)
  llama-status                                   # memory per instance
  llama-test [alias]                             # send "hi" to each running model: working, overloaded or broken?
  llama-restart [alias]                          # restart all / some models, one at a time (--test to check them)
  $SCRIPT_NAME --health                          # which ports answer /health

Call it:
  curl http://127.0.0.1:10021/v1/models
  curl http://127.0.0.1:10021/v1/chat/completions -H 'Content-Type: application/json' \\
      -d '{"model":"my-model","messages":[{"role":"user","content":"Hello"}]}'

Benchmark (does quantized KV hurt prompt processing? compare the pp512 lines):
  llama-bench -m $EX_MODEL -ngl $NGL -fa 1 -p 512 -n 0 -ctk f16  -ctv f16
  llama-bench -m $EX_MODEL -ngl $NGL -fa 1 -p 512 -n 0 -ctk q8_0 -ctv q8_0

Boot with cron instead of systemd (root crontab; don't use both for one model):
  @reboot sleep 30 && /usr/bin/systemctl start llama-my-model

Moving off Ollama: 'ollama list' -> point clients here -> 'sudo systemctl disable --now ollama'
  -> reclaim ~/.ollama or /usr/share/ollama/.ollama once everything works.
  Re-embed vector collections with the new embedding server instead of mixing vectors.
SUMMARY

case "$PLATFORM" in
    strix-halo)
        pages=$(( (MEM_GB - 8) * 262144 ))
        cat <<TIP

Strix Halo tip: the GPU can use at most the GTT size (default about half of RAM).
To let it use ~$((MEM_GB - 8)) GB, add to GRUB_CMDLINE_LINUX_DEFAULT in /etc/default/grub:
    ttm.pages_limit=$pages ttm.page_pool_size=$pages
then: sudo update-grub && sudo reboot   (check with: llama-status)
TIP
        ;;
    amd-ryzen-ai|amd-gpu)
        echo
        echo "AMD APU tip: models live mostly in GTT (shared RAM). A larger 'UMA frame buffer' in BIOS"
        echo "is not required with Vulkan, but more RAM = bigger models. Check usage with llama-status."
        echo "Qwen3.6-35B-A3B MTP (Q4_K_M, ~22.7 GB) with the APU-tuned flags, interactive:"
        echo "  llama-cli -m $MODEL_DIR/Qwen3.6-35B-A3B-UD-Q4_K_M.gguf $QWEN36_MTP"
        echo "  (download: $SCRIPT_NAME --model qwen-35b-a3b-mtp; server unit: llama-qwen-35b-a3b-mtp on :10029)"
        ;;
    dgx-spark)
        echo
        echo "DGX Spark: 128 GB unified memory - nvidia-smi shows [N/A] for memory; llama-status RSS is the real usage."
        [[ "$DO_ASR" == "1" ]] && echo "ASR: curl -F file=@audio.wav http://127.0.0.1:$ASR_PORT/transcribe   ($SCRIPT_NAME --asr-stop | --asr-start)"
        ;;
    rpi)
        echo
        echo "Raspberry Pi: use 0.6B-4B Q4 models, keep -c at 4096, and use active cooling (it throttles)."
        ;;
    intel|cpu)
        echo
        echo "CPU tip: MoE models (e.g. 35B-A3B) run surprisingly well on CPU if RAM allows; token speed ~ memory bandwidth."
        ;;
esac

# ------------------------------------------------------------------------------
# NEXT STEP: download models with download_llama_cpp_models.sh (same deployments
# folder as this installer). Look beside this script, then the current dir and ~.
DOWNLOADER="${DOWNLOADER:-}"
if [[ -z "$DOWNLOADER" ]]; then
    for d in "$(dirname "$SCRIPT_PATH")" "$PWD" "$RUN_HOME"; do
        if [[ -f "$d/download_llama_cpp_models.sh" ]]; then DOWNLOADER="$d/download_llama_cpp_models.sh"; break; fi
    done
fi
if [[ "$found" == "1" ]]; then
    echo
    echo "More models: llama-download   (menu: tick, Enter downloads + creates the unit; then llama-start / llama-boot)"
else
echo
echo "${c_g}==============================================================${c_0}"
echo "${c_g} NEXT STEP: download models${c_0}"
echo "${c_g}==============================================================${c_0}"
echo "  llama-download                 menu: pick catalog models (suggested: $(pick_default_model))"
echo "  then: llama-start (run now)    llama-boot (start at boot)"
echo
echo "  Or the full model set:"
if [[ -n "$DOWNLOADER" ]]; then
    [[ -x "$DOWNLOADER" ]] || chmod u+x "$DOWNLOADER" 2>/dev/null || true
    echo "  $DOWNLOADER $MODEL_DIR"
else
    echo "  download_llama_cpp_models.sh was not found next to this script."
    echo "  Copy it here from the deployments folder, then run:"
    echo "  ./download_llama_cpp_models.sh $MODEL_DIR"
fi
echo
echo "  It resumes partial files and skips finished ones, so it is safe to re-run (or cron)."
echo "  Then re-run this installer to create a systemd unit for each model (the build is skipped):"
echo "  $SCRIPT_PATH"
if [[ "$PLATFORM" == "rpi" || "$MEM_GB" -lt 48 ]]; then
    echo
    warn "That set is ~80 GB of 27B-35B models, too big for this machine (${MEM_GB} GB RAM)."
    warn "Get a model sized for it instead:  $SCRIPT_NAME --download   (suggested: $(pick_default_model))"
fi
fi

echo
ok "Done."

# Models on disk + an interactive terminal: go straight to the selector
# (tick models, Enter starts them and shows their ports). --no-menu / NO_MENU=1 skips it.
if [[ "$found" == "1" && "${NO_MENU:-0}" != "1" && -t 0 && -t 1 ]]; then
    /usr/local/bin/llama-start || true
fi
