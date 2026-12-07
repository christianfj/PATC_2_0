#!/bin/sh
# Runs the app's own PATC pipeline (PATC/patc.sh) on the two demo sequences with 24 combinations of settings
# (thresholds 30/60/90, balanced algorithm on/off, one or two passes) and compares everything it writes with the results of
# the shipped program (tests/pipeline/expected).
#   usage: pipeline_check.sh [app folder, default /app] [PATC program, default <app>/PATC/NewPATC052115Balanced]
# The one difference between computers is how an unused constant is printed in two columns of file_PATCpatc.dat:
# "1.00000000000000000000E+0000" (x86-64, 80-bit numbers) or "1.0000000000000000E+000" (ARM64, 64-bit numbers). It is
# written in the second form before comparing; every other byte, and every file the app displays, must be identical.
set -u
APP=${1:-/app}; BIN=${2:-$APP/PATC/NewPATC052115Balanced}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d); out=$(mktemp -d)
mkdir -p "$work/PATC"
cp "$APP/PATC/patc.sh" "$work/PATC/"; cp "$BIN" "$work/PATC/NewPATC052115Balanced"; chmod +x "$work/PATC/NewPATC052115Balanced"
cd "$work"
for fa in Demo Demo2; do for thr in 30 60 90; do for bal in B 0; do for typ in 0 1; do
  id="${fa}_t${thr}_b${bal}_ty${typ}"; mkdir -p "PATC/users/$id" "$out/$id"
  cp "$APP/PATC/$fa.fasta" "PATC/users/$id/file.fasta"
  sh PATC/patc.sh "$id" "$thr" "$bal" "$typ" > "$out/$id/stdout.txt" 2> "$out/$id/stderr.txt"; echo "exit $?" >> "$out/$id/stdout.txt"
  for f in tab.file DNA-patc.html Filt-array.fasta file_PATCpatc.dat file_PATCpatc.num file_PATCpatc.out file_PATCpatc.txt; do [ -f "PATC/users/$id/$f" ] && cp "PATC/users/$id/$f" "$out/$id/$f"; done
  [ -f "$out/$id/file_PATCpatc.dat" ] && sed -i 's/1\.00000000000000000000E+0000/1.0000000000000000E+000/g' "$out/$id/file_PATCpatc.dat"
done; done; done; done
# the program prints the name of the temporary folder; it is replaced by a fixed word before comparing
sed -i "s#$work#WORKDIR#g" "$out"/*/stdout.txt
status=0
if diff -r "$here/expected" "$out" > "$out.diff"; then
  echo "OK: all $(ls "$out" | wc -l | tr -d ' ') pipeline cases (Demo and Demo2) give exactly the expected results."
else
  head -30 "$out.diff"; echo "FAILED: the results differ from the shipped program's."; status=1
fi
cd /; rm -rf "$work" "$out" "$out.diff"
exit $status
