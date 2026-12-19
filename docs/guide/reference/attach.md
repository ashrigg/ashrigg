# `ashrigg attach`: follow a container until it ends

`attach` follows the output of a container started with `run -d` from
now on, and exits with the container's exit code when it ends, as
`docker attach` does. It never connects stdin: `run -d` gives the
container none.

```sh
ashrigg run -d --name job alpine:3.21 sh -c 'sleep 2; echo done; exit 4'
ashrigg attach job || echo "exit code $?"
```

```text
job
done
exit code 4
```

`attach` shows only what the container writes after it attaches; `ashrigg
logs` prints what came before.

| Argument | What it does |
| :--- | :--- |
| `<NAME>` | The container's name or ID |

## Detach, or stop the container, with Ctrl-C

In a terminal, Ctrl-C is passed to the container, as Docker's is: the
container gets SIGINT, and most programs end on it. With
`--sig-proxy=false`, Ctrl-C only detaches and the container runs on:

```sh skip=Ctrl-C needs a terminal
ashrigg run -d --name web alpine:3.21 sh -c 'while true; do date; sleep 1; done'
ashrigg attach --sig-proxy=false web
```

After Ctrl-C, `ashrigg ps` still lists `web`; `ashrigg rm -f web` ends
and removes it.

| Option | What it does |
| :--- | :--- |
| `--sig-proxy <SIG_PROXY>` | Pass SIGINT, SIGTERM, SIGQUIT, SIGUSR1 and SIGUSR2 to the container (`--sig-proxy=false`: Ctrl-C only detaches) [default: true] [possible values: true, false] |
| `--detach-keys <KEYS>` | Taken, as `docker attach --detach-keys`, and not needed: with no stdin, Ctrl-C detaches (with --sig-proxy=false) or ends it |
| `--no-stdin` | Taken, as `docker attach --no-stdin`: attach never connects stdin |

Unlike Docker, there is no detach key sequence (Docker's Ctrl-P Ctrl-Q),
since nothing reads the keyboard. A container that needs input runs in
the foreground with `ashrigg run -it` instead.

## Clean up

```sh
ashrigg rm job
```

```text
job
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``Container job is not running (`ashrigg logs job` shows its output)`` | It has ended: `ashrigg logs job` prints what it wrote, `ashrigg start -a job` runs it again and attaches. |
| ``No container job (`ashrigg ps -a` lists them)`` | No container has that name or ID. |

Related: [`ashrigg logs`](logs.md), [`ashrigg start`](start.md) (`-a`),
[Run it in the background](../run.md#run-it-in-the-background).
