#!/usr/bin/env bash
# Runs shellcheck on every tracked *.sh file of the repo.
# -x follows `source` lines, -P SCRIPTDIR resolves them next to the script.
# No severity filter: info and style findings are included. No env vars.
# Usage: bash .github/scripts/run_shellcheck.sh
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
mapfile -t files < <(git ls-files '*.sh')
echo "shellcheck $(shellcheck --version | sed -n 's/^version: //p'), ${#files[@]} files"
shellcheck -x -P SCRIPTDIR "${files[@]}"
echo "shellcheck passed"
