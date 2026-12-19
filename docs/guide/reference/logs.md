# `ashrigg logs`: a container's output

`logs` prints what a container started with `run -d` (or a named run in
the foreground) wrote, as `docker logs` does. The log is kept until
`ashrigg rm`, across `stop`, `start` and `restart`.

```sh
ashrigg run -d --name app alpine:3.21 sh -c 'echo one; echo two; echo three'
ashrigg wait app
ashrigg logs app
```

```text
app
0
one
two
three
```

`wait` holds until the container ends and prints its exit code. `logs`
prints the container's stdout to stdout and its stderr to stderr, so
`2>&1` puts both in one stream.

| Argument | What it does |
| :--- | :--- |
| `<NAME>` | The container's name (`run --name`, or as `ps` lists it) or ID |

## Print only part of it

```sh
ashrigg logs -n 1 app
ashrigg logs -t --since 10m app
```

```text
three
…Z one
…Z two
…Z three
```

`-n` keeps the last lines, `--since` and `--until` a stretch of time,
and `-t` starts each line with the time it was written.

| Option | What it does |
| :--- | :--- |
| `-n, --tail <N>` | Only the last N lines (`all`: every line) |
| `--since <TIME>` | Only lines from this time on: a duration back from now (10m, 1h30m), RFC 3339 or Unix seconds |
| `--until <TIME>` | Only lines up to this time (as --since) |
| `-t, --timestamps` | Start each line with the time it came (RFC 3339, nanoseconds) |
| `--details` | As Docker's, which adds the attributes a log driver records (`--log-opt labels=`): none are recorded, so the lines are as without it |

## Follow it as it grows

```sh
ashrigg run -d --name ticker alpine:3.21 sh -c 'for i in 1 2 3; do echo tick $i; sleep 1; done'
ashrigg logs -f ticker
```

```text
ticker
tick 1
tick 2
tick 3
```

`-f` keeps printing new lines and returns when the container ends;
Ctrl-C stops following and leaves the container running.

| Option | What it does |
| :--- | :--- |
| `-f, --follow` | Keep printing new output until the container ends |

A log grows without bound unless the container was started with
`--log-opt max-size=…`; `logs` reads across the files it keeps then
(see [Bound a container's log](../run.md#bound-a-containers-log)).

## Clean up

```sh
ashrigg rm app ticker
```

```text
app
ticker
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No container app (`ashrigg ps -a` lists them)`` | No container has that name or ID; a run in the foreground without `--name` keeps no log. |
| `--tail "abc": a number of lines, or all` | `-n` takes a number or `all`. |
| `"yesterday" is not a time: give a duration back from now (10m, 1h30m), RFC 3339 (2026-11-18T03:00:00Z) or Unix seconds` | `--since` and `--until` take one of those forms. |

Related: [Run it in the background](../run.md#run-it-in-the-background),
[`ashrigg attach`](attach.md), [`ashrigg ps`](ps.md).
