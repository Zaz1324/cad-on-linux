#!/usr/bin/env bash
# Print the speed test as an AutoCAD script (.scr): it runs with "acad.exe /b file.scr" or the SCRIPT
# command without loading a LISP file, so AutoCAD's SECURELOAD protection stays on.
sed -e 's/^ *;;.*//' -e '/^[[:space:]]*$/d' "$(dirname "$(readlink -f "$0")")/autocad-bench.lsp" | sed '/Type CADBENCH/d'
echo CADBENCH
