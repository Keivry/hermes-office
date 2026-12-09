FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PATH=/opt/venv/bin:$PATH

# libvulkan1 + mesa-vulkan-drivers: llama.cpp / ONNX-WebGPU 的 Vulkan 运行时
# AMD RDNA4 走 RADV，不需要 ROCm。Mesa 需 >= 25.0。
RUN apt-get update && apt-get install -y --no-install-recommends \
        python3 python3-venv python3-pip \
        libvulkan1 mesa-vulkan-drivers vulkan-tools \
        libgl1 libglib2.0-0 libgomp1 \
        curl ca-certificates fonts-noto-cjk \
    && rm -rf /var/lib/apt/lists/*

# 只装基础包：ONNX(WebGPU/Vulkan) + llama.cpp(Vulkan)，不装 torch/vllm
RUN python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install -U pip \
    && /opt/venv/bin/pip install -U "mineru>=4.0,<5"

WORKDIR /work
ENTRYPOINT ["mineru-kit"]
CMD ["--help"]
