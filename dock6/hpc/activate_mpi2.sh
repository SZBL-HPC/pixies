#!/usr/bin/env bash
# activate_mpi2.sh
#
# Cluster 2 (ln03, /lenovofs1) OpenMPI activation for the dock6 hpc environment.
# Pixi's default environment only contains the conda-forge `mpi-external`
# stub; the actual mpicxx/mpirun binaries come from the module below.
#
# Sites without /lenovofs1/software/modulefiles are left untouched so that
# activate_mpi1.sh can handle them.

module_env_root="/lenovofs1/software/module_environment"
module_dirs=(
    /lenovofs1/software/modulefiles/base_libraries
    /lenovofs1/software/modulefiles/compiler
    /lenovofs1/software/modulefiles/mpi
)

site_detected=1
if [[ ! -d "$module_env_root" && ! -d "${module_dirs[2]}" ]]; then
    site_detected=0
fi

if [[ "$site_detected" != "1" ]]; then
    if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
        exit 0
    fi
    return 0
fi

mpi_module="openmpi/5.0.8-gcc14.2-cuda12.8"

unset -f module 2>/dev/null || true
if [[ -r "$module_env_root/init/bash" ]]; then
    source "$module_env_root/init/bash" || true
elif [[ -x /usr/bin/modulecmd ]]; then
    module() { eval "$(/usr/bin/modulecmd bash "$@")"; }
elif [[ -r /usr/share/Modules/init/bash ]]; then
    source /usr/share/Modules/init/bash || true
    export -n -f module 2>/dev/null || true
fi

if ! type module >/dev/null 2>&1; then
    echo "DOCK6 HPC: cluster 2 module system is unavailable; skipping MPI activation." >&2
    if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
        exit 1
    fi
    return 0
fi

module use "${module_dirs[@]}" >/dev/null 2>&1 || true

for stale_module in \
    openmpi/4.1.6 \
    openmpi/4.1.6-gcc11.4-cuda12.8 \
    openmpi/5.0.7_gcc8.5 \
    openmpi/5.0.8_pmix \
    "$mpi_module" \
    ucx/1.19.0; do
    module unload "$stale_module" >/dev/null 2>&1 || true
done

# openmpi/5.0.8-gcc14.2-cuda12.8 pulls in gcc/14.2.0, cuda/12.8 and ucx/1.19.0.
if ! module load "$mpi_module" >/dev/null 2>&1 \
    || [[ ! -x "${MPI_HOME:-}/bin/mpicxx" || ! -x "${MPI_HOME:-}/bin/mpirun" ]]; then
    echo "DOCK6 HPC: failed to load $mpi_module on cluster 2; MPI_HOME is unset." >&2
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
