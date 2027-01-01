#!/usr/bin/env bash
# SPDX-FileCopyrightText: The toolchains Authors
# SPDX-License-Identifier: 0BSD
#
# Prints changed=true when HEAD pins another GraalVM in @graalvm than the base
# of the change does, or another hash of it in breto.lock, else changed=false.
# Exits 1 when it cannot read either side: two unreadable sides would compare
# as equal. Runs in the repository of the current directory and reads the
# event from GITHUB_EVENT_NAME, and for a merge group its base from
# MERGE_GROUP_BASE.
set -euo pipefail

# state REF: the members of @graalvm at REF and the lock entry of each.
state() {
  local group lock members member
  group=$(git show "$1:@graalvm.edn") || return 1
  lock=$(git show "$1:breto.lock") || return 1
  members=$(printf '%s\n' "${group}" | sed 's/;.*//' | grep -oE '"[^"@[:space:]]+@[^"[:space:]]+"') || return 1
  printf '%s\n' "${members}"
  while IFS= read -r member; do
    printf '%s\n' "${lock}" | grep -F -- "${member} {" || echo "${member} is not locked"
  done <<< "${members}"
}

case "${GITHUB_EVENT_NAME}" in
  # The checkout is the merge of the pull request into its base.
  pull_request) base=$(git rev-parse --verify --quiet 'HEAD^1') ;;
  # The previous push is no base: the Lock workflow pushes a commit that
  # changes only breto.lock, after the one that changed the pin.
  push) base=$(git merge-base origin/main HEAD) ;;
  merge_group) base=${MERGE_GROUP_BASE:?} ;;
  *) echo "changed=true"; exit 0 ;;
esac

before=$(state "${base}") || { echo "[ERROR] cannot read @graalvm at ${base}" >&2; exit 1; }
after=$(state HEAD) || { echo "[ERROR] cannot read @graalvm at HEAD" >&2; exit 1; }
if [ "${before}" = "${after}" ]; then echo "changed=false"; else echo "changed=true"; fi
