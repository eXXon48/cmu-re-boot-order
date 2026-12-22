#!/bin/sh
# usage: build-btids.sh   (needs cc, readelf and zig 0.14: ZIG=<zig command>, default /opt/zig/zig
#        as in the rvp-build container; CI: ZIG="python3 -m ziglang" from the ziglang wheel)
# Host unit test of the service id rule, then the ARM library for the unit (armel, glibc 2.11.1).
# The library depends on the stock Bluetooth transport (DT_NEEDED libjcibcacomm.so, found
# through the /jci/lib run path), so the device manager finds every transport function through
# it. At build time it links against an empty stand-in with the same name; no stock file is used.
# Only BCA_GetServiceId is exported (version script). -z lazy as for the other shims.
set -eu
ZIG=${ZIG:-/opt/zig/zig}
cd "$(dirname "$0")/.."
mkdir -p build/stub
cc -Wall -Wextra -DBTIDS_TEST -o build/btids_test test/btids_test.c src/btids.c
build/btids_test
echo 'void cmure_stub(void) {}' > build/stub/stub.c
$ZIG cc -target arm-linux-gnueabi.2.11 -mcpu=cortex_a9 -fPIC -shared \
    -Wl,-soname,libjcibcacomm.so -o build/stub/libjcibcacomm.so build/stub/stub.c
$ZIG cc -target arm-linux-gnueabi.2.11 -mcpu=cortex_a9 -O2 -Wall -fPIC -shared \
    -fvisibility=hidden -fno-unwind-tables -fno-asynchronous-unwind-tables -ffunction-sections -Wl,--gc-sections -Wl,-z,lazy \
    -Wl,--version-script=src/btids.map -Wl,-soname,libcmure-btids.so -Wl,-rpath,/jci/lib -s \
    -o build/libcmure-btids.so src/btids.c \
    -Wl,--no-as-needed -Lbuild/stub -ljcibcacomm -ldl
exports=$(readelf --dyn-syms -W build/libcmure-btids.so | awk '$7 != "UND" && $5 != "LOCAL" && NR > 3 {print $8}' | sort | tr '\n' ' ')
[ "$exports" = "BCA_GetServiceId " ] || { echo "unexpected exports: $exports" >&2; exit 1; }
readelf -d build/libcmure-btids.so | grep -q 'NEEDED.*\[libjcibcacomm.so\]' \
    || { echo "libjcibcacomm.so not in DT_NEEDED" >&2; exit 1; }
readelf -d build/libcmure-btids.so | grep -qE '(RPATH|RUNPATH).*\[/jci/lib\]' \
    || { echo "run path /jci/lib missing" >&2; exit 1; }
readelf --dyn-syms -W build/libcmure-btids.so | grep -q "UND __aeabi_unwind" && { echo "unwind helpers referenced: no libgcc_s in the device manager scope" >&2; exit 1; }
! readelf -d build/libcmure-btids.so | grep -qE 'BIND_NOW|FLAGS_1.*NOW' \
    || { echo "BIND_NOW set: build must be lazy" >&2; exit 1; }
echo "built build/libcmure-btids.so (exports: $exports)"
