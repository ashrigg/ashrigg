# Clients that work with the Docker API service

This page lists the Docker API clients checked against the [Docker API service](api-service.md), and how their own test suites fare.

Point a client at the service with `DOCKER_HOST`, as on the [overview](api-service.md#start-the-service-by-hand-and-connect-a-first-client); the tables below say what was checked.

## Check a client you use

Each was checked by hand on Linux, once each (n=1), with Ryuk (Testcontainers' cleanup container) on:

| Client | Version | Checked |
|---|---|---|
| Testcontainers for Java | 2.0.5 | a generic container with HTTP, exec, `copyFileFromContainer`, `withCopyToContainer` and `withCopyFileToContainer` before start, `copyFileToContainer` after it, the PostgreSQL module over JDBC |
| Testcontainers for Python | 4.15.0 | a generic container, exec, Redis |
| Testcontainers for Node.js | 12.2.1 | a generic container with HTTP, exec, stop |
| Testcontainers for Go | 0.45.0 | a generic container with HTTP, exec, the Redis module |
| docker-py | 7.2.0 | ping, version, info; images pull, get, list, tag, remove; `containers.run` in the foreground and detached (ports, labels, environment), list with a label filter, `exec_run` with its exit code, `put_archive` and `get_archive`, logs, pause and unpause, restart, stop, wait, remove; a network with a container found by name; a volume written and read; events with `since` and `until` (a probe, 2026-11-17) |
| Docker Compose | 5.6.1 | `up -d` (`PROJECT_default`, a service found by its name, a published port), `ps`, `logs`, `exec`, `port`, `down`; `build` with `DOCKER_BUILDKIT=0` and `up --abort-on-container-exit --exit-code-from` (Ashrigg's own test suite) |
| VS Code's container extension, through its client library `@microsoft/vscode-container-client` | 1.1.0, with the `docker` CLI 29.9.2 | the commands the extension runs, and its own parsing of their output, strict (42 of 42 on Linux, 2026-11-22; 41 of 41 on Windows through the pipe, with no push, 2026-11-24): version, info, pull, image list and inspect, the event stream, `run -d -P` (the image's exposed port published), container list with a label filter and inspect (ports, entrypoint and command), logs and `--follow`, exec, the file explorer's listing, `stat` and copies out and in, networks and volumes created, inspected and removed, restart, stop, start, remove, tag, push, contexts, the prunes of containers, networks, volumes and images, and its compose commands (`config --services`, `up -d`, logs, restart, stop, start, `down`). The extension's window itself is not checked yet |
| The `docker` CLI | 29.9.2 | `version`, `info`, `pull`, `images`, `tag`, `rmi`, `inspect`, `run`, `ps`, `logs`, `exec`, `start`, `stop`, `wait`, `port`, `cp` (out, and in before and after start), `rm`, `network ls` (Ashrigg's own test suite) |

These were short probes written for the check.

## The projects' own test suites on Linux

Each project's own tests ran unchanged against the service (n=1).

### testcontainers-go 0.45.0

Its root package: 178 pass, 12 fail, 7 skip.

Of the 12 that fail:

- 8 build a Go file with no `go.mod` (`go run file.go` at start).
- One expects `RUN exit 1` to run.
- One builds on an unpinned base from a password-protected local registry.
- One is Docker-in-Docker.
- The twelfth is a race between parallel test processes: `TestReaper_ReuseRunning` (on the shared reaper; it passes alone), or `TestGenericReusableContainerInSubprocess`, where one process lists the reused container by name while another is still creating it, and gets an ID that inspect doesn't find yet (a race in Ashrigg's service).

### testcontainers-python 4.15.0

Its `tests/core`: 486 pass, 35 fail, 1 skip. Of the 35:

- 30 import community modules the core's install leaves out, which isn't Ashrigg.
- One expects `DOCKER_HOST` unset.
- Two connect from the host to a container's bridge address.
- Two build the project's Dockerfile and run `uv run pytest` in the image, which an Ashrigg image can't do (it has no uv). The build stops with init's message, since the Dockerfile names no program.

### testcontainers-node 12.2.1

Its `packages/testcontainers`: 424 pass, 15 fail, 3 skip. Of the 15:

- 14 build fixture Dockerfiles init can't translate (`RUN openssl req`, `npm install` with no lockfile, BuildKit's `RUN --mount`), so the build stops with init's message.
- One sets `--ulimit memlock` to unlimited and reads 8192 in the container.

### testcontainers-java 2.0.5

Its `examples/`: 26 of its 28 tests pass. sftp's 2 fail pulling an image that is gone from Docker Hub.

The Kafka KRaft cluster test fails now and then, against Docker too: a broker's `InitProducerId` meets the controller while its leadership moves ("Unexpected error in InitProducerIdResponse"). Rerun it.

### docker-py 7.2.0

Its `tests/integration`, without the Swarm, service, secret, config, node and plugin files (n=1 each):

244 pass, 20 fail, 7 errors.

The 7 errors need a `docker-credential-*` helper on the test machine's `PATH`. Of the 20 failures:

- 11 build Dockerfiles init can't translate (`RUN` steps, `--target` of an untranslated stage).
- 3 create networks with Swarm's options (`scope`, `attachable`, `ingress`, which need `swarm init`).
- One called what the service didn't serve then (`rename` of a running container, and `distribution`); both are served now.
- Three context tests find a context left by an earlier run.
- The websocket attach test fails in the client itself (`scheme http+docker is invalid`).

## The test suites on Windows

Through the named pipe ([On Windows](api-service-windows-macos.md#use-the-service-on-windows)), on hosted `windows-2025` runners (n=1 each, 2026-11-21 and 22):

| Suite | Result |
|---|---|
| testcontainers-python's `tests/core` | 476 pass, 41 fail (486 and 35 on Linux; the difference is tests that use Windows paths of their own) |
| docker-py's `tests/integration` | 232 pass, 31 fail, 5 errors |
| testcontainers-java's `examples/` | 26 of 28, the same two sftp tests as on Linux |

## The checks on macOS

Through the socket into the VM ([On macOS](api-service-windows-macos.md#use-the-service-on-macos)), on an Apple silicon Mac: the `docker` CLI's `version`, a fixed and a random published port, a bind from `$TMPDIR` read and written, testcontainers-node with Ryuk, the VS Code client's calls, and `devcontainer up` all passed. The projects' own test suites haven't run on a Mac yet.

Next: [what the service serves](api-service-endpoints.md), and [how it differs from Docker](api-service-differences.md).
