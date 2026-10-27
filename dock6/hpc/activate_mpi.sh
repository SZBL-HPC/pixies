#!/usr/bin/env bash
# activate_mpi.sh
#
# Activate the cluster OpenMPI module for the dock6 hpc environment.
# Pixi's default environment only contains the conda-forge `mpi-external`
# stub; the actual mpicxx/mpirun/binaries come from this module.

mpi_module_dirs=(
    /lustre/software/Modules/base_software
    /lustre/software/Modules/compilers
)

unset -f module 2>/dev/null || true
if [[ -x /usr/bin/modulecmd ]]; then
    module() { eval "$(/usr/bin/modulecmd bash "$@")"; }
elif [[ -r /usr/share/Modules/init/bash ]]; then
    source /usr/share/Modules/init/bash || true
    export -n -f module 2>/dev/null || true
fi

module_system_available=1
if ! type module >/dev/null 2>&1; then
    module_system_available=0
else
    for module_dir in "${mpi_module_dirs[@]}"; do
        if [[ ! -d "$module_dir" ]]; then
            module_system_available=0
            break
        fi
    done
fi

if [[ "$module_system_available" == "1" ]]; then
    if ! module use "${mpi_module_dirs[@]}" >/dev/null 2>&1; then
        module_system_available=0
    fi
fi

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    exit "$((1 - module_system_available))"
fi

if [[ "$module_system_available" != "1" ]]; then
    echo "DOCK6 HPC: Slurm module environment is unavailable; skipping cluster MPI module activation." >&2
    if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
        return 0
    fi
    exit 0
fi

module unload openmpi/openmpi-4.1.1-slurm || true
module unload openmpi/4.1.8 || true
module unload openmpi/4.1.8-gcc12.2.0 || true
module unload ucx/1.19.0 || true
module unload openmpi/5.0.8-gcc14.2.0 || true

mpi_module="openmpi/5.0.8-gcc14.2.0"
module load gcc/14.2.0

module load "$mpi_module"
module list || true

mpi_root="${DOCK6_MPI_ROOT:-/lustre/software/openmpi/5.0.8-gcc14.2.0}"

if [[ -n "$mpi_root" && -d "$mpi_root/local/bin" && -d "$mpi_root/local/lib" ]]; then
    echo "DOCK6 HPC: prepending direct OpenMPI paths from $mpi_root." >&2
    export PATH="$mpi_root/local/bin:/lustre/software/ucx/1.19.0/bin:$PATH"
    export LD_LIBRARY_PATH="$mpi_root/local/lib:/lustre/software/ucx/1.19.0/lib:${LD_LIBRARY_PATH:-}"
    export PKG_CONFIG_PATH="$mpi_root/local/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
fi

export MPI_HOME="${MPI_HOME:-$mpi_root}"

# Pixi applies [activation.env] after these scripts, so the PATH that keeps the
# module-provided mpicxx/mpirun must be extended here rather than in the manifest.
export PATH="$PIXI_PROJECT_ROOT/pkg/dock6/bin:$PATH"

export OMPI_CC="${OMPI_CC:-/lustre/software/gcc/gcc-14.2.0/bin/gcc}"
export OMPI_CXX="${OMPI_CXX:-/lustre/software/gcc/gcc-14.2.0/bin/g++}"
export OMPI_FC="${OMPI_FC:-/lustre/software/gcc/gcc-14.2.0/bin/gfortran}"
