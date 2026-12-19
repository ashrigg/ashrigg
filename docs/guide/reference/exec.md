# `ashrigg exec`: run a command in a running container

`exec` runs a command beside the service of a container started with
`run -d`, as `docker exec` does: in the container's namespaces and
confinement, as its user, in its working directory and with its
environment, unless the options say otherwise.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg exec web cat /etc/os-release
```

```text
web
NAME="Alpine Linux"
ID=alpine
…
```

`exec` exits with the command's exit code; a command that isn't in the
container's `$PATH` exits with 127.

| Argument | What it does |
| :--- | :--- |
| `<NAME>` | The container's name or ID |
| `<COMMAND>...` | The command and its arguments |

## Set the user, directory and environment

```sh
printf 'MODE=test\n' > "$GUIDE_TMP/app.env"
ashrigg exec -u 1000:1000 -w /tmp -e GREETING=hello --env-file "$GUIDE_TMP/app.env" web sh -c 'id; pwd; echo $GREETING $MODE'
```

```text
uid=1000 gid=1000 groups=1000
/tmp
hello test
```

| Option | What it does |
| :--- | :--- |
| `-e, --env <NAME=VALUE>` | Set a variable (NAME=VALUE, or NAME for this shell's value). A NAME this shell doesn't set leaves the container's value; Docker's exec gets it empty |
| `--env-file <FILE>` | Read variables from FILE (repeatable), as `run --env-file` and `docker exec --env-file`; -e wins over it |
| `-u, --user <USER[:GROUP]>` | Run as this user (name or UID, with an optional :group) |
| `-w, --workdir <DIR>` | Run in this directory inside the container |
| `--privileged` | Every capability, in the container's own user namespace (never the host's), as `docker exec --privileged` under rootless Docker |

## Give it input, or a shell

```sh
echo 'from stdin' | ashrigg exec -i web cat
```

```text
from stdin
```

`-i` passes this shell's stdin to the command. In a terminal, `-it` gives
the command the terminal too, for an interactive shell:

```sh skip=needs a terminal
ashrigg exec -it web sh
```

Without a terminal, `-t` warns
`-t, but this is not a terminal: the command runs without one` and runs
the command anyway. Docker refuses piped input with `-it` instead
("cannot attach stdin to a TTY-enabled container because stdin is not a
terminal").

| Option | What it does |
| :--- | :--- |
| `-i, --interactive` | Keep stdin open (the command gets this terminal's input) |
| `-t, --tty` | Give the command this terminal |
| `--detach-keys <KEYS>` | Taken, as `docker exec --detach-keys`, and not needed: an exec never detaches on a key sequence (every key reaches the command; `exec -d` starts it detached) |

## Start a command in the background

```sh
ashrigg exec -d web sh -c 'echo written > /tmp/note'
sleep 1
ashrigg exec web cat /tmp/note
```

```text
written
```

`-d` returns as soon as the command starts and prints nothing; its
output is dropped.

| Option | What it does |
| :--- | :--- |
| `-d, --detach` | Start the command and return, as `docker exec -d` (no input, its output dropped) |

## Clean up

```sh
ashrigg rm -f web
```

```text
web
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``Container web is not running (`ashrigg ps -a` lists it)`` | `exec` needs a running container: `ashrigg start web` starts it again. |
| ``No container web (`ashrigg ps -a` lists them)`` | No container has that name or ID. |
| `executable file "bash" not found in the container's $PATH` | The image has no such program (Alpine and BusyBox images have `sh`, not `bash`); exit code 127. |

Related: [Run it in the background](../run.md#run-it-in-the-background),
[`ashrigg run`](run.md) (`-it` for a container of its own).
