# Run an image

This page runs a project, an image directory or a registry image on your
machine, in the foreground, in the background or as a systemd service.

`ashrigg run` runs a project, an OCI layout (an image directory, as
`build` writes it) or a registry image natively on Linux, with no daemon:

```sh check=service
ashrigg run -p 8080:8080 examples/python-hello
```

`-p 8080:8080` publishes the service's port 8080 on the host's
`127.0.0.1:8080`.

## Choose how the container runs

The service can write anywhere in the image's directories, into a layer of
the run's own that goes when it ends, as under Docker and Podman. It has
outbound network through slirp4netns, as under rootless Podman (Docker's own
bridge needs root): it reaches the internet and the host's addresses.

| Option | What it does | Example |
|---|---|---|
| `--read-only` | gives a read-only root, as `docker run --read-only` does; `ASHRIGG_READ_ONLY=1` makes that the default | `--read-only` |
| `--net none` | turns the network off, as `docker run --network none` does; `ASHRIGG_NETWORK=none` makes that the default | `--net none` |
| `--net NAME` | puts it on a network made with `ashrigg network create`, where its containers find each other by name | `--net backend` |
| `-v HOST:CONTAINER` | bind-mounts a host path, as `docker run -v` does (`-v NAME:/path` and `-v /path` are volumes, below) | `-v ./data:/data` |
| `--mount` | Docker's long form of `-v` and `--tmpfs`: `type=bind`, `volume` or `tmpfs`, with `readonly`, `volume-nocopy`, `bind-propagation`, `tmpfs-size`, `tmpfs-mode` | `--mount type=volume,source=data,target=/data` |
| `--verbose` | prints what the run prepares | `--verbose` |
| `-p` | publishes a port on the host's 127.0.0.1, unless it names an address | `-p 0.0.0.0:8080:8080` |
| `-P` | publishes every port the image exposes (and `--expose` adds) on a free port of 127.0.0.1; `ps` shows which | `-P` |
| `--publish-loopback=false` | leaves a service that listens only on the container's own loopback unpublished everywhere, as Docker's `-p`; `ASHRIGG_PUBLISH_LOOPBACK=false` does it for every run | `--publish-loopback=false` |

Before 1.0.0, `-v` meant `--verbose`. A `-v` that isn't a bind mount says
so, here for `ashrigg run -v alpine:3.21 true`:

```text
Error: -v alpine:3.21: not HOST:CONTAINER. hint: `ashrigg run -v` mounts a volume (HOST:CONTAINER), as `docker run -v` does; it was --verbose before, so write --verbose for that
```

A service that listens only on the container's own loopback (`127.0.0.1`
inside), which Docker's `-p` never reaches, is still reached through a
loopback host address, with a warning saying so. It is not reached through
a wider one, as under Docker.

A program that checks whether it runs in a container finds `/.dockerenv`, as
under Docker, and `/run/.containerenv`, as under Podman. Neither is there
under `--snapshot`, nor on a read-only `/run`.

## Keep data in a volume

A named volume keeps a service's data across containers, as Docker's does:

```sh
ashrigg run -d --name db -e POSTGRES_PASSWORD=secret -v pgdata:/var/lib/postgresql/data postgres:16
ashrigg volume ls
ashrigg rm -f db
ashrigg volume rm pgdata
```

- `-v NAME:/path` makes the volume on first use and fills it with the
  image's files at that path, unless `:nocopy` follows. The volumes are
  directories in the store.
- `-v /path` alone is an anonymous volume. The container keeps it across
  `restart`, and it stays after `rm`, as with Docker's `rm` without `-v`.
  `rm -v` removes it with the container, and so do `--rm` and a run in the
  foreground with no `--name`.
- `--volumes-from CONTAINER[:ro|:rw]` mounts another container's volumes
  and binds.

| Command | What it does |
| :--- | :--- |
| `volume create [NAME]` | makes a volume (`--label` too); prints its name |
| `volume ls` | lists them (`-q`, `--filter`, `--format`) |
| `volume inspect NAME` | prints a volume as JSON |
| `volume rm NAME` | removes it; a volume a container uses is refused |
| `volume prune` | removes the unused anonymous volumes (`-a`: every unused one; `-f`: without asking) |

## Run an image from a registry

`ashrigg pull` fetches an image into the store, Ashrigg's local cache of
images, without running it. Use it to warm a CI runner, or to prepare a
machine that will be offline. The image stays named there until
`ashrigg rmi`, and `run` starts it by that name without asking the
registry, short names included, as Docker runs a local image:

```sh
ashrigg pull redis:7
ashrigg images
ashrigg run -d --name cache redis:7
ashrigg stop cache
ashrigg rm cache
ashrigg rmi redis:7
```

`images` and `ps` print Docker's columns. The IDs they print (only those
with `-q`) work wherever a name does, for scripts that hand them to `rmi` or
`stop`. `ashrigg gc` keeps named images whatever their age.

An image the store hasn't got is pulled and named, as Docker's `run` does:

- A short name is Docker Hub's: `run alpine:3.20` is
  `docker.io/library/alpine:3.20`.
- `--pull always` asks the registry every time, and `--pull never` takes
  only the store's.
- A path of the same name (a project directory) comes first.
- `--platform` takes the host's only.

## Name, inspect and run your own image

`ashrigg build -t NAME` names its image the same way, as Docker's does.
Without `-t` the build is only its layout, `.ashrigg/oci-layout`.
`ashrigg tag` names a layout directory or another name, and
`ashrigg inspect` prints an image's configuration and digests as
`docker image inspect` does:

```sh check=project,service
ashrigg build -t my-app:1 .
ashrigg tag my-app:1 my-app:stable
ashrigg inspect --format '{{json .Config.ExposedPorts}}' my-app:1
ashrigg run -p 8080:8080 my-app:1
```

For a script, `--format '{{index .RepoDigests 0}}'` prints the image's first
digest reference.

## Move an image without a registry

For a machine with no registry, `ashrigg save` writes an image to a tar
that `docker load` reads too. `ashrigg load` reads `docker save`'s (Docker
25 and later, and the older format Podman's `docker-archive` writes):

```sh check=project
ashrigg save my-app:1 -o my-app.tar
ashrigg load -i my-app.tar
```

## Run it in the background

`-d` starts the container detached, and the usual commands manage it:

```sh
ashrigg run -d --name hello -p 8080:8080 examples/python-hello
ashrigg ps
ashrigg logs hello
ashrigg exec hello python3 -c 'print("hi")'
ashrigg inspect -f '{{.State.Running}}' hello
ashrigg stop hello
ashrigg rm hello
```

There is still no daemon: each detached container is supervised by its own
`ashrigg run` process.

`run -d` prints only the container's name, even for one that ended at once
(its output is in `logs`). A container that can't start shows why.
`create` makes one as `run -d` does, without starting it; `start` starts it,
or a stopped one again, its log continuing.

`rm`, `stop`, `kill`, `start` and `restart` take several names, as
Docker's do. A name that is gone, or a running one for `rm` without `-f`, is
reported, the others are still done, and the exit status is 1. `kill` sends
SIGKILL unless `-s` names another signal (`HUP`, `SIGHUP` or a number).
`logs` prints the container's stderr to stderr.

A detached container keeps what it wrote until `rm`. So `ashrigg restart
hello` (or `stop` and `restart`) finds its files again, as under Docker.
That includes the directories an image declares as volumes (`VOLUME` in
its Dockerfile, such as a database's data directory): they are on disk in
the container's layer, as Docker's anonymous volumes are, and a database
finds its data after a restart. A volume directory the image lacks is
created empty, owned by root, as Docker creates it. Under `--read-only` they are in memory
instead (tmpfs), empty at each start.
It also runs the image it was made from, as under Docker: a tag moved
since (`pull`, `tag`, `load`) changes nothing until you `rm` it and `run`
it again, and `--pull` applies at its first start only. A container made
from a project directory is built again at each start, so an edited
project starts from its new image; the restart says so.

A run in the foreground with `--name` is a container too, as under Docker.
`ps`, `logs` and `exec` find it while it runs, and it stays after it ends
until `rm` (or `--rm`); `restart` runs it again in the background.
Without `--name`, a foreground run keeps what the service writes (and the
image's volumes) in a directory on disk below `$TMPDIR`, or `/var/tmp`
when `TMPDIR` is unset, and removes it when the run ends; `ashrigg gc`
removes one a killed run left behind.

### Restart a container when it ends

`--restart always` (or `unless-stopped`, the same here, or `on-failure[:N]`)
starts a container again when it ends, after Docker's delay:

1. 100 ms before the first restart;
2. doubled each time, up to a minute;
3. back to 100 ms after a run of 10 s.

`stop`, `kill` and `rm -f` end it for good, until `start` or
`restart`. With no daemon, nothing starts it at boot: a service that should
come back after a reboot wants a systemd unit (see the next section).

### Stop a container

`stop` sends the container's stop signal, then `KILL` once the grace is
over, as Docker's does. The grace is `stop -t`'s, else
`run --stop-timeout`'s, else 10 s; `--stop-timeout` holds for a run in the
foreground too. The stop signal is, in order:

1. `stop -s`'s;
2. else `run --stop-signal SIGINT`'s;
3. else the image's (`stop-signal:` in `ashrigg.yaml`, Docker's
   `STOPSIGNAL`);
4. else SIGTERM.

### Check a container's health

An image with a health check (`healthcheck:`, Docker's `HEALTHCHECK`, with
`test`, `interval`, `timeout`, `start-period` and `retries`) has it run in
every detached container. `ps` shows `Up 5 seconds (healthy)`,
`(health: starting)` or `(unhealthy)`, and `ps --filter health=unhealthy`
lists the failing ones.

The check runs as the service's user (`-u`, the image's `USER`), in its
working directory and environment, as Docker's does. Its output is kept to
the first 4096 bytes, as Docker's.

| Option | What it does | Example |
|---|---|---|
| `--health-cmd` | the check, run by `/bin/sh -c` in the container, instead of the image's | `--health-cmd 'curl -f http://localhost:8080/'` |
| `--health-interval`, `--health-timeout`, `--health-start-period`, `--health-start-interval` | Go durations; under 1 ms is refused; without the flag, the image's, else Docker's default; 0 means Docker's default (30 s; the start period 0 s, its interval 5 s) | `--health-interval 5s` |
| `--health-retries` | failures in a row that make it unhealthy (3) | `--health-retries 5` |
| `--no-healthcheck` | runs no check | `--no-healthcheck` |

A health check doesn't run with `--snapshot`.

`init` writes a Dockerfile's `HEALTHCHECK` as `healthcheck:` with
`from-dockerfile: true`. Its command often needs a program (`curl` on a
slim base) that the Dockerfile's own `RUN` put there and the Ashrigg image
doesn't have, so the build keeps the check only where the image has the
program, and otherwise leaves it out with a warning naming it: a check
that can't run would leave the container unhealthy.

### Limit memory and CPU

| Option | What it does | Example |
|---|---|---|
| `--memory` | limits memory as Docker's does, and swap to as much again | `--memory 512m` |
| `--memory-swap` | memory and swap together (`-1`: no swap limit); needs `--memory`, and at least as much | `--memory-swap 1g` |
| `--cpus` | limits CPU as Docker's does | `--cpus 1.5` |
| `--cpu-shares` | weighs its CPU time against others' (1024 is the default) | `--cpu-shares 512` |
| `--cpuset-cpus` | the CPUs it may run on | `--cpuset-cpus 0-3` |
| `--pids-limit` | processes and threads it may have | `--pids-limit 200` |
| `--shm-size` | sizes `/dev/shm` (64m otherwise, as Docker's), for browsers and databases that keep shared memory there | `--shm-size 2g` |
| `--ulimit` | a resource limit; a hard limit above your own is lowered to it | `--ulimit nofile=4096` |
| `--env-file` | reads `KEY=VALUE` lines as Docker's does, values as written, with `-e` winning | `--env-file app.env` |

Docker's other cgroup flags work the same way: `--cpu-period`,
`--cpu-quota`, `--cpuset-mems`, `--memory-reservation`, `--blkio-weight`,
`--blkio-weight-device`, `--device-read-bps` and its kin, and
`--oom-score-adj`. `docker update` (or `ashrigg update`) changes them on a
running container that started with a limit, else from its next start.

Rootless, the container's cgroup (the kernel's unit for these limits) comes
from your user's systemd manager, as rootless Podman's does, and crun asks
it over your session bus. Where there is no manager (no login session and
no linger), no session bus (install `dbus-user-session` on Debian and
Ubuntu), or the controller isn't delegated, `run` says which and starts
without the limit.

The service sees its own cgroup, read-only, at `/sys/fs/cgroup`, as under
Docker on cgroup v2, so runtimes that size themselves by the limits read
`--memory` and `--cpus` there (the JVM's heap and thread counts, Go's
`GOMAXPROCS`). A `--snapshot` run and `--net host` don't have this view.

`--oom-kill-disable`, `--memory-swappiness` and `--kernel-memory` are taken
and not applied, as Docker warns on cgroup v2; `--cpu-rt-period`,
`--cpu-rt-runtime` and `--storage-opt` are refused, as Docker refuses them
there.

### Bound a container's log

A container's log is unbounded by default, as with Docker's `json-file`
driver. `--log-opt max-size=10m` bounds it the same way: when the next write
would take it past 10 MB it moves on to a new file, keeping
`--log-opt max-file=N` files (1 unless given). `logs` and `logs -f` read
across them.

| Option | What it does | Example |
|---|---|---|
| `--log-opt max-size=SIZE` | starts a new log file before one passes SIZE | `--log-opt max-size=10m` |
| `--log-opt max-file=N` | keeps N files (1 unless given) | `--log-opt max-file=3` |
| `ASHRIGG_LOG_MAX_SIZE`, `ASHRIGG_LOG_MAX_FILE` | in the environment of `run -d` or the API service, the bound for every container that names no size of its own, as `log-opts` in Docker's `daemon.json` | `ASHRIGG_LOG_MAX_SIZE=10m ASHRIGG_LOG_MAX_FILE=3` |

The variables are read when the container starts, so a `restart` from
another shell uses that shell's. Compose services take
`logging: { options: { max-size: 10m } }`. They share one `up.log`, so it's
bounded at the sum of their sizes, and only when every service has one.

A `run -d --snapshot` keeps its log unbounded, and says so.

`--log-driver json-file` and `local` are what Ashrigg keeps anyway. Another
of Docker's drivers (`journald`, `syslog`, `none`) keeps the log in the same
file, with a note, and `logs` reads it; an unknown driver is refused.

## Run it as a systemd service

`generate systemd` writes a user unit that keeps a service running, with
systemd as its supervisor: restarts, logs in the journal, and a start at
boot once lingering is on (`--install` says whether it is):

```sh skip=installs-a-unit
ashrigg generate systemd --install --restart always --name hello -- -p 8080:8080 examples/python-hello
systemctl --user enable --now ashrigg-hello
journalctl --user -u ashrigg-hello -f
```

`generate systemd --install` prints, when lingering is off:

```text
wrote /home/me/.config/systemd/user/ashrigg-hello.service
systemctl --user daemon-reload: done
start it now and at every login: systemctl --user enable --now ashrigg-hello
its output: journalctl --user -u ashrigg-hello -f
to start it at boot without a login: loginctl enable-linger me (usually allowed for your own user; otherwise an administrator's step)
```

Give `run`'s arguments after `--`, without `-d`. The unit runs `run` in the
foreground (`Type=notify`: it is ready once the container exists, or once
its health check passes). It names the binary by its path, so an upgrade in
place is used at the next start; `generate` again after moving it.

The service runs as a container named after the unit (`run --name NAME
--rm`), so `ashrigg ps`, `logs` and `exec NAME` find it while it runs, from
any shell, an ssh session too. What a killed run left behind is removed
before the next start. `Environment=` values keep `$` as written, and a
project path with a space works; a path with a newline or another control
character is refused.

`--compose` writes one for the compose project in the directory instead
(`compose up`, ready once every service has started). These are plain unit
files, not Quadlet, whose generator only root can install.

## Start faster from a process snapshot

`--snapshot` saves a snapshot of the service the first time it runs, once
it is idle and listening (after the warm-up requests, where there are any).
Later runs restore that snapshot instead of starting the runtime. It needs
crun and CRIU:

```sh check=service
ashrigg run --snapshot -p 8080:8080 examples/python-hello
```

Each restored copy gets fresh random state and the run's own settings. It
still shares with the snapshot its memory layout and the values the service
made before the snapshot was taken. The whole snapshot is loaded when it is
restored.

### Restore a snapshot on another host

A capture can also be restored on another host, such as a CI runner or the
machines you deploy to:

1. `ashrigg snapshot push KEY IMAGE` puts it in a registry beside the
   image. `run --snapshot --snapshot-push` does it as it captures, or, on a
   run that restores a capture an earlier run stored, pushes that one.
   Either way the image is a registry image named by tag: push it first
   (`ashrigg push REF .`).
2. `run --snapshot --snapshot-from REF@DIGEST` restores it elsewhere, by
   digest only.

A snapshot holds the service's memory, secrets included: push it to a
private repository with `--snapshot-repo`. It restores only on a CPU with
every feature the capturing one had. Where anything doesn't match, the run
captures its own instead of failing.

What must match: the image (by digest), the run's settings (published
ports, volumes' destinations, the environment), the user and groups a run
with a non-root `--user` starts as, the architecture, the same Ashrigg
release, a CRIU at least as new as the capture's, and the CPU features.

A service that isn't root and listens on a port needs CRIU 4.3 or later on
the capturing host. Its snapshot from an older CRIU is refused wherever it
is pulled, saying "an inet socket without its owner", and each host
captures its own.

A .NET image on Microsoft's runtime (a JIT app) starts without a snapshot,
with a warning saying why; a NativeAOT image snapshots.

## Know how `run` differs from Docker

`run` takes Docker's flags, and most behave as Docker's. These don't:

| Where | Ashrigg | Docker |
| :--- | :--- | :--- |
| `-p 8080:8080`, `-P` | publish on 127.0.0.1 unless the flag names an address | every address |
| `-p 8080` | host port 8080 | a random host port |
| The network | slirp4netns, as rootless Podman's: any user in the container binds any port and may `ping` | a root daemon's bridge |
| `--privileged` | every capability inside the container's user namespace and no seccomp profile; no host devices, never more than your own user's rights (rootless Podman's) | the host's devices and capabilities |
| `--cgroupns` | `private` on cgroup v2, as Docker's, but `host` with `--snapshot` or `--net host`; `host` shows no `/sys/fs/cgroup` | `private` on cgroup v2; `host` shows the host's cgroups |
| `--ipc`, `--uts`, `--pid` | `host` (and `--ipc none`, `private`, `shareable`); not `container:NAME`, and none with `--snapshot` | every mode |
| `/etc/mtab` | none, unless the image has one (Alpine's is a link to `/proc/mounts`); `df` and `mount` read `/proc` | a link to `/proc/mounts` in every container |
| Removing or renaming a whole top-level directory of the image (`/srv`, `mv /app /app.old`) | fails with `Resource busy`: each is mounted on its own. What is inside it can be removed | works |
| A file of the image's directly in `/` (`/entrypoint.sh`, `/config.yaml`) on a writable root | the container's own copy, as Docker's: written, replaced, removed, kept by `commit`; one larger than 1 MiB (a Go `/server`), or any such file in a dev container whose user's UID was updated, stays read-only (`Read-only file system`, or `Resource busy` for `rm`, `mv` and `sed -i`), and `cp` over it is refused, saying why | the container's own |
| A rename or hard link from one top-level directory to another (`/tmp/f` to `/srv/f`) on a writable root | fails with `Invalid cross-device link`, as between two file systems; `mv` copies instead. A program that renames into place itself should make its temporary file beside the target, which also works with a `tmpfs` `/tmp` | works |
| `run IMAGE sh` on an Ashrigg image | passes `sh` to the service, as the image keeps its whole command in `Entrypoint` (a note says so): use `--entrypoint sh IMAGE` | the same for such an image |
| `--gpus` | refused ([When to keep Docker](when-to-keep-docker.md#gpus)) | GPUs through the NVIDIA toolkit |
| `--restart always` | while the host is up; at boot only through a [systemd unit](#run-it-as-a-systemd-service) | the daemon starts it at boot |
| `--cgroup-parent`, `--device-cgroup-rule`, `--link-local-ip` | taken with a warning, not applied | applied |
| Image names | lower case: `run Alpine:3.20` is refused, asking `did you mean alpine:3.20?` | refused |
| `-v ./missing:/data` | refused, naming `mkdir -p` (a mistyped path mounts nothing) | creates an empty directory |
| `inspect` of a container `run` made | `HostConfig.NetworkMode` is `bridge` and `HostConfig.VolumesFrom` is empty, whatever `--network` and `--volumes-from` gave | as given (a container the [API service](api-service.md) made shows them as Docker's) |
| `export` or `commit` of a container with a bind or volume | leaves the mount's path out of the tar or image when the image hasn't it (a file bind to `/etc/app.conf` gives no `/etc/app.conf`) | an empty file or directory at the mount's path |
| `commit`, `diff` or `export` of a container that made a named pipe or device node (`mkfifo /fifo`) | refused, naming the file: remove it first | kept in the image or tar |
| A named pipe or device node in an image's layer | left out of the container: a rootless user can't make device nodes, and `/dev` is the container's own | in the container |
| `network disconnect` from one of two networks, through the [API service](api-service.md) | `HostConfig.NetworkMode` then names the network it is still on; off its last, it keeps its mode and can connect again | `NetworkMode` never changes |
| File capabilities and other extended attributes in an image's layers (`setcap`) | not on the container's files: `getcap` shows none, and `export` leaves them out. A pushed, tagged, saved or committed image keeps its layers' as they were. Every container has no-new-privileges unless `--security-opt no-new-privileges=false`, and file capabilities need that off; any user binds any port and may `ping` without them | on the container's files |
| `stop`, `kill` and Ctrl-C | the signal goes to the service's whole process group, as `tini -g` sends it: a shell script's children get it too | to the container's PID 1 only |
| `--network container:NAME`, then NAME renamed | its next start is refused, naming NAME: it joins by name | joins by ID, and keeps working |
| `/etc/hosts`, `/etc/hostname`, `/etc/resolv.conf` | the container's own, writable and written afresh at each start, as Docker's; read-only with `--read-only` and with `--snapshot` (a restore shares them) | writable unless `--read-only` |
| `--annotation run.oci.…` (also `org.criu.…`, `krun.…`, `module.wasm.image/variant`, `io.kubernetes.cri.container-type`) | refused, naming the key: these switch the container runtime's own settings (hooks, groups, the handler); compose's `annotations:` and the API service the same | passed to runc, which reads none of them |

`--detach-keys` and `--disable-content-trust` are taken and change
nothing; `run -q` leaves out the pull's lines, as Docker's does; `--userns` takes `host`, which a rootless run is anyway.
Container names are at most 250 characters. Images with zstd layers are
pulled and run; Ashrigg's own images stay gzip.

Docker's command names work too: `ashrigg container rm`, `image ls`,
`container prune` are `rm`, `images` and the rest. The commands beyond
`run` are listed in [When to keep Docker](when-to-keep-docker.md#what-ashrigg-covers-without-docker).

Next: [Push an image to a registry](push.md).
