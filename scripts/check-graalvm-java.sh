#!/usr/bin/env bash
# SPDX-FileCopyrightText: The toolchains Authors
# SPDX-License-Identifier: 0BSD
#
# Checks that JAVA_HOME is the package @graalvm pins and brings JDK 25.0.5 or
# later, the first with the TLS group SecP384r1MLKEM1024. A build on another
# java would say nothing about the pin. The argument is the directory of the
# toolchains checkout.
set -euo pipefail

pin=$(sed 's/;.*//' "$1/@graalvm.edn" | grep -oE '"[^"@[:space:]]+@[^"[:space:]]+"' | tr -d '"')
version=$(sed -n 's/^JAVA_VERSION="\(.*\)"$/\1/p' "${JAVA_HOME}/release")
echo "${pin} brings JDK ${version} in ${JAVA_HOME}"

home=$(readlink -f "${JAVA_HOME}/release")
case "${home}" in
  */"${pin%@*}/${pin#*@}"/*) ;;
  *) echo "::error::${home} is not of ${pin}"; exit 1 ;;
esac
printf '%s\n' 25.0.5 "${version}" | sort -V -C ||
  { echo "::error::JDK ${version} is older than 25.0.5"; exit 1; }
