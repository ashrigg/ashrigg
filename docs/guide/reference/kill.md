# `ashrigg kill`: send a signal to running containers

`kill` sends a signal to the first process of each container started
with `run -d`, SIGKILL unless `-s` names another, as `docker kill` does.
There is no grace time: for a clean stop, use `ashrigg stop`.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg kill web
ashrigg wait web
```

```text
web
web
137
```

`kill` prints each name it signalled; `wait` prints the exit code, 137
(128 + 9: SIGKILL).

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | Container names or IDs |

## Send another signal

```sh
ashrigg run -d --name reloader alpine:3.21 sh -c 'trap "echo reloading" HUP; while true; do sleep 1; done'
sleep 1
ashrigg kill -s HUP reloader
sleep 2
ashrigg logs reloader
```

```text
reloader
reloader
reloading
```

A program that handles the signal (here SIGHUP, which many services take
as "reload the configuration") goes on running.

| Option | What it does |
| :--- | :--- |
| `-s, --signal <SIGNAL>` | The signal: a name (KILL, TERM, HUP, with or without SIG) or a number [default: KILL] |

A container killed by hand is not started again by its `--restart`
policy, until `start` or `restart`.

## Clean up

```sh
ashrigg rm -f web reloader
```

```text
web
reloader
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Cannot kill container web: it is not running` | It has ended already; exit status 1, as Docker's. |
| `Invalid signal: FOO (a name such as KILL, TERM or HUP, or a number)` | `-s` takes a signal's name, with or without `SIG`, or its number. |
| ``No container web (`ashrigg ps -a` lists them)`` | No container has that name or ID. The other names given are still signalled, and the exit status is 1. |

Related: [`ashrigg stop`](stop.md), [Restart a container when it
ends](../run.md#restart-a-container-when-it-ends).
