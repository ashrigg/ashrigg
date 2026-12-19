# `ashrigg images`: list the images in the store

`images` lists every name in the store: the images `pull`, `tag`,
`build -t`, `load`, `import` and `commit` named, as `docker images`.

```sh
ashrigg pull -q alpine:3.21
ashrigg pull -q busybox:1.37
ashrigg images
```

```text
docker.io/library/alpine:3.21
docker.io/library/busybox:1.37
REPOSITORY   TAG       IMAGE ID       CREATED…   SIZE
alpine       3.21      …
busybox      1.37      …
```

IMAGE ID is the start of the image's config digest, which `rmi`, `tag`,
`run`, `save` and `inspect` take in place of a name. SIZE is the size
of its compressed layers, as a registry holds them; Docker shows the
unpacked size, which is larger. Docker Hub's names are shown short
(`alpine`, not `docker.io/library/alpine`).

An image `ashrigg build` made (also through the API service's `docker
build`) shows CREATED `N/A`, and `{{.CreatedAt}}` prints `N/A`: its
config records no build time, so building the same project again gives
the same image ID. Docker's records the time of the build.

| Argument | What it does |
| :--- | :--- |
| `[REPOSITORY]` | Only this repository's (NAME or NAME:TAG) |

| Option | What it does |
| :--- | :--- |
| `-q, --quiet` | Only the image IDs (short, as `docker images -q`), which `rmi`, `tag`, `run`, `save` and `inspect` take |
| `--format <FORMAT>` | Go template text instead, as Docker's: `{{.Repository}}:{{.Tag}}`, `table {{.ID}}\t{{.Size}}`, or `json` |
| `--no-trunc` | Whole image IDs (`sha256:` and 64 digits), not cut short |
| `-a, --all` | Every image, as Docker's `images -a`: the store keeps no intermediate images, so it lists the same ones (scripts pass it) |
| `-f, --filter <KEY=VALUE>` | Only those matching KEY=VALUE, as Docker's: `reference=NAME` (or a pattern, `app*`), `label=KEY[=VALUE]`, `dangling=true` (none: the store names every image it keeps), `before=IMAGE` and `since=IMAGE` (created before or after it); repeatable |
| `--digests` | A DIGEST column: each image's manifest digest, as Docker's |

## One repository's images

```sh
ashrigg images alpine
```

```text
REPOSITORY   TAG       IMAGE ID       CREATED…   SIZE
alpine       3.21      …
```

## Names only, for a script

```sh
ashrigg images --format '{{.Repository}}:{{.Tag}}'
```

```text
alpine:3.21
busybox:1.37
```

The template's fields are `Repository`, `Tag`, `ID`, `Digest`,
`CreatedSince`, `CreatedAt` and `Size`; `--format json` prints each image
as a JSON line with those keys.

## Filter

```sh
ashrigg images -f 'reference=busy*'
```

```text
REPOSITORY   TAG       IMAGE ID       CREATED…   SIZE
busybox      1.37      …
```

`-f` can be given several times. `dangling=true` lists nothing: an image
leaves the store with its last name, so none is left without one. An
image pulled by digest (`alpine@sha256:…`) shows the tag `<none>`.

## Clean up

```sh
ashrigg rmi alpine:3.21 busybox:1.37
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `--filter bogus: not supported (reference, label, dangling, before and since are)` | Use one of those five keys. |

An empty list (only the header) means the store has no such image:
`ashrigg pull` fetches one. Each store lists its own images:
`ASHRIGG_CACHE` chooses the store.

Related: [`ashrigg pull`](pull.md), [`ashrigg rmi`](rmi.md),
[`ashrigg tag`](tag.md), [`ashrigg history`](history.md).
