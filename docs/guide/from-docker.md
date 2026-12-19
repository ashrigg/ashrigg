# Docker commands in Ashrigg

Most Docker commands have an Ashrigg command of the same name, with the
same flags and the same output, and no daemon behind it:

```sh skip=example
docker ps -a      # becomes
ashrigg ps -a
```

`docker container ls`, `docker image rm` and the other long forms work
too: Ashrigg takes them as `ps`, `rmi` and the rest. This page lists every
Docker command with what to type in Ashrigg, and where the two differ.

## Containers

| Docker | Ashrigg | Differs |
| :--- | :--- | :--- |
| `docker run` | [`ashrigg run`](reference/run.md) | `-p 8080` publishes container port 8080 on host port 8080, not a random one; `-p 0:8080` gives a random port. Published ports listen on `127.0.0.1` unless you name an address (`-p 0.0.0.0:8080:8080`). `run` also runs a project directory (`ashrigg run .`), building it first. As in Docker, everything after the image is the command's: `ashrigg run --entrypoint ls busybox -l /etc`. |
| `docker create` | `ashrigg create` | |
| `docker ps` | [`ashrigg ps`](reference/ps.md) | Compose's services aren't listed: `ashrigg compose ps`, and the `compose` commands with the service's name. |
| `docker logs` | [`ashrigg logs`](reference/logs.md) | |
| `docker exec` | [`ashrigg exec`](reference/exec.md) | |
| `docker attach` | [`ashrigg attach`](reference/attach.md) | |
| `docker start`, `stop`, `restart`, `kill` | [`start`](reference/start.md), [`stop`](reference/stop.md), [`restart`](reference/restart.md), [`kill`](reference/kill.md) | |
| `docker rm`, `wait` | [`ashrigg rm`](reference/rm.md), [`wait`](reference/wait.md) | |
| `docker pause`, `unpause` | [`pause`](reference/pause.md), [`unpause`](reference/unpause.md) | |
| `docker rename`, `top`, `diff`, `port` | [`rename`](reference/rename.md), [`top`](reference/top.md), [`diff`](reference/diff.md), [`port`](reference/port.md) | |
| `docker stats`, `update` | [`stats`](reference/stats.md), [`update`](reference/update.md) | |
| `docker cp` | [`ashrigg cp`](reference/cp.md) | |
| `docker events` | [`ashrigg events`](reference/events.md) | |
| `docker inspect` | [`ashrigg inspect`](reference/inspect.md) | |
| `docker export` | [`ashrigg export`](reference/export.md) | |
| `docker container prune` | `ashrigg container prune` | |
| `docker checkpoint` | `ashrigg run --snapshot` ([snapshots](snapshots.md)) | A snapshot is taken once the service is ready and restored at the next start, not by hand. |

## Images and registries

| Docker | Ashrigg | Differs |
| :--- | :--- | :--- |
| `docker build` | [`ashrigg build`](first-build.md) | Builds from the project's lockfiles, with no `RUN` steps. A Dockerfile is translated (`build -f Dockerfile`, or `ashrigg init` once). [Build an existing project](first-build.md) |
| `docker buildx build --platform` | `ashrigg build --platform` | |
| `docker buildx bake` | none | Build each image with `ashrigg build`, or the services with `ashrigg compose build`. |
| `docker builder prune` | [`ashrigg gc`](reference/gc.md) | Builds keep no cache apart from the store. |
| `docker images`, `image ls` | [`ashrigg images`](reference/images.md) | A built image shows CREATED `N/A`: it records no build time, so the same project builds the same image ID. |
| `docker pull`, `push` | [`ashrigg pull`](reference/pull.md), [`push`](reference/push.md) | `push` also takes a project's build directly. |
| `docker login`, `logout` | [`ashrigg login`](reference/login.md), [`logout`](reference/logout.md) | Same `config.json` and credential helpers. |
| `docker tag`, `rmi` | [`ashrigg tag`](reference/tag.md), [`rmi`](reference/rmi.md) | A name's first part is a registry only with a `.` or `:`, or as `localhost`; Docker also takes one with capitals (`Registry/app`). `a___b` (three underscores) is taken, though Docker refuses it and a registry may too. |
| `docker save`, `load` | [`ashrigg save`](reference/save.md), [`load`](reference/load.md) | Docker's tar format and OCI layouts, both ways. A pulled image is saved with the manifest the store wrote for it, so the saved image's digest isn't the registry's; its config and layers are the registry's, byte for byte. |
| `docker import`, `commit`, `history` | [`import`](reference/import.md), [`commit`](reference/commit.md), [`history`](reference/history.md) | |
| `docker search` | [`ashrigg search`](reference/search.md) | Docker Hub only. |
| `docker manifest inspect` | [`ashrigg manifest inspect`](reference/manifest.md) | `manifest create` and `push`: build with `--platform` and push instead. |
| `docker image prune` | `ashrigg image prune` | |
| `docker init` | [`ashrigg init`](first-build.md) | Writes `ashrigg.yaml` from an existing Dockerfile, rather than a Dockerfile from templates. |
| `docker scout cves`, `docker scout sbom` | [`ashrigg audit`](reference/audit.md), [`sbom`](reference/sbom.md) | Free, from the image's exact packages. |
| `docker trust` | [`ashrigg verify`](sbom-and-audit.md) | Checks provenance and cosign signatures. |

## Volumes, networks and the system

| Docker | Ashrigg | Differs |
| :--- | :--- | :--- |
| `docker volume` | [`ashrigg volume`](reference/volume.md) | The `local` driver only. |
| `docker network` | [`ashrigg network`](reference/network.md) | The `bridge` driver only. |
| `docker compose` | [`ashrigg compose`](compose.md) | What it reads, warns about and refuses: [Compose](compose.md). |
| `docker info`, `version` | [`ashrigg info`](reference/info.md), [`version`](reference/version.md) | |
| `docker system df`, `prune`, `events`, `info` | `ashrigg system df`, `prune`, `events`, `info` | |
| `docker context` | [`ashrigg context`](reference/context.md) | Only `default`: Ashrigg itself. |
| `docker system dial-stdio` | none | |

## `--format` templates

`--format` and `-f` take the parts of Docker's Go templates that scripts
use: `{{.Field}}` and `{{.A.B}}`, `{{json .Field}}`, `{{index .Field KEY}}`,
`{{.Label KEY}}`, `{{range .Field}}…{{end}}`, `table` and `json`.

| Template | Docker | Ashrigg |
| :--- | :--- | :--- |
| A function such as `{{len .Mounts}}` or `{{upper .Name}}` | Runs it | Refused, naming the forms it takes |
| A field that isn't there, `{{.Nope}}` | Refused ("can't evaluate field", "map has no entry"), exit 1 | Prints `<no value>` |

## No Ashrigg command

These need Docker (or Podman) beside Ashrigg:
[When to keep Docker](when-to-keep-docker.md) says what each needs.

| Docker | Why |
| :--- | :--- |
| `docker swarm`, `service`, `stack`, `node`, `secret`, `config` | Swarm: Ashrigg runs containers on one host. Use Compose or Kubernetes. |
| `docker plugin` | Docker's engine plugins have no equivalent. |
| `docker buildx` (builders, `imagetools`) | BuildKit's own commands. |

## Tools that talk to Docker's socket

Testcontainers, VS Code's Dev Containers, docker-py and the `docker`
command itself talk to the Docker Engine API rather than run a command.
Start Ashrigg's [API service](api-service.md) and point `DOCKER_HOST` at
it.
