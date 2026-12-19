# `ashrigg wait`: wait for containers to end

`wait` blocks until each container stops, then prints its exit code, one
a line in the order given, as `docker wait` does. A container that has
already ended answers at once.

```sh
ashrigg run -d --name build alpine:3.21 sh -c 'sleep 2; exit 3'
ashrigg run -d --name test alpine:3.21 true
ashrigg wait build test
```

```text
build
test
3
0
```

`wait` itself exits 0 whatever the codes are: a script reads them from
its output, as `code=$(ashrigg wait build)`.

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | The containers' names or IDs |

`wait` has no options. It returns on the container's next exit: one with
a `--restart` policy may be started again after `wait` returns.

## Clean up

```sh
ashrigg rm build test
```

```text
build
test
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Error response from daemon: No such container: nosuch` | No container has that name or ID; the other names are still waited for. A last line, `Error: 1 of 2 containers failed`, counts them, and the exit status is 1. |

Related: [Run it in the background](../run.md#run-it-in-the-background),
[`ashrigg attach`](attach.md), which shows the output as it waits.
