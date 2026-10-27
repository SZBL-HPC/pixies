#!/usr/bin/env bash
#SBATCH -J dock6-test
#SBATCH -N 1
#SBATCH --ntasks=2
#SBATCH --cpus-per-task=1
# ln03's partition QoS enforces gres/gpu=1 as a minimum, so every job needs one
# GPU even though these DOCK6 MPI tests run on the CPU.
#SBATCH --gres=gpu:1
#SBATCH --export=NONE
#SBATCH -o dock6-test-%j.out
#SBATCH -e dock6-test-%j.err

# Cluster 2 (ln03, /lenovofs1): run the DOCK6 MPI test cases on the default
# partition. Submit from this directory with `sbatch slurm2.sh`; the script also
# works when executed directly for a quick check.
#
# The MPI flavour comes from activate_mpi2.sh (openmpi/5.0.8-gcc14.2-cuda12.8),
# which pixi sources when the environment activates, so no module commands are
# needed here.

set -euo pipefail

# sbatch copies this script into its spool directory, so BASH_SOURCE is useless
# under Slurm; SLURM_SUBMIT_DIR points at the directory the job was submitted
# from, which is where pkg/ and pixi.toml live.
SCRIPT_DIR="${SLURM_SUBMIT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
cd "$SCRIPT_DIR"

export PATH="$HOME/.pixi/bin:$PATH"

# Keep caches and scratch off the shared filesystems.
TMP_DIR="${DOCK6_TMP_DIR:-$SCRIPT_DIR/tmp}"
mkdir -p "$TMP_DIR"
export PIXI_CACHE_DIR="${PIXI_CACHE_DIR:-$TMP_DIR/pixi-cache}"
export TMPDIR="$TMP_DIR"
export TMP="$TMP_DIR"
export TEMP="$TMP_DIR"

LOG="${DOCK6_TEST_LOG:-$SCRIPT_DIR/test-${SLURM_JOB_ID:-manual}.log}"

echo "host=$(hostname) job=${SLURM_JOB_ID:-manual} dir=$SCRIPT_DIR"

set +e
pixi run test >"$LOG" 2>&1
status=$?
set -e

passed=$(grep -c 'PASSED' "$LOG" || true)
failures=$(grep -c 'possible FAILURE' "$LOG" || true)
errors=$(grep -cE 'Error [0-9]' "$LOG" || true)

echo "log=$LOG"
echo "passed=$passed possible_failure=$failures error=$errors exit=$status"

if [[ $status -ne 0 || $errors -ne 0 || $failures -ne 0 ]]; then
    grep -nE 'possible FAILURE|Error [0-9]' "$LOG" | head -20 || true
    exit 1
fi

exit 0
