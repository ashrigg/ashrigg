# `ashrigg ps`: list containers

`ps` lists the containers started with `run -d` (and runs in the
foreground given a `--name`), as `docker ps` does. Without `-a` it lists
only those that run.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg run --name job alpine:3.21 sh -c 'exit 3' || true
ashrigg ps
```

```text
web
CONTAINER ID   IMAGE …NAMES
…   alpine:3.21   "sleep 300"   … ago   Up …web
```

`run -d` prints the container's name. `job` ended at once with exit code
3, so `ps` leaves it out. The columns are Docker's; `PORTS` shows what
`-p` published.

## List ended containers too

```sh
ashrigg ps -a --format '{{.Names}}\t{{.Status}}'
```

```text
job	Exited (3) …
web	Up …
```

`STATUS` is `Up …` (with `(healthy)`, `(unhealthy)` or
`(health: starting)` when the container has a health check), `Exited (N)
… ago`, `Created` for a container `create` made and nobody started, or
`Starting`. Rows are newest first, as Docker's.

| Option | What it does |
| :--- | :--- |
| `-a, --all` | Also those that have ended |
| `-n, --last <N>` | Only the N last created, ended ones too, as Docker's `ps -n` |
| `-l, --latest` | Only the last created, ended or not, as Docker's `ps -l` |

## Pick containers with filters

```sh
ashrigg ps --filter exited=3 -q
```

```text
…
```

It prints `job`'s 12-digit ID: `-q` gives only IDs, which every container
command takes as it takes names. `--filter status=…` or `exited=…` looks
at ended containers without `-a`.

| Option | What it does |
| :--- | :--- |
| `-f, --filter <KEY=VALUE>` | KEY=VALUE, as Docker's: id, name, label, status, ancestor, exited, health, before, since, expose, publish, volume, network (repeat it: one of a key's values, every key) |
| `-q, --quiet` | Only the container IDs, one a line (as `docker ps -q`), which every container command takes, as it takes names |

`id` takes the start of an ID, `name` part of a name, `label` `KEY` or
`KEY=VALUE` (the container's `run -l`), `status` Docker's states
(`running`, `exited`, `created`), `exited` an exit code, `health`
`healthy`, `unhealthy`, `starting` or `none`, and `ancestor` the image's
name as the `IMAGE` column shows it.

## Choose the columns

```sh
ashrigg ps --format 'table {{.Names}}\t{{.Image}}\t{{.Command}}' --no-trunc
```

```text
NAMES     IMAGE         COMMAND
web       alpine:3.21   "sleep 300"
```

| Option | What it does |
| :--- | :--- |
| `--format <FORMAT>` | Go template text instead, as Docker's: `table {{.Names}}\t{{.Status}}`, `{{.ID}} {{.Ports}}`, or `json` |
| `--no-trunc` | Whole IDs and commands, not cut short |
| `-s, --size` | A SIZE column, as Docker's `ps -s`: the files each container wrote, and with its image's (`virtual`) |

The fields are Docker's: `.ID`, `.Names`, `.Image`, `.Command`,
`.CreatedAt`, `.RunningFor`, `.Status`, `.State`, `.Ports`, `.Labels`,
`.Size`. `--format json` prints one JSON object a line with all of them.
A field that doesn't exist prints `<no value>`.

## Clean up

```sh
ashrigg rm -f web job
```

```text
web
job
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `--filter bogus: Ashrigg's ps filters by id, name, label, status, ancestor, exited, health, before, since, expose, publish, volume and network` | The filter key is not one of those: Docker's `is-task` (Swarm's) is not taken. |
| A container you started is missing | It has ended: `ps -a` lists it too. A run in the foreground without `--name` leaves no container behind. |

Related: [Run it in the background](../run.md#run-it-in-the-background),
[`ashrigg logs`](logs.md), [`ashrigg rm`](rm.md).
