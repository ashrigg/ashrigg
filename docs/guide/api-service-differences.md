# How the Docker API service differs from Docker

This page lists where the [Docker API service](api-service.md) behaves differently from Docker's daemon, so a client's surprise can be explained.

```sh skip=needs a running API service
docker run -d -p 8080:80 nginx
```

Through the service, this port listens on 127.0.0.1 only, where Docker's would listen on every interface. That difference and the others follow.

## Ports and networks

- **Published ports bind 127.0.0.1** when the request gives no `HostIp`. Docker binds every interface. A random host port (`HostPort` empty or `0`) works as Docker's does.
- **A service on the container's loopback only** (`127.0.0.1` inside) is reached through a binding on a loopback host address, with a warning; Docker's bindings never reach it. Through `0.0.0.0` or another wider address it isn't, as on Docker, and `--publish-loopback=false` turns the loopback case off too (see [Security](api-service-security.md#keep-loopback-only-services-unpublished)).
- **`ashrigg run -p 8080` binds host port 8080**, as `-p 8080:8080` does. `docker run -p 8080` picks a random host port. Through the API service, `docker run -p 8080` and an empty `HostPort` get Docker's random port; only Ashrigg's own CLI keeps the same number.
- **The `bridge` network's gateway is the host's own address**, the one `--add-host NAME:host-gateway` gives. A container reaches the host's services there when they listen on every interface.
- **Containers on the default `bridge` network have addresses the others reach** (inspect's `IPAddress`, `docker network inspect bridge`), on a subnet of the 10.89.N.0/24 scheme, as each user-defined network has. Unlike Docker's default bridge, they also find each other by container name there.
- **The host can't reach those addresses** (rootless, as under Podman): reach a container from the host through its published ports.

## Privileges and limits

- **`Privileged`** works as on rootless Podman: every capability inside the container's user namespace and no seccomp profile, but no host devices and nothing you don't have yourself. The create response warns, and `--refuse-privileged` refuses them, with `CapAdd: ["ALL"]` and `seccomp=unconfined` (see [Security](api-service-security.md#refuse-privileged-containers)).
- **`Ulimits` above your own hard limit are lowered to it**, with a warning in the container's log: a rootless container can't raise a hard limit (`memlock: -1` on a user with 8 MiB gets 8 MiB). Docker, as root, can. A low `nproc` counts the container's own processes, as Docker's does, except with `init: false` (an image without Ashrigg's init), where it also counts the processes and threads your user runs on the host.
- **`HostConfig.RestartPolicy` restarts a container while the host is up** (`run --restart`), but nothing starts it at boot, which Docker's daemon does for `always`.
- **`Memory` and `NanoCpus`** apply where the user's systemd manager can make the container's cgroup, through your session bus (on Debian and Ubuntu, the `dbus-user-session` package); elsewhere its log says the limit is not applied, and why.
- **`Memory` limits swap too**, to as much again, as Docker's default does. `MemorySwap` (memory and swap together, -1 for no limit) applies at create and with `docker update`, with Docker's refusals. Given alone, it goes with the container's own memory limit; a new `Memory` alone resets swap to as much again.
- **`pause` stops the container's processes with SIGSTOP** (rootless, there is no cgroup freezer to use), and `unpause` resumes them with SIGCONT. A process that waits for its children's stops can see it, which Docker's freezer hides. `stop`, `restart` and `rm -f` resume a paused container first.
- **Docker-in-Docker doesn't work:** `docker:dind` starts with `Privileged`, but its own daemon, rootless, has no `bridge` network to give its containers.

## Logs

- **Logs and attach keep stdout and stderr apart** for the containers the service created, as Docker's do. A container `ashrigg run -d` started has one log, all of it read as stdout.
- **Ashrigg's own notes after the start** (a health check's result, a port forward's warning) are in `ashrigg logs` but not in the API's `logs` and `attach`, which hold the container's output alone, as Docker's do. Notes from before the start (a lowered ulimit, why a start failed) are in both, and so is everything a `--snapshot` run prints.
- **A container's log can also hold Ashrigg's own warnings** from its run (`[run] warning: …`), beside the container's output.
- **A log line's time is when its piece of output reached the service's relay**, for `timestamps`, `since` and `until`: lines written in one piece share a time. A container started with `ashrigg run -d --snapshot` keeps no times.

## Files and copies

- **API containers are writable** unless the request sets `ReadonlyRootfs`, as Docker's are.
- **A copy into a container that isn't running waits for its start**, and goes into its writable layer then.
- **A copy into a container with a read-only root is refused**, even below a tmpfs or a volume (Docker allows a volume).
- **Volumes are the local driver's plain directories.** `docker volume create --opt` (a tmpfs, NFS or another device) and other drivers (`-d`) are refused, as `ashrigg volume create` refuses them; for a tmpfs, use `--tmpfs` or a `tmpfs` mount on the container instead.
- **A copy that can't be applied at the start** (a file where the tar needs a directory) stops the start, with the reason in the container's log, and is dropped.
- **Copies drop setuid and setgid bits and leave out device files.** The archive may be plain, gzip, xz or bzip2; zstd is refused by name.
- **A tar entry with a GNU long name or PAX header over 1 MiB is refused** ("the tar has a PAX header of N bytes, more than the 1048576 an extension header may hold"), as Docker's Go tar refuses it.
- **A copy into a running container whose target directory is replaced while it's copied** (by a link, say) is stopped: "… changed while it was copied into (it is now …): not copied".

## Images

- **`docker history` and `docker images` give a layer's compressed size**, as stored; Docker gives the unpacked size.
- **The docker CLI 29's `docker images` table** puts that under DISK USAGE and shows CONTENT SIZE as 0B: that column comes from API 1.47's per-manifest sizes, and the service speaks API 1.44.
- **`docker ps -s` and `inspect --size`** give a container's own files' bytes (`SizeRw`, the files `docker diff` lists) and, as its virtual size, those plus its image's stored size.
- **`docker diff` and `ps -s` count a file of the image over 64 MiB that the container copied up unchanged as changed** (kind 0), since its bytes aren't compared.
- **An image built by Ashrigg has no history in its config**, so `docker history` shows one line per layer, with no command.
- **`docker search` searches Docker Hub only**; a term naming another registry is refused.
- **An image without `Entrypoint` or `Cmd`** (a `docker import`ed one) runs the command given after it, as Docker's does; with none, `run` says to give one.

## Containers and the service

- **The engine version reads 25.0.0**, the Docker release that brought API 1.44, since clients compare it with Docker's. Ashrigg's own version is listed beside it.
- **An exec created just before the service exits when idle is lost**: the client gets a 404 for it. One made and never started is forgotten after 10 minutes, as Docker's are.
- **`docker stop` of a program that doesn't handle SIGTERM ends it at once, with 143.** A small init is PID 1 in every container (as with Docker's `--init`) and passes the signal on, so the program isn't PID 1 and dies of SIGTERM. Under Docker, such a program (`sleep`, `sh -c 'while …'`) is PID 1, ignores SIGTERM, and is killed after the stop timeout, with 137. The init passes each signal to the program's whole process group, as `tini -g` does, so a shell's children get it too: `kill -s USR1` of `sh -c 'trap … USR1; while true; do sleep 1; done'` runs the trap and also ends the `sleep` it was waiting on, which Docker's `kill` leaves alone.
- **`kill`, `stop`, `restart`, `pause`, `unpause` and `exec_*` events come only for the requests the service handled.** A container stopped or paused with `ashrigg stop` or `ashrigg pause` shows its `die` but no `stop` or `pause`. `docker stop` gives `die` and `stop` without Docker's `kill` before them, and `docker restart` gives `die`, `start` and `restart` without its `kill` and `stop`; a `die` the stream catches in the middle of a restart has no exit code. `health_status` comes for every container with a health check.
- **Image events are `pull`, `import` and `commit` only.** Docker also sends `tag`, `untag`, `delete`, `save`, `load` and `create`, and a container's `export` and `commit`. `docker images` and `docker image inspect` show the change; a tool that refreshes its image list on those events sees it at its next refresh.

Next: [what the service serves](api-service-endpoints.md), or back to the [overview](api-service.md).
