# Decide when to keep Docker

This page lists what still needs Docker or Podman beside Ashrigg, with an
example of each case and what Ashrigg says when it meets one.

Ashrigg builds, runs and pushes images without Docker. A few things
still need Docker or Podman beside it. Where Ashrigg can tell for
certain, it says so at the first step. For a Meson project, for example:

```text
Error: ./netatalk is a Meson project (meson.build), and Ashrigg does not run Meson's build (`meson setup` and `ninja`): it builds C and C++ through CMake, a Makefile or a sources list. Keep building this image with Docker (see https://ashrigg.com/docs/ashrigg/when-to-keep-docker#build-systems-ashrigg-doesnt-run), or, if the project also builds with CMake or make, build from the directory that has that file
```

## What Ashrigg covers without Docker

Docker's everyday commands are Ashrigg commands, with no daemon and no
service running. Docker's names for them work too (`container rm`,
`image ls`, `system prune`):

```sh
ashrigg ps -a
ashrigg images
ashrigg system df
```

```text
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
…
REPOSITORY   TAG       IMAGE ID   CREATED   SIZE
…
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          …
Containers      …
Local Volumes   …
Build Cache     …
```

| Task | Commands |
| :--- | :--- |
| Run and manage containers | `run`, `create`, `start`, `stop`, `restart`, `kill`, `rm`, `ps`, `logs`, `exec`, `attach`, `wait`, `pause`, `unpause`, `rename`, `update`, `top`, `stats`, `diff`, `port`, `cp`, `events`, `inspect`, `commit` |
| Images | `build`, `pull`, `push`, `images`, `tag`, `rmi`, `history`, `save`, `load`, `import`, `search`, `manifest inspect`, `login`, `logout` |
| Volumes and networks | `volume create`, `ls`, `inspect`, `rm`, `prune`; `network create`, `ls`, `inspect`, `rm`, `prune`, `connect`, `disconnect` |
| Clean up | `container prune`, `image prune`, `volume prune`, `network prune`, `system prune`, and `ashrigg gc` for the store (`builder prune` names it) |
| The host | `info`, `system df`, `system events`, `version`, `context ls` (only `default`) |
| Several services | `compose` ([Run a Compose project](compose.md)) |

`run` takes Docker's flags; [Run an image](run.md#know-how-run-differs-from-docker)
lists where they behave differently. `manifest create` and `push` are
`build --platform` and `push` here.

## Tools that talk to the Docker Engine API

Tools such as Testcontainers call a daemon's socket, not a command. On
Linux, Windows and macOS, `ashrigg system service` answers that API
([The Docker API service](api-service.md)). No `docker` command needs the
service any more: it is for tools that speak the API.

**What runs against it:** Testcontainers in Java, Python, Node.js and Go,
docker-py, `docker compose` v2 and the `docker` CLI, user-defined networks
included (a container may be on several). VS Code's container extension's
commands and their output pass on Linux and Windows, through its own
client library; its window itself hasn't been checked yet.

**What still needs Docker or Podman:**

- Docker-in-Docker.
- BuildKit builds: `docker buildx build`, and `docker build` unless
  `DOCKER_BUILDKIT=0` selects the legacy builder, which goes through
  `init`'s translation.
- So Tilt and Skaffold too, where a Dockerfile does what `init` doesn't
  translate.

**Example:** `docker buildx build` against the service starts buildx's
BuildKit container, and the service refuses it (see
[Build through the API service](api-service-build.md#build-with-the-classic-builder)):

```text
buildx_buildkit_default is buildx's BuildKit container, and Ashrigg's API service serves no BuildKit: build with the classic builder (DOCKER_BUILDKIT=0 docker build, and for docker compose build too), which the service builds as ashrigg init translates the Dockerfile
```

The classic builder goes through instead:

```sh skip=needs the docker CLI and a running API service
DOCKER_BUILDKIT=0 docker build -t my-app:1 .
```

**On Windows**, the service serves Docker's named pipe through WSL 2. It
was checked on hosted runners with compose v2, Ryuk, the four
Testcontainers quick starts, testcontainers-python's and docker-py's own
tests, and testcontainers-java's examples. Some of the tests' failures
there are their own Windows paths ([The Docker API service](api-service.md)).

**On macOS**, the service runs through Ashrigg's VM. On a Mac it has
served `docker version`, published ports, a bind from `$TMPDIR` and
testcontainers-node with Ryuk. Binds from outside your home and the
temporary folders (`/tmp`, `/Volumes`) fail there
([macOS](api-service-windows-macos.md#bind-mounts-and-ports-on-macos)).

## Dev container Features you want on by default

Dev container Features (install scripts a dev container runs when it is
built) run through the service only when you start it with
`--allow-devcontainer-features`. The images they make are marked
unverified: `ashrigg push` and `save` refuse them without
`--allow-unverified-features` ([Dev containers](devcontainers.md)).

If you want Features on by default for any repository you open, or want to
push those images without the flag, keep Docker for dev containers.

**Example:** a `devcontainer.json` with a Feature:

```json
{
  "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
  "features": {
    "ghcr.io/devcontainers/features/node:1": {}
  }
}
```

Without the setting, the build stops:

```text
This build runs dev container Features' install scripts (the devcontainer CLI's Features build), which Ashrigg's API service does only when started with --allow-devcontainer-features: the scripts download what they like, unverified, so the image is marked unverified and `ashrigg push` refuses it without --allow-unverified-features. Start the service with that setting, or remove the Features from devcontainer.json
```

## Windows container images

Windows container images (`windows/amd64`) need Docker on Windows Server,
or Windows with Hyper-V isolation. Ashrigg builds Linux images only, for
amd64 and arm64.

**Example:** asking for a Windows platform:

```sh skip=example of a refused platform
ashrigg build --platform windows/amd64 .
```

```text
Error: --platform takes linux/amd64 or linux/arm64, not "windows/amd64"
```

## Swarm services and stacks

Swarm (Docker's own cluster mode) services and stacks need Docker Engine in
Swarm mode. For a cluster, use Ashrigg's images on Kubernetes
([Kubernetes](kubernetes.md)).

**Example:** a Compose file written for a Swarm stack, with `deploy:` and
an `external` secret:

```yaml
services:
  web:
    image: my-app:1
    deploy:
      replicas: 3
    secrets: [api_key]
secrets:
  api_key:
    external: true
```

`ashrigg compose` refuses the external secret:

```text
Error: In compose.yaml

Caused by:
    secrets api_key is external: it lives in Swarm's or a platform's store, which ashrigg compose doesn't read; give it a file: here
```

With the secret in a file (`file: ./api_key.txt`), it runs one container
without `deploy:`'s settings:

```text
[compose] web: deploy ignored (Swarm's replicas, placement and limits): one container, without limits
[compose] started web
```

## GPUs

GPUs need Docker or Podman with the NVIDIA Container Toolkit.
`ashrigg run --device` passes device nodes through, but not the GPU
driver set-up that `--gpus` does.

**Example:** a machine-learning service that runs with
`docker run --gpus all`:

```sh skip=example of a refused flag
ashrigg run --gpus all my-app:1
```

```text
Error: --gpus: Ashrigg doesn't give containers GPUs yet: run GPU services with Docker or Podman (see https://ashrigg.com/docs/ashrigg/when-to-keep-docker#gpus)
```

Compose's `gpus:` and `deploy.resources.reservations.devices`, and the API
service's `DeviceRequests` (`docker run --gpus` through it), are refused
the same way.

## Buildx bake files and BuildKit-specific builds

Buildx bake files and BuildKit-specific builds (`RUN --mount`, custom
frontends) need BuildKit. Ashrigg builds from lockfiles, and
`ashrigg init` translates the parts of a Dockerfile it can map.

**Example:** a Dockerfile that names a custom frontend, or a project built
with `docker buildx bake`:

```dockerfile
# syntax=docker/dockerfile:1
FROM rust:1.92-slim-bookworm AS build
RUN --mount=type=cache,target=/app/target/ cargo build --locked --release
```

`ashrigg init` lists each line in its ledger as mapped or dropped, with
the reason, and refuses a line it can't map, naming what to write in
`ashrigg.yaml` instead ([Troubleshooting](troubleshooting.md)).

## Languages Ashrigg doesn't build

Ashrigg builds Node.js, Bun, Python, Java, Kotlin, Scala, Go, Rust, C#,
F#, Ruby, PHP, C and C++ projects, and static sites. A project in another
language (Deno, Elixir, Erlang, Gleam, Swift, Dart, Haskell and others)
keeps building with Docker.

**What Ashrigg says:** `build` names the language where it finds the
language's own project file (`deno.json`, `mix.exs`, `rebar.config`,
`gleam.toml`, `Package.swift`, `pubspec.yaml`, `stack.yaml`) and nothing
it builds, and `init` where the Dockerfile's image is that language's
official one:

```text
Error: FROM denoland/deno:2.1.4 (line 1) is Deno's image, and Ashrigg does not build Deno projects: it builds Node.js, Bun, Python, Java, Kotlin, Scala, Go, Rust, C#, F#, Ruby, PHP, C, C++ and static sites. Keep building this image with Docker (see https://ashrigg.com/docs/ashrigg/when-to-keep-docker#languages-ashrigg-doesnt-build)
```

## Build systems Ashrigg doesn't run

Ashrigg builds each language through its own lockfiles and compilers,
not through a project's arbitrary build tool. Where `ashrigg build` or
`init` can tell for certain that a project needs one of these, it says so
at the first step and names this section.

### Meson, SCons and Bazel

**The project:** a `meson.build`, `SConstruct`, `MODULE.bazel` or
`WORKSPACE`, with no `CMakeLists.txt` or Makefile. C and C++ build through
CMake, a Makefile or a `sources:` list.

**What Ashrigg says:** for a Meson project, the message at the top of
this page.

### Kotlin/JS

**The project:** a Kotlin Multiplatform module with a `js()` target and
no `jvm()`, which the Kotlin Gradle plugin builds with webpack.
Multiplatform modules with a `jvm()` target build, also through a
`buildSrc` convention plugin.

**What Ashrigg says:**

```text
Error: web is a Kotlin/JS module (a js() target and no jvm()), which the Kotlin Gradle plugin builds with webpack, and Ashrigg does not build Kotlin/JS: keep building this image with Docker (see https://ashrigg.com/docs/ashrigg/when-to-keep-docker#kotlinjs), or build the module's output with Gradle first, keep it in the project and have the image take it with files:
```

### PHP older than 8.2

**The project:** a PHP 7 app. Ashrigg's PHP images serve the app with
FrankenPHP, which needs 8.2; a PHP 7 app needs PHP-FPM or Apache's
`mod_php`.

**What Ashrigg says**, for `runtime: php:7.4`:

```text
Error: php:7.4 is older than PHP 8.2, and Ashrigg's PHP images serve the app with FrankenPHP, which needs PHP 8.2 or later, so no image it builds can start this app. A PHP 7.4 app needs PHP-FPM or Apache's mod_php, which Ashrigg's PHP images do not run: keep building it with Docker (see https://ashrigg.com/docs/ashrigg/when-to-keep-docker#php-older-than-82), or move it to a pinned PHP (8.5, 8.4, 8.3) and set runtime: to it
```

### A web server's own modules

**The project:** a PHP app that relies on Apache's modules or
`.htaccess` rules, set up with `a2enmod`:

```dockerfile
FROM php:8.4-apache
RUN a2enmod rewrite
```

**What Ashrigg does:** Ashrigg's PHP images serve the app with
FrankenPHP, not Apache. `init` translates the app and leaves Apache's
setup out, with a note:

```text
[init] RUN a2enmod rewrite (line 2) is not carried over: Apache's setup; Ashrigg's PHP image serves with FrankenPHP
```

An app that needs those modules keeps Docker. So does a Dockerfile that
installs and sets up the servers it runs: `init` refuses a `RUN` line it
can't map, and writes nothing.

### Generated programs

**The project:** an OpenTelemetry Collector Builder manifest
(`builder-config.yaml`), from which the `ocb` tool writes a Go module.

**What Ashrigg says:** the build's message ends by naming the one `ocb`
step that writes the Go module:

```text
Error: No project Ashrigg can build in .: … builder-config.yaml is an OpenTelemetry Collector Builder manifest: the collector's Go module is generated by ocb, so there is none here until then. Generate it once with network (`ocb --config builder-config.yaml --skip-compilation`), which writes the module with its go.mod and go.sum into the manifest's dist.output_path, and build that directory: Ashrigg builds a Go module from go.sum
```

After that step, Ashrigg builds that module, though the generated
sources are outside every lock.

### A `setup.py` whose command classes run a build

**The project:** a Python package whose `setup.py` command classes run a
build, such as CMake for a helper program.

**What Ashrigg does:** it never runs `setup.py`, and the build warns
that the helper is not in the image.

Next: [The Docker API service](api-service.md), or [Troubleshooting](troubleshooting.md).
