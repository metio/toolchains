#!/usr/bin/env bash
# SPDX-FileCopyrightText: The toolchains Authors
# SPDX-License-Identifier: 0BSD
#
# Checks that every breto lock command in the workflows names --platforms all,
# and that Verify and Release both check the lock file. Without the option
# breto compares only the runner's platform, so an entry that lacks the hash
# of another platform passes the check and is released.
set -euo pipefail
cd "$(dirname "$0")/.."

status=0
for workflow in .github/workflows/*.yml; do
  number=0
  checks=0
  while IFS= read -r line || [ -n "${line}" ]; do
    number=$((number + 1))
    # Comments and step names mention the command without running it.
    [[ "${line}" =~ ^[[:space:]]*(#|(-[[:space:]]+)?name:) ]] && continue
    [[ "${line}" =~ breto[[:space:]]+lock([[:space:]]|$) ]] || continue
    if [[ "${line}" =~ [[:space:]]--check([[:space:]]|$) ]]; then
      checks=$((checks + 1))
    fi
    if ! [[ "${line}" =~ [[:space:]]--platforms[[:space:]]+all([[:space:]]|$) ]]; then
      echo "[ERROR] ${workflow}:${number}: breto lock without --platforms all hashes only the runner's platform" >&2
      status=1
    fi
  done < "${workflow}"
  case "${workflow}" in
    */verify.yml | */release.yml)
      if [ "${checks}" -eq 0 ]; then
        echo "[ERROR] ${workflow}: no breto lock --check found" >&2
        status=1
      fi
      ;;
  esac
done
exit "${status}"
