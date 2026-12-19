# Push an image to a registry

This page sends an image to a registry, with the credentials your machine
already has.

`ashrigg push` sends an image to any OCI registry: GHCR, Docker Hub, ECR,
ACR, Artifact Registry, Harbor, Quay, Nexus, a local `registry:2`.

```sh check=project,registry
ashrigg push ghcr.io/my-org/my-app:v1 .
```

After the build's lines, the push ends with what it sent, the image's size,
and the reference pinned to the pushed digest:

```text
…
[push] … blobs: … in …ms
[push] tagged …/my-org/my-app:v1
[image] … layers, … bytes compressed (… MiB)
…/my-org/my-app@sha256:…
```

Only what the registry lacks is sent:

- layers the registry already holds cost nothing;
- layers in another repository of the same registry are mounted from there,
  without being uploaded again;
- a push where nothing changed is one manifest upload.

The reference comes first, then what to push:

| After the reference | What is pushed |
|---|---|
| a project directory (`.`) | the project, built first |
| an OCI layout directory | that layout |
| nothing | the image the store names REF (`build -t`, `tag`, `pull`), as `docker push` does; without one, `.ashrigg/oci-layout` in the current directory, with a note when that holds another image |

Other options of the push:

| Option | What it does | Example |
|---|---|---|
| `-a`, `--all-tags` | pushes every tag of the repository in the store, as `docker push -a` (the reference without a tag) | `ashrigg push -a ghcr.io/my-org/my-app` |
| `-q`, `--quiet` | prints only the pushed name on stdout; the push's lines go to stderr | `-q` |
| `--metadata-file FILE` | writes the pushed digest and name as JSON, as buildx's | `--metadata-file meta.json` |
| `--verbose` | prints the outcome of every blob | `--verbose` |

A path in the reference's place is refused ("… is a path, not an image
reference"): the reference comes first.

## Give the registry your credentials

Ashrigg reads the credentials Docker, Podman and Skopeo already keep, so a
machine that has logged in with any of them needs nothing more. It looks in
this order:

1. `--username` with `--password-stdin` (the push target only):

   ```sh check=project,registry
   echo "$GITHUB_TOKEN" | ashrigg push --username my-user --password-stdin ghcr.io/my-org/my-app:v1 .
   ```

2. The variables `ASHRIGG_REGISTRY_USERNAME` and
   `ASHRIGG_REGISTRY_PASSWORD` (the push target only).
3. The auth files: `REGISTRY_AUTH_FILE`, then Podman's
   `$XDG_RUNTIME_DIR/containers/auth.json`, then Docker's `config.json`
   (under `DOCKER_CONFIG` if it is set). Their `credHelpers` and
   `credsStore` entries run the named credential helper directly, such as
   `docker-credential-ecr-login` or `docker-credential-acr-env`; no daemon
   is involved.

Pulls (`run REF`, base images) use step 3 as well.

When the registry refuses, the message says which case it is:

| Message | What to do |
|---|---|
| `… has no such tag or repository (HTTP 404)` | check the name and tag |
| `… refused access (HTTP 401): the repository does not exist, or it needs a login` | log in (below), or check the name |
| `… refused the push, and no credentials for it are stored: run ashrigg login …` | log in (below) |
| `… could not be reached` | check the network, the proxy (`HTTPS_PROXY`) or the mirror |

## Log in without Docker

On a machine with no Docker, `ashrigg login` writes those files. It checks
the credentials against the registry first. Then it stores them in Docker's
`config.json` (or in `REGISTRY_AUTH_FILE` when that is set), with the
credential helper the file names in `credsStore` or `credHelpers`, as
`docker login` does. `docker` reads them too:

```sh check=project,registry
echo "$GITHUB_TOKEN" | ashrigg login ghcr.io --username my-user --password-stdin
ashrigg push ghcr.io/my-org/my-app:v1 .
ashrigg logout ghcr.io
```

```text
credentials for … stored in …/config.json (base64, not encrypted; a credential helper keeps them encrypted: `credsStore` in that file)
Login Succeeded
…
Removed the credentials for … from …/config.json
```

Without a credential helper, `login` names the file it wrote,
`~/.docker/config.json` unless `DOCKER_CONFIG` names another directory, and
`logout` the file it removed them from.

Without a helper, the file holds the password base64-encoded, not
encrypted, as Docker's does. `--password` on the command line works too,
with a warning:

```text
warning: a password on the command line shows in the process list and the shell's history; use --password-stdin
```

With no registry named, both commands mean Docker Hub.

## Add another tag in the registry

`ashrigg tag --remote` names a pushed image again in its registry, as
`crane tag` does, without pulling it or sending a layer:

```sh check=registry
ashrigg tag --remote ghcr.io/my-org/my-app:v1 ghcr.io/my-org/my-app:stable
```

- In the same repository, only the manifest goes up.
- In another repository of the same registry, every blob is mounted from the
  first.
- A multi-platform image index can be tagged only in its own repository: its
  images are manifests, which a registry does not mount.
- For another registry, `pull` and `push`.

## Push for several platforms

Without `--platform`, the image is for the host's architecture.
`--platform linux/amd64,linux/arm64` builds both and pushes one image index,
the list that points each platform to its own image:

```sh check=project,registry
ashrigg push ghcr.io/my-org/my-app:v1 . --platform linux/amd64,linux/arm64
```

## Attach an SBOM, provenance or an audit

| Option | What it does | Example |
|---|---|---|
| `--sbom` | attaches an SPDX 2.3 SBOM (a list of the image's packages) as an OCI referrer of the pushed image ([SBOM and audit](sbom-and-audit.md)) | `--sbom` |
| `--provenance` | attaches a build provenance statement (how and from what the image was built) as an OCI referrer; it needs the project directory, not a layout | `--provenance` |
| `--audit` | checks the image's packages first and pushes nothing on a finding at the given level or above | `--audit=critical` |
| `--k8s-manifest FILE` | writes a Deployment and Service for the pushed digest ([Deploy to Kubernetes](kubernetes.md)) | `--k8s-manifest k8s.yaml` |

## Push through a mirror or without TLS

Company mirrors and registries listed in `insecure-registries` (Docker's
`daemon.json`) or `insecure = true` (`registries.conf`) are honored, with a
warning for each plain-HTTP or unverified connection. A listed host whose
certificate fails its check is accepted, saying so. Here a registry with a
self-signed certificate on `localhost:5443`, listed in `registries.conf`:

```sh skip=needs a registry with a self-signed certificate
ashrigg push localhost:5443/my-org/my-app:v1 .
```

```text
[registry] warning: localhost:5443's TLS certificate is not checked, as insecure = true in /home/me/.config/containers/registries.conf, [[registry]] prefix "localhost:5443" allows: anyone on the network path could read the credentials sent to it
[tls] warning: localhost's TLS certificate failed its check and was accepted, because insecure = true in /home/me/.config/containers/registries.conf, [[registry]] prefix "localhost:5443" lists localhost:5443: this holds for every port and service of localhost, and anyone on the network path could read the credentials sent to it
…
localhost:5443/my-org/my-app@sha256:…
```

A registry on `localhost` or `127.0.0.1` is reached over plain HTTP with
no setting. One that serves HTTPS there needs the same listing; HTTPS is
then tried first.

Base images are fetched by their pinned digest from wherever the host's
container configuration sends them: `registries.conf`, as Podman reads it,
or Docker's `registry-mirrors` for Docker Hub. Tags are resolved through
those mirrors too, as Docker and Podman resolve them (`digest-only` mirrors
are skipped). What comes back is verified against the digest, and the image
keeps the public name and digest.

With no mirror set, Docker Hub's official images, and the few other Docker
Hub images Ashrigg itself pins, are tried at `mirror.gcr.io` (Google's
public copy of Docker Hub) when Docker Hub fails, with a warning naming the
host. `ASHRIGG_DOCKER_HUB_FALLBACK=off` turns that off.

Next: [Build and push in CI](ci.md), or [Deploy to Kubernetes](kubernetes.md).
