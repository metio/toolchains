#!/usr/bin/env bash
# SPDX-FileCopyrightText: The toolchains Authors
# SPDX-License-Identifier: 0BSD
#
# Checks that every group member carries the Renovate comment directly above
# it, that the README's table row of each group names every member, and that
# the README's ci-lint sentence names every command ci-lint depends on.
set -euo pipefail
cd "$(dirname "$0")/.."

status=0
fail() { echo "[ERROR] $*" >&2; status=1; }

for file in @*.edn; do
  group=${file%.edn}
  row=$(grep -F "| \`${group}\` |" README.md || true)
  [ -n "${row}" ] || fail "README.md has no table row for ${group}"
  previous=""
  while IFS= read -r line; do
    for member in $(printf '%s\n' "${line}" | grep -oE '"@?[A-Za-z0-9._+-]+(@[A-Za-z0-9._+-]+)?"' | tr -d '"'); do
      case "${member}" in
        @*) name=${member} ;;
        *@*)
          name=${member%@*}
          printf '%s\n' "${previous}" | grep -qE '^[[:space:]]*(\{:members \[)?;; renovate: datasource=[^ ]+ depName=[^ ]+' ||
            fail "${file}: ${member} has no ';; renovate:' comment directly above it"
          ;;
        *) continue ;;
      esac
      printf '%s\n' "${row}" | grep -qE "(^|[^A-Za-z0-9_.-])${name}([^A-Za-z0-9_.-]|$)" ||
        fail "README.md: the row of ${group} does not name ${name}"
    done
    previous=${line}
  done < "${file}"
done

sentence=$(grep -F 'breto run ci-lint` runs' README.md || true)
depends=$(grep -oE '"ci-lint" \{:depends \[[^]]*\]' @lint.edn | grep -oE '"ci-[a-z]+"' | tr -d '"' | grep -vx ci-lint)
for command in ${depends}; do
  printf '%s\n' "${sentence}" | grep -qF "\`${command}\`" ||
    fail "README.md: the ci-lint sentence does not name ${command}"
done

exit "${status}"
