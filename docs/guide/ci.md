# Build and push in CI

This page builds and pushes an image from a CI job, on GitHub Actions,
GitLab CI and other systems.

A CI job needs no Docker, no Docker-in-Docker service and no privileged
runner. One `ashrigg push IMAGE DIR` builds and pushes the image:

```sh check=project,registry
ashrigg push ghcr.io/my-org/my-app:v1 .
```

It prints what [Push an image to a registry](push.md) shows, ending with the
reference pinned to the pushed digest.

A fresh runner starts with an empty store, Ashrigg's local cache of
images and packages. The shared layer cache and the compile cache in your
registry let it reuse earlier builds' layers instead of downloading them
again. On ephemeral runners, use the registry caches. On persistent agents,
the store (`~/.cache/ashrigg`) can simply stay on disk between builds.

## Build and push with GitHub Actions

The Ashrigg action takes `docker/build-push-action`'s main inputs, so a
workflow usually only changes its `uses:` line, to
`uses: ashrigg/ashrigg@v1`. It runs on Linux runners only.

A complete workflow, `.github/workflows/image.yml`, that builds the
repository's project and pushes it to GHCR:

```yaml
name: image
on: push
permissions:
  contents: read
  packages: write        # push the image and the caches
jobs:
  image:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      # was docker/build-push-action@v6
      - uses: ashrigg/ashrigg@eb4885bbb13ae4b062fdc1bbca6fd9e9ef7d61bb # v1.0.1
        id: image
        with:
          context: .
          # lowercase: registries refuse capitals, and github.repository_owner keeps them
          tags: ghcr.io/your-org/app:${{ github.sha }}
          push: true
      - run: echo "${{ steps.image.outputs.pushed }}"
```

The action logs in to GHCR with the workflow's `GITHUB_TOKEN`, which needs
`packages: write` to push. GHCR needs no login step.

A full commit after the `@` fixes both the action and the Ashrigg release
it runs: the action holds the SHA-256 of that release's binaries, and
refuses a download that differs. Dependabot and Renovate update the commit
and the version in the comment beside it. `@v1` works too and moves to each
new 1.x release by itself, but a tag can be moved, so a commit is the safer
choice.

What one run produces:

- **The image**, pushed under every tag, with the layer cache and the compile
  cache in the same registry. Layers found in the layer cache are mounted
  into the image's repository, never downloaded to the runner.
- **An SBOM and a provenance statement** attached to each pushed image as OCI
  referrers, so the image's digest does not change. GHCR, which has no
  referrers API, gets them under the tag `sha256-<digest>`.
- **An audit** of the image's packages against a downloaded copy of OSV, the
  open vulnerability database. No package name leaves the runner.
- **A job summary** with the digest, pushed tags, image size (layers and
  compressed bytes), build time, build key hit or miss, the `[layers]`,
  `[layer-cache]` and `[compile-cache]` lines of the first build, its phase
  timings, and the audit's findings by level.
- **The step's outputs**:

| Output | What it holds |
|---|---|
| `digest` | the manifest digest (the image index's for several platforms; with the Docker fallback, build-push-action's digest) |
| `pushed` | `repository@digest`, one line per tag (empty without a push) |
| `builder` | `ashrigg`, or `docker` when the fallback built the image |

build-push-action's `imageid` and `metadata` outputs are not set.

### Choose what the action builds

A `context` with `ashrigg.yaml` builds from it. Without one, a Dockerfile
(`file`, default `<context>/Dockerfile`) is translated by `ashrigg init`
first, with `build-args` as `--build-arg` and `target` as `--target`. With
neither, Ashrigg detects the project as `ashrigg build` does.

| Option | What it does | Example |
|---|---|---|
| `context` (or the older `path`) | the project directory, not a Git URL; default `.` | `context: services/api` |
| `file` | the Dockerfile to translate, read only without `ashrigg.yaml`; default `<context>/Dockerfile` | `file: docker/Dockerfile.prod` |
| `tags` | image references, newline- or comma-separated | `tags: ghcr.io/your-org/app:v1` |
| `push` | `true` pushes every tag; default `false` | `push: true` |
| `load` | `true` builds a Docker archive and `docker load`s it, tagged with every tag (one platform only); default `false` | `load: true` |
| `platforms` | `linux/amd64`, `linux/arm64`, or both as one image index; empty means the runner's architecture | `platforms: linux/amd64,linux/arm64` |
| `build-args` | `NAME=VALUE` lines for the Dockerfile's `ARG`s; refused with an `ashrigg.yaml` | `build-args: VERSION=1.2` |
| `target` | the Dockerfile stage `ashrigg init --target` translates (default: the last); refused with an `ashrigg.yaml` | `target: app` |
| `image` | the older single-reference form of `tags` with `push: true` | `image: ghcr.io/your-org/app:v1` |
| `registry`, `username`, `password` | the registry for the caches and the login; default `ghcr.io`, the workflow's actor and `GITHUB_TOKEN`. Logins of earlier steps (`docker/login-action`) are kept, and win for that registry | `registry: docker.io` |
| `layer-cache` | the shared layer cache's repository; default `<registry>/<owner>/<repo>/ashrigg-layers:<tag>`; `none` disables it | `layer-cache: none` |
| `compile-cache` | the Go and Rust compile cache's repository; default `<registry>/<owner>/<repo>/ashrigg-compile:<tag>`; `none` disables it | `compile-cache: none` |
| `push-caches` | `auto`: only `push` events on the default branch write the caches; or `true`, `false` | `push-caches: true` |
| `version` | the Ashrigg release to download (a tag or `latest`), checked against its `SHA256SUMS`; empty (recommended): the release this commit of the action was published with, checked against the SHA-256 in the action | `version: v1.0.0` |
| `ashrigg` | a path to an `ashrigg` binary; overrides `version` | `ashrigg: /usr/local/bin/ashrigg` |
| `fallback` | `true`: the Docker fallback below; `false` fails the step instead | `fallback: false` |
| `sbom` | `true` attaches an SPDX SBOM to each pushed image (`push --sbom`); `false` attaches none | `sbom: false` |
| `provenance` | `true` attaches a build provenance statement (in-toto, SLSA Provenance v1, unsigned) naming this workflow run as the builder; `false` attaches none | `provenance: false` |
| `audit` | `true` audits the image's packages and lists the findings in the job summary; `false` skips it | `audit: false` |
| `audit-fail-on` | fails the step on a finding at this level or above, before anything is pushed; empty only reports | `audit-fail-on: critical` |
| `audit-include-unfixed` | with `audit-fail-on`, also fails on findings without a fixed version | `audit-include-unfixed: true` |

`ashrigg verify` checks an image against its provenance statement.

Several build-push-action inputs are not supported by Ashrigg:
`platforms` other than `linux/amd64` and `linux/arm64`, `labels`, `secrets`
and `outputs`. Each goes to the Docker fallback, or fails the step with
`fallback: false` or without a Dockerfile. `cache-from` and `cache-to` are
ignored with a warning, since the registry caches replace them, and passed
to the fallback.

### Fall back to Docker

If Ashrigg can't build a project and there is a Dockerfile, the action
builds with `docker/setup-buildx-action` and `docker/build-push-action` from
the same inputs instead, with a visible warning. Ashrigg can't build a
project when:

- `ashrigg init` can't translate its Dockerfile, such as one with
  `apt-get`;
- an input asks for something Ashrigg doesn't support;
- the Ashrigg build fails.

The job summary says why, and what would let Ashrigg build it.
`fallback: false` fails the step instead, with the same reasons:

```yaml
      - uses: ashrigg/ashrigg@eb4885bbb13ae4b062fdc1bbca6fd9e9ef7d61bb # v1.0.1
        with:
          tags: ghcr.io/your-org/app:${{ github.sha }}
          push: true
          fallback: false
```

### Fail a build on a critical vulnerability

`audit-fail-on` fails the step on a finding at that level or above (`low`,
`medium`, `high`, `critical` or `malicious`; findings of unknown level count
too), and nothing is pushed. By default, only findings that name a fixed
version fail it; the others are listed in the summary. A failed audit never
goes to the Docker fallback.

```yaml
      - uses: ashrigg/ashrigg@eb4885bbb13ae4b062fdc1bbca6fd9e9ef7d61bb # v1.0.1
        with:
          tags: ghcr.io/your-org/app:${{ github.sha }}
          push: true
          audit-fail-on: critical
```

### Build for two platforms

`platforms` builds `linux/amd64` and `linux/arm64` as one image index, and
`digest` is then the index's. Without it, an `ubuntu-24.04-arm` runner builds
`linux/arm64`; set it for the same image from every runner:

```yaml
      - uses: ashrigg/ashrigg@eb4885bbb13ae4b062fdc1bbca6fd9e9ef7d61bb # v1.0.1
        with:
          tags: ghcr.io/your-org/app:${{ github.sha }}
          push: true
          platforms: linux/amd64,linux/arm64
```

### Keep the caches trustworthy

Every pulled cache entry is verified against its digest. What can't be
verified is that a cache key maps to the right layer, so whoever can write
the cache can change what later builds produce. `push-caches: auto` writes
only from pushes to the default branch; pull requests, including from forks,
read the default branch's caches. Other branches writing their own must opt
in with `push-caches: true`.

### Use a self-hosted runner

On GitHub-hosted runners, the action loads an AppArmor profile that lets
Ashrigg's build containers create user namespaces on Ubuntu 24.04. On
self-hosted runners it changes nothing outside `$RUNNER_TEMP`. If the
restriction is on there, the action warns and Ashrigg's build containers
fail until the runner's administrator installs Ashrigg with its profile,
as root:

```sh skip=self-hosted-runner-setup
install -m 755 ashrigg-linux-x86_64 /usr/local/bin/ashrigg
install -m 644 ashrigg.apparmor /etc/apparmor.d/ashrigg
apparmor_parser -r /etc/apparmor.d/ashrigg
```

Then pass that binary to the action:

```yaml
      - uses: ashrigg/ashrigg@eb4885bbb13ae4b062fdc1bbca6fd9e9ef7d61bb # v1.0.1
        with:
          ashrigg: /usr/local/bin/ashrigg
```

## Build and push with GitLab CI

Ashrigg's GitLab template, `ashrigg.gitlab-ci.yml`, is a hidden job
(`.ashrigg`) to `extends:`. It uses the project's container registry
(`CI_REGISTRY_IMAGE`, `CI_REGISTRY_USER`, `CI_REGISTRY_PASSWORD`) for the
image and both caches. As on GitHub, only the default branch writes the
caches.

1. Copy the template into your project, here as
   `ci/gitlab/ashrigg.gitlab-ci.yml`.
2. Build a job image that contains `ashrigg`, and set
   `ASHRIGG_JOB_IMAGE` to it.
3. Add a job that extends `.ashrigg` in `.gitlab-ci.yml`.

A complete `.gitlab-ci.yml`:

```yaml
include:
  - local: ci/gitlab/ashrigg.gitlab-ci.yml
variables:
  ASHRIGG_JOB_IMAGE: registry.gitlab.com/my-group/ashrigg-job:1
build-image:
  extends: .ashrigg
  variables:
    ASHRIGG_PROJECT: services/api
```

On the default branch, the job prints where its caches are and whether it
writes them:

```text
layer cache: registry.gitlab.com/my-group/my-app/ashrigg-layers:main; compile cache: registry.gitlab.com/my-group/my-app/ashrigg-compile:main; push caches: true
```

Then it runs `ashrigg push` and pushes the image as
`$CI_REGISTRY_IMAGE:$CI_COMMIT_SHORT_SHA`. In a merge request, the caches are
read and not written (`push caches: false`).

The template's variables:

| Option | What it does | Example |
|---|---|---|
| `ASHRIGG_PROJECT` | the project directory; default `.` | `services/api` |
| `ASHRIGG_IMAGE` | the pushed image; default `${CI_REGISTRY_IMAGE}:${CI_COMMIT_SHORT_SHA}`; empty builds without pushing | `""` |
| `ASHRIGG_LAYER_CACHE_REPO` | the layer cache's repository; default `$CI_REGISTRY_IMAGE/ashrigg-layers:<tag>`, where `<tag>` is the default branch (the current branch when the job writes the caches); `none` disables it | `none` |
| `ASHRIGG_COMPILE_CACHE_REPO` | the compile cache's repository; default `$CI_REGISTRY_IMAGE/ashrigg-compile:<tag>`, `<tag>` as for the layer cache; `none` disables it | `none` |
| `ASHRIGG_PUSH_CACHES` | `auto`: only pipelines on the default branch write the caches; or `true`, `false` | `true` |

### Build the job image

The job image must contain `ashrigg`. Python, Node.js and Java projects
need nothing else; Ashrigg fetches the pinned JDK itself. Go, Rust and C
or C++ need their toolchain on `PATH` unless it is locked (go.mod's
`toolchain go1.X.Y`; a `rust-toolchain.toml` that names a release, or the
`rust-toolchain.lock.json` that `ashrigg lock` writes; a `zig:` version),
in which case Ashrigg fetches and verifies it.

A job image as small as this one works:

```dockerfile
FROM ubuntu:24.04
RUN apt-get update -q && apt-get install -y -q --no-install-recommends ca-certificates git && rm -rf /var/lib/apt/lists/*
COPY ashrigg /usr/local/bin/ashrigg
```

Rust also needs a C compiler as its linker unless `zig:` is locked. Without
either, the build fails with cargo's "linker `cc` not found" and a hint
naming both. Add sccache (`COPY sccache /usr/local/bin/sccache`) for Rust's
and C/C++'s compile cache; without it those builds warn and run without one.

## Use another CI system

[Build and push on other CI systems](ci-systems.md) has a complete
configuration for Jenkins, Azure Pipelines, CircleCI, Bitbucket Pipelines
and Buildkite, and says which have been tested. On any of them, the job runs
`ashrigg push IMAGE DIR` as above, logged in through a `config.json` in
`DOCKER_CONFIG` or with `ashrigg login`.

Set the caches with environment variables, as the GitLab template does:

| Variable | What it does |
|---|---|
| `ASHRIGG_LAYER_CACHE` | the shared layer cache's repository, read by every build |
| `ASHRIGG_LAYER_CACHE_PUSH=1` | also write new layers to it; set it only on trusted builds, such as the default branch's |
| `ASHRIGG_COMPILE_CACHE` | the Go and Rust compile cache's repository |
| `ASHRIGG_COMPILE_CACHE_PUSH=1` | also write to the compile cache |
| `ASHRIGG_CACHE` | where the store is (default `~/.cache/ashrigg`), to keep it in the system's own cache between jobs |

Next: [Deploy to Kubernetes](kubernetes.md).
