# `ashrigg import`: make an image of a root file system's tar

`ashrigg import` turns a tar of a root file system into an image of one
layer, as `docker import` does. The tar may be gzip, bzip2 or xz
compressed, or not.

```sh
curl -fsSLo rootfs.tar.gz "https://dl-cdn.alpinelinux.org/alpine/v3.21/releases/$(uname -m)/alpine-minirootfs-3.21.0-$(uname -m).tar.gz"
ashrigg import -c 'CMD ["/bin/sh"]' -c 'ENV GREETING=hello' -m 'Alpine mini root' rootfs.tar.gz my-alpine:3.21
ashrigg run --rm my-alpine:3.21 sh -c 'cat /etc/alpine-release; echo $GREETING'
```

```text
sha256:…
3.21.0
hello
```

`import` prints the new image's ID, and on standard error the name, the
layer's digest and the number of entries:
`[api] import -> my-alpine:3.21 (sha256:…, 519 entries)`.

An imported image's files come from a tar Ashrigg can't trace to a
package, so they have no verified inputs and no SBOM entries.

| Argument | What it does |
| :--- | :--- |
| `<SOURCE>` | The tar, or `-` for standard input (a URL: download it first) |
| `[REPOSITORY]` | The image's name, NAME[:TAG]; else `ashrigg-imported:` and the start of the layer's digest |

| Option | What it does |
| :--- | :--- |
| `-c, --change <INSTRUCTION>` | A Dockerfile instruction applied to the image's config (CMD, ENTRYPOINT, ENV, EXPOSE, LABEL, USER, VOLUME, WORKDIR, ...) |
| `-m, --message <MESSAGE>` | A message recorded with the step |
| `--platform <PLATFORM>` | The host's platform only, as `pull --platform` (the store keeps one) |

`-c` takes the instructions `docker commit` takes: CMD, ENTRYPOINT, ENV,
EXPOSE, LABEL, ONBUILD, USER, VOLUME, WORKDIR and STOPSIGNAL. Give one
`-c` per instruction.

## See the message

```sh
ashrigg history my-alpine:3.21
```

```text
IMAGE          CREATED…CREATED BY…SIZE      COMMENT
…   ashrigg API service: POST /images/create (im…   3.64MB    Alpine mini root
```

`-m`'s message is the step's comment. The step is the API service's
`docker import` call, which `ashrigg import` runs in-process.

## Import from standard input

```sh
ashrigg import - from-stdin:1 < rootfs.tar.gz
```

```text
sha256:…
```

Without a name, the image is `ashrigg-imported:` and the start of its
layer's digest, such as `ashrigg-imported:5466dff7ca56`; `ashrigg tag`
gives it a better one.

```sh
ashrigg rmi my-alpine:3.21 from-stdin:1
rm rootfs.tar.gz
```

```text
Untagged: my-alpine:3.21
Deleted: sha256:…
Untagged: from-stdin:1
Deleted: sha256:…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``ashrigg import takes a file or - (standard input): download https://example.com/a.tar first; …`` | Unlike `docker import`, a URL is refused: download it (`curl -fLO URL`), then import the file. |
| `The imported archive is not a usable tar: failed to read entire block` | The file is not a tar (or one of the three compressions), or it is cut short. |
| `RUN is not a Dockerfile instruction --change takes (CMD, ENTRYPOINT, ENV, EXPOSE, LABEL, ONBUILD, USER, VOLUME, WORKDIR, STOPSIGNAL): RUN echo hi` | `-c` only changes the config; nothing runs. Run the command in a container and [`ashrigg commit`](commit.md) it instead. |
| ``Bad:Name is not an image name (NAME[:TAG], as Docker's `-t`): …`` | Names are lowercase letters, digits and `.`, `_`, `-`, with an optional `:TAG`. |
| `Cannot read nosuch.tar` | No such file: check the path. |

Related: [`ashrigg load`](load.md), which reads `docker save`'s archives
instead, [`ashrigg commit`](commit.md), [`ashrigg run`](../run.md).
