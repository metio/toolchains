#!/usr/bin/env bash
# SPDX-FileCopyrightText: The toolchains Authors
# SPDX-License-Identifier: 0BSD
#
# Checks that ci-markdown of @lint lints every Markdown file git tracks,
# including paths that markdownlint-cli2 would read as glob syntax: a file
# under a directory with parentheses and a file whose name starts with '#'.
# Each scratch repository tracks one such file with a lint error, so
# ci-markdown has to fail in every one of them.
set -euo pipefail
cd "$(dirname "$0")/.."
toolchains=$(pwd)

scratch=$(mktemp -d)
trap 'rm -rf "${scratch}"' EXIT
printf '{:extra-registries ["%s"]}\n' "${toolchains}" > "${scratch}/config.edn"

status=0
for path in 'app/(group)/README.md' '#notes.md' 'pages/[id]/README.md' 'plain.md'; do
  repo=$(mktemp -d "${scratch}/repo.XXXXXX")
  mkdir -p "${repo}/$(dirname "${path}")"
  printf '#broken heading\n\n\ntrailing spaces  \n' > "${repo}/${path}"
  echo '{:packages ["@lint"]}' > "${repo}/.breto.edn"
  git -C "${repo}" init -q
  git -C "${repo}" add -- "${path}"
  breto allow --config "${scratch}/config.edn" --dir "${repo}" > /dev/null
  if (cd "${repo}" && breto run --config "${scratch}/config.edn" ci-markdown) > "${scratch}/out" 2>&1; then
    cat "${scratch}/out" >&2
    echo "[ERROR] ci-markdown passed a tracked ${path} with lint errors" >&2
    status=1
  fi
done
exit "${status}"
