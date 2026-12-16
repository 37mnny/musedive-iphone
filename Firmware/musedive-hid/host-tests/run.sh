#!/usr/bin/env bash
# Builds and runs the host tests of the pure modules in components/advp_core with the Mac's or Linux's cc.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
core="$here/../components/advp_core"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

cc_flags=(-std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -fno-sanitize-recover=all -I"$core/include")

for test in enroll status; do
    cc "${cc_flags[@]}" -o "$out/test_$test" "$here/test_$test.c" "$core/advp_$test.c"
    "$out/test_$test"
done
