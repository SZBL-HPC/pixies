#!/bin/sh
# Patch DOCK6's generated install/config.h for current compilers.
#
# DOCK6 v6.13.1 sources are pre-ANSI K&R C with old-style function
# declarations; GCC 15 defaults to C23 (-std=gnu23) and then rejects
# them with "too many arguments to function" errors.  Pinning the C
# dialect to gnu89 (the historical default up to GCC 4.x) fixes the
# build without touching the sources.
set -eu

config=${1:-pkg/dock6/install/config.h}

if grep -q 'std=gnu89' "$config"; then
	exit 0
fi

sed -i.bak \
	-e 's/^\(CFLAGS=.*[^[:space:]]\)$/\1 -std=gnu89/' \
	-e 's/^\(OCFLAGS=.*[^[:space:]]\)$/\1 -std=gnu89/' \
	"$config"
rm -f "$config.bak"

grep -E '^(CFLAGS|OCFLAGS)=' "$config"
