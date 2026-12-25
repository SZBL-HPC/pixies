#!/bin/bash
# 让 pixi 环境在 CentOS 7（系统 glibc 2.17）上可运行 jax / torch。
#
# 背景：conda-forge 的 CUDA 库（如 cuda-cupti-12.9）构建要 GLIBC_2.25，而登录/计算节点系统 libc
#       只有 2.17；站点可用的新 glibc 在 nix profile 里，所以把解释器改成它的 loader。
# 用法：patch-glibc.sh [env-prefix] [glibc-lib-dir]
# 注意：pixi install 更新环境后需要重新执行。
set -euo pipefail

ENV_PREFIX=${1:-/lustre/software/pixi/bindcraft2/.pixi/envs/default}
GLIBC_LIB=${2:-/nix/var/nix/profiles/nss/shared/lib}
LOADER=$GLIBC_LIB/ld-linux-x86-64.so.2
PY=$ENV_PREFIX/bin/python3.12

[ -x "$LOADER" ] || { echo "no dynamic loader at $LOADER" >&2; exit 1; }
[ -x "$PY" ] || { echo "no python at $PY" >&2; exit 1; }

# 解释器指向 nix glibc 的 loader；rpath 保留 env 自身 lib，再追加 nix glibc
if [ "$(patchelf --print-interpreter "$PY")" != "$LOADER" ]; then
    patchelf --set-interpreter "$LOADER" --set-rpath "\$ORIGIN/../lib:$GLIBC_LIB" "$PY"
fi
printf "%-22s %s\n" "python3.12" "$(patchelf --print-interpreter "$PY")"
