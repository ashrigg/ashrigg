# `ashrigg cp`: copy files between a container and the host

`cp` copies a file or a directory out of a container or into one, running
or stopped. No daemon or service needs to run.

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
cd "$(mktemp -d)"
ashrigg cp web:/etc/alpine-release .
cat alpine-release
```

```text
web
3.21.…
```

The examples work in a new scratch directory (`mktemp -d`). `run -d`
prints the container's name; `cp` writes `Successfully copied 2.05kB to .`
on stderr (the size of the tar stream it copied), which `-q` leaves out.
Files copied out keep their permission bits, without set-user-ID,
set-group-ID or sticky bits (Docker's `cp` keeps those).

## Copy into a container

```sh
cd "$(mktemp -d)"
echo 'hello' > notes.txt
mkdir conf && echo 'debug=1' > conf/app.ini
ashrigg cp notes.txt web:/tmp/
ashrigg cp conf web:/etc/
ashrigg exec web cat /tmp/notes.txt /etc/conf/app.ini
ashrigg exec web stat -c '%u %n' /tmp/notes.txt
```

```text
hello
debug=1
… /tmp/notes.txt
```

A directory goes into an existing directory under its own name
(`/etc/conf`). Files that go in keep their owners' uid and gid as they
are on the host (the number `stat` prints is the uid of the user who ran
`cp`), as Docker 29's do; with `-a` they are owned by the container's
user (`--user`, or the image's `USER`), where it names one.

Files that come out keep their mode and times, with two differences
from Docker's: set-user-ID and set-group-ID bits are dropped from the
host's copies, and out of a stopped container the files it wrote itself
are dated 1980-01-01 (the image's keep their times; a running
container's keep theirs).

| Argument | What it does |
| :--- | :--- |
| `<SOURCE>` | NAME:PATH, a host path, or `-` |
| `<DESTINATION>` | NAME:PATH, a host path, or `-` |

One side names the container, as `NAME:PATH` (or its ID); copying from one
container to another is refused.

| Option | What it does |
| :--- | :--- |
| `-a, --archive` | Files going in are owned by the container's user (its uid and gid), where it names one |
| `-L, --follow-link` | Follow a link SRC names |
| `-q, --quiet` | No line saying how much was copied. Without `-q` the line goes to standard error even when that is no terminal; Docker's writes it only to a terminal |

## Copy out of a container

```sh
cd "$(mktemp -d)"
ashrigg cp -q web:/etc/conf/. conf
ashrigg cp -q -L web:/etc/os-release .
ls conf
head -n 1 os-release
```

```text
app.ini
NAME="Alpine Linux"
```

`SRC/.` copies a directory's contents rather than the directory itself.
Without `-L`, a symbolic link is copied as the link: `/etc/os-release` is
one on Alpine, so `-L` copies the file it points to.
Two hard links to one file come out as two files; Docker's `cp` keeps
the link.

## Copy as a tar stream

```sh
ashrigg cp web:/etc/hostname - | tar -t
```

```text
hostname
```

`-` as the destination writes a tar archive to stdout; as the source, `cp`
reads one from stdin and unpacks it at the container's path.

```sh
ashrigg rm -f web
```

```text
web
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Error: Could not find the file /nosuch in container web` | No such path in the container: check it with `ashrigg exec web ls`, or `ashrigg diff web` for files the container made. |
| `Error: No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them. |
| `copying between containers is not supported` | Copy out to the host, then into the other container. |

Related: [`ashrigg diff`](diff.md), [`ashrigg run`](../run.md),
[`ashrigg exec`](exec.md).
