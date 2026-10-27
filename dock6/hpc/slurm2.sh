#!/usr/bin/env bash
#SBATCH -J dock6-dock
#SBATCH -N 1
#SBATCH --ntasks=2
#SBATCH --cpus-per-task=1
# ln03's partition QoS enforces gres/gpu=1 as a minimum, so every job needs one
# GPU even though DOCK6 6.13.1 has no GPU support and runs on the CPU.
#SBATCH --gres=gpu:1
#SBATCH --export=NONE
#SBATCH -o dock6-dock-%j.out
#SBATCH -e dock6-dock-%j.err

# Cluster 2 (ln03, /lenovofs1): run real DOCK6 docking with the installed
# dock6.mpi binary through the generated modulefile. No Pixi, no make, no
# compile: `module load dock6/6.13.1` is the only setup step.
#
# Prerequisite, run once on the login node:
#     cd /lenovofs1/software/pixi/dock6 && ./scripts/make-modulefile.sh
#
# Submit from this directory with `sbatch slurm2.sh`.
#
# Docking input comes from the upstream regression cases (12 ligands, flex
# search, grid scoring). The cases are replayed in a directory directly under
# install/test so the relative paths inside the .dockin (../grid_generation,
# ../../../parameters) still resolve and the output matches the reference files
# in install/test/mpi/*.save verbatim.

set -euo pipefail

PREFIX="/lenovofs1/software/pixi/dock6"
MODULE_ROOT="$PREFIX/modulefiles"
DOCK6_HOME="$PREFIX/pkg/dock6"
TEST_DIR="$DOCK6_HOME/install/test"

# sbatch copies this script into its spool directory, so BASH_SOURCE is useless
# under Slurm; SLURM_SUBMIT_DIR points at the directory the job was submitted
# from.
SCRIPT_DIR="${SLURM_SUBMIT_DIR:-$PWD}"
cd "$SCRIPT_DIR"

# --export=NONE starts from a bare environment, so the module function from
# /etc/profile.d/modules.sh has to be sourced by hand.
if [[ -r /etc/profile.d/modules.sh ]]; then
    . /etc/profile.d/modules.sh
fi

# The modulefile pulls in openmpi/5.0.8-gcc14.2-cuda12.8 (which in turn loads
# gcc/14.2.0, cuda/12.8 and ucx/1.19.0), exports MPI_HOME/DOCK6_HOME, and
# prepends pkg/dock6/bin to PATH.
module use "$MODULE_ROOT"
module load dock6/6.13.1

echo "host=$(hostname) job=${SLURM_JOB_ID:-manual}"
echo "module load dock6/6.13.1"
echo "DOCK6_HOME=${DOCK6_HOME:-unset}"
echo "MPI_HOME=${MPI_HOME:-unset}"
echo "export PATH=\"$PATH\""
for exe in dock6.mpi grid showbox mpirun; do
    printf 'which %-9s -> %s\n' "$exe" "$(command -v "$exe" || echo MISSING)"
done

for required in "$DOCK6_HOME/bin/dock6.mpi" "$TEST_DIR/grid_generation/grid.nrg"; do
    if [[ ! -x "$required" && ! -f "$required" ]]; then
        echo "missing $required; build once with 'pixi run mpi' and 'pixi run test'" >&2
        exit 1
    fi
done

RUN_DIR="$TEST_DIR/hpcrun-${SLURM_JOB_ID:-manual}"
rm -rf "$RUN_DIR"
mkdir -p "$RUN_DIR"
cp "$TEST_DIR"/mpi/{mpi.dockin,residues.dockin,multi_lig.mol2,residues.mol2,struct.sph} "$RUN_DIR/"

run_case() {
    local name=$1 ligand=$2

    echo "=== docking $name ($ligand) with ${DOCK_PROCESSES:-2} MPI ranks ==="
    echo "cd $RUN_DIR && mpirun -np ${DOCK_PROCESSES:-2} dock6.mpi -i $name.dockin -o $name.dockmpiout"
    ( cd "$RUN_DIR" \
        && mpirun -np "${DOCK_PROCESSES:-2}" dock6.mpi -i "$name.dockin" -o "$name.dockmpiout" )

    echo "--- $name scoring summary ---"
    grep -E 'Molecules Processed|Total elapsed time|Molecule:|Grid_Score' \
        "$RUN_DIR/$name.dockmpiout" | tail -8

    echo "--- $name compared with reference ---"
    ( cd "$RUN_DIR" \
        && "$TEST_DIR/dockdif" -t 8 "$TEST_DIR/mpi/$name.dockmpiout.save" "$name.dockmpiout" \
        && "$TEST_DIR/dockdif" -t 8 "$TEST_DIR/mpi/${name}_ranked.mol2.save" "${name}_ranked.mol2" )
}

run_case mpi multi_lig.mol2
run_case residues residues.mol2

echo "run dir: $RUN_DIR"
echo "result: all docking cases PASSED"
