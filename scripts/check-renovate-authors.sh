#!/usr/bin/env bash
# SPDX-FileCopyrightText: The toolchains Authors
# SPDX-License-Identifier: 0BSD
#
# Checks that renovate.json5 lists the Lock workflow's commit address in
# gitIgnoredAuthors. Renovate stops rebasing, updating and automerging a
# branch that carries a commit by an author it does not ignore, and the Lock
# workflow commits breto.lock to Renovate's branches.
set -euo pipefail
cd "$(dirname "$0")/.."

workflow=.github/workflows/lock.yml
config=renovate.json5

addresses=$(grep -oE 'git config user\.email "[^"]+"' "${workflow}" | sed -E 's/.*"([^"]+)"$/\1/' || true)
count=$(printf '%s' "${addresses}" | grep -c . || true)
if [ "${count}" -ne 1 ]; then
  echo "[ERROR] ${workflow}: expected one 'git config user.email \"...\"', found ${count}" >&2
  exit 1
fi

# The array closes on a line of its own, so the ] of [bot] does not end it.
ignored=$(awk '
  /^[[:space:]]*"gitIgnoredAuthors":[[:space:]]*\[[[:space:]]*$/ { inside = 1; next }
  inside && /^[[:space:]]*\],?[[:space:]]*$/ { inside = 0; next }
  inside && /^[[:space:]]*\/\// { next }
  inside && match($0, /"[^"]*"/) { print substr($0, RSTART + 1, RLENGTH - 2) }
' "${config}")

if ! printf '%s\n' "${ignored}" | grep -qxF -- "${addresses}"; then
  echo "[ERROR] ${config}: gitIgnoredAuthors does not list ${addresses}, the address ${workflow} commits breto.lock with" >&2
  exit 1
fi
