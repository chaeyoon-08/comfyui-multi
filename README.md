# comfyui-multi

ComfyUI 기반 다중 모드(이미지·영상·음성) GPU 워크로드 컨테이너 이미지.
gcube 클라우드 플랫폼에서 단일 워크로드로 다양한 ComfyUI 워크플로를 운영하기 위해 만들어졌습니다.

## 지원 모델

### 안정 지원 (이 이미지가 명시적으로 검증한 모델)

| 모드 | 모델 | 출처 |
|---|---|---|
| `image` | FLUX.1-dev (FP8), FLUX.2-dev (FP8) | ComfyUI 공식 가이드의 분리 파일 (diffusion + VAE + text encoder) |
| `video` | Wan 2.2 TI2V-5B (Text-to-Video + Image-to-Video) | [Comfy-Org/Wan_2.2_ComfyUI_Repackaged](https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged) |
| `audio` | Chatterbox (다국어 23개, 감정 제어) — TTS-Audio-Suite 경유 | [ResembleAI/chatterbox](https://huggingface.co/ResembleAI/chatterbox) |

⚠ ComfyUI는 자체 모델 호스팅 없음. **ComfyUI 호환 형식**으로 재패키징된 출처(`Comfy-Org/*` 등)를 사용해야 호환 문제가 없습니다.

### 실험적 (같은 카테고리 안 다른 모델)

같은 venv 카테고리 안에서는 다른 모델도 시도할 수 있습니다. 단, 동작은 보장되지 않습니다.

- `image`: SDXL, SD 1.5/3, PixArt, Kolors 등 (diffusers 호환 모델)
- `video`: HunyuanVideo, LTX-Video 등
- `audio`: TTS-Audio-Suite가 지원하는 다른 엔진 (F5-TTS, VibeVoice, Higgs Audio 2 등)

의존성 충돌 시 `PIP_EXTRA_PACKAGES` 환경변수로 패키지 버전을 강제할 수 있습니다.

## 환경변수

### 공통 (모든 모드)

| 환경변수 | 필수/옵션 | 용도 |
|---|---|---|
| `SERVICE_MODE` | 필수 | `image` / `video` / `audio` 중 하나. venv 활성화 트리거 |
| `CUSTOM_NODE_GIT_URLS` | 옵션 | 공백 구분 N개 커스텀 노드 git URL |
| `WORKFLOW_URLS` | 옵션 | 공백 구분 N개 워크플로 JSON URL |
| `PIP_EXTRA_PACKAGES` | 옵션 | 공백 구분 N개 pip 패키지 (활성화된 venv에 설치) |
| `HUGGINGFACE_TOKEN` | 옵션 | gated 모델(FLUX 등) 다운로드용 |

### 모델 다운로드 (디렉토리별 환경변수, 모드 무관)

| 환경변수 | 다운로드 디렉토리 | 용도 |
|---|---|---|
| `MODELS_CHECKPOINTS_URLS` | `/workspace/ComfyUI/models/checkpoints/` | 단일 파일 모델 (SDXL·SD1.5 등) |
| `MODELS_DIFFUSION_URLS` | `/workspace/ComfyUI/models/diffusion_models/` | 분리형 diffusion (FLUX·Wan) |
| `MODELS_VAE_URLS` | `/workspace/ComfyUI/models/vae/` | VAE |
| `MODELS_TEXT_ENCODERS_URLS` | `/workspace/ComfyUI/models/text_encoders/` | T5·UMT5 등 텍스트 인코더 |
| `MODELS_CLIP_URLS` | `/workspace/ComfyUI/models/clip/` | CLIP |
| `MODELS_CLIP_VISION_URLS` | `/workspace/ComfyUI/models/clip_vision/` | CLIP vision |
| `MODELS_LORAS_URLS` | `/workspace/ComfyUI/models/loras/` | LoRA |
| `MODELS_CONTROLNET_URLS` | `/workspace/ComfyUI/models/controlnet/` | ControlNet |
| `MODELS_UPSCALE_URLS` | `/workspace/ComfyUI/models/upscale_models/` | 업스케일 |
| `MODELS_TTS_URLS` | `/workspace/ComfyUI/models/TTS/` | TTS 모델 |

→ 필요한 디렉토리에만 채우면 됩니다. 빈 값은 자동 스킵.

## 사용 예시 (gcube 워크로드 yml)

### Image 모드 (FLUX.2-dev)

```yaml
description: "comfyui image mode (FLUX.2)"
cuda: "12090"
sharedMemory: 16

containers:
  - repo: ghcr.io
    containerImage: chaeyoon-08/comfyui-multi:latest
    port: 8188
    maxConnection: 20
    isCredential: true
    containerEnvs:
      - SERVICE_MODE: "image"
      - HUGGINGFACE_TOKEN: "hf_..."
      - MODELS_DIFFUSION_URLS: "<flux2_dev_fp8mixed.safetensors URL>"
      - MODELS_VAE_URLS: "<flux2-vae.safetensors URL>"
      - MODELS_TEXT_ENCODERS_URLS: "<mistral_3_small_flux2_bf16.safetensors URL>"
    userStorages:
      - "96": "/workspace/ComfyUI/output/"
      - "97": "/workspace/ComfyUI/custom_nodes/"

gpuSpecs:
  - gpuCode: "025"
```

### Video 모드 (Wan 2.2 TI2V-5B)

```yaml
containerEnvs:
  - SERVICE_MODE: "video"
  - MODELS_DIFFUSION_URLS: "https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_ti2v_5B_fp16.safetensors"
  - MODELS_VAE_URLS: "https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/vae/wan2.2_vae.safetensors"
  - MODELS_TEXT_ENCODERS_URLS: "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors"
```

### Audio 모드 (Chatterbox via TTS-Audio-Suite)

```yaml
containerEnvs:
  - SERVICE_MODE: "audio"
  - MODELS_TTS_URLS: "<Chatterbox checkpoint URL>"
```

TTS-Audio-Suite는 이미지에 사전 설치되어 있어 별도 git URL 추가 불필요.

## 디렉토리 구조

| 경로 | 의미 |
|---|---|
| `/workspace/ComfyUI` | ComfyUI 본체 |
| `/workspace/ComfyUI/custom_nodes/` | 커스텀 노드 (SER 97 마운트로 영속화) |
| `/workspace/ComfyUI/models/<카테고리>/` | 모델 다운로드 위치 (디렉토리별) |
| `/workspace/ComfyUI/user/default/workflows/` | 워크플로 JSON |
| `/workspace/ComfyUI/output/` | 결과물 (SER 96 마운트) |
| `/opt/venv-image`, `/opt/venv-video`, `/opt/venv-audio` | venv 3개 (의존성 격리) |
| `/opt/preinstalled_nodes/` | 사전 설치 노드 보관소 (entrypoint가 첫 기동 시 마운트된 custom_nodes/로 복사) |

## 동작 흐름 (entrypoint.sh)

```
컨테이너 기동
  ├─ SERVICE_MODE 검증 (없으면 종료)
  ├─ 해당 venv 활성화 (/opt/venv-{mode})
  ├─ 사전 설치 노드 동기화 (마운트에 없으면 /opt/preinstalled_nodes/에서 복사)
  ├─ CUSTOM_NODE_GIT_URLS 처리 (git clone + 의존성 설치)
  ├─ PIP_EXTRA_PACKAGES 처리
  ├─ audio 모드 첫 기동 시: TTS-Audio-Suite install.py 실행 (마커로 한 번만)
  ├─ MODELS_*_URLS 처리 (디렉토리별 다운로드, 이미 있으면 스킵)
  ├─ WORKFLOW_URLS 처리
  └─ ComfyUI 실행 (0.0.0.0:8188)
```

## 트러블슈팅

### 노드 import 실패

새 노드가 의존성 문제로 import 실패할 때:
1. 컨테이너 로그에서 누락 패키지 확인
2. `PIP_EXTRA_PACKAGES` 환경변수에 추가
3. 워크로드 재시작

### 모델 다운로드 실패 (401/403)

FLUX 등 gated 모델은 HuggingFace 토큰이 필요합니다:
1. https://huggingface.co/settings/tokens 에서 토큰 발급
2. 해당 모델 페이지에서 라이선스 동의
3. `HUGGINGFACE_TOKEN` 환경변수에 설정

### VRAM 부족 (OOM)

GPU 025 (RTX 5090 32GB) 기준:
- FLUX FP8: OK (~20GB)
- FLUX.2-dev FP8 mixed: OK (~25GB)
- Wan 2.2 TI2V-5B: OK (~24GB)
- Chatterbox: OK (~6GB)

FP16/FP32 풀버전은 80GB+ GPU가 필요합니다. FP8 양자화 또는 GGUF 양자화 모델을 사용하세요.

## 참고

- ComfyUI: https://github.com/comfyanonymous/ComfyUI
- ComfyUI Manager: https://github.com/ltdrdata/ComfyUI-Manager
- TTS-Audio-Suite: https://github.com/diodiogod/TTS-Audio-Suite
- Comfy-Org HuggingFace (ComfyUI 호환 모델): https://huggingface.co/Comfy-Org
- gcube: https://gcube.ai
