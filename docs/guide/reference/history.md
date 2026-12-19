# `ashrigg history`: the steps that made an image

`history` lists the steps recorded in an image in the store, newest
first, each with the size of the layer it made, as `docker history`.

```sh
ashrigg pull -q alpine:3.21
ashrigg history alpine:3.21
```

```text
docker.io/library/alpine:3.21
IMAGE          CREATED       CREATED BY                                      SIZE      COMMENT
…   CMD ["/bin/sh"]                                 0B        buildkit.dockerfile.v0
<missing>      …   ADD alpine-minirootfs-3.21.… …   …    buildkit.dockerfile.v0
```

The newest step's ID is the image's; the earlier ones show `<missing>`,
as Docker shows them for a pulled image. A step that made no files
(`CMD`, `ENV`) has the size `0B`. CREATED BY is cut at 45 characters.

| Argument | What it does |
| :--- | :--- |
| `<IMAGE>` | The image: a name or ID in the store |

| Option | What it does |
| :--- | :--- |
| `-q, --quiet` | Only the IDs (the newest step's is the image's; `<missing>` for the rest, as Docker's for a pulled image) |
| `--format <FORMAT>` | Go template text instead, as Docker's: `{{.CreatedBy}}`, `table {{.Size}}\t{{.CreatedBy}}`, or `json` |
| `--no-trunc` | Whole IDs and steps, not cut short |
| `-H, --human <HUMAN>` | Sizes and times for people (`-H=false`: bytes and RFC 3339 times) [default: true] [possible values: true, false] |
| `--platform <PLATFORM>` | The host's platform only, as `pull --platform` (the store keeps one) |

## Whole steps, exact sizes

```sh
ashrigg history --no-trunc -H=false --format '{{.Size}} {{.CreatedBy}}' alpine:3.21
```

```text
0 CMD ["/bin/sh"]
… ADD alpine-minirootfs-3.21.… / # buildkit
```

The template's fields are `ID`, `CreatedSince`, `CreatedAt`,
`CreatedBy`, `Size` and `Comment`; `--format json` prints each step as
a JSON line with those keys.

## Clean up

```sh
ashrigg rmi alpine:3.21
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No such image: NAME (`ashrigg images` lists the names)`` | Pull the image first, or use a name `ashrigg images` lists. |
| `--platform linux/arm64: the store keeps the host's platform of an image (linux/amd64) …` | The store has the host's platform only. |

Related: [`ashrigg images`](images.md), [`ashrigg inspect`](inspect.md),
[`ashrigg commit`](commit.md).
