# `ashrigg commit`: make an image of a container's changes

`commit` saves the files a container wrote as one more layer over its
image, with its configuration, under a new name, as `docker commit`.

```sh
ashrigg run -d --name box alpine:3.21 sleep 300
ashrigg exec box sh -c 'echo hello > /greeting'
ashrigg commit -c 'CMD ["cat", "/greeting"]' box greeter:v1
ashrigg run --rm greeter:v1
```

```text
box
sha256:…
hello
```

`commit` prints the new image's ID. The image runs as any other: here its
command is the `CMD` the `-c` gave it, and `/greeting` is in its files.

The container can be running or stopped. A running one is paused while
its files are read, and goes on afterwards.

As Docker's, the new layer holds no volume's or bind mount's contents:
a database's data in its image's `VOLUME` (postgres's
`/var/lib/postgresql/data`) stays out of the image.

Files `ashrigg cp` put into a created or stopped container are in the
image too, as Docker's, except those copied into a volume or bind mount.
Unlike Docker's, a copied file with two hard links is in the image as
two files, the image has no empty directory for a mount point its
base lacks (a `-v ./data:/data` container's `/data`), and the files the
container wrote are dated 1980-01-01 (the image's keep their times).

A container run from a project directory or an OCI layout
(`ashrigg run -d --name web .`) commits the same way, over the image
`run` built for it.

| Argument | What it does |
| :--- | :--- |
| `<CONTAINER>` | The container: a name or the start of its ID |
| `[REPOSITORY]` | The new image's name, NAME[:TAG] (`:latest` without a tag); else `ashrigg-committed/<container>:latest` |

| Option | What it does |
| :--- | :--- |
| `-a, --author <AUTHOR>` | The image's author |
| `-c, --change <INSTRUCTION>` | A Dockerfile instruction applied to the image's config (CMD, ENTRYPOINT, ENV, EXPOSE, LABEL, ONBUILD, USER, VOLUME, WORKDIR, STOPSIGNAL) |
| `-m, --message <MESSAGE>` | A message recorded with the step |
| `-p, --pause [<PAUSE>]` | Pause a running container while its files are read (`-p=false`: don't) [default: true] [possible values: true, false] |
| `--no-pause` | Don't pause it, as `-p=false` |

## Record who made it and why

```sh
ashrigg commit -a 'Ana <ana@example.com>' -m 'add a greeting' box greeter:v2
ashrigg inspect -f '{{.Author}} / {{.Comment}}' greeter:v2
```

```text
sha256:…
Ana <ana@example.com> / add a greeting
```

`ashrigg history greeter:v2` shows the message in its COMMENT column,
beside the step `ashrigg API service: POST /commit`.

## Commit without a name

```sh
ashrigg commit box
ashrigg images --format '{{.Repository}}:{{.Tag}}' ashrigg-committed/box
```

```text
sha256:…
ashrigg-committed/box:latest
```

Docker leaves such an image unnamed. Ashrigg keeps images by name, so it
names it after the container.

## What the image holds

- Its files: the image's, plus what the container wrote, as one layer.
- Its configuration: the image's, then the container's own (its command,
  environment and so on), then each `-c` instruction in turn.
- A label, `dev.ashrigg.committed`, naming the image the container ran.
  Files a commit added have no verified inputs and no SBOM entries, unlike
  the layers `ashrigg build` makes.

## Clean up

```sh
ashrigg rm -f box
ashrigg rmi greeter:v1 greeter:v2 ashrigg-committed/box
```

```text
box
…
```

`rm -f` stops and removes the container, `rmi` the three images.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `No such container: box` | No container has that name or ID: `ashrigg ps -a` lists them. |
| `RUN is not a Dockerfile instruction --change takes (CMD, ENTRYPOINT, …): RUN echo` | `-c` takes configuration only. To run a command, `ashrigg exec` it in the container, then commit. |
| `Bad:Name is not an image name (NAME[:TAG], as Docker's …): …` | Names are lowercase letters, digits and `.` `_` `-`, with an optional `:TAG`. |

Related: [`ashrigg run`](../run.md), [`exec`](exec.md),
[`images`](images.md), [`history`](history.md), [`push`](push.md) to send
the image to a registry.
