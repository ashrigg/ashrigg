# `ashrigg rename`: give a container a new name

`rename` changes a container's name, running or stopped; later commands
use the new one. No daemon or service needs to run.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg rename web frontend
ashrigg ps --format '{{.Names}} {{.Status}}'
```

```text
…
web
frontend Up …
```

`run -d` prints the container's name; `rename` prints nothing when it
works. The container keeps running under its new name.

| Argument | What it does |
| :--- | :--- |
| `<CONTAINER>` | The container's name or ID |
| `<NEW_NAME>` | Its new name: letters, digits, `_`, `.` and `-`, starting with a letter or digit |

A running container on a user-defined network is reached there by its new
name from then on, and no longer by the old one.

```sh
ashrigg rm -f frontend
```

```text
frontend
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Conflict. The container name "/api" is already in use by container "…". You have to remove (or rename) that container to be able to reuse that name.` | Another container has that name: choose another, or remove or rename that one first. |
| `Renaming a container with the same name as its current name: web` | The new name is the old one. |
| `Invalid container name "bad name": letters, digits, ...` | Use letters, digits, `_`, `.` and `-`, starting with a letter or digit. |
| `No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them. |

Related: [`ashrigg run`](../run.md) (`--name`), [`ashrigg network`](network.md).
