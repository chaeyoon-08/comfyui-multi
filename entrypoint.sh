#!/usr/bin/env bash
set -e

SERVICE_HOST="0.0.0.0"
SERVICE_PORT="8188"
COMFY_ROOT="/workspace/ComfyUI"
MODEL_BASE="${COMFY_ROOT}/models"
CUSTOM_NODES_DIR="${COMFY_ROOT}/custom_nodes"
WORKFLOWS_DIR="${COMFY_ROOT}/user/default/workflows"
PREINSTALLED_NODES_DIR="/opt/preinstalled_nodes"

log() { echo "[ $1 ] $2"; }

if [ -z "${SERVICE_MODE:-}" ]; then
    log "ERROR" "SERVICE_MODE is required (image | video | audio)"
    exit 1
fi

case "$SERVICE_MODE" in
    image|video|audio) ;;
    *)
        log "ERROR" "Invalid SERVICE_MODE: '$SERVICE_MODE' (must be image|video|audio)"
        exit 1
        ;;
esac

VENV_PATH="/opt/venv-${SERVICE_MODE}"
log "START" "SERVICE_MODE=${SERVICE_MODE}, venv=${VENV_PATH}"

# shellcheck disable=SC1091
source "${VENV_PATH}/bin/activate"

log "DOING" "Syncing preinstalled nodes to ${CUSTOM_NODES_DIR}"
for node_path in "${PREINSTALLED_NODES_DIR}"/*/; do
    [ -d "$node_path" ] || continue
    node_name=$(basename "$node_path")
    target="${CUSTOM_NODES_DIR}/${node_name}"
    if [ ! -d "$target" ]; then
        cp -r "$node_path" "$target"
        log "OK" "Copied preinstalled node: ${node_name}"
    else
        log "SKIP" "Preinstalled node already present: ${node_name}"
    fi
done

if [ "$SERVICE_MODE" = "audio" ]; then
    tts_marker="${VENV_PATH}/.tts_audio_suite_installed"
    tts_dir="${CUSTOM_NODES_DIR}/TTS-Audio-Suite"
    if [ ! -f "$tts_marker" ] && [ -d "$tts_dir" ] && [ -f "${tts_dir}/install.py" ]; then
        log "DOING" "Running TTS-Audio-Suite install.py in venv-audio (one-time)"
        (cd "$tts_dir" && python install.py) && touch "$tts_marker"
        log "OK" "TTS-Audio-Suite install complete"
    else
        log "SKIP" "TTS-Audio-Suite install (already done or not applicable)"
    fi
fi

if [ -n "${CUSTOM_NODE_GIT_URLS:-}" ]; then
    log "DOING" "Processing CUSTOM_NODE_GIT_URLS"
    cd "$CUSTOM_NODES_DIR"
    for url in $CUSTOM_NODE_GIT_URLS; do
        repo_name=$(basename "$url" .git)
        if [ -d "$repo_name" ]; then
            log "SKIP" "Custom node already present: ${repo_name}"
        else
            log "DOING" "git clone ${url}"
            git clone --depth 1 "$url" "$repo_name" || { log "WARN" "Failed to clone ${url}"; continue; }
            if [ -f "${repo_name}/install.py" ]; then
                (cd "$repo_name" && python install.py) || log "WARN" "install.py failed for ${repo_name}"
            elif [ -f "${repo_name}/requirements.txt" ]; then
                pip install --no-cache-dir -r "${repo_name}/requirements.txt" || log "WARN" "requirements.txt install failed for ${repo_name}"
            fi
            log "OK" "Custom node installed: ${repo_name}"
        fi
    done
    cd "$COMFY_ROOT"
fi

if [ -n "${PIP_EXTRA_PACKAGES:-}" ]; then
    log "DOING" "Installing PIP_EXTRA_PACKAGES into ${VENV_PATH}"
    pip install --no-cache-dir $PIP_EXTRA_PACKAGES || log "WARN" "Some packages in PIP_EXTRA_PACKAGES failed"
    log "OK" "PIP_EXTRA_PACKAGES processed"
fi

download_url() {
    local url="$1"
    local folder="$2"
    local file_name
    file_name=$(basename "$url" | cut -d'?' -f1)
    local target="${MODEL_BASE}/${folder}/${file_name}"

    if [ -f "$target" ]; then
        log "SKIP" "${folder}/${file_name} (already exists)"
        return 0
    fi

    log "DOING" "${folder}/${file_name}"
    local auth_header=()
    if [ -n "${HUGGINGFACE_TOKEN:-}" ] && [[ "$url" == *"huggingface.co"* ]]; then
        auth_header=(--header="Authorization: Bearer ${HUGGINGFACE_TOKEN}")
    fi
    wget -q --show-progress "${auth_header[@]}" -O "$target" "$url" || { log "ERROR" "Failed: ${url}"; rm -f "$target"; return 1; }
    log "OK" "${folder}/${file_name}"
}

DOWNLOAD_MAP=(
    "MODELS_CHECKPOINTS_URLS:checkpoints"
    "MODELS_DIFFUSION_URLS:diffusion_models"
    "MODELS_VAE_URLS:vae"
    "MODELS_TEXT_ENCODERS_URLS:text_encoders"
    "MODELS_CLIP_URLS:clip"
    "MODELS_CLIP_VISION_URLS:clip_vision"
    "MODELS_LORAS_URLS:loras"
    "MODELS_CONTROLNET_URLS:controlnet"
    "MODELS_UPSCALE_URLS:upscale_models"
    "MODELS_TTS_URLS:TTS"
)

for entry in "${DOWNLOAD_MAP[@]}"; do
    var_name="${entry%%:*}"
    folder="${entry##*:}"
    urls="${!var_name:-}"

    if [ -z "$urls" ]; then
        continue
    fi

    for url in $urls; do
        download_url "$url" "$folder" || true
    done
done

if [ -n "${WORKFLOW_URLS:-}" ]; then
    log "DOING" "Downloading workflow JSON files"
    for url in $WORKFLOW_URLS; do
        file_name=$(basename "$url" | cut -d'?' -f1)
        target="${WORKFLOWS_DIR}/${file_name}"
        if [ -f "$target" ]; then
            log "SKIP" "workflow/${file_name} (already exists)"
        else
            wget -q -O "$target" "$url" && log "OK" "workflow/${file_name}" || log "WARN" "Failed: ${url}"
        fi
    done
fi

log "DONE" "Setup complete. Launching ComfyUI on ${SERVICE_HOST}:${SERVICE_PORT}"
cd "$COMFY_ROOT"
exec python main.py --listen "$SERVICE_HOST" --port "$SERVICE_PORT"
