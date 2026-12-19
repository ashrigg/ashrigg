# What the Docker API service serves

This page lists the Docker API requests the [Docker API service](api-service.md) answers, and those it doesn't.

```sh skip=needs a running API service
docker run -it alpine sh
```

This uses the terminal and input listed under [Containers](#containers). Where a served request behaves unlike Docker's, see [How it differs from Docker](api-service-differences.md).

## The system and images

- **System:** ping, version and info; image prune, `docker builder prune` with `DOCKER_BUILDKIT=0` (nothing to reclaim: builds keep no cache of their own here) and `system df`.
- **Images:** list, pull, inspect, tag, remove.
- **`docker save`** of one image or several into one archive.
- **`docker import`** of a root file system's tar, gzip, bzip2 or xz compressed or not, as an image of one layer with `--change` and `--message`. Not from a URL, which is refused: download it, then import the file.
- **`docker history`**, from the image config's history.
- **`docker search`**, on Docker Hub only, with the `is-official` and `stars` filters.
- **What a registry serves for a name now**, `GET /distribution/NAME/json`, with its platforms.

Builds and commits: [their own page](api-service-build.md).

## Containers

- Create, start, list with Docker's filters, inspect, logs, attach, wait, stop, kill, restart, pause and unpause, remove, commit, `export`, `diff`, `top` and `stats`.
- Update (`docker update`) of `Memory`, `MemorySwap`, `MemoryReservation`, `NanoCpus`, `CpuShares`, `CpuPeriod`, `CpuQuota`, `CpusetCpus`, `CpusetMems`, `BlkioWeight`, `PidsLimit` and the restart policy; another key is refused, naming those. A running container's limits change there and then where it started with one, since that gives it a cgroup; otherwise from its next start, which a warning says.
- At create, the same limits, `OomScoreAdj`, the `Blkio*Device*` lists, `Domainname` and `HostConfig.Annotations` apply (annotations under `run.oci.`, `org.criu.` or `krun.`, `module.wasm.image/variant` and `io.kubernetes.cri.container-type` are refused with a 400 naming the key). A `Runtime` other than runc or crun, a `VolumeDriver` other than `local`, an `Isolation` other than `default`, and any `StorageOpt` are refused with the reason, and so are GPUs (`DeviceRequests`, `docker run --gpus`).
- A terminal of the container's own with `Tty`, and input with `OpenStdin`, so `docker run -it IMAGE sh` and `docker run -i IMAGE cmd < file` work as with Docker.
- `--dns`, `--dns-search` and `--dns-option` (`HostConfig.Dns`, `DnsSearch`, `DnsOptions`).
- Exec, with or without a terminal. An exec made and never started is forgotten 10 minutes after it was made (`/exec/ID/start` then answers 404), as Docker's are; an ended one 10 minutes after its end.

## Copy files in and out

- **Out of a container** (`docker cp CONTAINER:PATH`, Testcontainers' `copyFileFromContainer`), running or not: from its image, the changes it made while it ran, its volumes and binds, and the files copied in for its start.
- **Into a container**, running or not (`docker cp PATH CONTAINER:PATH`, Testcontainers' `copyFileToContainer`). A copy into a container whose run is ending waits up to 60 s for it to end, then goes in as into a stopped one.

Files keep their mode, as with Docker. A file that grows while it is copied out comes out at the size it had when the copy began; one that shrinks fails the copy ("… became N bytes shorter while it was copied"). A file of `/proc` comes out empty, as with Docker.

## Networks

Docker's three predefined networks (`bridge`, `host`, `none`) are listed and inspected.

User-defined networks are served:

- `docker network create`, `ls`, `inspect`, `rm`, `connect` and `disconnect`; `--network`, `--network-alias` and `--mac-address`.
- `--internal` networks, whose members reach each other and nothing beyond.
- A subnet of the network's own with `--subnet`, `--ip-range`, `--gateway` and `--aux-address`, one IPv4 pool per network, and a member's address with `--ip`, or `ashrigg run --ip`.
- IPv6 beside it with `--ipv6`, on one IPv6 pool given with `--subnet` or else `fd89:0:0:N::/64`, and a member's IPv6 address with `--ip6`, or `ashrigg run --ip6`. Members reach each other over IPv6, but nothing outside, and `/etc/hosts` names them by their IPv4 addresses only.

On those networks, containers find each other by name and alias through `/etc/hosts`. A container may be on several (`eth0`, `eth1`… in the order it joined them, its default route through the first). A running container on a user-defined network can be connected to another or disconnected (`ashrigg run --net network:A,B` does the same at the start).

### Links

Links are served: `docker run --link NAME:ALIAS`, `HostConfig.Links`, an endpoint's `Links` at create and at `network connect`, and `docker rm --link`; `ashrigg run --link` on a user-defined network. The container finds the target by ALIAS in its `/etc/hosts` while the target runs on one of its networks, including a target started after it.

On the default `bridge` they are Docker's legacy links: the target must exist. The container gets `ALIAS_NAME` and `ALIAS_ENV_*` for the target's `Env` as Docker sets them, but not the `ALIAS_PORT_*` variables, since the target's address isn't known at create.

### Another container's network

`--network container:NAME` (`NetworkMode: container:ID`) gives the same addresses, ports and host name, joined when the container starts. `ashrigg run --net container:NAME` does the same.

## Volumes

Named volumes are served as directories in the store: create, list and remove with label filters, inspect, `-v NAME:/path` and `--mount type=volume`. A volume a container names is created for it, as Docker creates it, and its directory is 0755 whatever your umask.

`--mount type=tmpfs` (`HostConfig.Mounts`) keeps `tmpfs-size`, `tmpfs-mode` and `readonly`, as Docker's.

A new volume (named or anonymous) mounted over a directory of the image gets that directory's files at its first start, with their owners and modes (setuid and setgid bits dropped, as for copies), as Docker's does. `volume-nocopy` (`VolumeOptions.NoCopy`, or `nocopy` in a bind) leaves it empty, and a `volume-subpath` mount is never filled. A subpath must be a directory of the volume reached through no symbolic link, checked when the container is created and again each time it starts.

## Events

Container events (`docker events`: `create`, `start`, `die` with the exit code, `destroy`, and `health_status: healthy` or `unhealthy` when a health check's state changes, with `--filter` by type, event, container, image, volume, network and label) are served for containers started through the API or with `ashrigg run -d`. The requests the service handles add Docker's `kill` (with the signal's number), `stop`, `restart`, `pause`, `unpause`, and `exec_create`, `exec_start` and `exec_die` (with the exit code). `--filter event=health_status`, `exec_create` or `exec_start` matches those actions whatever follows the colon, as Docker's.

They come from the containers' own files. `--since` replays only what those prove (a container's creation, and its last start and exit), and, for a removed container, what the store recorded of it at its removal (`removed-containers.jsonl`, its newest 256 KiB).

The stream looks at those files every 200 ms, so a container stopped and started again between two looks shows only its start. The service's own pulls, imports and commits give image events, and the volumes and networks it creates and removes give `create` and `destroy` (and a network `connect` and `disconnect`), kept while it runs.

## What top, stats, prune and df report

| Command | What it does |
|---|---|
| `docker top` | Runs the host's `ps` (`-ef`, or the arguments given) and keeps the container's rows, without Ashrigg's own init, as Docker's daemon does. |
| `docker stats` | Reads the container's processes from `/proc` (rootless crun gives it no cgroup of its own to read): CPU time, resident memory (shared pages count once per process), block I/O of the processes running as the container's root, and its interfaces' traffic, a reading a second. There is no memory limit to report but the host's memory. |
| `docker image prune` | Removes nothing by default, since every image in Ashrigg's store has a name, and with `-a` every image no container uses. |
| `docker system df` | Adds up the images' sizes (layers two images share count twice) and reports no build cache. |

## Push, login and rename

`docker push` and `docker login` go through the service. A login is checked against the registry and nothing is stored by the service (the `docker` CLI keeps it, as with Docker).

A running container is renamed as Docker renames it, and on a user-defined network the others find it by the new name at once.

## Requests not served yet

These are answered with a 501 that names the request:

- connecting or disconnecting a running container that isn't on a user-defined network already (`--isolate-default-network`'s), connecting a container to `host` or `none` after it's created, and an IPv6 pool's `AuxiliaryAddresses`;
- volume drivers or options other than `local`'s plain directory.

```sh skip=needs a running API service
docker volume create --driver nfs data
```

```text
Error response from daemon: The volume driver nfs is not supported by Ashrigg (local only)
```

Not planned: Swarm, plugins, checkpoints, `--gpus`, Windows containers and BuildKit sessions.

Next: [build and commit images](api-service-build.md).
