# `ashrigg rmi`: remove images

`rmi` removes image names from the store, as `docker rmi`. An image
goes with its last name; the layers it used stay cached until
[`ashrigg gc`](gc.md) frees the ones nothing else uses.

```sh
ashrigg pull -q alpine:3.21
ashrigg tag alpine:3.21 my-alpine:1
ashrigg rmi my-alpine:1
ashrigg rmi alpine:3.21
```

```text
docker.io/library/alpine:3.21
Untagged: my-alpine:1
Untagged: alpine:3.21
Deleted: sha256:…
```

The first `rmi` only removes a name: `alpine:3.21` still points at the
image. The second removes its last name, so the image goes too.

| Argument | What it does |
| :--- | :--- |
| `<REFERENCES>...` | Names, or image IDs (`images -q`) |

| Option | What it does |
| :--- | :--- |
| `-f, --force` | An ID with several names: remove them all, as `docker rmi -f` |
| `--no-prune` | As Docker's, which keeps untagged parent images: the store keeps no parent images, so it changes nothing |
| `--platform <PLATFORM>` | The host's platform only, as `pull --platform` (the store keeps one) |

## Remove an image by ID

```sh
ashrigg pull -q busybox:1.37
ashrigg tag busybox:1.37 my-busybox:1
ashrigg rmi -f "$(ashrigg images -q busybox:1.37)"
```

```text
docker.io/library/busybox:1.37
Untagged: busybox:1.37
Untagged: my-busybox:1
Deleted: sha256:…
```

An ID stands for every name of its image. Without `-f`, an ID with
several names is refused, so one name isn't removed by surprise.

## Free the space

```sh
ashrigg gc --max-age-days 0
```

```text
…
```

`rmi` leaves the layers in the store's cache, where a later pull or
build can use them again. `gc` frees the cached layers nothing names.

Unlike Docker's, `rmi` does not check whether a container was started
from the image, and `-f` is only about names.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No such image: NAME (`ashrigg images` lists the names)`` | No such name in the store: `ashrigg images` lists them. The other names given are still removed. |
| `Image ID has N names (…): give a name, or -f to remove them all` | Give one of the names, or `-f` to remove every one. |
| `ID is the start of the IDs of N images: give more of it, or a name` | The ID is too short to pick one image: give more digits. |

Related: [`ashrigg images`](images.md), [`ashrigg gc`](gc.md),
[`ashrigg tag`](tag.md), [`ashrigg pull`](pull.md).
