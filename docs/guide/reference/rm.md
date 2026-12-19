# `ashrigg rm`: remove containers

`rm` removes containers started with `run -d` (or a named run, or
`create`) that have ended, with their log and the files they wrote, as
`docker rm` does. A running one needs `-f`.

```sh
ashrigg run -d --name job alpine:3.21 true
ashrigg wait job
ashrigg rm job
```

```text
job
0
job
```

`rm` prints each name it removed. `run --rm` removes a container by
itself when it ends.

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | Container names or IDs |

## Remove a running container

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg rm -f web
```

```text
web
web
```

`-f` kills the container at once (SIGKILL, no grace) and removes it.

| Option | What it does |
| :--- | :--- |
| `-f, --force` | Stop a running one first, as `docker rm -f` |

## Remove its anonymous volumes too

```sh
ashrigg run -d --name db -v /data alpine:3.21 true
ashrigg wait db
ashrigg rm -v db
```

```text
db
0
db
```

`-v /data` gave the container an anonymous volume; without `rm -v` it
would stay (`ashrigg volume ls` lists it). Named volumes (`-v NAME:/path`)
always stay.

| Option | What it does |
| :--- | :--- |
| `-v, --volumes` | Also remove the anonymous volumes it used (`run -v /path`), as `docker rm -v`; named volumes stay |
| `-l, --link` | Docker's link removal: refused (a container's `--link`s go with it) |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``Container web is running; `ashrigg stop web` first, or `rm -f` `` | Stop it first, or remove it with `-f`. |
| ``No container web (`ashrigg ps -a` lists them)`` | No container has that name or ID. The other names given are still removed, and the exit status is 1, with `-f` too (Docker's `rm -f` exits 0 for a name that is gone). |
| `rm --link removes a legacy link from Docker's default bridge; …` | A container's `--link`s belong to it and go with `ashrigg rm`; on a user network, `ashrigg network disconnect` takes one off. |

Related: [Keep data in a volume](../run.md#keep-data-in-a-volume),
[Run it in the background](../run.md#run-it-in-the-background),
[`ashrigg stop`](stop.md).
