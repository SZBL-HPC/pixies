#!/usr/bin/env bash
# activate_mpi1.sh
#
# Cluster 1 (ln01, /lustre) OpenMPI activation for the dock6 hpc environment.
# Pixi's default environment only contains the conda-forge `mpi-external`
# stub; the actual mpicxx/mpirun binaries come from the module below.
#
# Sites without /lustre/software/Modules are left untouched so that
# activate_mpi2.sh can handle them.

module_dirs=(
    /lustre/software/Modules/base_software
    /lustre/software/Modules/compilers
)

site_detected=1
for module_dir in "${module_dirs[@]}"; do
    if [[ ! -d "$module_dir" ]]; then
        site_detected=0
        break
    fi
done

if [[ "$site_detected" != "1" ]]; then
    if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
        exit 0
    fi
    return 0
fi

mpi_module="openmpi/5.0.8-gcc14.2.0"
gcc_module="gcc/14.2.0"

unset -f module 2>/dev/null || true
if [[ -x /usr/bin/modulecmd ]]; then
    module() { eval "$(/usr/bin/modulecmd bash "$@")"; }
elif [[ -r /usr/share/Modules/init/bash ]]; then
    source /usr/share/Modules/init/bash || true
    export -n -f module 2>/dev/null || true
fi

if ! type module >/dev/null 2>&1; then
    echo "DOCK6 HPC: cluster 1 module system is unavailable; skipping MPI activation." >&2
    if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
        exit 1
    fi
    return 0
fi

module use "${module_dirs[@]}" >/dev/null 2>&1 || true

for stale_module in \
    openmpi/openmpi-4.1.1-slurm \
    openmpi/4.1.8 \
    openmpi/4.1.8-gcc12.2.0 \
    "$mpi_module" \
    ucx/1.19.0; do
    module unload "$stale_module" >/dev/null 2>&1 || true
done

module load "$gcc_module" >/dev/null 2>&1 || true

if ! module load "$mpi_module" >/dev/null 2>&1 \
    || [[ ! -x "${MPI_HOME:-}/bin/mpicxx" || ! -x "${MPI_HOME:-}/bin/mpirun" ]]; then
    echo "DOCK6 HPC: failed to load $mpi_module on cluster 1; MPI_HOME is unset." >&2
    if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
        exit 1
    fi
    return 0
fi

module list 2>&1 | sed 's/^/DOCK6 HPC: /' >&2 || true

# Pixi applies [activation.env] after these scripts, so the PATH that keeps the
# module-provided mpicxx/mpirun must be extended here rather than in the manifest.
export PATH="$PIXI_PROJECT_ROOT/pkg/dock6/bin:$PATH"

export OMPI_CC="${OMPI_CC:-$(command -v gcc)}"
export OMPI_CXX="${OMPI_CXX:-$(command -v g++)}"
export OMPI_FC="${OMPI_FC:-$(command -v gfortran)}"
