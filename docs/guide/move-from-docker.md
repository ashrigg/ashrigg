# Move a Docker project to Ashrigg

This page takes a project that has a `Dockerfile` and a `compose.yaml` (an
app with PostgreSQL and Redis) from Docker to Ashrigg, step by step: the
build, the local stack, the registry, CI and the tools that call Docker's
socket.

```sh skip=needs the reader's project
ashrigg doctor
ashrigg init
ashrigg lock
ashrigg compose up -d
ashrigg push ghcr.io/my-org/my-app:v1 .
```

Each step has a section below, and links to the page that covers it in
full. The examples use a small Python app with a Dockerfile; the steps are
the same for every language Ashrigg builds.

## Check the host

```sh
ashrigg doctor
```

```text
ashrigg … on linux/…, kernel …
ok      runtime          … (crun version …)
ok      user namespaces  unprivileged user namespaces allowed
ok      subordinate IDs  … UIDs from …, … GIDs from …, newuidmap/newgidmap present
ok      slirp4netns      …
ok      snapshots        CRIU … (…)
ok      store            …: … GiB free
…
ok      licence          none (every free command works without one)
```

`doctor` checks what `run` and `compose` need on this machine: the OCI
runtime, user namespaces, subordinate IDs, slirp4netns, the store's free
space. Each line reads `ok`, `note` or `MISSING`, and it exits 1 when
something is missing. It changes nothing.

`build` and `push` need none of these. [`ashrigg doctor`](reference/doctor.md)
says how to fix each line, and [Install](install.md) what each system needs.

## Translate the Dockerfile

```sh check=project:dockerfile-app
ashrigg init            # or: ashrigg init -f docker/Dockerfile.prod --target app
```

```text
…
[init] what the image …
…
[init] wrote …ashrigg.yaml
```

Ashrigg doesn't run a Dockerfile's `RUN` lines: it builds the image from
the project's lockfiles. `init` reads the Dockerfile once and writes
`ashrigg.yaml`, the file every build reads from then on. For a multi-stage
Dockerfile, `--target` names the stage that is the image (default: the
last), and `--build-arg` gives its `ARG`s.

Read its report before you commit the file:

| Part of the report | What it says |
| :--- | :--- |
| Notes | what each line it used became: the language's version from `FROM`, the start command from `CMD`, the port from `EXPOSE`, `ENV` |
| `the Dockerfile's other lines:` | every other line, with what became of it: `pip install` and `npm ci` lines are dropped, since the build installs what the lockfile pins |
| `what the image will differ in from the Dockerfile's` | the start command, `USER`, a directory's owner, a `VOLUME`, the port, the language's version, each with the `ashrigg.yaml` key that keeps the Dockerfile's, or a note that no key does |

`apt-get install` and `apk add` lines become `packages:`, which
`ashrigg lock` locks next. A compiler a Python, Node.js or Ruby image
installs for its native packages (`build-essential`, `gcc`) is left out:
Ashrigg's build has its own. A step `init` can't translate is refused, and
the message names the line and what to write instead. Some projects still
need Docker to build ([below](#keep-docker-for-what-needs-it)).

Commit `ashrigg.yaml` beside the lockfiles (and `apko.yaml`, which `init`
writes for Alpine's `apk` lines):

```sh skip=changes the reader's repository
git add ashrigg.yaml
git commit -m "Build the image with Ashrigg"
```

`init` never overwrites an `ashrigg.yaml`. [Build an existing
project](first-build.md) covers what it maps, and [Configure a build with
ashrigg.yaml](configuration.md) every key.

## Lock the dependencies

```sh check=project:dockerfile-app
ashrigg lock
```

```text
[lock] uv pip compile requirements.txt --generate-hashes --quiet -o requirements.txt --python-version 3.12 (writes requirements.txt)
[lock] with uv …: the project doesn't pin it, so another version may write different bytes for the same resolution; required-version in uv.toml or pyproject.toml's [tool.uv] pins it
[lock] wrote requirements.txt
```

The build reads only locked, hashed dependencies. `ashrigg lock` writes or
refreshes the lockfile with the ecosystem's own tool (uv, npm, pnpm,
Poetry, Maven, Gradle, go, cargo, dotnet, Bundler), and locks the system
packages `init` wrote as `packages:`. A project whose lock is already
complete needs no `lock`; run it again when the dependencies change.

Commit what it writes. Two machines with the same lock build the same
image, byte for byte. [Write a lockfile](first-build.md#write-a-lockfile)
says what `lock` does where a tool isn't installed.

## Build and run it locally

```sh check=project:dockerfile-app
ashrigg build
```

```text
…
[build] Python image sha256:… -> … in …ms (no pip, no interpreter, no container execution)
```

`build` writes the image to `.ashrigg/oci-layout` in the current
directory; `-t my-app:dev` also names it in the store, as `docker build -t`
does. Then run it:

```sh check=project:dockerfile-app,service
ashrigg run -p 8080:8080 .
```

`run .` builds the project first, and starts it with no daemon.
Two things differ from `docker run`:

| Option | Ashrigg | Docker |
| :--- | :--- | :--- |
| `-p 8080:8080` | publishes on `127.0.0.1:8080` | publishes on every interface |
| `-p 8080` | host port 8080 | a random host port (`-p 0:8080` here) |

For every interface, name it: `-p 0.0.0.0:8080:8080`. In the background,
as `docker run -d`:

```sh check=project:dockerfile-app
ashrigg run -d --name my-app -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f my-app
```

```text
my-app
Hello from Ashrigg (Python)
my-app
```

[Run an image](run.md) covers volumes, health checks, limits and running
as a systemd service.

## Run the whole stack with Compose

```sh check=project:compose-app
ashrigg compose up -d
ashrigg compose ps
ashrigg compose down
```

```text
…
[compose] started web
…
[compose] running in the background (PID …); `ashrigg compose logs -f` follows the output, `ashrigg compose down` stops it
…
```

`ashrigg compose` reads the same file as `docker compose`
(`compose.yaml`, `compose.yml`, `docker-compose.yaml` or
`docker-compose.yml`), with its `.env`, and starts each service with
`ashrigg run`. Services reach each other by name, as on Docker's project
network. A typical file needs no change:

```yaml
services:
  web:
    build: .
    ports: ["8080:8080"]
    environment:
      DATABASE_URL: postgres://app:${DB_PASSWORD:-secret}@db:5432/app
      REDIS_URL: redis://cache:6379
    depends_on:
      db:
        condition: service_healthy
      cache:
        condition: service_started
  db:
    image: postgres:16
    environment:
      POSTGRES_USER: app
      POSTGRES_PASSWORD: ${DB_PASSWORD:-secret}
    healthcheck:
      test: ["CMD", "pg_isready", "-U", "app", "-h", "127.0.0.1"]
      interval: 2s
      start_period: 30s
    volumes:
      - data:/var/lib/postgresql/data
  cache:
    image: redis:7
volumes:
  data:
```

What happens to each part:

| In `compose.yaml` | What `ashrigg compose` does |
| :--- | :--- |
| `build:` | builds the context as an Ashrigg project, from its `ashrigg.yaml` and lockfiles; with no `ashrigg.yaml`, it translates the context's Dockerfile as `init` would, in memory, at each `up` |
| `image:` | pulls it as `ashrigg run` does; `postgres:16` is Docker Hub's |
| `ports:` | published on `127.0.0.1` unless the entry names an address |
| named volumes | volumes of the store, named `<project>_<key>` as Docker Compose names them; they outlive `down`, and `down -v` removes them |
| `depends_on` | starts the services in order, waiting for `service_healthy` and `service_completed_successfully` |
| keys it doesn't act on | ignored with a `note:` (`container_name`, `networks` but for an `ipam` subnet, `ipv4_address` and `internal`, `deploy`); a few are refused by name |

`ashrigg compose config` prints each service as the `ashrigg run` line it
becomes, with those notes, without starting anything: run it first to see
how your file is read. `ashrigg compose lock` writes each built service's
lock.

Your PostgreSQL data stays in Docker's volume: dump it with `pg_dump`
there and restore it into the new one if you need it. [Run a Compose
project](compose.md) covers every key.

## Log in and push

```sh check=project,registry
echo "$GITHUB_TOKEN" | ashrigg login ghcr.io -u my-user --password-stdin
ashrigg push ghcr.io/my-org/my-app:v1 .
```

```text
credentials for … stored in …/config.json (base64, not encrypted; a credential helper keeps them encrypted: `credsStore` in that file)
Login Succeeded
…
[push] tagged …/my-org/my-app:v1
…
…/my-org/my-app@sha256:…
```

A machine already logged in with `docker login` needs no `ashrigg login`:
`push` reads Docker's `config.json` and its credential helpers, and
Podman's `auth.json`. `login` writes the same file, so `docker` reads it
too.

`push REF .` builds the project and pushes it in one step, sending only the
layers the registry lacks, and ends with the reference pinned to the
pushed digest. `push REF` alone pushes an image `build -t` named, as
`docker push` does. [Push an image to a registry](push.md) covers
platforms, SBOMs and mirrors.

## Switch CI

On GitHub Actions, replace `docker/build-push-action` with Ashrigg's
action. It takes the same main inputs, so the `uses:` line is usually the
only change:

```yaml
      # was docker/build-push-action@v6
      - uses: ashrigg/ashrigg@eb4885bbb13ae4b062fdc1bbca6fd9e9ef7d61bb # v1.0.1
        with:
          context: .
          tags: ghcr.io/your-org/app:${{ github.sha }}
          push: true
```

The job needs no Docker, no Docker-in-Docker service and no privileged
runner. The steps `docker/setup-buildx-action` and, for GHCR,
`docker/login-action` can go. Without an `ashrigg.yaml`, the action
translates the Dockerfile with `init` first, and falls back to Docker's
build when Ashrigg can't build the project.

On GitLab CI, include Ashrigg's template and extend its job:

```yaml
include:
  - local: ci/gitlab/ashrigg.gitlab-ci.yml
variables:
  ASHRIGG_JOB_IMAGE: registry.gitlab.com/my-group/ashrigg-job:1
build-image:
  extends: .ashrigg
```

On any other system, the job runs `ashrigg push IMAGE DIR`. [Build and
push in CI](ci.md) covers the action's inputs, the GitLab template, the
registry caches that keep fresh runners fast, and the job image.

## Keep tools that call Docker's socket working

```sh skip=changes the user's systemd units
ashrigg system service --install
systemctl --user enable --now ashrigg.socket
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
```

Testcontainers, docker-py, VS Code's Dev Containers and the `docker`
command itself call the Docker Engine API on a socket rather than run a
command. `ashrigg system service` answers that API on a socket of your
own, so these tools work with no Docker daemon installed. With the
systemd socket unit, it starts on the first connection and exits when
idle. Set `DOCKER_HOST` in your shell's profile.

You don't need the service for Ashrigg's own commands. [Serve the Docker
API without Docker](api-service.md) covers starting it by hand, Windows
and macOS, and [Clients that work](api-service-clients.md) which tools
are checked.

## Keep Docker for what needs it

A few things still need Docker or Podman beside Ashrigg. Where Ashrigg can
tell, it says so at the first step:

- Docker-in-Docker, and BuildKit-specific builds (`docker buildx build`,
  bake files);
- build systems Ashrigg doesn't run, such as Meson, SCons and Bazel;
- Swarm services and stacks, GPUs and Windows container images.

[Decide when to keep Docker](when-to-keep-docker.md) lists each case with
its example and what Ashrigg says. [Docker commands in
Ashrigg](from-docker.md) gives the Ashrigg command for each Docker
command.

Next: [Fix a problem](troubleshooting.md), or [Deploy to
Kubernetes](kubernetes.md).
