# `ashrigg stop`: stop running containers

`stop` sends each container its stop signal, waits for it to end, and
sends SIGKILL once the grace time is over, as `docker stop` does. The
container stays, with its files and log, until `ashrigg rm`; `ashrigg
start` runs it again.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg stop web
ashrigg ps -a --format '{{.Names}}\t{{.Status}}'
```

```text
web
web
web	Exited (143) …
```

`stop` prints each name it stopped. Exit code 143 is 128 + 15: the
process ended on SIGTERM.

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | Container names or IDs |

## Choose the signal and the grace time

```sh
ashrigg start web
ashrigg stop -s INT -t 2 web
```

```text
web
web
```

The signal is, in order: `-s`'s, else the container's
`run --stop-signal`, else the image's `STOPSIGNAL`, else SIGTERM. The
grace is `-t`'s, else the container's `run --stop-timeout`, else 10
seconds. `sleep` ends on SIGINT at once here; a program that ignores
the signal is killed when the grace is over.

| Option | What it does |
| :--- | :--- |
| `-t, --time <TIME>` | Seconds to wait after SIGTERM before SIGKILL, as Docker's (default: the container's `run --stop-timeout`, else 10) [alias: --timeout] |
| `-s, --signal <SIGNAL>` | The signal to stop with, as Docker's `stop -s` (default: the container's `--stop-signal` or the image's STOPSIGNAL, else TERM) |

A container stopped by hand is not started again by its `--restart`
policy (until `start` or `restart`). Stopping one that has already ended
prints `web is not running` and succeeds.

## Clean up

```sh
ashrigg rm web
```

```text
web
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No container web (`ashrigg ps -a` lists them)`` | No container has that name or ID. The other names given are still stopped, and the exit status is 1. |

Related: [Stop a container](../run.md#stop-a-container),
[`ashrigg kill`](kill.md), [`ashrigg restart`](restart.md),
[`ashrigg rm`](rm.md).
