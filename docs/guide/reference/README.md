# Command reference

One page per `ashrigg` command: an example with its real output, every
option, and the errors you may meet. `ashrigg COMMAND --help` prints the
same options.

## Containers

| Command | What it does |
| :--- | :--- |
| [`run`](run.md) | Run a project, an OCI layout or a registry image |
| [`create`](run.md) | Make a container without starting it: `run`'s options, started later with `start` |
| [`ps`](ps.md) | List the containers started with `run -d` |
| [`logs`](logs.md) | Print the output of a container started with `run -d` |
| [`attach`](attach.md) | Follow a container's output until it ends |
| [`exec`](exec.md) | Run a command in a running container |
| [`stop`](stop.md) | Stop running containers |
| [`kill`](kill.md) | Send a signal to running containers |
| [`start`](start.md) | Start stopped containers |
| [`restart`](restart.md) | Restart containers |
| [`rm`](rm.md) | Remove containers |
| [`wait`](wait.md) | Block until each container stops, then print its exit code |
| [`pause`](pause.md) | Freeze all processes in containers, as `docker pause` |
| [`unpause`](unpause.md) | Thaw the processes of paused containers, as `docker unpause` |
| [`rename`](rename.md) | Rename a container, as `docker rename` |
| [`top`](top.md) | A container's processes, as `docker top` |
| [`diff`](diff.md) | The files a container changed (C), added (A) and deleted (D), as `docker diff` |
| [`export`](export.md) | Write a container's files as a tar archive, as `docker export` |
| [`port`](port.md) | A container's published ports, or the host addresses of one, as `docker port` |
| [`stats`](stats.md) | Containers' CPU, memory, network and block I/O, as `docker stats` |
| [`update`](update.md) | Change containers' limits and restart policy, as `docker update` |
| [`cp`](cp.md) | Copy files between a container and the host, as `docker cp` |
| [`events`](events.md) | Containers' events (create, start, die, destroy, rename, health_status), as `docker events` |
| [`inspect`](inspect.md) | Show a container's or an image's details as JSON |
| [`commit`](commit.md) | Make an image of a container's changes |

## Images and registries

| Command | What it does |
| :--- | :--- |
| [`build`](build.md) | Build an OCI image of a project from its lockfiles, without a daemon |
| [`pull`](pull.md) | Fetch an image into the store |
| [`push`](push.md) | Push an image to a registry |
| [`images`](images.md) | List the images named in the store (by `pull`) |
| [`history`](history.md) | Show an image's history |
| [`tag`](tag.md) | Name an image again |
| [`rmi`](rmi.md) | Remove images |
| [`save`](save.md) | Write images to a tar archive |
| [`load`](load.md) | Load images from a tar archive |
| [`import`](import.md) | Make an image of a root file system's tar |
| [`manifest`](manifest.md) | An image's manifest or index from its registry, as `docker manifest` |
| [`search`](search.md) | Search Docker Hub for images |
| [`login`](login.md) | Log in to a registry |
| [`logout`](logout.md) | Remove a registry's stored credentials |
| [`rebase`](rebase.md) | Move an image onto a new base without rebuilding |

## Projects

| Command | What it does |
| :--- | :--- |
| [`init`](init.md) | Write ashrigg.yaml from the project's Dockerfile |
| [`lock`](lock.md) | Create or refresh the project's lockfile with its ecosystem's tool |
| [`compose`](compose.md) | Run the services of a compose.yaml |
| [`bench`](bench.md) | Measure build times and starts |

## Supply chain

| Command | What it does |
| :--- | :--- |
| [`sbom`](sbom.md) | Print an image's SBOM (SPDX or CycloneDX) |
| [`audit`](audit.md) | Check an image's packages for known vulnerabilities |
| [`provenance`](provenance.md) | Print an image's build provenance |
| [`verify`](verify.md) | Check an image against its provenance or a signature |
| [`check`](check.md) | Check an image or a project against a policy (paid), or an OCI layout |
| [`notices`](notices.md) | Print an image's third-party notices (paid) |
| [`attest`](attest.md) | Sign a statement about a file (paid) |
| [`bundle`](../sbom-and-audit.md#use-the-paid-commands) | Write an image's customer bundle: SBOMs, vulnerabilities, notices (paid) |
| [`recheck`](recheck.md) | Check stored SBOMs against what has been disclosed since (paid) |
| [`db`](db.md) | List, refresh and carry the vulnerability databases |

## Volumes, networks and the host

| Command | What it does |
| :--- | :--- |
| [`volume`](volume.md) | Manage named volumes (`run -v NAME:/path`) |
| [`network`](network.md) | Manage user-defined networks, as `docker network` |
| [`system`](system.md) | The Docker-compatible API service (`system service`) |
| [`info`](info.md) | Ashrigg's store, containers and host, as `docker info` shows a daemon's |
| [`version`](version.md) | Show Ashrigg's version |
| [`doctor`](doctor.md) | Check what this host has and lacks for each command |
| [`context`](context.md) | Docker's contexts: only `default`, Ashrigg itself |
| [`gc`](gc.md) | Remove unused cached data |
| [`snapshot`](snapshot.md) | Manage stored process snapshots (`run --snapshot`) |
| [`generate`](generate.md) | Write a systemd user unit for a service or a compose project |
| [`license`](license.md) | Show, install or remove this user's licence |
| [`cluster`](cluster.md) | Ashrigg Cluster: build and capture in a Kubernetes pod |
| [`gocacheprog`](gocacheprog.md) | Go build cache program backed by the store |
| [`cache-server`](cache-server.md) | WebDAV cache endpoint for sccache, backed by the store |
