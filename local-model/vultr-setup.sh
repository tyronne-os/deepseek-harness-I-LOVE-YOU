#!/usr/bin/env bash
# Run ONCE as root on a fresh Ubuntu Vultr GPU instance (paste into "Startup script", or ssh in and run).
# Installs llama.cpp with CUDA, downloads the uncensored 9B model, and serves it on 127.0.0.1:8080 ONLY.
# You reach it from your laptop through an SSH tunnel, so no port is exposed to the internet.
# Optional: export HF_TOKEN=... first for faster/limit-free Hugging Face downloads.
set -euo pipefail
exec > >(tee -a /var/log/dsh-model-setup.log) 2>&1
REPO=mradermacher/DeepSeek-V4-Pro-Qwen3.5-9B-UNCENSORED-heretic-GGUF
FILE=DeepSeek-V4-Pro-Qwen3.5-9B-UNCENSORED-heretic.Q4_K_M.gguf
export DEBIAN_FRONTEND=noninteractive

nvidia-smi >/dev/null 2>&1 || { echo "No working NVIDIA driver. Use a Vultr image with the driver preinstalled, or: apt install -y ubuntu-drivers-common && ubuntu-drivers install && reboot"; exit 1; }
apt-get update -y && apt-get install -y git cmake build-essential curl ca-certificates
command -v nvcc >/dev/null || apt-get install -y nvidia-cuda-toolkit

mkdir -p /opt/llm && cd /opt/llm
[ -d llama.cpp ] || git clone --depth 1 https://github.com/ggml-org/llama.cpp
cmake -S llama.cpp -B llama.cpp/build -DGGML_CUDA=ON -DCMAKE_BUILD_TYPE=Release
cmake --build llama.cpp/build -j"$(nproc)" --target llama-server

[ -f "$FILE" ] || curl -fL -C - ${HF_TOKEN:+-H "Authorization: Bearer $HF_TOKEN"} -o "$FILE" "https://huggingface.co/$REPO/resolve/main/$FILE"

cat > /etc/systemd/system/dsh-model.service <<U
[Unit]
Description=llama-server for DeepSeek Harness
After=network-online.target
[Service]
ExecStart=/opt/llm/llama.cpp/build/bin/llama-server -m /opt/llm/$FILE --jinja -c 32768 -ngl 99 --host 127.0.0.1 --port 8080 --cache-reuse 256
Restart=on-failure
[Install]
WantedBy=multi-user.target
U
systemctl daemon-reload && systemctl enable --now dsh-model.service
echo "DONE. Check: curl -s http://127.0.0.1:8080/health   |   logs: /var/log/dsh-model-setup.log"
