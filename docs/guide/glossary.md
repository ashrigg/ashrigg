# Glossary

The words this guide uses, in alphabetical order. Each entry links to
the page that explains it in use.

| Term | Meaning |
| :--- | :--- |
| <a id="api-service"></a>API service | `ashrigg system service`: a socket that answers the Docker Engine API, for tools that talk to Docker's socket rather than run the `docker` command (Testcontainers, VS Code's Dev Containers, docker-py). Off unless you start it. [The Docker API service](api-service.md) |
| <a id="ashrigg-yaml"></a>`ashrigg.yaml` | A project's optional settings file: the app to run, its port, language settings, system packages. `ashrigg init` writes one from a Dockerfile. [Configuration](configuration.md) |
| <a id="ashrigg-dir"></a>`.ashrigg/` | Ashrigg's directory of build files: `build` writes the image as an OCI layout (`.ashrigg/oci-layout`) in the directory it runs in, and the project's own `.ashrigg/` holds the build's records. It has its own `.gitignore`. [First build](first-build.md) |
| <a id="ashr"></a>`ashr` | The short name of `ashrigg`, linked beside it by the install script and the `.deb`. `ashi` is Ashrigg Inspect's. [Install](install.md) |
| <a id="audit"></a>Audit | `ashrigg audit`: the image's packages checked against public vulnerability databases. Each match is a *finding*, with a level (low to critical). [SBOM and audit](sbom-and-audit.md) |
| <a id="base-image"></a>Base image | The image a build starts from (a language's runtime image, pinned by digest). Your project's layers go on top of it. `ashrigg rebase` moves an image onto a newer base without rebuilding. |
| <a id="cluster"></a>Ashrigg Cluster | The paid Kubernetes component: the in-cluster builder and snapshot restore pods, installed with a Helm chart. Free on one cluster of up to 5 nodes. [Kubernetes](kubernetes.md) |
| <a id="compose-project"></a>Compose project | The services of one `compose.yaml`, started together by `ashrigg compose up`, with a network of their own. Its name is the directory's unless `-p` gives one. [Compose](compose.md) |
| <a id="container"></a>Container | A running (or stopped) copy of an image, with its own processes, network and writable layer. `ashrigg run -d` starts one in the background; `ashrigg ps` lists them. [Run](run.md) |
| <a id="criu"></a>CRIU | Checkpoint/Restore In Userspace: the Linux tool that saves a running process to files and restores it. Ashrigg's snapshots use it. Install it from your distribution. |
| <a id="dependency-layer"></a>Dependency layer | A layer holding one locked package (or a few small ones). Changing one dependency rebuilds and re-uploads only its layer. |
| <a id="digest"></a>Digest | A content hash (`sha256:…`) that names an image, a layer or a file exactly. Two builds of the same inputs give the same image digest. |
| <a id="finding"></a>Finding | One known vulnerability in one package of an image, named by its advisory ID. [SBOM and audit](sbom-and-audit.md) |
| <a id="health-check"></a>Health check | A command run inside a container at an interval; its result shows in `ps` as healthy or unhealthy. From the image's `HEALTHCHECK`, `healthcheck:` or `run --health-cmd`. [Run](run.md#check-a-containers-health) |
| <a id="image"></a>Image | The files and settings a container starts from, as OCI layers and a config. Ashrigg builds images from a project's lockfiles, without a Dockerfile's `RUN` steps. |
| <a id="init"></a>`init` | `ashrigg init`: writes `ashrigg.yaml` from a Dockerfile, and reports what it did with each line. [First build](first-build.md) |
| <a id="layer"></a>Layer | One tar archive of files in an image. Images share layers, so a pull or push sends only the ones the other side lacks. |
| <a id="licence"></a>Licence | A signed file that turns on the paid commands (`notices`, `attest`, `bundle`, `recheck`, `check`'s policies, Cluster). Every other command is free and needs none. `ashrigg license` shows it. |
| <a id="lockfile"></a>Lockfile | The file your package manager writes with every dependency's exact version and hash (`package-lock.json`, `uv.lock`, `Cargo.lock`, `go.sum`, …). Ashrigg builds from it, and checks each download against its hash. `ashrigg lock` writes or refreshes one. |
| <a id="mirror"></a>Mirror | A server inside your company that serves copies of public registries and package indexes. Ashrigg reads the settings your tools already use, plus `ASHRIGG_DOWNLOAD_MIRRORS`. [Install](install.md) |
| <a id="oci-layout"></a>OCI layout | An image as a directory of files (the OCI standard), rather than in a registry. `ashrigg build` writes one; `run`, `push` and `save` take one. |
| <a id="provenance"></a>Provenance | A statement of how an image was built: its digest, its base by digest, and every input by hash. `ashrigg provenance` prints it; `ashrigg verify` checks an image against it. |
| <a id="purl"></a>purl | A package URL (`pkg:npm/express@4.21.2`): one way to name a package in any ecosystem, used in SBOMs and findings. |
| <a id="read-only-root"></a>Read-only root | A container whose own files can't be changed (`run --read-only`), only its volumes and temporary directories. Containers are writable by default, as Docker's; Kubernetes manifests Ashrigg writes keep the root read-only. |
| <a id="registry"></a>Registry | A server that stores images by name and tag: Docker Hub, GHCR, ECR, a company's Harbor. `ashrigg pull` and `push` talk to it; `ashrigg login` stores your credentials for it. [Push](push.md) |
| <a id="rootless"></a>Rootless | Running containers as your own user, without root or a daemon. Ashrigg is always rootless; it needs user namespaces and subordinate IDs. |
| <a id="sbom"></a>SBOM | Software Bill of Materials: the list of every package in an image, with versions and licences. `ashrigg sbom` prints it (SPDX or CycloneDX). [SBOM and audit](sbom-and-audit.md) |
| <a id="slirp4netns"></a>slirp4netns | The program that gives a rootless container its outbound network, as rootless Podman uses. `run --net none` runs without it. |
| <a id="snapshot"></a>Snapshot | A saved copy of a running service's memory and open files (taken with CRIU), so the next start restores it instead of starting from scratch. `run --snapshot`. [Run](snapshots.md) |
| <a id="store"></a>Store | The directory where Ashrigg keeps images, layers, downloads and caches: `ASHRIGG_CACHE`, else `$XDG_CACHE_HOME/ashrigg`, else `~/.cache/ashrigg`. `ashrigg gc` trims it. |
| <a id="subordinate-ids"></a>Subordinate IDs | The ranges of user and group IDs your account may use inside containers (`/etc/subuid`, `/etc/subgid`). `ashrigg doctor` checks them. |
| <a id="tag"></a>Tag | A readable name for an image version (`:1.4`, `:latest`). A tag can move; a digest can't. |
| <a id="user-namespace"></a>User namespace | The Linux feature that maps your user to root inside a container without giving it root on the host. Rootless containers and Ashrigg's build steps run in one. |
| <a id="verified-input"></a>Verified input | A download whose hash was checked against your lockfile (or a pin) before the build used it. Ashrigg's builds use only verified inputs, and their steps have no network unless a setting asks for it (`build_network` under the language, such as `node.build_network`); a C or C++ step that fails confined runs again with the network, and the build warns and labels the image. |
| <a id="volume"></a>Volume | A directory a container keeps beyond its own life: named (`-v data:/var/lib/data`), anonymous (`-v /data`) or a host directory (`-v ./data:/data`). `ashrigg volume` manages the named ones. [Run](run.md#keep-data-in-a-volume) |
| <a id="writable-layer"></a>Writable layer | A container's own changes to its files, kept until `ashrigg rm`; the image itself never changes. `ashrigg commit` makes an image of them. |
