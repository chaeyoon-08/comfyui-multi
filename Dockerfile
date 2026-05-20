FROM nvidia/cuda:12.9.0-devel-ubuntu22.04

LABEL maintainer="chaeyoon-08"
LABEL description="ComfyUI multi-mode (image/video/audio) GPU workload image for gcube"

ENV DEBIAN_FRONTEND=noninteractive
ENV PIP_BREAK_SYSTEM_PACKAGES=1
ENV PYTHONUNBUFFERED=1

RUN apt-get update && apt-get install -y --no-install-recommends \
        software-properties-common \
        ca-certificates \
        curl \
        wget \
        git \
        build-essential \
        ffmpeg \
        libgl1 \
        libglib2.0-0 \
    && add-apt-repository ppa:deadsnakes/ppa -y \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        python3.12 \
        python3.12-dev \
        python3.12-venv \
    && rm -rf /var/lib/apt/lists/* \
    && ln -sf /usr/bin/python3.12 /usr/local/bin/python \
    && ln -sf /usr/bin/python3.12 /usr/local/bin/python3 \
    && curl -sS https://bootstrap.pypa.io/get-pip.py | python3.12

WORKDIR /workspace

RUN git clone --depth 1 https://github.com/comfyanonymous/ComfyUI.git /workspace/ComfyUI

RUN mkdir -p \
        /workspace/ComfyUI/models/checkpoints \
        /workspace/ComfyUI/models/diffusion_models \
        /workspace/ComfyUI/models/vae \
        /workspace/ComfyUI/models/text_encoders \
        /workspace/ComfyUI/models/clip \
        /workspace/ComfyUI/models/clip_vision \
        /workspace/ComfyUI/models/loras \
        /workspace/ComfyUI/models/controlnet \
        /workspace/ComfyUI/models/upscale_models \
        /workspace/ComfyUI/models/TTS \
        /workspace/ComfyUI/custom_nodes \
        /workspace/ComfyUI/user/default/workflows \
        /workspace/ComfyUI/output \
        /opt/preinstalled_nodes

RUN python3.12 -m venv /opt/venv-image \
    && python3.12 -m venv /opt/venv-video \
    && python3.12 -m venv /opt/venv-audio

RUN /opt/venv-image/bin/pip install --no-cache-dir --upgrade pip wheel setuptools \
    && /opt/venv-image/bin/pip install --no-cache-dir \
        torch==2.5.1 torchvision torchaudio \
        --index-url https://download.pytorch.org/whl/cu124 \
    && /opt/venv-image/bin/pip install --no-cache-dir -r /workspace/ComfyUI/requirements.txt \
    && /opt/venv-image/bin/pip install --no-cache-dir \
        diffusers \
        transformers \
        accelerate \
        sentencepiece \
        bitsandbytes \
        gguf \
        protobuf

RUN /opt/venv-video/bin/pip install --no-cache-dir --upgrade pip wheel setuptools \
    && /opt/venv-video/bin/pip install --no-cache-dir \
        torch==2.5.1 torchvision torchaudio \
        --index-url https://download.pytorch.org/whl/cu124 \
    && /opt/venv-video/bin/pip install --no-cache-dir -r /workspace/ComfyUI/requirements.txt \
    && /opt/venv-video/bin/pip install --no-cache-dir \
        diffusers \
        transformers \
        accelerate \
        sentencepiece \
        av \
        decord \
        imageio \
        imageio-ffmpeg

RUN /opt/venv-audio/bin/pip install --no-cache-dir --upgrade pip wheel setuptools \
    && /opt/venv-audio/bin/pip install --no-cache-dir \
        torch==2.5.1 torchvision torchaudio \
        --index-url https://download.pytorch.org/whl/cu124 \
    && /opt/venv-audio/bin/pip install --no-cache-dir -r /workspace/ComfyUI/requirements.txt \
    && /opt/venv-audio/bin/pip install --no-cache-dir \
        transformers \
        accelerate \
        librosa \
        soundfile \
        vocos

RUN git clone --depth 1 https://github.com/ltdrdata/ComfyUI-Manager.git /opt/preinstalled_nodes/ComfyUI-Manager \
    && git clone --depth 1 https://github.com/diodiogod/TTS-Audio-Suite.git /opt/preinstalled_nodes/TTS-Audio-Suite

RUN for venv in /opt/venv-image /opt/venv-video /opt/venv-audio; do \
        "$venv/bin/pip" install --no-cache-dir -r /opt/preinstalled_nodes/ComfyUI-Manager/requirements.txt || true; \
    done

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

WORKDIR /workspace/ComfyUI

EXPOSE 8188

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
