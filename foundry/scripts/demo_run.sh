#!/bin/bash
# GPU 节点上跑官方 demo：先自检 torch.cuda，再跑 rfd3 design
set -u
cd /lustre/software/pixi/foundry/demo/examples || exit 1
echo "HOST=$(hostname)  GLIBC=$(getconf GNU_LIBC_VERSION)  OS=$(head -1 /etc/os-release)"
nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader
CKPT=/lustre/software/pixi/foundry/checkpoints/rfd3_latest.ckpt
[ -f "$CKPT" ] || { echo "checkpoint 缺失: $CKPT"; exit 2; }
ls -l "$CKPT"
pixi run --as-is python -c "
import torch
print(\"torch\", torch.__version__, \"cuda\", torch.version.cuda)
print(\"available\", torch.cuda.is_available())
if torch.cuda.is_available():
    print(\"dev\", torch.cuda.get_device_name(0))
"
time pixi run --as-is rfd3 design out_dir="${OUT_DIR:-demo_output}" inputs=demo.json
echo "=== output ==="
find "${OUT_DIR:-demo_output}" -type f 2>/dev/null | head -20
