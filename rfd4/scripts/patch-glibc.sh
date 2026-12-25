#!/bin/bash
# 让 pixi 环境在 CentOS 7（系统 glibc 2.17）上可运行 torch / openbabel。
#
# 背景：conda-forge 的 cuda 库（cuda-cupti-12.9、nccl 等）要 GLIBC_2.25/2.27，而登录/计算节点系统
#       libc 只有 2.17；站点可用的新 glibc 在 nix profile 里，所以把解释器改成它的 loader。
#       另外 PyPI 的 openbabel-wheel 插件 .so 只带 pip 风格的 rpath，找不到 env/lib 下的 X11 库。
# 用法：patch-glibc.sh [env-prefix] [glibc-lib-dir]
# 注意：pixi install 更新环境后需要重新执行。
set -euo pipefail

ENV_PREFIX=${1:-/lustre/software/pixi/rfd4/.pixi/envs/default}
GLIBC_LIB=${2:-/nix/var/nix/profiles/nss/shared/lib}
LOADER=$GLIBC_LIB/ld-linux-x86-64.so.2
PY=$ENV_PREFIX/bin/python3.12

[ -x "$LOADER" ] || { echo "no dynamic loader at $LOADER" >&2; exit 1; }
[ -x "$PY" ] || { echo "no python at $PY" >&2; exit 1; }

# 1) 解释器指向 nix glibc 的 loader；rpath 保留 env 自身 lib，再追加 nix glibc
if [ "$(patchelf --print-interpreter "$PY")" != "$LOADER" ]; then
    patchelf --set-interpreter "$LOADER" --set-rpath "\$ORIGIN/../lib:$GLIBC_LIB" "$PY"
fi
printf "%-22s %s\n" "python3.12" "$(patchelf --print-interpreter "$PY")"

# 2) libtorch_global_deps.so 需要 $ENV_PREFIX/lib 里的 libmkl_*/libgomp
GD=$ENV_PREFIX/lib/python3.12/site-packages/torch/lib/libtorch_global_deps.so
if [ -f "$GD" ]; then
    patchelf --set-rpath "\$ORIGIN/.:\$ORIGIN:$ENV_PREFIX/lib" "$GD"
    printf "%-22s %s\n" "global_deps rpath" "$(patchelf --print-rpath "$GD")"
fi

# 3) PyPI openbabel-wheel 的插件 .so：把 env/lib 放进 rpath（--force-rpath 让查找可传递，
#    否则 libXrender 找到了、它依赖的 libxcb 等找不到）
OB=$ENV_PREFIX/lib/python3.12/site-packages/openbabel/lib
if [ -d "$OB" ]; then
    n=0
    while IFS= read -r -d '' f; do
        rp=$(patchelf --print-rpath "$f")
        case ":$rp:" in
            *":$ENV_PREFIX/lib:"*) ;;
            *) patchelf --force-rpath --set-rpath "$rp:$ENV_PREFIX/lib" "$f"; n=$((n+1)) ;;
        esac
    done < <(find "$OB" -name '*.so*' -type f -print0)
    printf "%-22s %s\n" "openbabel .so" "patched $n"
fi
