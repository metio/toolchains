#!/usr/bin/env bash
# SPDX-FileCopyrightText: The toolchains Authors
# SPDX-License-Identifier: 0BSD
#
# Checks that graalvm-changed.sh sees every change of the GraalVM pin or its
# hash on each event Verify runs for, sees no change where there is none, and
# fails when it cannot tell. Runs it in a scratch repository.
set -euo pipefail
cd "$(dirname "$0")/.."
detect=$(pwd)/scripts/graalvm-changed.sh

scratch=$(mktemp -d)
trap 'rm -rf "${scratch}"' EXIT
cd "${scratch}"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=check GIT_AUTHOR_EMAIL=check@localhost
export GIT_COMMITTER_NAME=check GIT_COMMITTER_EMAIL=check@localhost
git init -q -b main

# pin VERSION, lock VERSION HASH JQ-HASH: write the two files.
pin() { printf '{:members [;; renovate: depName=graalvm\n           "graalvm-ce-25@%s"]}\n' "$1" > @graalvm.edn; }
lock() { printf '{"graalvm-ce-25@%s" {:sha256 "%s"}\n "jq@1.8.2" {:sha256 "%s"}}\n' "$1" "$2" "$3" > breto.lock; }
commit() { git add -A && git commit -q -m change; }
# start: a new branch off main. merged: main with the branch merged into it,
# as GitHub checks out a pull request or a merge group.
start() { git checkout -q -B change main; }
merged() { git checkout -q -B merged main && git merge -q --no-ff -m merge change; }

status=0
# expect CASE RESULT EVENT [MERGE-GROUP-BASE]: RESULT is true, false or error.
expect() {
  local got
  if got=$(GITHUB_EVENT_NAME=$3 MERGE_GROUP_BASE=${4:-} "${detect}" 2> err); then
    got=${got#changed=}
  else
    got=error
  fi
  rm -f err
  if [ "${got}" != "$2" ]; then
    echo "[ERROR] $1 ($3): expected $2, got ${got}" >&2
    status=1
  fi
}

pin 6.5.1
lock 6.5.1 aaa jjj
commit
git update-ref refs/remotes/origin/main main

expect "main itself" false push
expect "an unknown event" true workflow_dispatch

start
pin 7.0.6
commit
expect "a new pin without a lock entry" true push
lock 7.0.6 bbb jjj
commit
expect "a lock-only commit after the pin" true push
merged
expect "a lock-only commit after the pin" true pull_request
expect "a lock-only commit after the pin" true merge_group "$(git rev-parse main)"
git checkout -q change
lock 7.0.6 bbb kkk
commit
expect "a later commit that leaves the pin alone" true push
expect "a merge group without a base" error merge_group
expect "an unknown base" error merge_group 0123456789012345678901234567890123456789

start
lock 6.5.1 ccc jjj
commit
expect "the same pin with another hash" true push

start
echo '{:members ["jq@1.8.2"]}' > @lint.edn
lock 6.5.1 aaa kkk
commit
expect "another group and its lock entry" false push

start
sed 's/depName=graalvm/depName=other/' @graalvm.edn > new && mv new @graalvm.edn
commit
expect "only the comment in @graalvm.edn" false push

start
git rm -q @graalvm.edn
commit
expect "no group file in HEAD" error push
git update-ref refs/remotes/origin/main HEAD
expect "no group file on both sides" error push

exit "${status}"
