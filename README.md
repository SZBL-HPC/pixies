# pixies
repo for Pixi toml files.

Install [Pixi](https://pixi.prefix.dev/) first: `curl -fsSL https://pixi.sh/install.sh | sh`

Then clone this repo as: `git clone https://github.com/SZBL-HPC/pixies.git`

## rmats-turbo

Uses multiple environments to allow **rMATS** to run with Python 3, while **DARTS** runs with Python 2 via **Rscript**.

```bash
cd rmats-turbo
pixi run install
pixi run test
pixi run help
```

You can symlink `./rmats-turbo/rmats` to a directory in your `PATH` so that the `rmats` command can be run directly from anywhere.

## Clair3 GPU

```bash
cd clair3
pixi run install
```

## Boltz

````shell
cd boltz
pixi run fetch
pixi run test
````

## DOCK6 (v6.13.1)

Builds the UCSF DOCK 6.13.1 suite (gcc/g++/gfortran). The serial build is the
default environment; MPI (`mpich`) is a separate environment.

```bash
cd dock6
pixi run install        # serial binaries into pkg/dock6/bin
pixi run test           # DOCK quality-control suite
pixi run -e mpi parallel   # MPI build -> pkg/dock6/bin/dock6.mpi
```

`pixi run install` downloads the `v6.13.1` tarball, unpacks it into
`dock6/pkg/dock6`, runs `install/configure gnu`, and builds everything. The
`dock6` command is available inside the Pixi environment because
`pkg/dock6/bin` is prepended to `PATH`; `DOCK6_HOME` points at the source tree.

Two adaptations are needed for current toolchains, both applied automatically:

- `scripts/patch-config.sh` appends `-std=gnu89` to `CFLAGS`/`OCFLAGS` in
  `install/config.h`; DOCK6 is pre-ANSI K&R C and GCC 15 defaults to C23.
- the tarball is downloaded from `codeload.github.com`, which keeps file modes
  at 644, so every file with a `#!` shebang is made executable after unpacking.

`make test` reports a few known platform-dependent failures (`de_novo` random
biasing, `amber_score` restart files) that are documented in
`pkg/dock6/install/test/KNOWN_FAILURES`. The MPI tests only run in the `mpi`
environment, where `mpirun` is on `PATH`:

```bash
pixi run -e mpi test-mpi
```

## DOCK6 HPC (cluster MPI modules)

`dock6/hpc` is a separate `linux-64` workspace that builds only the parallel
`dock6.mpi` against the cluster OpenMPI module instead of a conda-forge MPI.
Two Slurm clusters are supported, each with its own activation script. Both are
listed in `[activation]`; each one probes for its own module tree and returns
quietly when it is absent.

| Cluster | Login node | Install prefix | Module |
| --- | --- | --- | --- |
| 1 | `ln01` | `/lustre/software/pixi/dock6` | `openmpi/5.0.8-gcc14.2.0` |
| 2 | `ln03` | `/lenovofs1/software/pixi/dock6` | `openmpi/5.0.8-gcc14.2-cuda12.8` |

```bash
cd dock6/hpc
pixi run mpi     # pkg/dock6/bin/dock6.mpi
pixi run test    # MPI test cases via $MPI_HOME/bin/mpirun
```

The default environment only installs the conda-forge `mpi-external` stub and
`zlib`; `activate_mpi1.sh` (cluster 1, `/lustre/software/Modules`) and
`activate_mpi2.sh` (cluster 2, `/lenovofs1/software/modulefiles`) load the
matching GCC + OpenMPI module, export
`MPI_HOME`/`OMPI_CC`/`OMPI_CXX`/`OMPI_FC`, and prepend `pkg/dock6/bin` to
`PATH`. `flex`, `bison`, `make`, `perl` and `python3` come from the host. If
neither module tree exists both scripts warn and leave the environment usable,
but `pixi run configure` then fails on the missing `MPI_HOME`.

The `test` task first builds the serial utilities (`grid`, `showbox`) because
the MPI test cases need `grid_generation/grid.nrg`, then reruns
`configure gnu parallel` so `dock6.mpi` is the only binary produced.

Both sites are verified: `pixi run test` exits 0 with all MPI cases PASSED on
`ln01` and `ln03`. On `ln03` OpenMPI prints a harmless
`unable to open mca_accelerator_cuda: libcuda.so.1` warning on login nodes
because the selected module also ships the CUDA accelerator component.

### Using DOCK6 without Pixi

Pixi is only needed to build. `scripts/make-modulefile.sh` writes
`modulefiles/dock6/<version>`, an environment-modules file that loads the
matching cluster GCC + OpenMPI, sets `DOCK6_HOME`, and prepends
`pkg/dock6/bin` to `PATH`. The dependency lines are picked from the local
module tree, so the same script works on both clusters:

```bash
cd /lustre/software/pixi/dock6        # or /lenovofs1/software/pixi/dock6
./scripts/make-modulefile.sh          # -> modulefiles/dock6/6.13.1

module use /lustre/software/pixi/dock6/modulefiles
module load dock6/6.13.1
mpirun -np 2 dock6.mpi -i input.dockin -o output.dockmpiout
```

`pixi run modulefile` does the same thing through the workspace. The generated
file is not committed: it contains absolute install paths. Two copies generated
on the actual clusters are kept for reference under `modulefiles/ln01/` and
`modulefiles/ln03/`; they differ only in the install prefix and in the module
that provides OpenMPI.

`slurm1.sh` (cluster 1) and `slurm2.sh` (cluster 2) replay the upstream MPI
docking cases with `module load dock6/6.13.1` alone, no Pixi and no `make`.
Submit them from `dock6/hpc`; results land in
`install/test/hpcrun-<jobid>/` and are compared against the shipped `*.save`
reference files with `dockdif`. Cluster 2 needs `--gres=gpu:1` because its QoS
requires a GPU even for CPU-only jobs.
