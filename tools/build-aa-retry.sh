#!/bin/sh
# usage: build-aa-retry.sh   (needs cc, readelf and zig 0.14, see build-btids.sh)
# Host test of the Android Auto session retry, then the ARM library for the unit.
# Only aap_create_session is exported (version script).
set -eu
ZIG=${ZIG:-/opt/zig/zig}
cd "$(dirname "$0")/.."
so=build/libcmure-aa-retry.so
h=build/host
mkdir -p $h
cc -Wall -Wextra -fPIC -shared -o $h/libcmure-aa-retry.so src/aa-retry.c -ldl
cc -Wall -Wextra -DSTANDIN -fPIC -shared -Wl,-soname,libaap_interface.so -o $h/libaap_interface.so test/aa_retry_test.c
cc -Wall -Wextra -o $h/aa_retry_test test/aa_retry_test.c -L$h -laap_interface
sh test/aa_retry.sh $h
$ZIG cc -target arm-linux-gnueabi.2.11 -mcpu=cortex_a9 -O2 -Wall -Wextra -fPIC -shared \
    -fvisibility=hidden -fno-unwind-tables -fno-asynchronous-unwind-tables -ffunction-sections -Wl,--gc-sections -Wl,-z,lazy \
    -Wl,--version-script=src/aa-retry.map -Wl,-soname,libcmure-aa-retry.so -s \
    -o $so src/aa-retry.c -Wl,-T,src/reloc.ld -ldl
exports=$(readelf --dyn-syms -W $so | awk '$7 != "UND" && $5 != "LOCAL" && NR > 3 {print $8}' | sort | tr '\n' ' ')
[ "$exports" = "aap_create_session " ] || { echo "unexpected exports: $exports" >&2; exit 1; }
if readelf --dyn-syms -W $so | grep -q 'UND __aeabi_unwind'; then echo "unwind helpers referenced" >&2; exit 1; fi
if readelf -d $so | grep -qE 'BIND_NOW|FLAGS_1.*NOW'; then echo "BIND_NOW set: build must be lazy" >&2; exit 1; fi
if readelf -d $so | grep NEEDED | grep -vE '\[(libc\.so\.6|libdl\.so\.2)\]'; then echo "unexpected dependency" >&2; exit 1; fi
# see src/reloc.ld
readelf -SW $so | sed 's/^ *\[ *[0-9]*\] *//' | awk '$1 == ".rel.dyn" {a = $3; n = $5} $1 == ".rel.plt" {b = $3} END {print a, n, b}' | {
    read -r a n b
    [ "$a" ] && { [ -z "$n" ] || [ $((0x$a + 0x$n)) -eq $((0x$b)) ]; } || { echo ".rel.plt does not follow .rel.dyn" >&2; exit 1; }
}
echo "built $so (exports: $exports)"
