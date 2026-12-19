# Serve the Docker API without Docker

`ashrigg system service` lets tools that call the Docker Engine API work with no Docker daemon installed.

```sh check=background:$XDG_RUNTIME_DIR/ashrigg/docker.sock
ashrigg system service --time 0
```

```text
[service] Docker API 1.44 on unix://…/ashrigg/docker.sock (DOCKER_HOST=unix://…/ashrigg/docker.sock)
```

## What the service is for

Some tools don't run the `docker` command: they call the Docker Engine API on a socket. Testcontainers, docker-py and the `docker` CLI itself are examples. `ashrigg system service` answers that API on a unix socket of your own, backed by Ashrigg's `run`, `pull`, `exec` and `logs`, so these tools work with no Docker daemon installed.

You don't need the service for the `docker` commands themselves: `ashrigg` has Docker's container, image, volume and network commands (`cp`, `diff`, `stats`, `network` and the rest) with no service running, for its own containers and the service's. The service is for tools that speak the API.

It's off unless you start it. Started by hand, it exits after 5 idle seconds (`--time SECS`, 0 for never). With the systemd socket unit, systemd starts it on the first connection and it exits again when idle, so nothing runs in the background between uses.

Where it listens depends on the system:

| System | What the service serves |
|---|---|
| Linux | A unix socket. |
| Windows | A named pipe whose connections go on into WSL 2. See [On Windows](api-service-windows-macos.md#use-the-service-on-windows). |
| macOS | A unix socket whose connections go on into Ashrigg's VM. See [On macOS](api-service-windows-macos.md#use-the-service-on-macos). |

## Start the service by hand and connect a first client

1. In one terminal, start the service with `ashrigg system service --time 0`, as at the top of this page.
2. It prints the socket and the `DOCKER_HOST` line to use, by default `unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock`.
3. In the shell that runs your tests, point clients at it:

```sh
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
docker version
```

## Start the service on demand with systemd

Systemd's user units can listen on the socket and start the service at the first connection:

```sh skip=changes the user's systemd units
ashrigg system service --install
systemctl --user enable --now ashrigg.socket
```

```text
wrote /home/me/.config/systemd/user/ashrigg.socket
wrote /home/me/.config/systemd/user/ashrigg.service
systemctl --user daemon-reload: done
enable it now and at every login: systemctl --user enable --now ashrigg.socket
then: export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
lingering is on for me: the socket listens from boot
```

Without lingering, the last line says how to turn it on instead:
`to start it at boot without a login: loginctl enable-linger me (usually allowed for your own user; otherwise an administrator's step)`.

`--install` writes `ashrigg.socket` and `ashrigg.service` under `~/.config/systemd/user/`. Set `DOCKER_HOST` as above in your shell's profile.

## Give a container the socket

`ashrigg run --use-api-socket` mounts the service's socket at `/var/run/docker.sock` in the container, as `docker run --use-api-socket` mounts Docker's, so a `docker` CLI or a Testcontainers run inside it reaches the service:

```sh skip=needs a running API service
ashrigg run --use-api-socket docker:cli docker ps
```

The service must serve the default socket (the systemd unit, or `ashrigg system service` in another terminal); without it, `run` says so. Unlike Docker's, no registry credentials are copied into the container.

## Trace the requests a client makes

`ASHRIGG_API_TRACE=1` prints each request and its status. This helps when a client stops at an endpoint that isn't served yet.

```sh skip=starts a service that runs until stopped
ASHRIGG_API_TRACE=1 ashrigg system service --time 0
```

```text
[service] 0.134 HEAD /_ping -> 200 (0 ms)
[service] 0.137 GET /version -> 200 (0 ms)
```

Those two lines are a `docker version`.

Each line also gives the seconds since the service started, when the request arrived, and the milliseconds it took. That way the order of concurrent requests can be read.

## More about the service

| Page | What it covers |
|---|---|
| [On Windows and macOS](api-service-windows-macos.md) | The named pipe into WSL 2 on Windows, the socket into Ashrigg's VM on macOS, bind mounts and published ports there. |
| [Security](api-service-security.md) | Who can use the socket, and the stricter settings. |
| [Testcontainers without Docker](testcontainers.md) | A Testcontainers test run against the service, end to end. |
| [Clients that work](api-service-clients.md) | Testcontainers, docker-py, Docker Compose, VS Code and the `docker` CLI, as checked. |
| [What the service serves](api-service-endpoints.md) | The Docker API requests it answers, and those it doesn't. |
| [Build and commit images](api-service-build.md) | `docker build` and `docker commit` through the service. |
| [How it differs from Docker](api-service-differences.md) | Ports, logs, copies, signals and other behavior that isn't Docker's. |

Next: [check the clients you use](api-service-clients.md), then [secure the socket](api-service-security.md).
