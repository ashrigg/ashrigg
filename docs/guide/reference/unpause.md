# `ashrigg unpause`: let a paused container go on

`unpause` thaws the processes [`ashrigg pause`](pause.md) froze; they carry
on from where they stopped. No daemon or service needs to run.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg pause web
ashrigg unpause web
ashrigg ps --format '{{.Names}} {{.Status}}'
```

```text
…
web
web
web
web Up …
```

`run -d`, `pause` and `unpause` each print the container's name; after
`unpause`, `ps` no longer says `(Paused)`.

## Unpause several containers

```sh
ashrigg run -d --name worker alpine:3.21 sleep 300
ashrigg pause web worker
ashrigg unpause web worker
```

```text
worker
web
worker
web
worker
```

Give as many names or IDs as you like. Each is unpaused in turn and its
name printed; one that fails is named on stderr, the others are still
unpaused, and the command exits with 1:

```sh check=exit:1
ashrigg unpause web 2>&1
```

```text
Error response from daemon: Container … is not paused
Error: 1 of 1 containers failed
```

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | The containers' names or IDs |

```sh
ashrigg rm -f web worker
```

```text
web
worker
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Container … is not paused` | It is running already: nothing to do. |
| `Container … is not running` | It has stopped: `ashrigg start` it. |
| `No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them. |
| `1 of 1 containers failed` | One of the names failed, with its own message on the line above. |

Each container's error starts with `Error response from daemon:`, as the
`docker` CLI's does, though no daemon runs.

Related: [`ashrigg pause`](pause.md), [`ashrigg run`](../run.md).
