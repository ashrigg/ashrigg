# `ashrigg start`: start stopped containers

`start` runs a container again that was started with `run -d` (or made
with `create`) and has stopped, with the same command line and its files
as it left them, as `docker start` does. Its log continues. A container
that is running is left as it is.

```sh
ashrigg run -d --name job alpine:3.21 sh -c 'echo ran'
ashrigg wait job
ashrigg start job
ashrigg wait job
ashrigg logs job
```

```text
job
0
job
0
ran
ran
```

`start` prints each name it started; the log holds both runs' output.

A container runs the image it was made from, as Docker's does, not
what its image's name stands for now; a project directory (`run -d .`)
is built again at each start. [`ashrigg restart`](restart.md) says more.

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | Container names or IDs |

## Start a container `create` made

```sh
ashrigg create --name later alpine:3.21 echo hello
ashrigg ps -a --filter name=later --format '{{.Status}}'
ashrigg start -a later
```

```text
later
Created
hello
```

`-a` shows the container's output from this start until it ends, and
exits with its exit code, as `docker start -a` does. It takes one name.

| Option | What it does |
| :--- | :--- |
| `-a, --attach` | Show the container's output from this start until it ends, and exit with its code, as `docker start -a` (one container; Ctrl-C and SIGTERM go to the container, as `attach`'s --sig-proxy) |
| `-i, --interactive` | As -a, as Docker's `start -i` attaches: the container's stdin is not connected (a warning says so) |
| `--detach-keys <KEYS>` | Taken, as `docker start --detach-keys`: Ctrl-C ends the attach |

Unlike Docker's, `start -i` connects no stdin: it warns
`start -i attaches the container's output, not its stdin` and acts as
`-a`. A container that needs input runs with `ashrigg run -it`.

## Clean up

```sh
ashrigg rm job later
```

```text
job
later
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No container job (`ashrigg ps -a` lists them)`` | No container has that name or ID (`--rm` removes one when it ends). The other names given are still started, and the exit status is 1. |
| ``You cannot start and attach multiple containers at once (as Docker's `start -a`): one name`` | `-a` and `-i` take one container. |

Related: [Run it in the background](../run.md#run-it-in-the-background),
[`ashrigg restart`](restart.md), [`ashrigg attach`](attach.md).
