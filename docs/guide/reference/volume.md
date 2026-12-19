# `ashrigg volume`: data that outlives containers

A named volume is a directory in the store that containers mount with
`run -v NAME:/path`, as Docker's volumes with the `local` driver. Its
files stay when the container is removed.

```sh
ashrigg volume create data
ashrigg run --rm -v data:/data alpine:3.21 sh -c 'echo hello > /data/greeting'
ashrigg run --rm -v data:/data alpine:3.21 cat /data/greeting
```

```text
data
hello
```

The second container reads what the first wrote. `run -v NAME:/path`
also makes the volume when it doesn't exist yet, so `volume create` is
needed only for a label or to make it ahead of time.

## Create a volume

```sh
ashrigg volume create --label env=dev cache
```

```text
cache
```

It prints the volume's name. Without NAME, it makes one with a random
64-character name; `volume prune` treats such volumes as anonymous.
Creating a volume that exists already prints its name and changes nothing.

| Argument | What it does |
| :--- | :--- |
| `[NAME]` | The volume's name: letters, digits, `_`, `.` and `-`, starting with a letter or digit |

| Option | What it does |
| :--- | :--- |
| `-d, --driver <DRIVER>` | Only `local` (Docker's default): a directory in the store |
| `--label <LABEL>` | KEY=VALUE |
| `-o, --opt <OPT>` | The driver's options: refused (the local driver's plain directory only) |

Volumes on a tmpfs, NFS or another device are not supported: `-o` and
another `--driver` are refused. `run --tmpfs` mounts a tmpfs instead.

## List volumes

```sh
ashrigg volume ls
ashrigg volume ls -q -f label=env=dev
```

```text
DRIVER    VOLUME NAME
local     cache
local     data
cache
```

| Option | What it does |
| :--- | :--- |
| `-q, --quiet` | Only the names |
| `-f, --filter <FILTER>` | Docker's filters: name=, label=KEY[=VALUE], dangling=true\|false, driver=local |
| `--format <FORMAT>` | `table TEMPLATE`, `json` or a Go template for each volume |

`dangling=true` lists the volumes no container uses.

## Show a volume's details

```sh
ashrigg volume inspect -f '{{.Name}} {{.Driver}} {{json .Labels}}' cache
```

```text
cache local {"env":"dev"}
```

Without `-f`, it prints Docker's JSON: `Mountpoint` is the volume's
directory on the host, under the store (`volumes/NAME/_data`).

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | The volumes' names |

| Option | What it does |
| :--- | :--- |
| `-f, --format <FORMAT>` | A Go template for each volume |

## Remove volumes

```sh
ashrigg volume rm data cache
```

```text
data
cache
```

`volume rm` prints each volume it removed. The data in it is lost. A
volume a container uses, even a stopped one, is not removed: remove the
container first.

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | The volumes' names |

| Option | What it does |
| :--- | :--- |
| `-f, --force` | No error for a volume that does not exist |

## Remove unused volumes

```sh
ashrigg volume create
ashrigg volume prune -f
```

```text
…
Deleted Volumes:
…
```

`volume prune` removes the anonymous volumes no container uses, and
prints their names. With `-a` it removes every volume no container uses,
named ones too. Without `-f` it doesn't ask: it stops with an error,
since there is no prompt to answer.

| Option | What it does |
| :--- | :--- |
| `-a, --all` | Every volume no container uses, named ones too |
| `--filter <FILTER>` | label=KEY[=VALUE] or label!=… |
| `-f, --force` | Without asking first |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Volume data is in use by container web: remove the container first …` | A container, running or stopped, mounts it: `ashrigg rm -f web`, then remove the volume. |
| `No such volume: nosuch …` | No volume has that name: `ashrigg volume ls` lists them. `volume rm -f` skips it silently. |
| `-o type=tmpfs: volume driver options (a tmpfs, NFS or another device) are not supported by Ashrigg: …` | Volumes are plain directories only: drop `-o`, or use `run --tmpfs` for a tmpfs. |
| `--driver nfs: only the local driver (a directory in the store) is served` | Drop `--driver`, or give `local`. |
| `create bad name: "bad name" includes invalid characters for a local volume name, …` | Use letters, digits, `_`, `.` and `-` only, starting with a letter or digit. |
| `… volume prune asks first; -f (--force) removes without asking` | Add `-f`. |

Related: [`ashrigg run`](../run.md) (`-v`), [Compose](../compose.md),
whose `volumes:` are these, [`rm`](rm.md).
