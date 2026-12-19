# `ashrigg run`: run a container

`run` runs a project, a local OCI layout (an image directory, as `build`
writes it) or a registry image, in the foreground or in the background,
with no daemon. It takes Docker's `run` flags. This page lists every
option by task; [Run an image](../run.md) walks through them.

```sh
ashrigg run --rm alpine:3.21 echo hello
```

```text
hello
```

The image is pulled first if the store doesn't have it (its progress goes
to stderr). `--rm` leaves nothing behind; a run in the foreground without
`--name` doesn't either.

| Argument | What it does |
| :--- | :--- |
| `[TARGET]` | What to run: a project directory, an OCI layout, or an image (NAME[:TAG], NAME@sha256:DIGEST) [default: .ashrigg/oci-layout] |
| `[COMMAND]...` | Replace the image's command, as the arguments after the image in `docker run` (`run IMAGE CMD ARG...`, or after `--`): they follow the image's entrypoint, if any. Everything after the image is the command's, options included, as in `docker run`: `run`'s own options go before the image |

## Run in the foreground or the background

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg ps --format '{{.Names}}\t{{.Status}}'
```

```text
web
web	Up …
```

`-d` prints the container's name and returns once it runs; `ps`, `logs`,
`exec`, `stop` and `rm` manage it. See
[Run it in the background](../run.md#run-it-in-the-background).

| Option | What it does |
| :--- | :--- |
| `--help` | Print help (`-h` is --hostname, as Docker's) |
| `-d, --detach` | Run in the background (as `docker run -d`), returning once the container runs: `ashrigg logs NAME` shows its output, `ashrigg stop NAME` ends it, `ashrigg ps` lists it. With -t the container has a terminal of its own, as `docker run -dt` |
| `--name <NAME>` | The container's name (with -d, default: the image's name and six random hex digits). In the foreground too, as Docker's: `ps`, `logs`, `exec` and `stop` find it, and it stays after it ends until `rm` (or `--rm`) |
| `--rm` | Remove the container (its log too) when it ends by itself or through `stop`, as `docker run --rm`. A run in the foreground with no --name leaves nothing behind anyway |
| `-t, --tty` | Give the container a terminal (as `docker run -t`): our stdin, in raw mode when it is a terminal, and stdout are relayed to it, and its size follows ours |
| `-i, --interactive` | Keep stdin open and relay ours to the service (as `docker run -i`); without it the service reads end of file (-t relays stdin anyway). With -d, stdin stays open with nothing written to it, as Docker's |
| `-a, --attach <STREAM>` | Attach these streams only (repeatable: stdin, stdout, stderr), as `docker run -a`: the others are not shown (nor kept in a named run's log). Not with -d or --snapshot [possible values: stdin, stdout, stderr] |
| `--sig-proxy[=<SIG_PROXY>]` | Pass SIGINT, SIGTERM, SIGQUIT, SIGUSR1 and SIGUSR2 to the container, as Docker's default. `--sig-proxy=false`, as Docker's: Ctrl-C stops following its output and the container runs on (`ashrigg ps` lists it, `ashrigg stop` ends it). Not applied with -i or -t [default: true] [possible values: true, false] |
| `--detach-keys <KEYS>` | Taken, as `docker run --detach-keys`, and not needed: a run in the foreground never detaches on a key sequence (every key reaches the container; `run -d` and `attach` detach instead) |
| `--cidfile <FILE>` | Write the container's ID to FILE, as `docker run --cidfile` (a container's only: with -d or --name); FILE must not exist |
| `-q, --quiet` | Pull an image without the lines that say so, as Docker's `run -q` |
| `--verbose` | Print bundle preparation details to stderr (`-v` is --volume, as Docker's) |

`-h` is `--hostname`, as Docker's; `--help` prints the help. `-v` is
`--volume`, not `--verbose`.

`-v`'s SELinux relabel options (`z`, `Z`) and Docker Desktop's
consistency hints (`cached`, `delegated`, `consistent`) are taken and
change nothing: a rootless container has no label of its own for files
to match.

## Choose what runs

```sh
ashrigg run --rm -w /etc --entrypoint pwd alpine:3.21
```

```text
/etc
```

| Option | What it does |
| :--- | :--- |
| `--pull <POLICY>` | Of an image: when to pull it, as `docker run --pull`: `missing` (only when the store has no image of that name), `always`, or `never` (the store's, else an error) [default: missing] [possible values: missing, always, never] |
| `--platform <PLATFORM>` | The platform to run, as `docker run --platform`: the host's only (linux/amd64 or linux/arm64), which `run` starts natively |
| `--entrypoint <PROGRAM>` | Replace the image's entrypoint (as `docker run --entrypoint`: the image's command is dropped too unless a command follows the image; an empty value runs the command without an entrypoint) |
| `-w, --workdir <DIR>` | Working directory instead of the image's (an absolute path) |
| `--artifact <ARTIFACT>` | Of a project: package this executable (see `build --artifact`) instead of building it |
| `--materialize` | Unpack every layer into a private writable rootfs instead of mounting cached snapshots |
| `--bytecode <BYTECODE>` | Attach bytecode derived by the image's own Python interpreter (cached per base and layer) [default: true] [possible values: true, false] |
| `--jvm-aot <JVM_AOT>` | Attach a JVM AOT cache (JDK 25+; AppCDS on JDK 13-24) derived from a background training run of this exact deployment (requests --snapshot-warmup paths, default `/`) [default: true] [possible values: true, false] |
| `--init <INIT>` | Run a minimal injected init as PID 1 that relays signals and reaps zombies [default: true] [possible values: true, false] |
| `--runtime <RUNTIME>` | The OCI runtime, as `docker run --runtime`: runc (Docker's default) and crun run with crun, which Ashrigg uses; others (runsc, kata, nvidia) are refused, saying why |
| `--disable-content-trust[=<DISABLE_CONTENT_TRUST>]` | Taken as Docker's (true, its default: no content trust); every image Ashrigg pulls is checked against its digest [default: true] [possible values: true, false] |
| `--isolation <TECHNOLOGY>` | Taken as `docker run --isolation`: only `default`, as on Docker's Linux (hyperv and process are Windows containers') |
| `--rootless <ROOTLESS>` | Run in a user namespace mapped to the caller (`false` needs root) [default: true] [possible values: true, false] |

## Publish ports and join networks

```sh
ashrigg run -d --name site -p 18431:80 busybox httpd -f -p 80 -h /etc
curl -s -o /dev/null -w '%{http_code}\n' --retry 10 --retry-connrefused --retry-delay 1 http://127.0.0.1:18431/hostname
ashrigg rm -f site
```

```text
site
200
site
```

Unlike Docker, `-p` publishes on the host's 127.0.0.1 unless it names an
address (`-p 0.0.0.0:8080:8080`). The default network is slirp4netns, as
rootless Podman's; `--net NAME` joins a network made with
[`ashrigg network create`](network.md). See
[Choose how the container runs](../run.md#choose-how-the-container-runs).

| Option | What it does |
| :--- | :--- |
| `-p, --publish <PUBLISH>` | Publish a container port: [HOST_IP:]HOST_PORT[:CONTAINER_PORT][/udp] (repeatable; TCP unless /udp; the host IP defaults to 127.0.0.1; an empty or 0 HOST_PORT is a free one, `127.0.0.1::80`). Needs no privilege [alias: --port] |
| `-P, --publish-all` | Publish every port the image exposes (and --expose adds), each on a free host port of 127.0.0.1, as `docker run -P` (`ps` shows which) |
| `--expose <PORT>` | A container port to expose, PORT[-LAST][/udp] (repeatable), as `docker run --expose`: -P publishes it too |
| `--publish-loopback <PUBLISH_LOOPBACK>` | Publish a service that listens on the container's loopback only (127.0.0.1 inside), which Docker's -p doesn't reach: on a loopback host address only, with a warning. `false`, the strict setting, leaves it unpublished, as Docker's; ASHRIGG_PUBLISH_LOOPBACK=false makes that the default [default: true] [possible values: true, false] |
| `--net <NET>` | Network mode: `slirp4netns`, the default (private namespace with outbound access through a user-mode network helper, as rootless Podman's; no privilege. slirp4netns from PATH, else a pinned static release), `none` (isolated namespace, no network), `host`, or `network:NAME`, a user-defined network the Docker API service created (outbound access too; its containers find each other by name), or `container:NAME`, the network of the running container NAME (as Docker's: the same addresses and ports). As Docker's `--network`: a plain NAME is network:NAME, and `bridge` is slirp4netns. ASHRIGG_NETWORK=none makes `none` the default [alias: --network] |
| `--network-alias <NAME>` | With --net network:NAME: another name the network's other containers find this one by (repeatable, as `docker run --network-alias`) |
| `--link <NAME[:ALIAS]>` | With --net network:NAME: the container NAME is found here by ALIAS too (NAME without one), while it runs on one of this container's networks, as `docker run --link` (repeatable) |
| `--mac-address <[NETWORK=]MAC>` | With --net network:NAME: the MAC address of the container's interface on its first network, as `docker run --mac-address`; NETWORK=MAC for another of its networks (repeatable). Without one, an interface gets 02:42 and its IPv4 address |
| `--ip <[NETWORK=]ADDRESS>` | With --net network:NAME: the container's IPv4 address on its first network, as `docker run --ip`; NETWORK=ADDRESS for another of its networks (repeatable). Only on a network made with a subnet of its own |
| `--ip6 <[NETWORK=]ADDRESS>` | With --net network:NAME: the container's IPv6 address on its first network, as `docker run --ip6`; NETWORK=ADDRESS for another (repeatable). Only on a network with IPv6 |
| `--add-host <NAME:IP>` | Add a line to the container's /etc/hosts: NAME:IP (repeatable, as `docker run --add-host`); NAME:host-gateway is the host's address |
| `-h, --hostname <NAME>` | The container's host name (its UTS namespace, /etc/hostname and /etc/hosts), as `docker run --hostname`; else `ashrigg` |
| `--domainname <NAME>` | The container's NIS domain name (its UTS namespace's, which `domainname` prints), as `docker run --domainname` |
| `--dns <IP>` | A nameserver for the container's /etc/resolv.conf, instead of the host's (repeatable, as `docker run --dns`) |
| `--dns-search <DOMAIN>` | A search domain for /etc/resolv.conf, instead of the host's (repeatable; `.` for none), as `docker run --dns-search` |
| `--dns-option <OPTION>` | A resolver option for /etc/resolv.conf (`ndots:2`), instead of the host's (repeatable), as `docker run --dns-option` |
| `--link-local-ip <ADDRESS>` | Taken as `docker run --link-local-ip`, and not applied: the networks here give no link-local addresses (a warning) |

## Mount volumes and files

```sh
ashrigg run --rm -v notes:/data alpine:3.21 sh -c 'echo kept > /data/note'
ashrigg run --rm -v notes:/data:ro alpine:3.21 cat /data/note
ashrigg volume rm notes
```

```text
kept
notes
```

`-v NAME:/path` is a named volume, made on first use; `-v /path` alone an
anonymous one; `-v ./dir:/path` (a path starting with `/` or `.`) a bind
mount. See [Keep data in a volume](../run.md#keep-data-in-a-volume).

| Option | What it does |
| :--- | :--- |
| `-v, --volume <HOST:CONTAINER[:OPTIONS]>` | Bind-mount a host file or directory: HOST:CONTAINER[:OPTIONS] (repeatable; HOST is absolute or starts with `.`), as `docker run -v`; OPTIONS are ro or rw and a propagation (rshared, rslave, ...), comma-separated |
| `--mount <KEY=VALUE,...>` | Docker's long form of -v and --tmpfs (repeatable): type=bind,source=HOST,target=PATH[,readonly][,bind-propagation=P], type=volume,source=NAME,target=PATH[,readonly][,volume-nocopy] (the default type; with no source, an anonymous volume, as -v PATH), or type=tmpfs,target=PATH[,tmpfs-size=N][,tmpfs-mode=M] |
| `--volumes-from <CONTAINER[:ro\|:rw]>` | Mount the volumes and binds of another container (its -v and --mount volumes), as `docker run --volumes-from`: read-only with `:ro`, read-write with `:rw`, else as they are there; a path this run mounts itself keeps its own (repeatable) |
| `--tmpfs <PATH[:OPTIONS]>` | Mount a tmpfs at PATH[:OPTIONS] (repeatable; options as for Docker, for example size=64m). /tmp, /run and /var/tmp are tmpfs already. The path must exist in the image unless it is top-level |
| `--read-only` | A read-only root, as `docker run --read-only`: the service writes only to tmpfs at /run, /tmp and /var/tmp, the image's volumes and what --tmpfs and --volume give (and a known framework's own directories). By default the root is writable, as under Docker and Podman; ASHRIGG_READ_ONLY=1 makes this the default |
| `--read-only-tmpfs <READ_ONLY_TMPFS>` | With --read-only: tmpfs at /run, /tmp and /var/tmp (`false`: none, so nothing in the container is writable but what --tmpfs and --volume give), as Podman's --read-only-tmpfs [default: true] [possible values: true, false] |
| `--writable` | A writable root (the default, unless ASHRIGG_READ_ONLY is set): the service writes anywhere in the image's directories and adds top-level entries, into an overlay layer of this run's own, removed at exit; the image never changes. With --snapshot only where the kernel passes an overlay probe; given explicitly, a failed probe refuses instead of running read-only |
| `--device <HOST[:CONTAINER][:PERMISSIONS]>` | Give the service a host device, as `docker run --device` (repeatable; CONTAINER defaults to HOST and is under /dev). It is bind-mounted with read and write access: rootless, Ashrigg cannot limit a device's permissions |
| `--shm-size <BYTES>` | The size of /dev/shm, as `docker run --shm-size`: bytes, or with a unit (2g). The default is 64m, as Docker's |
| `--volume-driver <DRIVER>` | Taken as `docker run --volume-driver`: only `local`, Docker's default (volumes are directories in the store) |
| `--storage-opt <OPTION>` | Refused as Docker refuses it without overlay on XFS with project quotas: a container's writable layer has no size limit here |

## Set the environment and labels

```sh
ashrigg run --rm -e GREETING=hello -l team=web alpine:3.21 sh -c 'echo $GREETING'
```

```text
hello
```

| Option | What it does |
| :--- | :--- |
| `-e, --env <ENV>` | Extra environment variables (KEY=VALUE, or KEY for this shell's value, left out where it has none, as Docker's), overriding the image's |
| `--env-file <FILE>` | Read environment variables from FILE (repeatable), as `docker run --env-file`: KEY=VALUE lines taken as written (no quotes removed), KEY alone for this shell's value, blank lines and lines starting with `#` skipped. -e wins over it |
| `-l, --label <KEY=VALUE>` | A label on the container, KEY=VALUE (repeatable), as `docker run -l`: `ps --filter label=KEY[=VALUE]` finds it |
| `--label-file <FILE>` | Read labels from FILE (repeatable), as `docker run --label-file`: a KEY=VALUE line each, KEY alone for an empty value, blank lines and lines starting with `#` skipped. -l wins over it |
| `--annotation <KEY=VALUE>` | An annotation in the container's OCI config, KEY=VALUE (repeatable), as `docker run --annotation`; none under `run.oci.` (the runtime's own switches) |

## Limit memory, CPU and other resources

```sh
ashrigg run --rm --memory 256m --cpus 0.5 --ulimit nofile=512:512 alpine:3.21 sh -c 'ulimit -n'
```

```text
512
```

The cgroup limits need your user's systemd manager, as rootless Podman's
do: where there is none, `run` warns and starts without them. See
[Limit memory and CPU](../run.md#limit-memory-and-cpu).

| Option | What it does |
| :--- | :--- |
| `-m, --memory <BYTES>` | A memory limit, as `docker run --memory`: bytes, or with a unit (512m, 2g; at least 6m; swap as much again, as Docker's, unless --memory-swap says otherwise). Rootless, the container's cgroup comes from the user's systemd manager (as rootless Podman's); where there is none, or it has no memory controller, the run warns and goes on without the limit |
| `--memory-swap <BYTES>` | Memory and swap together, as `docker run --memory-swap` (-1: no swap limit); with --memory alone, as much swap again, as Docker's |
| `--memory-reservation <BYTES>` | Memory the container keeps under pressure, as `docker run --memory-reservation` (cgroup v2's memory.low; at most --memory) |
| `--cpus <CPUS>` | CPUs the container may use, as `docker run --cpus` (1.5: one and a half CPUs' time), under the same cgroup as --memory |
| `--cpu-shares <SHARES>` | The container's CPU weight against others, as `docker run --cpu-shares` (1024 is the default; 2 to 262144), under the same cgroup as --memory. No `-c`: `run IMAGE -c ...` gives the command its `-c`, as `python3 -c` and `sh -c` take it |
| `--cpu-period <MICROSECONDS>` | The CPU period in microseconds, as `docker run --cpu-period` (1000 to 1000000; 0: none), with --cpu-quota; not with --cpus |
| `--cpu-quota <MICROSECONDS>` | The CPU time per period in microseconds, as `docker run --cpu-quota` (at least 1000; 0 or -1: none; 50000 of the default 100000: half a CPU); not with --cpus |
| `--cpuset-cpus <CPUS>` | The CPUs the container may run on, as `docker run --cpuset-cpus` (0-3, 0,2), under the same cgroup as --memory |
| `--cpuset-mems <MEMS>` | The memory nodes it may use, as `docker run --cpuset-mems` (0-1, 0,1) |
| `--pids-limit <N>` | Processes and threads the container may have, as `docker run --pids-limit` (-1 or 0: no limit, the default), under the same cgroup as --memory |
| `--blkio-weight <WEIGHT>` | Its block I/O weight against other containers, as `docker run --blkio-weight` (10 to 1000; 0: none), under the same cgroup as --memory |
| `--blkio-weight-device <DEVICE:WEIGHT>` | A block device's I/O weight, as `docker run --blkio-weight-device` (DEVICE:WEIGHT, 10 to 1000; cgroup v2's io.weight) |
| `--device-read-bps <DEVICE:RATE>` | Limit reads from a block device, as `docker run --device-read-bps` (DEVICE:RATE, bytes a second: /dev/sda:1mb; cgroup v2's io.max) |
| `--device-write-bps <DEVICE:RATE>` | Limit writes to a block device, as `docker run --device-write-bps` |
| `--device-read-iops <DEVICE:RATE>` | Limit read operations a second on a block device, as `docker run --device-read-iops` (DEVICE:RATE) |
| `--device-write-iops <DEVICE:RATE>` | Limit write operations a second on a block device, as `docker run --device-write-iops` |
| `--ulimit <NAME=SOFT[:HARD]>` | A resource limit, as `docker run --ulimit`: NAME=SOFT[:HARD] (nofile, nproc, memlock, core, stack and the rest; -1 is unlimited). A hard limit above this user's is lowered to it, with a warning: a rootless container cannot raise it. The open-file limit is by default a soft 1024 and this shell's hard limit, as Docker's |
| `--oom-score-adj <N>` | The container's OOM score adjustment, as `docker run --oom-score-adj` (-1000 to 1000; higher: killed first). Rootless, one below Ashrigg's own is not applied, with a warning |
| `--oom-kill-disable` | Taken as `docker run --oom-kill-disable`, and not applied: cgroup v2 has no such setting, as Docker warns there too |
| `--memory-swappiness <N>` | Taken as `docker run --memory-swappiness` (0 to 100), and not applied: cgroup v2 has no such setting, as Docker warns there too |
| `--kernel-memory <BYTES>` | Taken as `docker run --kernel-memory`, and not applied: cgroup v2 has no kernel memory limit, as Docker warns there too |
| `--cgroup-parent <CGROUP>` | Taken as `docker run --cgroup-parent`, and not applied: a rootless container's cgroup comes from the user's systemd manager (a warning) |
| `--device-cgroup-rule <RULE>` | Taken as `docker run --device-cgroup-rule`, and not applied: a rootless container reaches only the devices --device gives it (a warning) |
| `--cpu-rt-period <MICROSECONDS>` | Refused as Docker refuses it on cgroup v2: no real-time CPU period |
| `--cpu-rt-runtime <MICROSECONDS>` | Refused as Docker refuses it on cgroup v2: no real-time CPU budget |

## Check the container's health

```sh
ashrigg run -d --name checked --health-cmd 'test -e /etc/hostname' --health-interval 1s alpine:3.21 sleep 300
sleep 3
ashrigg ps --format '{{.Names}}\t{{.Status}}' --filter name=checked
ashrigg rm -f checked
```

```text
checked
checked	Up … (healthy)
checked
```

Without `--health-cmd`, the image's own check (Docker's `HEALTHCHECK`)
runs. See [Check a container's health](../run.md#check-a-containers-health).

| Option | What it does |
| :--- | :--- |
| `--health-cmd <COMMAND>` | Check the service's health with this command, run inside the container by /bin/sh -c (as `docker run --health-cmd`); status changes are printed. Without it, the image's own health check (Docker's HEALTHCHECK) runs. Not with --snapshot |
| `--health-interval <DURATION>` | Time between health checks (Go durations: 30s, 1m30s) [default: the image's, else 30s] |
| `--health-timeout <DURATION>` | A health check running longer fails [default: the image's, else 30s] |
| `--health-retries <N>` | Failures in a row that make the service unhealthy [default: the image's, else 3] |
| `--health-start-period <DURATION>` | Failures in this time after the start do not count [default: the image's, else 0s] |
| `--health-start-interval <DURATION>` | Time between health checks during the start period [default: the image's, else 5s] |
| `--no-healthcheck` | Do not run the image's health check |

## Restart, stop and keep the log

```sh
ashrigg run -d --name flaky --restart on-failure:2 alpine:3.21 sh -c 'echo try; exit 1'
sleep 10
ashrigg logs flaky
ashrigg rm -f flaky
```

```text
flaky
try
try
try
flaky
```

`on-failure:2` ran it twice more after the first failure, after Docker's
delays. See [Restart a container when it ends](../run.md#restart-a-container-when-it-ends),
[Stop a container](../run.md#stop-a-container) and
[Bound a container's log](../run.md#bound-a-containers-log).

| Option | What it does |
| :--- | :--- |
| `--restart <POLICY>` | Start the container again when it ends, as `docker run --restart`: `no`, `always`, `unless-stopped` (the same here), `on-failure[:N]`, after Docker's delay (100 ms, doubled each time up to a minute). `stop`, `kill` and `rm` end it for good. A container's only: with -d or --name [default: no] |
| `--stop-signal <SIGNAL>` | The signal `stop` sends the container, as `docker run --stop-signal` (SIGINT, SIGQUIT, a number) [default: the image's STOPSIGNAL, else SIGTERM] |
| `--stop-timeout <SECONDS>` | Seconds `stop` and `restart` wait after the stop signal before SIGKILL, unless they are given -t (Docker's default is 10) |
| `--log-opt <KEY=VALUE>` | Bound the container's log as `docker run --log-opt` does with Docker's json-file driver: max-size=SIZE (10m, 512k) moves the log on to a new file when it would grow past SIZE, keeping max-file=N files (1 unless given). Unbounded unless asked; ASHRIGG_LOG_MAX_SIZE and ASHRIGG_LOG_MAX_FILE give the default. A container's only: with -d or --name |
| `--log-driver <DRIVER>` | Docker's log driver: json-file and local are what Ashrigg keeps; another of Docker's (journald, syslog, none, ...) keeps the log in the same file, with a note; an unknown one is refused, as Docker's |

## Start from a process snapshot

```sh skip=needs crun and CRIU, and a service that becomes ready
ashrigg run --snapshot -p 8080:8080 examples/python-hello
```

The first run captures the service once it is ready; later runs restore
it. See [Snapshots](../snapshots.md).

| Option | What it does |
| :--- | :--- |
| `--snapshot` | Restore a snapshot of the service, saved by the first run once the service was ready and idle. Each restored copy starts from the service's memory at that moment, with fresh random state for Python services (random, tempfile, OpenSSL, numpy) and Node.js services (OpenSSL, randomUUID/randomInt caches, Math.random) before it serves, but the same hash seed and any secret made before the snapshot was saved. Requires crun and CRIU |
| `--snapshot-warmup <PATH>` | With --snapshot: request this URL path once the service is ready and before the snapshot is saved, so restores skip first-request work (repeatable). Java and Node.js services default to `/` (any HTTP answer counts); `none` disables |
| `--snapshot-from <REF@DIGEST>` | With --snapshot: restore the snapshot another host pushed (`ashrigg snapshot push`), named by digest (registry/repository@sha256:...), when none is stored here. It must have been captured from this image with the same settings, on a CPU whose features this host has, and with this CRIU or an older one; otherwise the run captures its own |
| `--snapshot-push` | With --snapshot: push the snapshot this run captures (or the one it restores, stored by an earlier run) beside its image (named registry/repository:tag), as `ashrigg snapshot push` does, while the service serves; it prints the digest --snapshot-from takes. Anyone who can pull the repository can read the snapshot, and with it the service's memory |
| `--snapshot-repo <REGISTRY/REPOSITORY>` | With --snapshot-push: push the snapshot to this repository (registry/repository) instead of the image's, for tighter access than the image's, such as a private repository beside a public image |
| `--snapshot-env <NAME=VALUE>` | With --snapshot: an environment variable (NAME=VALUE, repeatable) whose value is not part of the snapshot key, so instances restored from one snapshot can differ in it. The capture run starts with it; in a restore, Python and Node.js services see the restoring run's value before their `after_restore` hooks run (what the service derived from it before the snapshot was saved keeps the saved value). Restores also find the values in /.ashrigg/env/environ |

## Users, capabilities and namespaces

```sh
ashrigg run --rm --read-only --cap-drop ALL -u 1000:1000 alpine:3.21 sh -c 'id; touch /x 2>/dev/null || echo read-only'
```

```text
uid=1000 gid=1000 groups=1000
read-only
```

The container runs in a user namespace mapped to your own user: its root
is you, and no option gives it more than your user's rights.

| Option | What it does |
| :--- | :--- |
| `-u, --user <USER>` | Run as this user instead of the image's: NAME, UID, NAME:GROUP or UID:GID (as `docker run --user`; names from the image's /etc/passwd) |
| `--group-add <GROUP>` | Add a supplementary group to the container's process: a GID, or a name from the image's /etc/group (as `docker run --group-add`) |
| `--umask <UMASK>` | The process's umask, octal (as `docker run --umask`: 0027) |
| `--cap-add <CAPABILITY>` | Add a capability to Docker's default set (repeatable; NET_ADMIN or CAP_NET_ADMIN, ALL). Capabilities act inside the container's user namespace only |
| `--cap-drop <CAPABILITY>` | Drop a capability from the set (repeatable; ALL drops every one not added) |
| `--privileged` | As rootless Podman's --privileged: every capability (inside the container's user namespace) and no seccomp profile, the same as --cap-add ALL --security-opt seccomp=unconfined; no host devices, and never more than your own user's rights. `ASHRIGG_REFUSE_PRIVILEGED=1` refuses all three |
| `--security-opt <OPTION>` | seccomp=unconfined: no seccomp profile (by default Docker's, as Docker applies it; not with --snapshot: a snapshot can't be saved under a filter). no-new-privileges=false: setuid programs (sudo) work, raising a process to the container's root only, your own user outside it; with a warning, and not with --snapshot. Every container has no-new-privileges otherwise |
| `--sysctl <KEY=VALUE>` | A kernel setting of the container's own namespaces, as `docker run --sysctl` (repeatable): net.* (not with --net host or another container's network), kernel.shm*, kernel.msg*, kernel.sem, fs.mqueue.* |
| `--userns <MODE>` | The user namespace, as `docker run --userns`: only host, which is what a rootless run has anyway (the container's root is your own user, its other users your subordinate IDs, as rootless Podman's) |
| `--ipc <MODE>` | The IPC namespace, as `docker run --ipc`: host (the host's, with its /dev/shm), private or shareable (the container's own, the default), or none (the container's own, with no /dev/shm) |
| `--pid <MODE>` | The PID namespace, as `docker run --pid`: host (the host's processes, its /proc) |
| `--uts <MODE>` | The UTS namespace, as `docker run --uts`: host (the host's name) |
| `--cgroupns <MODE>` | The cgroup namespace, as `docker run --cgroupns`: private (a namespace of its own, rooted at its cgroup, which it sees read-only at /sys/fs/cgroup; the default on cgroup v2, as Docker's, but with --snapshot or --net host) or host (the container sees its cgroup's path as the host names it, and no /sys/fs/cgroup) [possible values: host, private] |
| `--use-api-socket` | Mount Ashrigg's API socket at /var/run/docker.sock, as `docker run --use-api-socket` mounts Docker's (`ashrigg system service` serves it; registry credentials are not copied in) |

## Clean up

```sh
ashrigg rm -f web
ashrigg rmi alpine:3.21 busybox >/dev/null
```

```text
web
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``The name web is in use by a running container: `ashrigg rm -f web` removes it, or give another --name`` | A container holds the name (running, or stopped: `ashrigg rm web`). Remove it, or pick another `--name`. Exit status 125, as Docker's. |
| `No path nosuch:1 here, and no image docker.io/library/nosuch:1 (run takes a project directory, an OCI layout, or an image)` | TARGET is neither a directory nor an image the registry has; the cause below it says why the pull failed (no such repository, a login needed: `ashrigg login`). |
| `[run] warning: -it, but stdin is not a terminal: …` | Input is piped into `run -it`: the container still gets a terminal, which echoes the input back and ends lines in CRLF. Docker refuses this; Ashrigg warns and runs. Drop `-t` for piped input (`-i` alone). |
| `No path ./app here: run takes a project directory, …` | A path TARGET (`./app`, `/srv/app`) that isn't there; `f.txt is a file, not a directory: …` for a file. Name the project's directory. |
| `ashrigg-init: entrypoint not found: bash is not in the image (a name without a slash is looked for in PATH)` | The image has no such program (Alpine and BusyBox images have `sh`); exit status 127. |
| `Invalid port "99999" in "99999:80": a port is a number up to 65535` | `-p` takes [HOST_IP:]HOST_PORT[:CONTAINER_PORT][/udp], ports up to 65535. |
| `Volume source ./data does not exist: create it first (mkdir -p ./data), or fix the path` | `-v HOST:PATH` names a host path that isn't there. Docker's `-v` would create an empty directory; Ashrigg refuses, so a mistyped path doesn't mount an empty one. |
| `touch: /x: Read-only file system` | The root is read-only (`--read-only`, `ASHRIGG_READ_ONLY`): `--tmpfs PATH` or `-v` give the service a place to write, as the hint after it says. |

[Know how `run` differs from Docker](../run.md#know-how-run-differs-from-docker)
lists the flags that behave differently.

Related: [Run an image](../run.md), [`ashrigg ps`](ps.md),
[`ashrigg logs`](logs.md), [`ashrigg stop`](stop.md),
[`ashrigg network`](network.md).
