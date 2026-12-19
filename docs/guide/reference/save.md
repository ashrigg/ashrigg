# `ashrigg save`: write images to a tar archive

`ashrigg save` writes images from the store to one tar file, to copy them
to a machine without a registry. The tar is both an OCI layout and
`docker save`'s format, so `docker load` and `ashrigg load` both read it.

```sh
ashrigg pull alpine:3.21
ashrigg save -o alpine.tar alpine:3.21
```

```text
[pull] docker.io/library/alpine:3.21 -> sha256:… (…)
[save] docker.io/library/alpine:3.21 -> alpine.tar
```

Each image is a name `ashrigg images` lists, an image ID, or an OCI layout
directory (`ashrigg build`'s output).

| Argument | What it does |
| :--- | :--- |
| `<IMAGE>...` | One or more: each image once, under every name given for it, as Docker's `save a b` |

| Option | What it does |
| :--- | :--- |
| `-o, --output <FILE>` | The tar (default: stdout, unless that is a terminal, as Docker's) |
| `--allow-unverified-features` | Save an image in which dev container Features' install scripts ran (`system service --allow-devcontainer-features`), with a warning; refused without this, as the tar carries no record of it |
| `--platform <PLATFORM>` | The host's platform only, as `pull --platform` (the store keeps one) |

## What the tar holds

```sh
tar -tf alpine.tar
```

```text
oci-layout
index.json
blobs/sha256/…
blobs/sha256/…
blobs/sha256/…
manifest.json
```

`oci-layout`, `index.json` and `blobs/` are the OCI layout; `manifest.json`
lists each image's names (`RepoTags`), as Docker's `docker save` does.

## Save several names, or write to stdout

```sh
ashrigg tag alpine:3.21 my-alpine:1
ashrigg save alpine:3.21 my-alpine:1 > both.tar
```

The two names are one image, so the tar holds it once, under both names.
Without `-o`, the tar goes to stdout, and `save` says so on standard
error (`[save] docker.io/library/alpine:3.21, docker.io/library/my-alpine:1 -> stdout`).
`docker load` and `ashrigg load` both read the tar compressed too (gzip,
bzip2 or xz).

```sh
ashrigg rmi my-alpine:1 alpine:3.21
rm alpine.tar both.tar
```

```text
Untagged: my-alpine:1
Untagged: alpine:3.21
Deleted: sha256:…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No such image: nosuch:1 (a name `ashrigg images` lists, or an OCI layout directory; `ashrigg pull nosuch:1` fetches it from its registry)`` | Pull the image first, or check its name with `ashrigg images`. |
| `Refusing to write the image's tar to a terminal: give -o FILE, or redirect stdout` | Give `-o FILE`, or send stdout to a file or a pipe. |
| `The folder /nonexist does not exist: create it first, or give -o a file in a folder that does` | `-o` doesn't make directories: `mkdir -p` it first. |
| ``--platform linux/arm64: the store keeps the host's platform of an image (linux/amd64), …`` | The store holds one platform of each image, the host's; `--platform` takes only that one. |

Related: [`ashrigg load`](load.md), [`ashrigg push`](push.md), which sends
an image to a registry instead, [Push and deploy](../push.md).
