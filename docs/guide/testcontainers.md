# Run Testcontainers tests without Docker

Testcontainers starts real databases and services for your tests through the Docker API. Ashrigg's [Docker API service](api-service.md) answers that API, so the tests run unchanged on a machine with no Docker installed.

```sh check=background:$XDG_RUNTIME_DIR/ashrigg/docker.sock
ashrigg system service --time 0
```

```sh check=project:testcontainers-python
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
uv run pytest -q
```

```text
.                                                                        [100%]
1 passed in …s
```

The test started a Redis container, wrote and read a key, and Testcontainers removed the container when the test ended.

## What you need

- Ashrigg, [installed](install.md) on Linux. On Windows and macOS the service is reached through WSL 2 or Ashrigg's VM: see [On Windows and macOS](api-service-windows-macos.md).
- Your tests and their Testcontainers library. You don't need the `docker` command or a Docker daemon.

## Start the service

Start it in a terminal of its own, as at the top of this page. `--time 0` keeps it running until you stop it with Ctrl-C; without it, it exits after 5 idle seconds.

To have it start by itself whenever a test connects, install the systemd socket unit once:

```sh skip=changes the user's systemd units
ashrigg system service --install
systemctl --user enable --now ashrigg.socket
```

[Start the service on demand with systemd](api-service.md#start-the-service-on-demand-with-systemd) explains the unit.

## Point the tests at the service

Every Testcontainers library reads `DOCKER_HOST`. Set it in the shell, or in your test runner's environment, before the tests start:

```sh
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
```

| Library | Checked version | What else it needs |
|---|---|---|
| Testcontainers for Python | 4.15.0 | nothing |
| Testcontainers for Java | 2.0.5 | nothing; with the service's `--refuse-privileged`, `ryuk.container.privileged=false` |
| Testcontainers for Node.js | 12.2.1 | nothing |
| Testcontainers for Go | 0.45.0 | nothing |

Ryuk, the container Testcontainers starts to clean up after a test run, works through the service; leave it on.

[Clients that work with the Docker API service](api-service-clients.md) lists what was checked with each library, and how their own test suites fare.

## Write a test

The test at the top of this page is an ordinary Testcontainers test. Nothing in it names Ashrigg:

```sh check=project:testcontainers-python
cat test_cache.py
```

```text
from testcontainers.community.redis import RedisContainer


def test_redis_keeps_a_value():
    with RedisContainer("redis:8.2-alpine") as redis:
        client = redis.get_client()
        client.set("greeting", "hello")
        assert client.get("greeting") == b"hello"
```

Its project locks `pytest` and `testcontainers[redis]` with uv, as a development dependency group.

The first run pulls `redis:8.2-alpine` into Ashrigg's store; later runs start it from there.

## Check that nothing was left behind

When the tests end, Ryuk removes their containers. `ashrigg ps -a` lists the service's containers as well as your own:

```sh
ashrigg ps -a
```

```text
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
```

## What doesn't work

Most tests run as they are. These don't:

- **Images built from a Dockerfile with `RUN` steps `init` can't translate.** Testcontainers' `GenericContainer` built from a Dockerfile goes through `ashrigg init`'s translation, which runs no `RUN` step: it maps the ones it knows (`apt-get install` becomes `packages:`), and the build stops with init's message naming any other. Build the image with Ashrigg beforehand, or use a published image.
- **Connecting from the host to a container's bridge address.** Use the mapped port Testcontainers gives you (`get_exposed_port`, `getMappedPort`), as the libraries' own examples do.
- **Docker-in-Docker** and **Swarm**.
- **Privileged containers**, when the service runs with `--refuse-privileged`. See [Security](api-service-security.md).

## Run them in CI

In a CI job, start the service in the background before the tests and set `DOCKER_HOST` for the test step. [CI](ci.md) shows how to install Ashrigg on each system.

```sh skip=a CI job's steps
ashrigg system service --time 0 &
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
uv run pytest
```
