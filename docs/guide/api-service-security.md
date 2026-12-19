# Secure the Docker API service

This page explains who can use the [Docker API service](api-service.md)'s socket, and the settings that make it stricter than Docker. The last sections cover what every container gets, and two strict settings beyond the service: for builds, and for the Mac's VM.

```sh skip=changes the user's systemd units
ashrigg system service --install --refuse-privileged
```

This installs the socket unit with privileged containers refused. Each setting is described below.

## Who can use the socket

Whoever can connect to the socket can do what you can with Ashrigg: run containers, read their logs and exec in them. That's how Docker's and rootless Podman's sockets work too.

The socket is yours alone:

- It's created 0600 in a 0700 directory, and the service checks every connection's user ID.
- There's no TCP listener.
- On Windows the pipe admits only your user and SYSTEM, and only local clients.

Mounting the socket into a container hands that container the same rights. Testcontainers' Ryuk (its cleanup container) gets it that way, as it does under Docker.

## Choose stricter settings

The service matches Docker by default, with the stricter choice as a setting:

| Option | What it does | Example |
|---|---|---|
| `--refuse-privileged` | Refuses privileged containers and execs (and `CapAdd: ["ALL"]` or `seccomp=unconfined`, which give the same) with a 403 that says why. | `ashrigg system service --install --refuse-privileged` |
| `--no-new-privileges` | Gives every container and exec no-new-privileges, so setuid programs such as `sudo` gain nothing in them. | `ashrigg system service --no-new-privileges` |
| `--publish-loopback=false` | Never publishes a container's service that listens on its loopback only (`127.0.0.1` inside), as Docker's port bindings never reach it. | `ashrigg system service --publish-loopback=false` |
| `--isolate-default-network` | Keeps each container that names no network in a network namespace of its own, with outbound access and no address the others reach (Docker's `icc=false`, roughly). | `ashrigg system service --isolate-default-network` |
| `ASHRIGG_NETWORK=none` | Gives every container no network unless it asks for one. | `ASHRIGG_NETWORK=none ashrigg system service` |
| `ASHRIGG_LOG_MAX_SIZE`, `ASHRIGG_LOG_MAX_FILE` | Bound every container's log that names no size of its own. | `ASHRIGG_LOG_MAX_SIZE=10m ASHRIGG_LOG_MAX_FILE=3 ashrigg system service` |

On macOS, `--install` keeps the strict settings you give it ([launchd](api-service-windows-macos.md#start-it-on-demand-with-launchd)).

## Refuse privileged containers

`--refuse-privileged` refuses `docker run --privileged` and `HostConfig.Privileged` with a 403, and so `CapAdd: ["ALL"]` and `seccomp=unconfined`, which give a container the same:

```sh skip=needs a running API service
docker run --rm --privileged alpine:3.21 true
```

```text
docker: Error response from daemon: A privileged container is refused (Privileged, or CapAdd ALL or seccomp=unconfined, which give the same): this API service runs with --refuse-privileged (or ASHRIGG_REFUSE_PRIVILEGED). For Testcontainers' Ryuk, set ryuk.container.privileged=false in ~/.testcontainers.properties (or TESTCONTAINERS_RYUK_CONTAINER_PRIVILEGED=false; Python's is TESTCONTAINERS_RYUK_PRIVILEGED=false); otherwise drop them from the request, or start the service without that setting
```

What privileged means here is on [How it differs from Docker](api-service-differences.md#privileges-and-limits).

1. Testcontainers for Java starts Ryuk privileged unless `ryuk.container.privileged=false` is in `~/.testcontainers.properties` (or `TESTCONTAINERS_RYUK_CONTAINER_PRIVILEGED=false`; Python's is `TESTCONTAINERS_RYUK_PRIVILEGED=false`). Set it before you turn this on.
2. For the socket unit, install it with the flag: `ashrigg system service --install --refuse-privileged`.

`ashrigg run` and `ashrigg compose` refuse the same three when `ASHRIGG_REFUSE_PRIVILEGED=1` is set, before anything starts, and `ashrigg exec` refuses `--privileged`. An API service started with it set refuses as with `--refuse-privileged`. In compose, those are `privileged: true`, `cap_add: [ALL]` and `security_opt: [seccomp:unconfined]`:

```sh skip=a refusal
ASHRIGG_REFUSE_PRIVILEGED=1 ashrigg run --rm --privileged alpine:3.21 true
```

```text
Error: --privileged is refused: ASHRIGG_REFUSE_PRIVILEGED is set, which refuses a privileged container (--privileged, or --cap-add ALL or --security-opt seccomp=unconfined, which give the same). …
```

## Turn on no-new-privileges for every container

By default a container has no-new-privileges only when its request asks (`docker run --security-opt no-new-privileges`), as on Docker, so a dev container's `sudo` works. Even then, a setuid program raises a process only to the container's root, which is your own user outside it: never the host's root.

`ashrigg run`, `ashrigg compose` and builds keep no-new-privileges on whatever this says. `ashrigg run --security-opt no-new-privileges=false` turns it off for one container, with a warning. `ashrigg doctor` and `docker info` show the setting.

## Keep loopback-only services unpublished

By default a service on the container's loopback is reached from a loopback host address only (the 127.0.0.1 a binding with no `HostIp` gets), with a warning that Docker wouldn't reach it. It's never reached from a wider one (`HostIp` `0.0.0.0`, a LAN address, `::`), as on Docker.

`--publish-loopback=false` turns that off. `ashrigg run --publish-loopback=false`, or `ASHRIGG_PUBLISH_LOOPBACK=false` in the environment, does the same for `run` and `compose`.

## Isolate containers on the default network

By default, containers that name no network share the `bridge` network, as on Docker. `--isolate-default-network` gives each one a network namespace of its own instead.

## Give containers no network unless they ask

`ashrigg run` and API containers have outbound access by default, as under Docker and rootless Podman. With `ASHRIGG_NETWORK=none` set in the service's (and your shell's) environment:

- `run` with no `--net` gets only loopback, as `--net none`, and so does a request with no `NetworkMode`.
- A container that names a network (`bridge` included) still gets it.

## Bound container logs

`ASHRIGG_LOG_MAX_SIZE=10m` (and `ASHRIGG_LOG_MAX_FILE=3`) in the service's environment bounds every container's log that names no size of its own, as `log-opts` in Docker's `daemon.json`. Unset, a log grows until `rm`, as under Docker's default `json-file` driver.

A request's `HostConfig.LogConfig.Config` (`max-size`, `max-file`) bounds its own. The `local` driver's defaults (20m in 5 files) apply when a request names it. See [Run an image](run.md#bound-a-containers-log).

## Publish ports on every interface

Published ports bind 127.0.0.1 when a request gives no `HostIp`, where Docker binds every interface. That's the default already, since it costs no compatibility for local clients. Give `HostIp` `0.0.0.0` (`-p 0.0.0.0:8080:80`) to publish on every interface.

## What every container gets

These hold whatever the settings say:

- Each API container, and any container with `CAP_SYS_ADMIN` (`--privileged`, `--cap-add SYS_ADMIN`), gets its own copies of the files Ashrigg shares between containers (`/etc/hosts`, the init) and read-only overlays of the shared directories, so remounting them writable changes nothing another container sees.
- A privileged exec into an `ashrigg run` container started without `SYS_ADMIN` gets every capability but that one.
- A container on the host's network (`--net host`) sees the host's `/sys` read-only, `/sys/fs/cgroup` included.
- slirp4netns, which gives a container its outbound network, runs sandboxed (`--enable-sandbox --enable-seccomp`, as rootless Podman runs it). Where it can't start so, it starts without them, with a warning that a flaw in its network stack would then run as you.

## Refuse build steps that can't be confined

A build step that runs a project's own code (a CMake configure, a build script, the Kotlin compiler) runs in Ashrigg's sandbox. On a host that can't give it one (no unprivileged user namespaces; macOS and Windows natively), it runs unconfined, with a warning. `--require-sandbox`, a flag of every command, or `ASHRIGG_REQUIRE_SANDBOX=1`, refuses it instead:

```sh skip=needs a host without unprivileged user namespaces
ASHRIGG_REQUIRE_SANDBOX=1 ashrigg build
```

```text
… on this host (…): --require-sandbox (ASHRIGG_REQUIRE_SANDBOX) refuses that, so it did not run. Build where Ashrigg's sandbox works (`ashrigg doctor` names what this host lacks), or leave the setting off to run it with a warning …
```

Under the setting, a step whose empty home directory can't be made is refused too ("a build step (…) would see your home directory …").

`ashrigg lock` runs the ecosystem's tool on this host, so it refuses a project's `.cargo/config.toml` (in the project or above it in its Git work tree) that names a cargo credential provider other than cargo's own, or a `credential-alias`: cargo would run that program here. Name the provider in your own `~/.cargo/config.toml`.

## Share only the project with the Mac's VM

On macOS the VM shares your home directory read-write, as Docker Desktop shares `/Users`. `ASHRIGG_VM_HOME=read-only` shares it read-only, with only the project writable:

```sh skip=macOS only
export ASHRIGG_VM_HOME=read-only
cd ~/src/my-app
ashrigg run .
```

| What | In the VM |
|---|---|
| The project's top-level directories (of the Git work tree the command runs in) | writable |
| The project's `.git` and top-level files | read-only |
| A top-level directory made after the VM started | read-only until `ashrigg vm stop` |
| The rest of the home, binds from it included | read-only |
| The temporary folders | only your `$TMPDIR` (`…/T/`), not all of `/private/var/folders` |

A command in another project, or with the other setting, while the VM runs is refused with "… Stop it with `ashrigg vm stop` …", since the VM's shares are set when it starts.

Next: [clients that work](api-service-clients.md).
