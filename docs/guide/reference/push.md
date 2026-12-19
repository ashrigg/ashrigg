# `ashrigg push`: send an image to a registry

`push` uploads an image to any OCI registry (GHCR, ECR, ACR, Docker Hub,
Harbor). Blobs the registry already holds are skipped, or mounted from
another repository there, instead of being uploaded again.

```sh
ashrigg pull -q alpine:3.21
```

```text
docker.io/library/alpine:3.21
```

```sh check=registry
ashrigg tag alpine:3.21 ghcr.io/my-org/push-demo:v1
ashrigg push ghcr.io/my-org/push-demo:v1
```

```text
[push] 2 blobs: … in …
[push] tagged …/my-org/push-demo:v1
[image] 1 layers, … bytes compressed (…)
…/my-org/push-demo@sha256:…
```

`push` takes the image the store names REFERENCE (as `build -t`, `tag`
and `pull` name them). It prints how many blobs were already there,
mounted or uploaded, then the pushed image's name with its digest, the
name to deploy when you want exactly this image.

## Push an image

| Argument | What it does |
| :--- | :--- |
| `<REFERENCE>` | Target, e.g. ghcr.io/org/app:v1 (the tag defaults to latest) |
| `[PATH]` | OCI layout to push, or a project directory to build first (default: the image named REFERENCE in the store, as `build -t`, `tag` and `pull` name them, else .ashrigg/oci-layout here) |

| Option | What it does |
| :--- | :--- |
| `-a, --all-tags` | Every tag of REFERENCE's repository in the store, each pushed in turn, as `docker push -a` (REFERENCE without a tag) |
| `-q, --quiet` | Only the pushed name on stdout, as `docker push -q` (the push's lines go to stderr) |
| `--concurrency <CONCURRENCY>` | Parallel blob transfers [default: 6] |
| `--verbose` | Print the outcome of every blob |
| `--metadata-file <FILE>` | Write the pushed image's digest (`containerimage.digest`) and name to FILE as JSON, as buildx's `--metadata-file` |

With no image of that name in the store, `push` takes
`.ashrigg/oci-layout` in the current directory, which `ashrigg build`
writes. When both exist, it pushes the store's and says so on stderr.

## Push quietly, and record the digest

```sh check=registry
ashrigg push -q --metadata-file "$GUIDE_TMP/push.json" ghcr.io/my-org/push-demo:v1 2>/dev/null
grep -c containerimage.digest "$GUIDE_TMP/push.json"
```

```text
…/my-org/push-demo:v1
1
```

The file is JSON with `containerimage.digest` (the pushed digest) and
`image.name`, as buildx writes it, for a later step of a CI job.

## Push every tag

```sh check=registry
ashrigg tag alpine:3.21 ghcr.io/my-org/push-demo:v2
ashrigg push -a -q ghcr.io/my-org/push-demo 2>/dev/null
```

```text
…/my-org/push-demo:v1
…/my-org/push-demo:v2
```

## Build and push a project

```sh skip=builds a project
ashrigg push ghcr.io/my-org/app:v1 .
```

With a project directory as PATH, `push` builds it first, as
`ashrigg build` would, and pushes the result. These options apply to that
build:

| Option | What it does |
| :--- | :--- |
| `--platform <PLATFORM>` | Platforms to build a project directory for, comma-separated (as for build; default the host's architecture); several are pushed as one image index |
| `--dependency-layers <N>` | At most N dependency layers in a project directory's image (as for build) |
| `--allow-unverified-features` | Push an image in which dev container Features' install scripts ran (`system service --allow-devcontainer-features`), with a warning; refused without this |

## Attach an SBOM or provenance

```sh check=registry
ashrigg push --sbom -q ghcr.io/my-org/push-demo:v1 2>/dev/null
```

```text
…/my-org/push-demo:v1
```

The SBOM goes next to the image as an OCI referrer; the image itself
is unchanged.

| Option | What it does |
| :--- | :--- |
| `--sbom` | Also attach an SPDX 2.3 SBOM (`ashrigg sbom`) to each pushed image as an OCI referrer (the tag schema where the registry has no referrers API). The image itself is unchanged |
| `--provenance` | Also attach a build provenance statement (`ashrigg provenance`: in-toto, SLSA Provenance v1, unsigned) to each pushed image as an OCI referrer. Needs a project directory, not a layout |
| `--audit [<LEVEL>]` | Audit the image's packages before pushing (`ashrigg audit`): nothing is pushed on a finding at LEVEL or above (default high) [possible values: unknown, low, medium, high, critical, malicious] |
| `--audit-include-unfixed` | With --audit: fail on findings without a fixed version too (by default they are printed and do not fail) |
| `--audit-report <FILE>` | Write the audit's report (JSON, by platform) to FILE; audits even without --audit, which alone decides whether to fail |

## Credentials

`push` looks for credentials in this order: `--username` with the
password on stdin, then `ASHRIGG_REGISTRY_USERNAME` and
`ASHRIGG_REGISTRY_PASSWORD`, then the Docker and Podman auth files and
their credential helpers, which [`ashrigg login`](login.md) writes.

```sh skip=needs a real registry account
echo "$GITHUB_TOKEN" | ashrigg push -u my-user --password-stdin ghcr.io/my-org/app:v1
```

| Option | What it does |
| :--- | :--- |
| `-u, --username <USERNAME>` | Username for the target registry (otherwise ASHRIGG_REGISTRY_USERNAME/ _PASSWORD, then Docker/Podman auth files and credential helpers) |
| `--password-stdin` | Read the password or token for --username from stdin |

## Kubernetes

`push` can also write a Deployment and a Service for the pushed digest.
See [Kubernetes](../kubernetes.md).

| Option | What it does |
| :--- | :--- |
| `--k8s-manifest <FILE>` | Also write a Kubernetes Deployment and Service for the pushed digest here: the port and user from the image, a hardened securityContext, a TCP readiness probe (HTTP with `health:` in ashrigg.yaml) and a preStop sleep |
| `--k8s-writable <DIR>` | A directory the app writes, which --k8s-manifest's plain Deployment makes an emptyDir volume under its read-only root, seeded with the image's files there by an init container that runs the image's `/bin/sh` and `cp`, in restore pods too (repeatable) |
| `--k8s-env-from <KIND/NAME>` | The app's settings from a Secret or a ConfigMap in its namespace (`secret/NAME` or `configmap/NAME`), as `envFrom` in --k8s-manifest's pods and in --k8s-snapshot's capture pod: the snapshot holds what the app read (repeatable) |
| `--k8s-secret-volume <NAME:PATH>` | A Secret mounted read-only at PATH in --k8s-manifest's pods and in --k8s-snapshot's capture pod (repeatable) |
| `--k8s-snapshot` | Experimental: capture the image in a pod of the current kubectl context, push the process snapshot next to it (`<tag>-snapshot-<cpu class>`, a referrer of the image) and make --k8s-manifest's Deployment restore it, falling back to a normal start |
| `--k8s-namespace <K8S_NAMESPACE>` | The capture pod's namespace; its Pod Security level must be `privileged` [default: ashrigg-snapshots] |
| `--k8s-snapshot-warmup <PATH>` | Requests sent to the captured service before the dump (by default `/` for Java and Node.js, as for --snapshot-warmup; `none` for none) |
| `--k8s-node-selector <KEY=VALUE>` | A node label the capture pod requires (repeatable) |
| `--k8s-pull-secret <NAME>` | An image pull secret in the namespace for the capture pod |

## Clean up

```sh check=registry
ashrigg rmi ghcr.io/my-org/push-demo:v1 ghcr.io/my-org/push-demo:v2 alpine:3.21
```

```text
…
```

`rmi` removes the names from the store only; the registry keeps what
was pushed.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``Token service ghcr.io refused anonymous access (403 Forbidden) … (no credentials for ghcr.io: run `ashrigg login ghcr.io`)`` | No credentials for the registry: `ashrigg login ghcr.io`, or `-u` with `--password-stdin`. |
| `No image here: the store has no image named REF … and .ashrigg/oci-layout is not in DIR …` | The store has no image of that name and there is no build output here: `ashrigg tag` an image to that name, build with `-t REF`, or give a layout or project as PATH. |
| `--username needs --password-stdin (passwords are never taken as arguments)` | Pipe the password or token: `echo "$TOKEN" \| ashrigg push -u USER --password-stdin REF`. |
| `--provenance records the build's inputs, so it needs the project directory, not an OCI layout …` | Push the project: `ashrigg push REF PROJECT --provenance`. |
| `HOST could not be reached` | The registry's host or port is wrong, or there is no network to it; behind a proxy, set `HTTPS_PROXY`. |

Related: [`ashrigg login`](login.md), [`ashrigg tag`](tag.md),
[`ashrigg pull`](pull.md), [`ashrigg manifest`](manifest.md),
[Kubernetes](../kubernetes.md).
