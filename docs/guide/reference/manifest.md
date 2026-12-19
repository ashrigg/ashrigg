# `ashrigg manifest`: what a registry serves for an image

`manifest inspect` prints the manifest a registry serves for an image,
or its index when the image has several platforms, as
`docker manifest inspect`. It reads the registry, not the store.

```sh
ashrigg manifest inspect alpine:3.21
```

```text
{
   "manifests": [
…
   "mediaType": "application/vnd.oci.image.index.v1+json",
   "schemaVersion": 2
}
```

`alpine:3.21` is an index: `manifests` lists one manifest per platform,
each with its `digest` and `platform`. Keys are sorted.

## Inspect one image's manifest

```sh
ashrigg pull -q alpine:3.21
```

```text
docker.io/library/alpine:3.21
```

```sh check=registry
ashrigg tag alpine:3.21 ghcr.io/my-org/manifest-demo:v1 >/dev/null
ashrigg push -q ghcr.io/my-org/manifest-demo:v1 2>/dev/null
ashrigg manifest inspect ghcr.io/my-org/manifest-demo:v1
```

```text
…/my-org/manifest-demo:v1
{
…
   "config": {
      "digest": "sha256:…",
      "mediaType": "application/vnd.oci.image.config.v1+json",
      "size": …
   },
   "layers": [
      {
         "digest": "sha256:…",
         "mediaType": "application/vnd.oci.image.layer.v1.tar+gzip",
         "size": …
      }
   ],
   "mediaType": "application/vnd.oci.image.manifest.v1+json",
   "schemaVersion": 2
}
```

`push` sends the host's platform only, so the pushed image is a single
manifest: its `config` and its `layers`, each with a digest and size.

| Argument | What it does |
| :--- | :--- |
| `<REFERENCE>` | [REGISTRY/]REPOSITORY[:TAG\|@DIGEST] |

| Option | What it does |
| :--- | :--- |
| `-v, --verbose` | Taken, as Docker's: the JSON is the same |
| `--insecure` | Plain HTTP: refused here, as the registry's setting is the way |

A private repository needs credentials first: [`ashrigg login`](login.md).

## Multi-platform images

Docker's `manifest create`, `annotate`, `push` and `rm` are refused:
`ashrigg build --platform linux/amd64,linux/arm64 -t NAME` builds both
images, and `ashrigg push NAME` pushes them as one index.

## Clean up

```sh check=registry
ashrigg rmi ghcr.io/my-org/manifest-demo:v1 alpine:3.21
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `no such manifest: REFERENCE` | The registry has no such tag or repository: check the name. |
| `` `manifest create`: Ashrigg makes multi-platform indexes itself … `` | The same for `annotate`, `push` and `rm`: build with `--platform` and `push`, as above. |
| `--insecure: a registry is reached over plain HTTP where Docker's daemon.json insecure-registries or registries.conf's insecure = true lists it, as for every pull` | List the registry as insecure there instead of passing `--insecure`. |

Related: [`ashrigg push`](push.md), [`ashrigg pull`](pull.md),
[`ashrigg inspect`](inspect.md).
