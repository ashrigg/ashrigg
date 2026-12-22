# Fix a problem

This page lists what Ashrigg prints when something goes wrong, grouped by
area, with the cause and what to change. The quoted messages are
Ashrigg's own text; `…` stands for the parts that depend on your project.
When a message names a fix, following it should change the outcome; if
one doesn't, that's a bug.

Start with `ashrigg doctor`:

```sh skip=reports on this host's setup
ashrigg doctor
```

It checks the OCI runtime (the program that starts containers, such as
crun or runc), user namespaces, subordinate IDs, slirp4netns, CRIU, the
store's free space and emulation for the other platform. It changes
nothing, and it exits 1 when something `run` needs is missing.

Then find your message by area:

- [Running a service](#running-a-service)
- [Setting up the container](#setting-up-the-container)
- [Downloads](#downloads)
- [Images and registries](#images-and-registries)
- [Build steps](#build-steps)
- [Python](#python) · [Node.js](#nodejs) · [Java and Kotlin](#java-and-kotlin) ·
  [Rust](#rust) · [Go](#go) · [Ruby](#ruby) · [.NET](#net) · [C and C++](#c-and-c)
- [Packages](#packages)
- [Compose](#compose)
- [Kubernetes](#kubernetes)
- [The API service](#the-api-service)

## Running a service

`run` reads the service's output. When the output shows one of these
causes, `run` adds a hint once the service exits.

### The service writes to a read-only root

```text
[run] hint: the root is read-only (--read-only or ASHRIGG_READ_ONLY, as `docker run --read-only`); --tmpfs PATH or --volume HOST:PATH give the service a place to write, and without --read-only it can write anywhere in the image but over its files directly in / larger than 1 MiB
```

**Cause:** under `--read-only` the service failed writing a file.

**Fix:** give it a place to write, or run without `--read-only`:

```sh skip=needs an image that writes to its root
ashrigg run --read-only --tmpfs /app/cache my-app:1
```

Known frameworks (Laravel, Symfony, CodeIgniter, Matomo, Grav, AbanteCart)
get their writable directories automatically, with a note.

### The service reaches for the network

```text
[run] hint: the service has no network (--net none, as `docker run --network none`; -p only publishes its ports): --net slirp4netns gives it outbound access, to a database or an API by its address or name, --net host the host's network (localhost included)
```

**Cause:** the service ran with `--net none` (or `ASHRIGG_NETWORK=none`)
and failed connecting to a database or an API.

**Fix:** run it with a network. `slirp4netns` is the default:

```sh skip=needs an image that uses the network
ashrigg run --net slirp4netns my-app:1
```

### No outbound network inside a container

```text
[run] warning: no outbound network for the service (this host has no /dev/net/tun, which slirp4netns needs; inside a Docker or Podman container (a dev container), start that container with --device /dev/net/tun); it runs as with --net none
```

**Cause:** Ashrigg itself runs in a container (a dev container, a CI
job's container) that has no `/dev/net/tun`, which the default network
needs.

**Fix:** start that container with `--device /dev/net/tun` (for a dev
container, in `runArgs`: [Dev containers](devcontainers.md)). Published
ports work without it.

### The service imports a devDependency

```text
[run] hint: the service imports tsyringe, which package.json lists in devDependencies, and the image has none (as `npm ci --omit=dev`): move it to dependencies, or keep it with `node: { keep_dev: [tsyringe] }` in ashrigg.yaml
```

**Cause:** a Node.js image has no devDependencies, as `npm ci
--omit=dev`, and the service imports one.

**Fix:** move the package to `dependencies`, or keep it in
`ashrigg.yaml`:

```yaml
node:
  keep_dev: [tsyringe]
```

### The service runs out of open files

```text
[run] hint: the service ran out of open files (its limit is 1024, with 524288 at most, as under Docker): --ulimit nofile=65536 raises it, as `docker run --ulimit`
```

**Cause:** the open-file limit is Docker's default, a soft 1024.

**Fix:**

```sh skip=needs an image that opens many files
ashrigg run --ulimit nofile=65536 my-app:1
```

### The service mounts a FUSE filesystem

```text
[run] hint: the service mounts a FUSE filesystem, which needs the host's /dev/fuse and the mount capability, as under Docker: --device /dev/fuse --cap-add SYS_ADMIN
```

**Cause:** a FUSE (user-space) filesystem needs the host's device and
the mount capability.

**Fix:**

```sh skip=needs an image that mounts FUSE
ashrigg run --device /dev/fuse --cap-add SYS_ADMIN my-app:1
```

### The service ends at once, on its own

```text
[run] note: the service exited after 0.4 s with code 0, running `/usr/local/bin/python3.12 /app/main.py`; if Ashrigg chose that command, the build's `entrypoint: …, chosen because …` line says why, and `entrypoint:` in ashrigg.yaml (or --entrypoint) starts another
```

**Cause:** a service whose image exposes a port exited within 5 s, with
no command or `--entrypoint` given. A file that defines an app without
serving it, or the wrong file of two, exits this way. There is no such
note for `run -d`, `compose up` or `--snapshot` runs.

**Fix:** name the program to start in `ashrigg.yaml`
([ashrigg.yaml](configuration.md)), or pass `--entrypoint`:

```yaml
entrypoint: app.py
```

### The program to start isn't in the image

```text
entrypoint not found: /app/server is not in the image (a name without a slash is looked for in PATH)
```

**Cause:** the image has no such program (exit code 127). When the file
is there, the message says instead that the interpreter its `#!` line
names, or the dynamic loader it was linked for (glibc's on an Alpine
image, say), is not. "entrypoint could not be executed" (exit code 126)
means a file that isn't executable.

**Fix:** correct `entrypoint:` in `ashrigg.yaml`, or pick a base that has
the interpreter or loader. Ashrigg's images keep their whole command in
the entrypoint, so `ashrigg run IMAGE sh` passes `sh` to the service; run
a shell with `--entrypoint sh`.

### A container stopped or removed while it started

```text
Error: Container web was stopped while it started (`ashrigg stop` or `kill`, or one through the API service); `ashrigg start -a web` starts it again
```

**Cause:** `ashrigg stop`, `kill` or `rm -f` (or the same through the API
service) reached the container before its command started, so `run -d`
or `start -a` exits with an error instead of the container's code. After
`rm -f` the message says "was removed while it started", and the
container is gone.

**Fix:** none is needed if you meant to stop it. Otherwise start it again
with `ashrigg start NAME`, or run it again after `rm -f`, and look for the
script or tool that stops it.

### Part of the image left the store while it started

```text
Error: A layer holding /app left the store while the root was planned; run again
```

**Cause:** while `run` or a build prepared the container's files, `gc`
removed one of the image's unpacked layers from the store, or its base
("The image's base left the store while the root was planned"). That
happens when the store is above its bound (`ASHRIGG_STORE_MAX_MIB`, 20480
by default) and a build or push started `gc` in the background, or when
`ashrigg gc --max-store-mib N` ran in another terminal. It stops rather
than start the service with some of its files missing.

**Fix:** run the same command again: it unpacks what was removed. If it
keeps happening, raise the bound (`ASHRIGG_STORE_MAX_MIB`) so the store
isn't trimmed while you work, and give it the disk space that needs (see
[the disk is full](#the-disk-is-full)).

### A connection to a published port is refused

```text
could not forward a connection to container port 3000: … (the container's PORT is 8080, and a service that reads it listens there: publish -p HOST:8080, or run with -e PORT=3000)
```

**Cause:** the service listens on another port than the one published.
Here the image sets `PORT`; otherwise the message names the ports the
service does listen on ("the service listens on 8080 instead").

**Fix:** publish the port the service listens on, or set `PORT`:

```sh skip=needs an image that sets PORT
ashrigg run -p 3000:8080 my-app:1
ashrigg run -p 3000:3000 -e PORT=3000 my-app:1
```

When the service has exited, the message says so: "a connection to
container port 3000 was refused: the container's service has ended
(`ashrigg logs` and `ashrigg ps -a` show why)".

### A host port can't be published

```text
Cannot publish 127.0.0.1:8080: the host port is in use, by another container's -p (`ashrigg ps` lists them) or a program on this host; publish another host port (-p OTHER:8080)
```

**Cause:** something else holds the host port. For a port below 1024 the
message says instead that "host ports below 1024 are privileged here
(net.ipv4.ip_unprivileged_port_start), and a rootless run can't bind
them".

**Fix:** publish another host port (`-p 8081:8080`, or `-p 8080:80` for
a privileged one), or let users bind low ports, as root:
`sysctl net.ipv4.ip_unprivileged_port_start=80`.

### A service that needs a GPU

```text
Ashrigg doesn't give containers GPUs yet: run GPU services with Docker or Podman (see https://ashrigg.com/docs/ashrigg/when-to-keep-docker#gpus)
```

**Cause:** `run --gpus`, compose's `gpus:` or device reservations, and the
API's `DeviceRequests` are refused.

**Fix:** run that service with Docker or Podman
([When to keep Docker](when-to-keep-docker.md)).

### Snapshot notes after an upgrade

```text
[snapshot] the CRIU kit in … is not as it was made: making it again
```

**Cause:** the kit `--snapshot` uses changed, once after an upgrade. If
it comes again, something changed the kit. "the snapshot hooks in …
changed since they were made: making them again" is the same for the
hooks. A capture that fills the disk falls back to serving without a
snapshot, with the full-disk hint (see [The disk is full](#the-disk-is-full)).

**Fix:** nothing, unless it repeats.

### A pulled snapshot isn't restored

```text
[run] warning: not restoring ghcr.io/org/app@sha256:…: it opens /app/data/db for reading and writing, which its user 1000 could not (owner 0, mode 644); capturing one here
[snapshot] warning: the pulled snapshot is not restored (it opens /proc/1/mem on the container's proc file system, which only the container's root could reopen for it); capturing here instead
```

**Cause:** a snapshot from `--snapshot-from` or `snapshot pull`, for a
service that doesn't run as root, opens or maps a file its user couldn't
open that way here, a name under `/proc` or `/sys` (or in `/dev`, other
than its standard devices), a path through a symbolic link, a Unix socket
with a name, a deleted file it would recreate as a link, a device or a
setuid file, a network socket of another user, a file lease, or a
descriptor a service doesn't usually hold (a raw or packet socket, a
terminal). Restoring it would hand the service what its user can't
reach, so the run captures a snapshot of its own instead. The check runs
at every restore, so a volume whose files changed can refuse a snapshot
that restored before.

**Fix:** capture the snapshot where the files have the same owners and
modes as where it restores (the same image, volumes made the same way),
or give the service's user the access the message names.

## Setting up the container

### Ubuntu refuses user namespaces

```text
kernel.apparmor_restrict_unprivileged_userns is 1 (Ubuntu's default) and ashrigg has no AppArmor profile, so its user namespaces and those of runtimes outside /usr/bin are denied; …
```

**Cause:** on Ubuntu 23.10 and later, AppArmor (the Linux security module
Ubuntu uses) restricts unprivileged user namespaces, and `ashrigg` has no
profile that allows them. The shipped profile covers `ashrigg` in
`/usr/bin`, `/usr/local/bin` and `/opt/ashrigg/bin`; for another path,
`install.sh` writes a profile for that path for root to load.

**Fix:** load the profile, `ashrigg.apparmor`, which each release
carries beside the binary ([Install](install.md)). Installing it needs
root:

```sh skip=needs root and the release's AppArmor profile
sudo install -m 644 ashrigg.apparmor /etc/apparmor.d/ashrigg
sudo apparmor_parser -r /etc/apparmor.d/ashrigg
```

In a Kubernetes pod on Ubuntu nodes, the message says "is 1 on this host
… and the AppArmor profile … does not allow user namespaces". Use a
Localhost `appArmorProfile`, a profile loaded on the nodes that allows
user namespaces ([Kubernetes](kubernetes.md)):

```yaml
securityContext:
  appArmorProfile: {type: Localhost, localhostProfile: ashrigg-build}
```

### Inside a dev container, or another Docker or Podman container

```text
the OCI runtime was refused setting up the container here; `ashrigg doctor` says what is missing. Inside a Docker or Podman container (a dev container), start that container with --security-opt seccomp=unconfined --security-opt apparmor=unconfined --security-opt systempaths=unconfined
```

**Cause:** the outer container's security settings refuse what the
runtime needs.

**Fix:** start the outer container with those settings. In
`devcontainer.json`:

```json
{
  "runArgs": [
    "--security-opt", "seccomp=unconfined",
    "--security-opt", "apparmor=unconfined",
    "--security-opt", "systempaths=unconfined"
  ]
}
```

Not every host needs all three: rootless Podman needs
`seccomp=unconfined` and `systempaths=unconfined`. See
[Dev containers](devcontainers.md).

### `exec` can't switch to the remote user

```text
Container app cannot run a command as node (1000:1000): its user namespace maps only UID 0 and GID 0, because newuidmap and newgidmap could not map your subordinate IDs when it was created. Install the uidmap package (shadow-utils on Fedora), restart `ashrigg system service` if it is running, and create the container again
```

**Cause:** the container was made without `newuidmap` and `newgidmap`, so
only one user ID exists in it.

**Fix:** install `uidmap` (`shadow-utils` on Fedora), restart the API
service if it runs, and create the container again. In VS Code, rebuild
the dev container.

### VS Code's WSL helper quits at once

VS Code's log says `unexpected end of parent stream` and no window opens on
the WSL folder.

**Cause:** an empty `known_hosts` file in the Windows user's `.ssh`
folder. This is VS Code's, not Ashrigg's.

**Fix:** add a comment line (`# known hosts`) to
`%USERPROFILE%\.ssh\known_hosts`, or remove the empty file.

### A user or group the image doesn't have

```text
unable to find user app: no matching entries in passwd file (the image's /etc/passwd)
```

**Cause:** `run -u`, `exec -u`, `--group-add` or `user:` in
`ashrigg.yaml` names a user or group the image doesn't have. The
message is Docker's.

**Fix:** a number works without an entry:

```sh skip=example user IDs
ashrigg run -u 1000:1000 my-app:1
```

Or add the user to the image with `users:` in `ashrigg.yaml`:

```yaml
users:
  - { name: app, uid: 1000 }
user: app
```

### `exec` prints only crun's `fail startup`

```text
fail startup
```

**Cause:** on kernels with 2025's `kill_seq` change, a shell whose
cgroup once had `cgroup.kill` written (by a supervisor that kept the
cgroup) can't fork into another cgroup, which is how crun starts an
`exec`.

**Fix:** `cat /proc/self/cgroup` names the cgroup. Run `ashrigg exec`
from a new cgroup: a new login, or a new scope:

```sh skip=needs a running container
systemd-run --user --scope ashrigg exec hello sh
```

### SELinux refuses `/proc`

```text
SELinux type container_t may not mount a new /proc; in a Kubernetes pod set `seLinuxOptions: {type: container_engine_t}` (`baseline` and `restricted` admit it), or run Podman or Docker with `--security-opt label=type:container_engine_t` …
```

**Cause:** on SELinux hosts (RKE2, Bottlerocket), a container labeled
`container_t` may not mount `/proc`.

**Fix:** in a Kubernetes pod, run with the type `container_engine_t`:

```yaml
securityContext:
  seLinuxOptions: {type: container_engine_t}
```

In a Podman or Docker container, add
`--security-opt label=type:container_engine_t`.

### Memory or CPU limits need the session bus

```text
the user's systemd manager runs, but there is no session bus, which crun needs to ask it for the container's cgroup ($XDG_RUNTIME_DIR/bus): install dbus-user-session (Debian, Ubuntu; dbus-daemon or dbus-broker's user units elsewhere) and log in again
```

**Cause:** `run -m`, `--cpus` and `docker update` need the user's
session bus to get a cgroup.

**Fix:** install the package the message names and log in again.

### The store can't be made

```text
Cannot create store directory /home/me/.cache/ashrigg (ASHRIGG_CACHE sets another)
```

**Cause:** the store's directory isn't writable, or is a file. `ashrigg
doctor` shows `MISSING store` then, as it does when no store directory
can be found (`HOME` unset).

**Fix:** set `ASHRIGG_CACHE` to a directory you can write.

### The disk is full

```text
Cannot store layer sha256:…: No space left on device
A disk is full: free space on it; `ashrigg gc` removes what the store no longer needs, and `ashrigg doctor` shows the store's free space
The store is at /home/you/.cache/ashrigg (ASHRIGG_CACHE moves it to another disk)
Builds unpack toolchains and keep targets in /var/tmp/ashrigg-* (ASHRIGG_RUST_TOOLCHAIN_DIR, ASHRIGG_CARGO_TARGET_DIR, ASHRIGG_ZIG_TOOLCHAIN_DIR and the other ASHRIGG_*_DIR variables move them to a disk)
```

**Cause:** the disk that holds the store, the output or the build
directories is full. The last two lines say where the store and the build
directories are.

**Fix:** free space; `ashrigg gc` removes what the store no longer uses,
and the toolchains and cargo targets no build used lately:

```sh skip=changes the store
ashrigg gc
```

### Removing the store gives `Permission denied`

```text
rm: cannot remove '/home/you/.cache/ashrigg/snapshots/derived/owned/…/app': Permission denied
```

**Cause:** some files in the store belong to an image's own users, which
are your [subordinate IDs](glossary.md#subordinate-ids) on the host, not
your account: a container's writable layer, and the copy of an image's
files owned by its non-root user. A plain `rm -rf` running as you can't
remove them.

**Fix:** let Ashrigg remove them first, then remove the directory:

```sh skip=removes the store
ashrigg ps -a                  # remove each container: ashrigg rm NAME
ashrigg gc --max-age-days 0
rm -rf ~/.cache/ashrigg
```

If a file still refuses, remove it as the subordinate IDs' owner:
`unshare --map-auto --map-root-user rm -rf ~/.cache/ashrigg` (util-linux
2.39 or later).

### Builds fill a small `/tmp` or `/var/tmp`

```text
ok      build dirs       /var/tmp/ashrigg-rust
note    build dirs       /var/tmp/ashrigg-rust: on a tmpfs of 3.0 GiB (memory), where a Rust or C/C++ build keeps 2-3 GB; ASHRIGG_RUST_TOOLCHAIN_DIR, …
```

**Cause:** Ashrigg keeps the Rust, zig and Go toolchains, cargo's targets
and unpacked crates at fixed paths below `/var/tmp/ashrigg-*` on Linux, the
same on every host so builds are the same everywhere. Where `/var/tmp` (or
the path a variable sets) is a tmpfs, they take memory, and a Rust or C/C++
build can run out of space. `ashrigg doctor` says when the tmpfs is under
8 GiB. Earlier versions used `/tmp/ashrigg-*`, a tmpfs on Debian 13 and
Fedora; `ashrigg gc` ages out what they left there.

**Fix:** point the variables at a disk:

```sh skip=example paths
export ASHRIGG_RUST_TOOLCHAIN_DIR=$HOME/ashrigg-dirs/rust
export ASHRIGG_CARGO_TARGET_DIR=$HOME/ashrigg-dirs/cargo
export ASHRIGG_ZIG_TOOLCHAIN_DIR=$HOME/ashrigg-dirs/zig
```

A path below your home can change what the build sees: Rust binaries may
record it, so their images differ from other hosts'.

### Other refusals at `run`

| Message | Cause and fix |
|---|---|
| `Invalid network alias …: a name with no space or control character` | The alias has a space or a control character; choose another. |
| `ASHRIGG_LICENSE is neither a licence (JSON, starting with {) nor a file's path …` | The variable holds something else, such as a truncated value; give the file's contents (as they are, or in base64), or its path. The value isn't printed. |
| `[network] warning: slirp4netns did not start with --enable-sandbox --enable-seccomp (…): starting it without them, …` | slirp4netns runs sandboxed, as rootless Podman's; this host can't start it so. The container still gets its network. |

## Downloads

### A download fails behind a company mirror

```text
Download failed: https://ziglang.org/download/0.13.0/zig-linux-x86_64-0.13.0.tar.xz (behind a mirror, set ASHRIGG_DOWNLOAD_MIRRORS="https://ziglang.org/=https://<mirror>/")
```

**Cause:** the network allows only a company mirror. Ashrigg reads the
configuration each language's own tools read, and sends every download
there. Ashrigg's own downloads (Debian and Ubuntu packages, Wolfi's
APKs, the zig compiler, slirp4netns, Composer) go through
`ASHRIGG_DOWNLOAD_MIRRORS`.

**Fix:** set the mirror the message names. `ASHRIGG_DOWNLOAD_MIRRORS`
takes space-separated `ORIGINAL=MIRROR` prefixes, each ending in `/`; a
mirror must be HTTPS:

```sh skip=needs a company mirror
export ASHRIGG_DOWNLOAD_MIRRORS="https://ziglang.org/=https://mirror.example.com/zig/"
```

For a language's packages, set that language's own tool setting (pip's,
npm's, Maven's and so on). Go's checksum database behind a mirror: see
[Go](#go). [Build behind a company mirror or proxy](mirrors.md) lists every setting.

### No host can be reached

```text
A host could not be reached (no network, DNS or a proxy): offline, a build or `run IMAGE` needs what it downloads in its store already (build or `ashrigg pull` once with the network, or carry in a store or an `ashrigg save` tar); behind a proxy, HTTPS_PROXY; through a company mirror, the language tools' own settings, ASHRIGG_DOWNLOAD_MIRRORS for Ashrigg's own downloads and registries.conf for images (see https://ashrigg.com/docs/ashrigg/mirrors)
```

**Cause:** no network, no DNS, or a proxy Ashrigg wasn't told of. A
download that gets no connection within 30 s says "no connection to HOST
within 30 s". After an image pull, whose message names the registry
mirror settings itself, the line starts "No host could be reached" and
stops after `HTTPS_PROXY`. A host that answered but has nothing listening
on that port says "The host refused the connection" instead: check the
address and port, and that the registry or mirror is running.

**Fix:** set `HTTPS_PROXY` (and `NO_PROXY`), which Ashrigg, uv, npm and
cargo read; for Maven and Gradle, see [Java and Kotlin](#java-and-kotlin).
Offline, build or `ashrigg pull` once with the network, or carry in a store
or an image saved with `ashrigg save` (`ashrigg load` reads it)
([Work behind a proxy or a mirror](install.md#work-behind-a-proxy-or-a-mirror)); for mirrors, see
[Build behind a company mirror or proxy](mirrors.md).

### A server answers with an odd status, or nothing

```text
Download failed: https://… answered HTTP 618, not a success, 5 times (…)
Download failed: https://…: objects.githubusercontent.com sent nothing for 300 s (…)
Download failed: https://…: the answer stopped before its end, 5 times
```

**Cause:** the server answered with a status that is neither a success
nor an error (GitHub's release CDN's 618 with a cut body), tried 5 times;
or it sent nothing for 300 s, which isn't tried again; or its answer
broke off partway every time it was asked. A server error (5xx) or a
"too many requests" (429) is also asked again a few times before the
download fails.
Nothing from a cut answer is kept. The file itself hasn't changed.

**Fix:** try again later.

### Credentials not sent to a host

```text
[credentials] warning: … not sent to repo.example.com: only the project names that host, and your credentials go only to hosts you name yourself; the request goes without them. If you trust repo.example.com, …add it to ASHRIGG_CREDENTIAL_HOSTS
```

**Cause:** your credentials (Maven servers, Gradle `credentials`, cargo
tokens, NuGet, `.npmrc` variables, `.netrc` logins) go only to hosts you
name in your own settings. A host only the project names gets the
request without them.

**Fix:** if you trust the host, add it to `ASHRIGG_CREDENTIAL_HOSTS`
(comma- or space-separated `host` or `host:port`). A bare host takes
credentials over HTTPS only; for a plain-HTTP server, name `host:port`
or an `http://` URL:

```sh skip=example host
export ASHRIGG_CREDENTIAL_HOSTS="repo.example.com"
```

## Images and registries

### A pull fails

```text
Cannot resolve ghcr.io/org/app:v1: ghcr.io has no such tag or repository (HTTP 404)
Cannot resolve ghcr.io/org/app:v1: ghcr.io refused access (HTTP 401): the repository does not exist, or it needs a login (`ashrigg login ghcr.io`)
```

**Cause:** the tag or repository doesn't exist, or it needs a login. "…
could not be reached" means no connection to the registry.

**Fix:** check the name, or log in:

```sh skip=needs registry credentials
ashrigg login ghcr.io
```

### Docker Hub's pull limit

```text
Cannot resolve docker.io/library/alpine:3.21: Docker Hub turned the request away for its pull limit (HTTP 429), which counts pulls without a login per address: log in (`ashrigg login docker.io`), pull through a mirror (registries.conf or daemon.json's registry-mirrors), or try again later
```

**Cause:** Docker Hub limits pulls without a login per IP address, so a
CI runner or a machine shared by several users meets the limit first.

**Fix:** log in with a Docker Hub account, whose limit is higher; or pull
through your company's mirror
([Build behind a company mirror or proxy](mirrors.md)); or wait for the
limit to reset.

```sh skip=needs registry credentials
ashrigg login docker.io
```

### A push fails

```text
ghcr.io refused the push, and no credentials for it are stored: run `ashrigg login ghcr.io`
```

**Cause:** the registry wants a login. Two other refusals: "… is a
path, not an image reference" (the reference comes first: `ashrigg push
REF [PATH]`), and "No image here: the store has no image named REF
… and .ashrigg/oci-layout is not in DIR" when no image in the store has
that name and the current directory has no build.

**Fix:** log in; or build in the directory you push from, or name the
project: `ashrigg push ghcr.io/org/app:v1 .`.

### An archive was cut short

```text
app.tar ends inside an entry: the archive was cut short (an interrupted save, copy or download); make it again
```

**Cause:** `load` read a tar that ends early; nothing is loaded.

**Fix:** make the archive again (`ashrigg save -o app.tar IMAGE`).

### A registry's certificate is accepted

```text
[tls] warning: registry.local's TLS certificate failed its check and was accepted, because … lists …: this holds for every port and service of registry.local, …
```

**Cause:** the host is listed in `insecure-registries`.

**Fix:** none needed if you meant it; otherwise remove the host from that
setting.

### A label is ignored

```text
[build] warning: labels: dev.ashrigg.… is ignored: labels under dev.ashrigg. are Ashrigg's own records of the build, which a project cannot set
```

**Cause:** `labels:` (or a Dockerfile's `LABEL`) uses Ashrigg's own
namespace. A base image's `dev.ashrigg.*` labels aren't copied either.

**Fix:** use another label name.

## Build steps

### `init` can't map a Dockerfile line

```text
passes --all-features, which init cannot map; list the features in rust.features in ashrigg.yaml
```

**Cause:** `ashrigg init` stops on a Dockerfile line it can't translate.
Its ledger lists every line as mapped or dropped, with the reason.

**Fix:** write what the message names in `ashrigg.yaml`:

```yaml
rust:
  features: [tls, metrics]
```

With no Dockerfile at all, `init` says "there is none here: a project
with its lockfile builds without one": run `ashrigg build`.

### The image differs from what the Dockerfile made

```text
what the image will differ in from the Dockerfile's, and how to keep it:
```

**Cause:** after the ledger, `init`, `build -f` and `compose up` list
differences from the Dockerfile's image, one line each: the start
command's arguments, `USER`, directory owners, `VOLUME`s, the port, the
language version and more.

**Fix:** each line names the `ashrigg.yaml` key that keeps what the
Dockerfile set, or says plainly that no key does. For a `VOLUME`:

```yaml
volumes: [/srv/data]
```

### `ashrigg lock` warns that the build would still refuse

```text
`ashrigg lock` has just written these files, so running it again won't change this
```

**Cause:** the lock ends by reading what it wrote with the build's own
readers, and finds the build would refuse. A build refusal that asks for
`ashrigg lock` gets the same note when the project's files are still as
the lock left them.

**Fix:** follow the cause the message gives, not the relock. Where it
names none, the message above it names what to change.

A second `ashrigg lock` in the same project waits for the first: "another
`ashrigg lock` is running in this project: waiting for it to finish".

### A tool's own error

```text
The compile found no header openssl/ssl.h. If a Debian package has it, `ashrigg lock` finds it in Debian's Contents index …
```

**Cause:** a build failed in javac, NuGet, Gradle, sqlx, or a C or C++
compiler. Ashrigg recognizes the common errors and adds the likely
cause below the tool's output.

**Fix:** do what the added cause says. For this header:

```yaml
build-packages: [libssl-dev]
```

### A project file changed during the build

```text
… changed during the build (edited or replaced); build again
```

**Cause:** a project file larger than 64 KiB is read when the image's
layer is written, not when the build starts. A file edited, replaced or
swapped for a link in between would make the image disagree with what
the build checked. "… changed while the project was read; build again"
is the same for a directory swapped for a link.

**Fix:** build again once nothing is writing to the project (an
editor's save, a watcher, a second build):

```sh skip=example project
ashrigg build .
```

An interrupted build or pull (Ctrl-C) leaves nothing a later build
needs; its partial download goes in the automatic cleanup an hour later.

### A file Ashrigg writes is a link

```text
.ashrigg/oci-layout is not a file (to …): Ashrigg writes the OCI layout … itself and follows no link there; remove it
```

**Cause:** Ashrigg follows no link where it writes its own files: under
`.ashrigg` ("… is a link (to …): Ashrigg keeps its own build files in
.ashrigg and follows no link there"), its lock and hash files, and a
project tool's lock that `lock` puts back.

**Fix:** remove the link and run the command again.

### A project file that isn't a file

```text
/home/me/app/go.mod is not a regular file
```

**Cause:** a build file, lock, `go.mod`, POM or `java.jar` is a FIFO, a
device or a link to one. Project files are read up to 64 MiB, jars up
to 2 GiB.

**Fix:** make it a regular file.

### A path outside the project

```text
Local package shared (../shared) resolves to /home/me/shared, outside /home/me/work/app, the top of the Git work tree that holds the project; a build reads nothing above it
```

**Cause:** a build reads nothing outside the Git work tree that holds
the project (outside Git: outside the project). The same message names
Python local packages and local wheels, `java.jar` and Java source
directories, Maven parent POMs and modules, protobuf sources, and .NET
project references and imports. A Git work tree whose top holds your
home directory (dotfiles kept with `git init ~`) doesn't count: then
the build reads only the project.

**Fix:** keep what the project uses in the same Git repository, or
inside the project.

### The project's directory must be writable

```text
Cannot make …/.ashrigg/native, where Ashrigg keeps this build's working files: the project's directory must be writable (build a writable copy of it)
```

**Cause:** Rust, C, C++ and cgo builds keep their objects in
`.ashrigg/native`. Python, Node.js, Ruby, Java and pure Go build from a
read-only checkout.

**Fix:** build a writable copy of the project.

### A build step can't read a file of your home

**Cause:** every confined build step sees an empty home directory,
offline too: a step that read `~/.npmrc` or another file of `~` no
longer sees it. A path the project's `env:` sets for a step (`GOPATH`,
`JAVA_HOME`, `PATH`) is seen there only inside the project or the store.

**Fix:** put the setting in the project, or pass it as an environment
variable the step lists (`build_env`); point such paths at a directory
of the project.

### `--require-sandbox` refuses a step

```text
python.build runs unconfined on this host (no user namespaces): --require-sandbox (ASHRIGG_REQUIRE_SANDBOX) refuses that, so it did not run. …
```

**Cause:** this host can't confine the step (no unprivileged user
namespaces; macOS and Windows natively), and `--require-sandbox` refuses
what can't be confined.

**Fix:** build where the sandbox works (`ashrigg doctor` names what this
host lacks), or leave the setting off to run the step with a warning.

### A step asks for Unix sockets

```text
this project's ashrigg.yaml sets node.build_unix_sockets: true, which lets node.build's code connect to the host's Unix sockets (the Docker socket, ssh-agent, gpg-agent). Ashrigg takes that only from you, not from the project: …
```

**Cause:** a project can't give its own build the host's sockets.

**Fix:** if you trust the project's build, pass `--allow-unix-sockets`
or set `ASHRIGG_ALLOW_UNIX_SOCKETS=1`:

```sh skip=needs a project with build_unix_sockets
ashrigg build --allow-unix-sockets
```

### A file over Ashrigg's size limits

```text
… unpacks to more than 2147483648 bytes
The base's /etc/passwd is … bytes, more than the 67108864 an account file may be here
```

**Cause:** Ashrigg bounds what it reads and unpacks, so a hostile or
broken file can't fill the disk or memory:

| What | Limit |
|---|---|
| A project file (a lock, a build file) | 64 MiB; jars 2 GiB |
| A base's `/etc/passwd`, `/etc/group`, shadow, `login.defs` and `/etc/skel` files | 64 MiB |
| A tar's PAX or GNU long-name header (layers, `docker cp`) | 1 MiB |
| A pinned tool download (trunk, Prisma's engines, PHP's) | 2 GiB |
| A git dependency | 1 GiB of files, 1,000,000 entries, 256 submodules |
| A C dependency's source archive, unpacked | 16 GiB |

The language sections below have their own.

**Fix:** none in Ashrigg: the file is larger than a build takes.

## Python

| Message | Cause and fix |
|---|---|
| `The build backend … asks for "…", which is not a requirement (an option or more than one line)` | At `lock`, a build backend's requirement looks like an option. Correct the backend's requirements. |
| `.python-version names the Python interpreter "./py" by path: uv would run it on this host, …` | `lock` runs no interpreter the project chooses. Name a version instead (`3.12`). |
| `[python] warning: the package index relay refused PATH: it is neither below the index's path (…) nor linked from a page of the index, …` | An sdist build asked the index's host for something the index doesn't list; that request goes without the index's credentials. |
| `[python] warning: the package index relay could not reach URL: …` | A networked sdist build reached a private index through the relay, and the request failed. Check the index's URL and the network. |
| `… redirected to …, plain HTTP on the same host and port, which would carry its credentials: not followed` | The index redirected from HTTPS to HTTP. Fix the index's URL or server. |
| `[python] warning: FILE names the tags …, which its .dist-info/WHEEL does not list (…)` | A wheel's file name claims other platforms than its contents. The build goes on; the next one asks the index again. |
| `…: the wheel its build made (…) is N bytes, more than a built wheel may be` | An sdist built a wheel over 2 GiB, packed or unpacked. |
| `… did not finish within 1200 s and was stopped` | Bytecode compilation gets 20 minutes. |

## Node.js

| Message | Cause and fix |
|---|---|
| `package-lock.json lockfileVersion 1 is not supported; regenerate it with npm >= 7 (lockfileVersion 2 or 3)` | Ashrigg reads each lockfile itself, never in part. Write it again: `npm install --package-lock-only`. [Lockfiles Ashrigg reads and writes](lockfiles.md) has the versions read. |
| `` package-lock.json is a link (to …): `ashrigg lock` writes this file itself and follows no link there; remove it `` | `lock` fills or upgrades entries of a lock that is a link (also `npm-shrinkwrap.json` and Yarn 1's `yarn.lock`). Remove the link. |
| `[node] warning: …'s install scripts failed in a tree of it and the N package(s) its dependencies lead to, and passed with every package of the lock, …` | A native addon's scripts use a package it doesn't declare. Declare it in the addon's `dependencies`. |
| `[node-build] node_modules changed since it was installed (an earlier build step wrote to it): installing it again from the lock` | A build script writes into `node_modules`, which costs the next build a fresh install. Write elsewhere. |
| `[credentials] warning: …` for a project `.npmrc` `registry=${VAR}` | A registry URL with a login (`${HTTPS_PROXY}` with a password) is ignored in a project's `.npmrc`. Set it in your own `~/.npmrc`. |

`node.build`'s tool caches inside `node_modules` (`.cache`, `.tmp`,
`.vite`, `.vite-temp`) are cleared before each build.

## Java and Kotlin

| Message | Cause and fix |
|---|---|
| `HTTPS_PROXY is set, but Maven does not read it: give the proxy in ~/.m2/settings.xml under <proxies> …` | Maven and Gradle don't read the proxy variables. Give Maven `<proxies>` in `~/.m2/settings.xml`, Gradle `systemProp.https.proxyHost` and `systemProp.https.proxyPort` in `~/.gradle/gradle.properties`, then lock again. |
| `java.classes has no ….class for the entrypoint …, though it has … (classes from an earlier build?)` | The classes directory is stale or the entrypoint is wrong. Build the classes again, or correct `entrypoint`. |
| `… is a symlink; application inputs must be regular files` | A Gradle source or resources root is a link. Use the directory itself. |
| `The build file's … has an unclosed string (…), which Ashrigg cannot read` | Close the string, or build the classes yourself and use `java.classes`. |
| `The build file passes kotlinc "…", which Ashrigg sets itself or does not support …` | `freeCompilerArgs` passes a compiler plugin or path Ashrigg chooses. Remove it, or use `java.classes`. |
| `the start script's class path names …, which is not a file of the distribution (a link is not followed)` | A Gradle distribution's class path must be its own files. |
| `Resource …: filtering it with the POM's properties makes more than 256 MiB` | A filtered Maven resource would grow past the limit. |
| `…'s Class-Path jars are more than 4 GiB together` | A runnable jar's `Class-Path` is too large. A Quarkus application is bounded at 4 GiB too. |

## Rust

| Message | Cause and fix |
|---|---|
| `This Rust project builds with the host's cargo, and there is no cargo on PATH: install Rust (rustup, https://rustup.rs) …` | Install Rust, or run `ashrigg lock`, which records stable's release in `rust-toolchain.lock.json` (commit it), or name a release in `rust-toolchain.toml`. |
| `rust-toolchain.toml names its toolchain by path (…): Ashrigg runs no compiler the project chooses on the host. …` | Name a release instead: `[toolchain] channel = "1.99.0"`. |
| `rust-toolchain.toml cannot be read (…): rustup would read it for the probes Ashrigg makes outside the sandbox, …` | Make it a small text file naming a release. `rust-toolchain` is read before `rust-toolchain.toml`, as rustup does. |
| `… names the cargo credential provider …: cargo would run it on this host, …` | A project's `.cargo/config.toml` names a credential provider. Name it in your own `~/.cargo/config.toml`, or use one of cargo's own (`cargo:token`, `cargo:libsecret` …). |

A `.crate` over 512 MiB, or unpacking to more than 2 GiB, is refused. A
project's `[registries.crates-io] index` is ignored: cargo reserves the
name.

## Go

```text
… sum.golang.org directly: no GOPROXY proxy serves sumdb/sum.golang.org; behind a mirror, set GOSUMDB="sum.golang.org https://MIRROR"
```

**Cause:** behind a mirror, the Go toolchain's checksum record comes
from a `GOPROXY` that proxies the checksum database, or from `GOSUMDB`.

**Fix:** set `GOSUMDB="sum.golang.org https://<mirror>"`. Go and cgo
steps that run `go generate` don't get your credentials: see
[C and C++](#c-and-c).

## Ruby

| Message | Cause and fix |
|---|---|
| `A compiled gem installed bin/…, which leads to …, outside its GEM_HOME` | A gem's install made a link out of its directory. Such a gem can't be built. |
| `The .gem's metadata.gz unpacks to more than 16777216 bytes` | A `.gem`'s metadata is over 16 MiB, or its `data.tar.gz` over 2 GiB. |

## .NET

| Message | Cause and fix |
|---|---|
| `The .NET build's input … resolves to …, outside …` | A project reference, `<Import>` or linked item leads outside the Git work tree. Keep a multi-project solution in one repository. |
| `The solution's application project resolves to …` | The application project is outside the directory built's Git work tree, or the `.sln` names it by absolute path. |

A NuGet package file over 2 GiB is refused.

## C and C++

### Credentials are left out of build steps

```text
[build] warning: … set here, but the project's configure, make, CMake and go.generate steps do not get the host's credentials (there is no setting that passes one in)
```

**Cause:** configure, make, CMake and `go generate` steps don't get
variables named like credentials (`TOKEN`, `SECRET`, `PASSWORD`,
`CREDENTIAL`, `API_KEY`, `PRIVATE_KEY`, `ACCESS_KEY`, `JWT`,
`CONNECTION_STRING`, the words `AUTH`, `KEY`, `PAT`, `SAS`), nor one
whose value is a URL with a password (`DATABASE_URL`).

**Fix:** none: the build must not need them. Steps with the network
also make no Unix sockets (no ssh or gpg agent).

### A step writes into `.git`

```text
Read-only file system
```

**Cause:** configure, make and CMake steps can't write the project's
`.git` or `.ashrigg`, only their temporary directory and CMake's build
directory there. They see an empty home directory too.

**Fix:** have the build write elsewhere; keep files it reads from `~` in
the project.

### Other C and C++ messages

| Message | Cause and fix |
|---|---|
| `c.cflags "-B…" would have the compiler load or run a program of the project's, …` | Flags that load plugins or programs (`-fplugin`, `-B`, `-wrapper`, `@file`, `-specs`, `--ld-path`) work only in a Makefile or CMake build, whose steps are confined. |
| `The built program … is a link to …, outside the project` | Only the project's own files go into the image. |
| `` vcpkg.lock.json names vcpkg's registry …, and this build takes … (ASHRIGG_VCPKG_REGISTRY or vcpkg's own): run `ashrigg lock` again `` | Lock and build must use the same registry setting. |
| `… is not on …'s default branch: the host serves it by its id …, but the repository does not hold it` | A `builtin-baseline` from a pull request or a fork. Use a commit of vcpkg's master or a release tag. |
| `A port asked for … after vcpkg's download step, and neither a locked port's files nor vcpkg's scripts name that SHA-512 with that host: not fetched` | A port downloads something nothing locked names. |
| `vcpkg's scripts at this baseline need a newer CMake than the host's: …` | Off x64, vcpkg runs the host's CMake; 2026's registry needs CMake 4.3 or later. Install it, or use an older baseline. |
| `[lock] warning: … download … has no URL_HASH …; it is pinned on first use …` | A CMake download without a SHA-256 or SHA-512 `URL_HASH` (MD5 and SHA-1 aren't checked) is pinned on first use; one over plain HTTP says so. Add `URL_HASH SHA256=…`. |

A shared library target is taken into the image (`/app/lib`) only when
CMake writes it inside the project.

## Packages

| Message | Cause and fix |
|---|---|
| `…: its hard links copy more than N MiB of its files; refused` | A `.deb`'s hard links would copy too much. |
| `APK data stream unpacks to more than 4294967296 bytes` | An Alpine or Wolfi package over 2 GiB, a `.PKGINFO` over 1 MiB, or data unpacking past 4 GiB. |
| `package-sources: …'s url "…" must be https://, with no credentials …` | Package sources are HTTPS; credentials go in APT's `auth.conf` or `.netrc`. |

## Compose

### A key Compose doesn't support

```text
`KEY` is not supported by ashrigg compose; remove it, or run this project with docker compose
```

**Cause:** `ashrigg compose` refuses a key it doesn't support, by name.

**Fix:** remove the key from `compose.yaml`, or run that project with
`docker compose`. See [Compose](compose.md) for the keys Ashrigg reads.

### A key that isn't a Compose key

```text
`imagee` is not a compose key; did you mean `image`?
```

**Cause:** the key is in no version of the Compose file format, usually
a typo. Docker Compose refuses it too.

**Fix:** correct the key's spelling; the message names the nearest one.

### Other Compose messages

| Message | Cause and fix |
|---|---|
| `` compose up is already running for this project (PID …); `ashrigg compose down` stops it `` | Two `up -d` at once. Wait, or bring it down. |
| `compose up is already running for this project (PID …), and web is not running with the file's settings now: …` | The file changed under a running project, or `--profile` named a service it hasn't started. `ashrigg compose down`, then `up -d` (with the profile). |
| `` External volume … not found: `ashrigg volume create …` makes it, or drop `external: true` `` | Make the volume first. |
| `` Volume … is in use by compose project …'s up (PID …; `ashrigg compose down` in DIR stops it) `` | A running `up` mounts the volume. Stop it first. |
| `${...} nests more than 32 deep in "…"` | Defaults nest at most 32 deep. |

## Kubernetes

| Message | Cause and fix |
|---|---|
| `the pod's image is not the one this snapshot was captured from (…)` | A restore pod runs another image than the one pushed with `--k8s-snapshot`; it starts normally, without the snapshot. Run the pushed image. |
| `the pod's settings differ from the capture's (NAMES): push --k8s-snapshot again` | The pod's variables differ from the capture's. Give both the same `--k8s-env-from` objects. |
| `the service made or changed files in … after it started, … bytes, more than a snapshot carries (…)` | Over 256 MiB of files made at start. Keep such data on a volume (a PersistentVolumeClaim). |
| `[snapshot] the snapshot's images could not be opened (…): the pod starts normally` | A restore pod couldn't open the sealed snapshot, for the reason given; it starts normally. |
| `The Secret … that keeps the sealed snapshots' keys is not in … (the chart makes it with cluster.snapshot.enabled: install it again)` | Install the chart again with `cluster.snapshot.enabled`. |
| `--k8s-manifest … is inside the project (…): …` | Name a path outside the project's directory. |
| `… did not answer within 120 s` | A `kubectl` call of `push --k8s-snapshot` hung, and fails rather than waiting forever ("… exited but kept its output open past …" is the same). |

See [Kubernetes](kubernetes.md), and
[Troubleshoot Ashrigg Cluster](cluster-troubleshooting.md) for Ashrigg
Cluster.

## The API service

| Message | Cause and fix |
|---|---|
| `… is buildx's BuildKit container, and Ashrigg's API service serves no BuildKit: build with the classic builder (DOCKER_BUILDKIT=0 docker build, …)` | Docker CLI 29 builds through buildx. Use `DOCKER_BUILDKIT=0 docker build` ([Build through the API service](api-service-build.md)). |
| `… became N bytes shorter while it was copied` | `docker cp` out of a file that shrank. A file that grows gets the size it had when the copy began. |
| `… changed while it was copied into (it is now …): not copied` | `docker cp` into a directory swapped for a link. |

Next: [When to keep Docker](when-to-keep-docker.md).
