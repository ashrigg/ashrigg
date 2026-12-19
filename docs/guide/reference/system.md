# `ashrigg system`: the store's use, pruning, and the Docker API service

`system df` shows how much of the store images, containers and volumes
take, `system prune` removes what nothing uses, and `system service` serves
the Docker Engine API for tools that call it rather than the `docker`
command.

```sh
ashrigg run --name done alpine:3.21 true
ashrigg system df
```

```text
…
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          …
Containers      …
Local Volumes   …
Build Cache     0         0         0B        0B
```

Each row counts one kind of item, how many are in use, their size, and
what removing the unused ones would free.

## Show the store's use

`system df` sums the store as `docker system df` does: images (ACTIVE: used
by a container, running or not), containers (ACTIVE: running; SIZE: the
files they wrote), and volumes (ACTIVE: mounted by a container). Build
Cache is always zero: the layers builds reuse are the images'.

| Option | What it does |
| :--- | :--- |
| `-v, --verbose` | Taken: the per-item tables are `ashrigg images`, `ps -s` and `volume ls` |
| `--format <FORMAT>` | `table TEMPLATE`, `json` or a Go template for each row (Type, TotalCount, Active, Size, Reclaimable) |

```sh
ashrigg system df --format '{{.Type}}: {{.TotalCount}}'
```

```text
Images: …
Containers: …
Local Volumes: …
Build Cache: 0
```

## Remove what nothing uses

```sh
ashrigg system prune -f
```

```text
Deleted Containers:
…

Total reclaimed space: …
```

`system prune` removes stopped containers, networks no container is on,
and dangling images (no tag, no container). It lists each kind it removed
and the space freed. Without `-f` it lists what it will remove and asks
first, as Docker's does; where there is no terminal to ask on (a script, a
CI job), it refuses:

```text
Error: `ashrigg system prune` asks first; -f (--force) removes without asking
```

| Option | What it does |
| :--- | :--- |
| `-a, --all` | Every image no container uses too, not only dangling ones |
| `--volumes` | The anonymous volumes no container uses too |
| `--filter <FILTER>` | label=KEY[=VALUE] or label!=… |
| `-f, --force` | Without asking first |

Named volumes stay, even with `--volumes`: remove one with
`ashrigg volume rm`.

With `-a`, the images no container uses go too, not only the dangling
ones:

```sh
ashrigg system prune -a -f
```

```text
…
Deleted Images:
untagged: alpine:3.21
deleted: sha256:…

Total reclaimed space: …
```

## Serve the Docker API

```sh
ashrigg system service --time 1 &
service=$!
for _ in $(seq 50); do
  curl -sf --unix-socket "$XDG_RUNTIME_DIR/ashrigg/docker.sock" http://localhost/_ping >/dev/null && break
  sleep 0.2
done
curl -s --unix-socket "$XDG_RUNTIME_DIR/ashrigg/docker.sock" http://localhost/_ping; echo
wait "$service"
```

```text
OK
```

The service answers the Docker Engine API on a unix socket, by default
`$XDG_RUNTIME_DIR/ashrigg/docker.sock`, and says so on stderr:

```text
[service] Docker API 1.44 on unix://…/ashrigg/docker.sock (DOCKER_HOST=unix://…/ashrigg/docker.sock)
```

`DOCKER_HOST=unix://…/docker.sock` points the `docker` CLI, docker-py,
Compose and Testcontainers at it. It is off unless you start it, and it
exits once no client has connected for `--time` seconds (5 by default,
0 for never); here it exits a second after the last request, and `wait`
returns once it has, its socket removed. The `ashrigg` commands themselves
need no service.

| Argument | What it does |
| :--- | :--- |
| `[URI]` | Where to listen: unix:///path/to/docker.sock |

| Option | What it does |
| :--- | :--- |
| `-t, --time <TIME>` | Exit after this many seconds with no connection (0: never) [default: 5] |
| `--install` | Write a systemd user socket unit for the default socket and the service it starts on demand, instead of serving (enable it with `systemctl --user enable --now ashrigg.socket`); on macOS, a launchd user agent that does the same (load it with the `launchctl bootstrap` line it prints) |
| `--refuse-privileged` | Refuse privileged containers and execs (`HostConfig.Privileged`, exec's `Privileged`) with a 403, the strict setting; by default they run as on rootless Podman, as Docker allows them |
| `--isolate-default-network` | Keep each container with no `NetworkMode` in a network namespace of its own, the strict setting (Docker's `icc=false` in spirit); by default they share the `bridge` network, each with an address the others reach, as on Docker's default bridge |
| `--allow-devcontainer-features` | Run dev container Features' install scripts for the devcontainer CLI's Features builds, each in a confined container with network (off by default). Their downloads aren't verified: the image is marked unverified in the store, and `push` refuses it without --allow-unverified-features. No other build path takes this |
| `--no-new-privileges` | Give every container and exec no-new-privileges, the strict setting: setuid programs (sudo) gain nothing in them. By default only those whose request asks for it (`SecurityOpt`), as Docker's; a setuid program can then raise a process only to the container's root, your own user outside it |
| `--publish-loopback <PUBLISH_LOOPBACK>` | Publish a container's service that listens on its loopback only (which Docker's port bindings don't reach) on a loopback host address, with a warning; `false`, the strict setting, never publishes it, as Docker's [default: true] [possible values: true, false] |

To have systemd start the service on the first connection instead:

```sh skip=writes and enables systemd user units
ashrigg system service --install
systemctl --user enable --now ashrigg.socket
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
```

The [Docker API service](../api-service.md) pages say more:
[what it serves](../api-service-endpoints.md),
[how it differs from Docker](../api-service-differences.md),
[the stricter settings](../api-service-security.md),
[clients that work with it](../api-service-clients.md),
[building through it](../api-service-build.md), and
[Windows and macOS](../api-service-windows-macos.md).

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `` `ashrigg system prune` asks first; -f (--force) removes without asking `` | There is no terminal to ask on: add `-f`. |
| ``--format takes {{.Field}}, {{json .Field}}, {{index .Field KEY}} and {{range .Field}}…{{end}}, not …`` | Write `system df`'s template with those forms only. |

Related: [`ashrigg info`](info.md), [`ashrigg gc`](gc.md), which trims the
store, [`ashrigg network`](network.md).
