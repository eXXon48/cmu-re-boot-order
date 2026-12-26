#!/bin/sh
# usage: mkpkg.sh <version> <rvp-pack> <out.rvp>
# needs build/libcmure-btids.so (sh tools/build-btids.sh) and
# build/libcmure-aa-retry.so (sh tools/build-aa-retry.sh)
set -eu
[ $# -eq 3 ] || { echo "usage: $0 <version> <rvp-pack> <out.rvp>" >&2; exit 2; }
ver=$1
case $ver in ''|*[!0-9A-Za-z.+~-]*) echo "bad version: $ver" >&2; exit 2;; esac
case $2 in /*) pack=$2;; *) pack=$PWD/$2;; esac
case $3 in /*) out=$3;; *) out=$PWD/$3;; esac
cd "$(dirname "$0")/.."
sh test/run.sh
[ -f build/libcmure-btids.so ] || { echo "build/libcmure-btids.so missing: run tools/build-btids.sh" >&2; exit 1; }
[ -f build/libcmure-aa-retry.so ] || { echo "build/libcmure-aa-retry.so missing: run tools/build-aa-retry.sh" >&2; exit 1; }
rm -rf build-pkg
cp -r pkg build-pkg
cp build/libcmure-btids.so build/libcmure-aa-retry.so build-pkg/payload/
sed "s/\"version\": \"0.0.0\"/\"version\": \"$ver\"/" pkg/manifest.json > build-pkg/manifest.json
grep -qF "\"version\": \"$ver\"" build-pkg/manifest.json || { echo "version rewrite failed" >&2; exit 1; }
"$pack" build-pkg "$out"
