# `ashrigg export`: a container's files as a tar archive

`export` writes a container's file system as a tar archive: its image's
files with the container's changes on top, running or stopped. It is
`docker export`, and no daemon or service needs to run.

```sh
ashrigg run --name setup alpine:3.21 sh -c 'echo ready > /tmp/note'
ashrigg export setup -o setup.tar
tar -tf setup.tar | grep note
```

```text
…
tmp/note
```

Without `-o`, the archive goes to standard output, so it can be piped:

```sh
ashrigg export setup | tar -xO tmp/note
```

```text
ready
```

| Argument or option | What it does |
| :--- | :--- |
| `<CONTAINER>` | The container's name or ID |
| `-o`, `--output FILE` | Write the archive to `FILE` instead of standard output |

As Docker's, the archive holds no volume's or bind mount's contents and
no entry for the root, and its names are relative (`tmp/note`).
Unlike Docker's, the files the container wrote are dated 1980-01-01
(the image's keep their times), and a file with two hard links is in it
twice rather than once and a link.
`ashrigg import` (or `docker import`) makes an image of it again, with no
history and no settings; `ashrigg commit` keeps the container's changes as
an image with its settings instead.

```sh
ashrigg rm setup
rm setup.tar
```

```text
setup
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them; a container run with `--rm` is gone once it ends. |
| `cowardly refusing to save to a terminal. Use the -o flag or redirect` | Standard output is a terminal: write to a file with `-o FILE`, or redirect or pipe it. |

The customer bundle of SBOMs, vulnerabilities and notices is
[`ashrigg bundle`](../sbom-and-audit.md#use-the-paid-commands).

Related: [`ashrigg diff`](diff.md) for the list of changed files,
[`ashrigg cp`](cp.md) to copy one path out, [`ashrigg import`](import.md).
