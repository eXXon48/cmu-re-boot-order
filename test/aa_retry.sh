#!/bin/sh
# usage: aa_retry.sh <dir with aa_retry_test, libaap_interface.so and libcmure-aa-retry.so> [runner...]
set -eu
d=$1; shift
run() { env LD_LIBRARY_PATH="$d" LD_PRELOAD="$d/libcmure-aa-retry.so" "$d/aa_retry_test" "$@"; }
[ $# -eq 0 ] || eval "run() { $* \"\$@\"; }"
run 0 262 1 0      # good boot: one call
run 1 262 2 0      # lost request: second attempt works
run 2 262 3 0
run 9 262 3 262    # receiver gone: gives up before the service manager's 30 s limit
run 1 269 2 0      # codes the stock loop handles itself
run 1 257 1 257    # other errors are not retried
