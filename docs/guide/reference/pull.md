# `ashrigg pull`: fetch an image into the store

`pull` downloads an image from its registry and names it in the store,
without running it. `ashrigg images` lists it, and it stays until
`ashrigg rmi` removes it. `run` pulls on its own when it needs to; `pull`
is for fetching ahead of time.

```sh
ashrigg pull -q alpine:3.21
```

```text
docker.io/library/alpine:3.21
```

With `-q` it prints only the image's whole name. Without it, it prints
the name, the digest and where the store keeps the image:

## Pull an image

```sh
ashrigg pull busybox:1.37
ashrigg images
```

```text
[pull] docker.io/library/busybox:1.37 -> sha256:… (…)
REPOSITORY   TAG       IMAGE ID       CREATED…   SIZE
alpine       3.21      …
busybox      1.37      …
```

A pull that runs longer than a minute prints a line now and then while
it goes (not with `-q`):

```text
[progress] pulling node:22-bookworm: still running, 1 min
```

A name without a registry is Docker Hub's (`alpine` is
`docker.io/library/alpine`), and without a tag it is `:latest`, as in
Docker. `NAME@sha256:DIGEST` pulls one exact image; `images` lists it
with the tag `<none>`.

| Argument | What it does |
| :--- | :--- |
| `<REFERENCE>` | The image: NAME[:TAG] or NAME@DIGEST (Docker Hub's defaults apply) |

| Option | What it does |
| :--- | :--- |
| `-a, --all-tags` | Every tag of the repository NAME (without a tag), as `docker pull -a` |
| `-q, --quiet` | Print only the image's name, as `docker pull -q` |
| `--platform <PLATFORM>` | linux/amd64 or linux/arm64: the store keeps the host's platform, so another one is refused, with the reason |

The store keeps one platform of each image, the host's. Unlike Docker,
`--platform` with another platform is refused rather than fetched.

## Pull every tag of a repository

```sh check=registry
ashrigg tag alpine:3.21 ghcr.io/my-org/pull-tags:a
ashrigg tag alpine:3.21 ghcr.io/my-org/pull-tags:b
ashrigg push -q ghcr.io/my-org/pull-tags:a 2>/dev/null
ashrigg push -q ghcr.io/my-org/pull-tags:b 2>/dev/null
ashrigg rmi ghcr.io/my-org/pull-tags:a ghcr.io/my-org/pull-tags:b
ashrigg pull -a -q ghcr.io/my-org/pull-tags
```

```text
…
…/my-org/pull-tags:a
…/my-org/pull-tags:b
```

`-a` takes the repository without a tag and pulls each tag the registry
lists, one after the other.

## Log in for a private image

A private image needs credentials: `ashrigg login REGISTRY` stores them
where `pull` (and Docker) read them. See [`ashrigg login`](login.md).

## Clean up

```sh check=registry
ashrigg rmi alpine:3.21 busybox:1.37 ghcr.io/my-org/pull-tags:a ghcr.io/my-org/pull-tags:b
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Cannot resolve docker.io/library/alpine:nosuchtag: docker.io has no such tag or repository (HTTP 404)` | The tag or repository is misspelt: check it on the registry. |
| `Cannot resolve docker.io/library/NAME:latest: docker.io refused access (HTTP 401): the repository does not exist, or it needs a login …` | Docker Hub answers 401 for a repository that does not exist as for a private one: check the name, or `ashrigg login docker.io`. |
| `tag can't be used with --all-tags/-a: give alpine:3.21 without its tag` | Give `-a` the repository alone: `ashrigg pull -a alpine`. |
| `--platform linux/arm64: the store keeps the host's platform of an image (linux/amd64) …` | Only the host's platform is pulled. `ashrigg build --platform` builds images for both. |
| `HOST could not be reached` | No network to the registry, a DNS failure or a proxy: behind a proxy, set `HTTPS_PROXY`. |

Related: [`ashrigg images`](images.md), [`ashrigg rmi`](rmi.md),
[`ashrigg login`](login.md), [`ashrigg run`](../run.md).
