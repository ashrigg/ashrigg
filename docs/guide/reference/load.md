# `ashrigg load`: load images from a tar archive

`ashrigg load` reads the images of a `docker save` tar (or an
`ashrigg save` one) into the store, checks every blob against its digest,
and names each image by the tags the tar gives it.

```sh
ashrigg pull alpine:3.21
ashrigg save -o alpine.tar alpine:3.21
ashrigg rmi alpine:3.21
ashrigg load -i alpine.tar
```

```text
[pull] docker.io/library/alpine:3.21 -> sha256:… (…)
[save] docker.io/library/alpine:3.21 -> alpine.tar
Untagged: alpine:3.21
Deleted: sha256:…
Loaded image: alpine:3.21
```

`load` prints each name it recorded as Docker's does (`Loaded image:
NAME`), or `Loaded image ID: sha256:…` for an image the archive gives no
name.
`ashrigg images` lists the image again.

| Option | What it does |
| :--- | :--- |
| `-i, --input <FILE>` | The tar (default: stdin, as Docker's) |
| `-q, --quiet` | As Docker's `load -q`, which hides its progress bars: `load` has none, and prints the loaded names either way |
| `--platform <PLATFORM>` | The host's platform only, as `pull --platform` (the store keeps one) |

It reads both formats `docker save` has written: an OCI layout with
`index.json` (Docker 25 and later, and Ashrigg) and the older one of
`manifest.json` and a tar per layer (also Podman's `docker-archive`). As
`docker load`, it takes the tar plain or compressed with gzip, bzip2 or xz
(`ashrigg load -i alpine.tar.gz`); a zstd one is refused: `zstd -d` it
first.

## A loaded name stands for the registry's

A loaded image's name, `docker.io/library/alpine:3.21` here, now means
that image in this store. `load` warns about it on standard error:

```text
[load] warning: docker.io/library/alpine:3.21 now names the loaded image sha256:…: a build that resolves docker.io/library/alpine:3.21 without a lock (`build -f` of a Dockerfile, a first `lock`) takes this image, not the registry's; a committed lock pins its base by digest
```

When the name named another image before, the warning adds
`in place of sha256:…`. Names under `localhost/` have no warning.

## Load from stdin

```sh
ashrigg load -q < alpine.tar
```

```text
Loaded image: alpine:3.21
```

```sh
ashrigg rmi alpine:3.21
rm alpine.tar
```

```text
Untagged: alpine:3.21
Deleted: sha256:…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `alpine.tar ends inside an entry: the archive was cut short (an interrupted save, copy or download); make it again` | The file is incomplete. Save or copy it again. |
| `stdin has no end-of-archive marker: it was cut short between entries (…); make it again` | The tar on stdin stopped early. Save or copy it again, or give the file with `-i`. |
| `stdin is empty: there is no archive to load` | Nothing came on stdin (or the file given is empty): give the file with `-i`. |
| `Reading notes.txt` … ``not a tar archive: `load` takes `save`'s tar or an OCI layout's, plain or gzip, bzip2 or xz`` | The file is not a tar at all: check the path given to `-i`. |
| ``The archive has neither index.json nor manifest.json: not a `docker save` archive`` | The tar is not an image archive: a root file system's tar is [`ashrigg import`](import.md)'s. |
| `Reading nosuch.tar` … `No such file or directory` | No such file: check the path given to `-i`. |
| `Reading alpine.tar.zst` … `A zstd archive: …` | The tar is compressed with zstd: `zstd -d alpine.tar.zst`, then load the tar. |

Related: [`ashrigg save`](save.md), [`ashrigg import`](import.md),
[`ashrigg pull`](pull.md).
