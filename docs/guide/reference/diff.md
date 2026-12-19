# `ashrigg diff`: the files a container changed

`diff` lists the files and directories a container added (`A`), changed
(`C`) and deleted (`D`) against its image, running or stopped. No daemon or
service needs to run.

```sh
ashrigg run --name setup alpine:3.21 sh -c 'echo ready > /tmp/note; rm /etc/motd'
ashrigg diff setup
```

```text
…
C /etc
D /etc/motd
C /tmp
A /tmp/note
```

A directory with something added or deleted in it shows as changed (`C`)
itself. The paths are the container's.

| Argument | What it does |
| :--- | :--- |
| `<CONTAINER>` | The container's name or ID |

`diff` reads the container's own writable layer, so it works after the
container has ended, until `ashrigg rm`. To keep the changes as an image,
`ashrigg commit` the container.

```sh
ashrigg rm setup
```

```text
setup
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them; a container run with `--rm` is gone once it ends. |

Related: [`ashrigg cp`](cp.md) to copy a changed file out,
[`ashrigg run`](../run.md).
