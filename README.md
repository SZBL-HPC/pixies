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
