#!/bin/sh
cd "$(dirname "$0")" || exit 1
fail=0
echo "== leftovers"
if grep -rnE '\bProto(Builder)?\b|/proto/' src --include=*.cr; then fail=1; fi
if grep -rn 'STDERR.puts' src; then fail=1; fi
echo "== non-English text"
if grep -rnE 'á|é|í|ó|ú|ñ|¿|¡' src spec --include=*.cr; then fail=1; fi
echo "== type check"
crystal build spec/api_check.cr -o crwa_check.bin --no-codegen || fail=1
rm -f crwa_check.bin
echo "== specs"
crystal spec spec || fail=1
[ $fail = 0 ] && echo "ALL OK" || echo "PROBLEMS FOUND"
exit $fail
