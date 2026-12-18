#!/usr/bin/env bash
# SPDX-FileCopyrightText: The toolchains Authors
# SPDX-License-Identifier: 0BSD
#
# Checks that every job of the Release workflow runs only on main. breto
# verifies a release against the keyless identity of release.yml on
# refs/heads/main, so a release dispatched on another ref would become the
# latest release and fail verification on every machine.
set -euo pipefail
cd "$(dirname "$0")/.."

workflow=.github/workflows/release.yml
status=0
in_jobs=0
job=""
guarded=0

finish() {
  if [ -n "${job}" ] && [ "${guarded}" -eq 0 ]; then
    echo "[ERROR] ${workflow}: job ${job} has no 'if: github.ref == 'refs/heads/main''" >&2
    status=1
  fi
}

while IFS= read -r line; do
  case "${line}" in
    jobs:*) in_jobs=1; continue ;;
  esac
  [ "${in_jobs}" -eq 1 ] || continue
  if [[ "${line}" =~ ^\ \ ([A-Za-z0-9_-]+):[[:space:]]*$ ]]; then
    finish
    job=${BASH_REMATCH[1]}
    guarded=0
  elif [[ "${line}" =~ ^\ \ \ \ if:\ github\.ref\ ==\ \'refs/heads/main\'[[:space:]]*$ ]]; then
    guarded=1
  fi
done < "${workflow}"
finish

[ -n "${job}" ] || { echo "[ERROR] ${workflow}: no jobs found" >&2; status=1; }
exit "${status}"
