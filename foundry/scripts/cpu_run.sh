#!/bin/bash
#SBATCH -J rfd3-cpu
#SBATCH -p cu-1
#SBATCH -N 1
#SBATCH -c 32
#SBATCH -t 6:00:00
#SBATCH -o rfd3-cpu-%j.out

# RFdiffusion3 demo on CPU (cu-1) — verifies env, weights and output writing
# without waiting for a GPU. FOUNDRY_DEVICE=cpu is honoured by
# rfd3._core.utils.ddp.set_accelerator_based_on_availability(). legacy mode is
# used on purpose: the fast preset torch.compile()s the denoiser, which costs
# minutes per shape on CPU and is not what this run is checking.

set -euo pipefail
cd /lustre/software/pixi/foundry

export FOUNDRY_DEVICE=cpu
export OMP_NUM_THREADS=${SLURM_CPUS_PER_TASK:-32}
export MKL_NUM_THREADS=$OMP_NUM_THREADS
export TORCHINDUCTOR_CACHE_DIR=$PWD/.cache/inductor

echo "== job ${SLURM_JOB_ID:-?} on $(hostname) $(date -Is) =="
lscpu | sed -n '1,8p'
free -g | head -2

# Patch must survive pixi installs; fail fast if the env is unpached again.
pixi run --as-is python - <<'PY'
import os, torch
print("torch", torch.__version__)
print("cuda available:", torch.cuda.is_available())
print("threads:", torch.get_num_threads(), "device env:", os.environ.get("FOUNDRY_DEVICE"))
PY

cd demo/examples
time pixi run --as-is rfd3 design \
    out_dir=demo_output_cpu \
    inputs=demo.json \
    json_keys_subset=M0255_1mg5_unfixed \
    diffusion_batch_size=1 \
    inference_mode=legacy

echo "== outputs =="
find demo_output_cpu -maxdepth 2 -type f | head -20
du -sh demo_output_cpu
echo "== done $(date -Is) =="