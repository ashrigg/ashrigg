# `ashrigg tag`: name an image again

`tag` gives an image in the store another name, as `docker tag`. Both
names then point at the same image; nothing is copied. With `--remote`,
it tags an image in a registry instead, without pulling it.

```sh
ashrigg pull -q alpine:3.21
ashrigg tag alpine:3.21 my-alpine:1
ashrigg images my-alpine
```

```text
docker.io/library/alpine:3.21
REPOSITORY   TAG       IMAGE ID       CREATED…   SIZE
my-alpine    1         …
```

`tag` prints nothing, as Docker's. A name without a registry is Docker
Hub's (`docker.io/library/`), and without a tag it is `:latest`, as in
Docker.

## Name an image in the store

```sh
ashrigg tag "$(ashrigg images -q alpine:3.21)" my-alpine:2
```

SOURCE can be a name, an image ID from `ashrigg images -q`, or an OCI
layout directory, such as the `.ashrigg/oci-layout` `ashrigg build`
writes: the layout is copied into the store under TARGET. To push an
image, tag it with the registry's name first:
`ashrigg tag my-alpine:1 ghcr.io/my-org/my-alpine:1`, then
[`ashrigg push`](push.md) it.

| Argument | What it does |
| :--- | :--- |
| `<SOURCE>` | The image: a name or image ID in the store, or an OCI layout directory |
| `<TARGET>` | The new name: NAME[:TAG] |

## Tag an image in its registry

```sh check=registry
ashrigg tag alpine:3.21 ghcr.io/my-org/tag-demo:v1 >/dev/null
ashrigg push -q ghcr.io/my-org/tag-demo:v1 2>/dev/null
ashrigg tag --remote ghcr.io/my-org/tag-demo:v1 ghcr.io/my-org/tag-demo:stable
```

```text
…/my-org/tag-demo:v1
[tag] …/my-org/tag-demo:stable -> sha256:…
```

With `--remote`, only the manifest is sent: the image is not pulled, and
the store is not changed. Both names must be in the same registry; in
another repository there, the blobs are mounted from SOURCE's.

| Option | What it does |
| :--- | :--- |
| `--remote` | In the registry instead: SOURCE and TARGET are references in one registry, and only the manifest is sent (another repository's blobs are mounted from SOURCE's); nothing is pulled |

## Clean up

```sh check=registry
ashrigg rmi my-alpine:1 my-alpine:2 ghcr.io/my-org/tag-demo:v1 alpine:3.21
```

```text
…
```

`rmi` of a name leaves the image while another name points at it.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No such image: nosuch (a name `ashrigg images` lists, or an OCI layout directory; `ashrigg pull nosuch` fetches it from its registry)`` | Pull the image first, or check the name with `ashrigg images`. |
| `Bad Name is not an image name (NAME[:TAG], as Docker's -t)` | Names take lowercase letters, digits and `. _ -`, with `/` between parts and `:TAG` at the end. |
| ``alpine:3.21 and localhost:5000/x:1 are in different registries, and a registry tags only what it holds …`` | `--remote` needs both names in one registry: `ashrigg pull` the image, then `ashrigg push` it to the other. |

Related: [`ashrigg images`](images.md), [`ashrigg push`](push.md),
[`ashrigg rmi`](rmi.md).
