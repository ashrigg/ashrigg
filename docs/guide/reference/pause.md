# `ashrigg pause`: freeze a container's processes

`pause` stops every process in a running container where it is, without
ending them; [`ashrigg unpause`](unpause.md) lets them go on. No daemon or
service needs to run.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg pause web
ashrigg ps --format '{{.Names}} {{.Status}}'
```

```text
…
web
web
web Up (Paused)
```

`run -d` prints the container's name, and so does `pause`. `ps` shows the
container as `Up (Paused)` until it is unpaused. The processes are stopped
with SIGSTOP and resumed with SIGCONT (a rootless container has no cgroup
freezer), so a process that waits for its children's stops can see it.
`ashrigg exec` in a paused container is refused until it is unpaused, as
Docker's.

## Pause several containers

```sh
ashrigg run -d --name worker alpine:3.21 sleep 300
ashrigg unpause web
ashrigg pause web worker
```

```text
worker
web
web
worker
```

Give as many names or IDs as you like. Each is paused in turn and its name
printed; one that fails is named on stderr, the others are still paused,
and the command exits with 1.

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | The containers' names or IDs |

## Stop a paused container

```sh
ashrigg unpause web worker
ashrigg rm -f web worker
```

```text
web
worker
web
worker
```

Unpause a container before you stop it: `ashrigg stop` on a paused
container reaches nobody with its SIGTERM, so after the grace time it kills
the container (exit code 137) rather than letting it end cleanly.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Container … is already paused` | It is paused already: nothing to do, or `ashrigg unpause` it. |
| `Container … is not running` | Only a running container can be paused: `ashrigg start` it first. |
| `No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them. |
| `1 of 2 containers failed` | One of the names failed, with its own message on the line above; the others were paused. |

Each container's error starts with `Error response from daemon:`, as the
`docker` CLI's does, though no daemon runs.

Related: [`ashrigg unpause`](unpause.md), [`ashrigg run`](../run.md).
