# `ashrigg stats`: containers' CPU, memory and I/O

`stats` shows how much CPU, memory, network and block I/O each running
container uses, and how many processes it has. No daemon or service needs
to run.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg stats --no-stream
```

```text
…
web
CONTAINER ID   NAME      CPU %     MEM USAGE / LIMIT…PIDS
…   web       …
```

Each row comes from two readings a second apart. Without `--no-stream`,
`stats` prints a new table every second until Ctrl-C, and, given no
names, takes in containers that start meanwhile.

The memory limit shown is the container's own (`run --memory`), or the
host's memory where it has none, as Docker's.

## Choose containers and columns

```sh
ashrigg stats --no-stream --format 'table {{.Name}}\t{{.PIDs}}' web
```

```text
NAME      PIDS
web       …
```

| Argument | What it does |
| :--- | :--- |
| `[NAMES]...` | The containers' names or IDs (default: every running one) |

| Option | What it does |
| :--- | :--- |
| `-a, --all` | Every container, ended ones too (at zero) |
| `--no-stream` | One table, then exit |
| `--no-trunc` | Whole IDs |
| `--format <FORMAT>` | Go template text instead, as Docker's: `table {{.Name}}\t{{.CPUPerc}}`, or `json` |

The fields are Docker's: `.ID`, `.Container`, `.Name`, `.CPUPerc`,
`.MemUsage`, `.MemPerc`, `.NetIO`, `.BlockIO` and `.PIDs`. `--format json`
prints each row as one line of JSON with those keys.

`.PIDs` counts the container's own processes, as Docker's does: the small
init that is PID 1 in every Ashrigg container is left out (`sleep 300`
shows 1).

```sh
ashrigg rm -f web
```

```text
web
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No container nosuch (`ashrigg ps -a` lists them)`` | No container has that name or ID. |

A named container that has ended shows zeros rather than an error.

Related: [`ashrigg top`](top.md), [`ashrigg update`](update.md) to change
a container's limits, [`ashrigg run`](../run.md#limit-memory-and-cpu).
