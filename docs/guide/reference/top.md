# `ashrigg top`: a container's processes

`top` lists the processes running in a container, as the host's `ps` sees
them. No daemon or service needs to run.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg top web
```

```text
web
UID                 PID                 PPID                C                   STIME               TTY                 TIME                CMD
…
```

`run -d` prints the container's name. The PIDs are the host's, and the
user is the host user the process runs as: your own, for a container's
root.

## Choose the columns

```sh
ashrigg top web -o pid,comm
```

```text
PID                 COMMAND
…
```

Anything after the container's name goes to `ps` instead of its default
`-ef`, so the columns and their titles are `ps`'s.

| Argument | What it does |
| :--- | :--- |
| `<CONTAINER>` | The container's name or ID |
| `[PS_ARGS]...` | Options for the host's `ps` (default `-ef`) |

```sh
ashrigg rm -f web
```

```text
web
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Container … is not running` | A stopped container has no processes: `ashrigg start` it, or `ashrigg logs` it. |
| `No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them. |
| `ps -o nosuch: error: unknown user-defined format specifier "nosuch"` | `ps` refused the options given: its own message and usage follow. |

Related: [`ashrigg stats`](stats.md), [`ashrigg exec`](../run.md) to run
`ps` inside the container instead.
