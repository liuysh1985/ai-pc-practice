FROM rocm/pytorch:rocm10.2.0_ubuntu26.04_py3.14_pytorch_release_2.15.0

ARG COMFYUI_VERSION=v0.46.3

ENV DEBIAN_FRONTEND=noninteractive
ENV PIP_BREAK_SYSTEM_PACKAGES=1

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    ffmpeg \
    libgl1 \
    libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace
RUN git clone --branch ${COMFYUI_VERSION} --depth 1 https://github.com/Comfy-Org/ComfyUI.git
WORKDIR /workspace/ComfyUI

RUN grep -vE "^(torch|torchvision|torchaudio)($|[=<>~!])" requirements.txt > requirements_no_torch.txt && \
    pip install --no-cache-dir -r requirements_no_torch.txt

RUN git clone --depth 1 https://github.com/Comfy-Org/ComfyUI-Manager.git \
    custom_nodes/ComfyUI-Manager && \
    pip install --no-cache-dir -r custom_nodes/ComfyUI-Manager/requirements.txt

EXPOSE 8188
CMD ["python3", "main.py", "--listen", "0.0.0.0", "--port", "8188", "--highvram"]
