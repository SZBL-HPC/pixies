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

## foundry (RFdiffusion3)

`rc-foundry` is not on conda-forge, so only `rc-foundry[rfd3]` (which drags in
`atomworks` and `pymol-remote`) is installed from PyPI; every other dependency is
solved from conda-forge. Site install: `/lustre/software/pixi/foundry` on `ln01`,
`/lenovofs1/software/pixi/foundry` on `ln03`.

```bash
cd foundry
pixi install
pixi run patch          # CentOS 7 (ln01) only; ln03 is EL8 with glibc 2.28, skip there
pixi run --as-is rfd3 --help
```

The platform is declared with the CUDA virtual package (`__cuda`, the driver's
CUDA capability) rather than `[system-requirements]`, which Pixi 0.86 no longer
accepts:

```toml
platforms = [{ name = "gpu-linux", subdir = "linux-64", cuda = "12" }]
```

Without the CUDA declaration the solver drops every package that requires
`__cuda` (it falls back to the CPU build of pytorch). `pytorch-gpu = "2.11.*"` is
the conda-forge meta package that pins the CUDA build explicitly; it resolves to
`pytorch 2.11.0 cuda129_mkl_py312` plus the CUDA 12.9 runtime from conda-forge.
`biotite` is pinned to `1.6.0` because `atomworks < 3.1` requires it — only
`atomworks 3.1.2` accepts `2.0`.

`cuda-cudart-dev` and `cuda-driver-dev` are in the dependencies because
`torch.compile` runs Triton, which shells out to gcc for `cuda_utils.c` and needs
`cuda.h` (the conda-forge `triton` package does not ship it).

### glibc 2.17 on the cluster

conda-forge's `cuda-cupti-12.9.79-h676940d_2` is built against glibc 2.25 while
the nodes run CentOS 7 (libc 2.17), so `import torch` dies with

```
ImportError: /lib64/libc.so.6: version `GLIBC_2.25' not found
  (required by .../envs/default/lib/libcupti.so.12)
```

`getconf GNU_LIBC_VERSION` reports 2.44 here, but that comes from the nix `ldd`
earlier in `PATH`, so Pixi assumed the default 2.28 sysroot while solving. All the
other CUDA libraries (`libpython`, `libcublas`, `libcudnn`) are 2.17-compatible;
only CUPTI is not.

`scripts/patch-glibc.sh` (exposed as `pixi run patch`) fixes this without
touching the solver:

1. points `bin/python3.12` at the nix glibc loader
   (`/nix/var/nix/profiles/nss/shared/lib/ld-linux-x86-64.so.2`) and sets its
   rpath to `$ORIGIN/../lib:/nix/var/nix/profiles/nss/shared/lib`;
2. appends the absolute `<env>/lib` to the rpath of torch's
   `libtorch_global_deps.so`. That file needs `libmkl_intel_lp64.so.3` from the
   environment root, and `torch/lib/libtorch_global_deps.so` is a symlink, so its
   own `$ORIGIN` entries do not resolve.

The script is idempotent and must be rerun after every `pixi install` or
`pixi add`, because Pixi relinks `python3.12` and drops the interpreter patch.

### Checkpoints

```toml
[activation.env]
FOUNDRY_CHECKPOINT_DIRS = "$PIXI_PROJECT_ROOT/checkpoints"
FOUNDRY_CHECKPOINTS_DIR = "$PIXI_PROJECT_ROOT/checkpoints"
```

`foundry install <model>` takes the first directory of
`FOUNDRY_CHECKPOINT_DIRS`, so weights land in the workspace's `checkpoints/`.
Do not pass `--checkpoint-dir`: the CLI then also writes the path into a `.env`
file. `rfd3` is `rfd3_latest.ckpt`, 2690316669 bytes, from
`https://files.ipd.uw.edu/pub/rfd3/rfd3_foundry_2025_12_01_remapped.ckpt`; the
upstream registry carries no `sha256`, so only the size can be checked.

### Demo

`demo/examples/demo.json` refers to `../input_pdbs/*.pdb`, so the directory layout
is fixed:

```bash
cd demo/examples
pixi run --as-is rfd3 design out_dir=demo_output inputs=demo.json
```

`scripts/demo_run.sh` is the batch wrapper: it prints `nvidia-smi`,
`torch.cuda.is_available()` and then runs the demo, e.g.
`sbatch -p gpu-1 --gres=gpu:1 -c 8 -t 60 scripts/demo_run.sh`.

### Downloading the weights

Login nodes have no direct egress; everything goes through the site proxy
`http://12.12.12.102:7777`, which delivers roughly 9 KB/s per connection (340 KB/s
with 32 parallel range requests) — unusable for 2.7 GB. Large files are fetched on
`pve` (direct egress, 20-50 MB/s, whose `/tmp` is tmpfs so the download does not
wear the SSD) and dropped into the cluster through its sshfs mount of `/lustre`
(`/lustre/home/tmp/`), then verified by size and md5 before being moved into
`checkpoints/`.

## BindCraft2

Binder design suite on JAX. `cuequivariance-ops-cu12` and the editable `bindcraft`
package come from PyPI; everything else — including jax 0.11.2, the cuda129
`jaxlib` (which bundles the jax-cuda12 plugin) and the CUDA 12.9 runtime — is
solved from conda-forge. Site install: `/lustre/software/pixi/bindcraft2` on `ln01`,
`/lenovofs1/software/pixi/bindcraft2` on `ln03`.

```bash
cd bindcraft2
pixi install
pixi run patch          # CentOS 7 (ln01) only; ln03 is EL8 with glibc 2.28, skip there
pixi run --as-is bindcraft --help
```

The workspace sets `BINDCRAFT_AF2_PARAMS` to `weights/alphafold` inside the
project; after `pixi install`, point that symlink at the site-wide AlphaFold2
parameters once (`ln -sfn /flashfs1/public/alphafold_data/params weights/alphafold`
on `ln01`, `/lenovofs1/public_data/alphafold_data/params` on `ln03`).
`BINDCRAFT_WEIGHTS` points at `weights/` too. The XLA compile cache is left to
bindcraft: it goes to `<project_folder>/compile_cache/<gpu card>` (or
`~/.cache/bindcraft/compile_cache/<gpu card>` if that is not writable), so users
of the shared install run from their own directory
(`pixi run --as-is -m <project>/pixi.toml ... --set project_folder=<own dir>`).

`platforms` declares `cuda = "12"` (the `__cuda` virtual package); without that
declaration the solver cannot pick builds that require `__cuda`, which the
cuda129 `jaxlib` build does.

On the RTX 4090D nodes (`NV_4090D` on `ln03`, driver 570) the default
`attention_backend=auto` (cuDNN fused attention) aborts the first gradient step
with `INTERNAL: ... cuModuleGetFunction ... cudaErrorInvalidValue`; run there
with `--set attention_backend=chunked` (verified on `ln03`: 1 accepted design
after 28 trajectories in ~1 h).

A campaign uses every GPU it can see (`CUDA_VISIBLE_DEVICES`, else `nvidia-smi`)
and packs several workers per card by free memory, so requesting more cards in
Slurm (`--gres=gpu:N`, 8 4090D per `gn` node) scales out without extra settings
(`workers_per_gpu`, `design_workers`, `gpu_ids`, `auto_multi_gpu` override it).
Measured on `ln03`: 1 card = 28 trajectories, 1 accepted in 62 min; 4 cards
(4 workers, 1 per card) = 75 trajectories, 5 accepted in 41 min.

## RFD4-Proteina

All-atom design model on PyTorch. `atomworks`, `tmol`, the cuEquivariance CUDA
operator wheels, `openbabel-wheel` and the editable `rfd4-proteina` package come
from PyPI; `pytorch 2.14.1` (cuda129), `biotite 1.6.0`, `lightning`, `peft` and
`cuequivariance(-torch) 0.13` are solved from conda-forge. Site install:
`/lustre/software/pixi/rfd4` on `ln01`, `/lenovofs1/software/pixi/rfd4` on `ln03`.

```bash
cd rfd4
pixi install
pixi run patch          # CentOS 7 (ln01) only; ln03 is EL8 with glibc 2.28, skip there
pixi run --as-is rfd4-generate --help
```

`platforms` declares `cuda = "12"` (the `__cuda` virtual package) and the
dependency is the `pytorch-gpu = "2.14.*"` meta package, so the solver picks the
CUDA build of pytorch; without the `cuda` declaration the solve falls back to the
CPU build. `cuda-cudart-dev` and `cuda-driver-dev` are in the dependencies
because `torch.compile` runs Triton, which shells out to gcc for `cuda_utils.c`
and needs `cuda.h` (the conda-forge `triton` package does not ship it). Verified
on `ln03` `NV_4090D`: the `quickstart` generation runs and writes
`inference_samples/5o45_cropped/5o45_cropped_generated.cif`.

Weights (`nvidia/RFD4-Proteina`, `config.json` + `model.safetensors`, 1.74 GB)
live in `hf_cache/`, and the activation sets `HF_HOME`,
`HF_ENDPOINT=https://hf-mirror.com` and `HF_HUB_OFFLINE=1` because
huggingface.co is unreachable from the cluster. Generation requires a GPU; on a
CPU node `rfd4-generate` exits with Lightning's `No supported gpu backend found!`.
