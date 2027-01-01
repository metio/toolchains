<!--
SPDX-FileCopyrightText: The toolchains Authors
SPDX-License-Identifier: 0BSD
-->

# toolchains

Shared toolchains for [breto](https://github.com/metio/breto): each `@NAME.edn` file is a breto group that pins the versions of the tools one kind of project needs. Renovate keeps the versions current, and every project naming the group follows.

## Usage

Add the published registry to the `:registries` of the breto config:

```clojure
{:registries [{:github "metio/toolchains"}]}
```

breto installs the latest signed release of this repository before the other packages on `breto update` and `breto sync`. In GitHub Actions, the breto action takes the same registry as a line of its `registries` input:

```yaml
- uses: metio/ci/breto@VERSION
  with:
    registries: github:metio/toolchains
```

A clone works too, as a directory under `:registries`, which is how a change to a group is tried before it is released.

The groups name packages that breto defines; a breto release carries those definitions, so no clone of breto is needed. A group member whose definition only a newer breto release has fails as an unknown package until breto is updated; `breto update` keeps it current when `breto` is in `:packages`.

A project then names the group in its `.breto.edn`:

```clojure
{:packages ["@go"]}
```

`breto env`, or the prompt hook in breto's `shell/env-hook.bash`, links the pinned versions into the project's bin directory. After a release brings a new version, `breto update` or `breto sync` installs it and moves every project using the group to it.

| Group | Tools |
| --- | --- |
| `@go` | go, staticcheck, gosec, gofumpt, arch-go, delve, govulncheck, gopls, modernize |
| `@lint` | uv, reuse, yamllint, typos, actionlint, shellcheck, harper-cli, jq, zizmor, node, markdownlint-cli2, renovate |
| `@helm` | helm, helm-schema, helm-unittest |
| `@charts` | chart-testing with the yamale and yamllint it calls and the uv that installs them, helm-docs, kube-score and kubeconform |
| `@babashka` | babashka |
| `@containers` | hadolint, cosign, trivy |
| `@envtest` | envtest, whose `KUBEBUILDER_ASSETS` points controller-runtime's envtest at etcd, kube-apiserver and kubectl |
| `@docs` | go, hugo, htmltest, biome, vale |
| `@jsonnet` | go-jsonnet, jsonnet-bundler |
| `@jdk17` | temurin-17, which sets `JAVA_HOME` |
| `@jdk25` | temurin-25, which sets `JAVA_HOME` |
| `@graalvm` | graalvm-ce-25, GraalVM Community, which sets `JAVA_HOME` and `GRAALVM_HOME`; it has no build for Intel macOS |
| `@maven` | maven, which runs on the java of the project |
| `@postgres` | postgresql-binaries, with initdb, pg_ctl, postgres and psql |
| `@clojure` | the `@babashka` group, clj-kondo, and the command `clojure`, which runs `bb clojure` |
| `@tlaplus` | tla2tools, whose command `tlc` runs the TLC model checker on the java of the project |
| `@rust` | rustup, whose proxies such as `cargo` and `rustc` run the toolchain the project's `rust-toolchain.toml` names, else rustup's default |
| `@terraform` | terraform |
| `@tofu` | opentofu, tflint |
| `@kubernetes` | kubesec |
| `@typst` | typst, typstyle |

## Releases

Every change to a group or to `breto.lock` that reaches `main` is released under a calendar version, once `breto lock . --check --platforms all` passes. A release carries `toolchains-VERSION.tar.gz` with the group files and the lock file, `toolchains_VERSION_SHA256SUMS`, and its cosign bundle `toolchains_VERSION_SHA256SUMS.bundle`, signed keyless by the release workflow.

## Lock file

`breto.lock` records the hash of every version the groups pin: the SHA-256 of the release asset, or for a tool built with `go install`, the module's `h1:` sum from the Go checksum database. breto reads the lock files of all registry directories, and an install of a pinned version whose download does not match its entry fails. A pinned version without an entry installs with a warning, or fails when the breto config sets `:require-locked true`.

CI writes the file, so a Renovate bump needs nothing run locally:

1. Renovate opens a pull request that changes a version in a group.
2. The `Lock` workflow installs the pinned versions, writes `breto.lock` and pushes it to the pull request's branch with a deploy key. A push made with the workflow's own token would start no further workflows, so the checks would never rerun.
3. The `Verify` workflow reruns on that push, which it runs on for `renovate/**` branches as well as `main`, since a deploy-key push may start push workflows only. `breto lock . --check --platforms all` fails while the file lags behind the groups or an entry lacks a platform its package defines, and an existing entry whose upstream asset has changed fails the install instead of being locked anew.
4. Renovate merges once the checks pass, and machines pick the change up with their next pull and `breto sync`.

A group changed by hand is locked with `breto lock . --platforms all`, since a lock file written for one platform fails the check.

Renovate keeps maintaining and automerging the branch after the Lock push because `renovate.json5` lists the address of the Lock commit in `gitIgnoredAuthors`; `scripts/check-renovate-authors.sh`, run by `Verify`, fails when the two disagree.

A new GraalVM reaches every project using `@graalvm` with the next release, so `Verify` first builds with it. When the version in `@graalvm` or its hash in `breto.lock` differs from `main`, it builds the native binaries of [tik](https://github.com/metio/tik) and [kajero](https://github.com/metio/kajero) from their `main` branches and runs their smoke tests, on Linux for x86_64 and aarch64. macOS and the other projects are not covered. A failure, also one that `main` of tik or kajero brings along, holds the GraalVM update. Renovate keeps that update apart from those of the other tools, so they go on.

The deploy key has write access to this repository, and its private key is in the secret `LOCK_DEPLOY_KEY`. The `deploy-key` module of metio/infrastructure creates both. The workflow only runs for branches named `renovate/*` in this repository, and on manual dispatch, which locks the branch it runs on; a dispatch on `main` creates the first lock file.

## Lint

`@lint` holds the checks most repositories run in CI. reuse and yamllint come from PyPI, so breto installs them with uv, which the group pins as well. markdownlint-cli2 and renovate come from npm, so breto installs them with the group's node, which also runs them. Their lock entries pin every dependency by hash together with the cut-off time of the resolution. The hash of an npm entry leaves out the deprecation messages the registry adds to a resolution, which needs breto 2026.12.24234638 or newer: an older breto refuses a fresh install of an entry whose resolution holds such a message.

The group also defines the commands that run these checks the way CI runs them. In a project naming `@lint`, `breto run ci-lint` runs `ci-typos`, `ci-yaml`, `ci-actionlint`, `ci-zizmor`, `ci-markdown` and `ci-renovate`, and each of those, `ci-reuse` and `ci-harper` also runs alone, with arguments passed on. The Baseline workflow of metio/ci checks REUSE compliance and scans every push and pull request for secrets with betterleaks, so `ci-lint` leaves REUSE to it and the group carries no secret scan. `ci-harper` runs on its own, since the Baseline workflow of metio/ci lints every repository's prose with the same rules through its harper action. `ci-zizmor` runs [zizmor](https://docs.zizmor.sh) over the repository. zizmor audits workflows, composite actions and Dependabot files for security problems such as template injection, credentials persisted in checkouts and unpinned actions. It fails on any finding of low severity or above. Informational findings, such as an expression of a trusted value in a `run:` block, are left out. zizmor reads `GH_TOKEN` for the audits that query GitHub, such as a tag that moved away from a pinned commit, and skips them without a token; `breto run ci-zizmor --format github` annotates the findings in a workflow run. A finding the code needs is suppressed on its line with `# zizmor: ignore[AUDIT]` and the reason. `ci-markdown` lints the Markdown git tracks, so ignored directories such as `node_modules` stay out of it. `ci-harper` lints the Markdown git tracks under `docs` and `kb`, or the whole tree when neither exists, and skips files `.gitattributes` marks `linguist-generated`. Spell checking and title case are off, and so are the rules that mostly misfire on code spans, list items and tool names: SentenceCapitalization, SplitWords, OrthographicConsistency, ExpandConfiguration, CompoundNouns, MassNouns and Everyone. `HARPER_IGNORE` adds further rules to skip, and each finding prints with its path, line, and column. The rules match the harper action of metio/ci, so a change to one goes to the other. The `Verify` workflow runs `ci-lint` and `ci-harper` on this repository through its own `.breto.edn`, which names `@lint`.

## Helm

helm-unittest is a helm plugin and links no command. In a project using `@helm`, `breto env` sets `HELM_PLUGINS` to a directory holding the project's plugins, where `helm unittest` finds it. Outside a project, helm does not see the plugin.

## Java

A project names one of `@jdk17`, `@jdk25` and `@graalvm`, since breto refuses two packages that set `JAVA_HOME` to different values. `@maven` and the `tlc` command of `@tlaplus` run on whichever of them the project names.

`@graalvm` provides GraalVM Community from the line that gets a new feature release about every month. A version names the feature release and the JDK update: 6.5.1 is GraalVM 25.6 on JDK 25.0.5.1. The JDK is 25.0.5 or later, which has the hybrid TLS group SecP384r1MLKEM1024.

## Go

The `go` command finds its GOROOT by resolving the symlink breto links it through, so neither GOROOT nor GOPATH needs setting. `go` downloads a newer toolchain on its own when a `go.mod` asks for one, unless `GOTOOLCHAIN=local` is set. With `GOTOOLCHAIN=local`, the pinned version is the one that runs, and a `go.mod` that needs a newer one fails until the group moves. govulncheck, gopls and modernize are built by the group's own `go` with `GOTOOLCHAIN=local` and `CGO_ENABLED=0`, so they need no C compiler. `@docs` pins the same `go` as `@go`, because breto builds `hugo` from its Go module with it. A project naming both groups gets the `go` of the group it names first, so the two pin the same version. That build is the standard edition of Hugo, without the LibSass of the extended edition.

## Adding a tool

Every member carries the comment Renovate reads, directly above it:

```clojure
;; renovate: datasource=github-releases depName=mvdan/gofumpt extractVersion=^v(?<version>.+)$
"gofumpt@0.12.0"
```

`datasource` and `depName` name where Renovate looks for releases, `extractVersion` turns a tag into the version breto expects, and `versioning` is available for versions that are not semantic. A member needs a breto definition of the same name. Tools that breto builds with `go install`, such as govulncheck, use `datasource=go` with the module path as `depName`; the Go proxy lists versions with a leading `v`, which `extractVersion` removes. `@graalvm` uses `versioning=loose`, since its versions can have four parts, such as 5.5.0.3, and the semantic versionings ignore the fourth. `scripts/check-groups.sh` checks that every member carries the comment and that the table above names it, and the `Verify` workflow runs it.

## License

[0BSD](LICENSES/0BSD.txt).
