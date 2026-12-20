# Use the Docker API service on Windows and macOS

**Ashrigg for Windows is coming soon.** It isn't in this release.

This page shows how the [Docker API service](api-service.md) works on Windows, where it serves a named pipe into WSL 2, and on macOS, where it serves a socket into Ashrigg's VM.

```powershell skip=Windows only
ashrigg.exe system service
docker version
```

```text
[service] Docker API on \\.\pipe\docker_engine (DOCKER_HOST=npipe:////./pipe/docker_engine)
[service] \\.\pipe\docker_engine is Docker's own pipe, free here, so clients find it with no DOCKER_HOST; to leave it to Docker, serve npipe:////./pipe/ashrigg_engine
```

## Use the service on Windows

`ashrigg.exe system service` serves Docker's own pipe, `\\.\pipe\docker_engine`, when no Docker serves it, as Podman's machine does. The `docker` CLI and Testcontainers then find it with no `DOCKER_HOST`. Start it as above, and run `docker version` in another terminal.

### Run it beside Docker

Where Docker (Docker Desktop, or Docker Engine for Windows containers) already serves `docker_engine`, the service says so and serves `\\.\pipe\ashrigg_engine` beside it, so both can be installed:

```text
[service] Docker API on \\.\pipe\ashrigg_engine (DOCKER_HOST=npipe:////./pipe/ashrigg_engine)
[service] \\.\pipe\docker_engine is served already (by Docker, or another service), so this one serves \\.\pipe\ashrigg_engine
```

Point clients at that pipe:

```powershell skip=Windows only
$env:DOCKER_HOST = "npipe:////./pipe/ashrigg_engine"
docker version
```

Starting the service while Docker Desktop is stopped takes its pipe, and Docker Desktop can't start until the service stops. To leave the pipe to Docker, give the other one: `ashrigg.exe system service npipe:////./pipe/ashrigg_engine`.

Two clients to know about:

- **testcontainers-node 12** only reaches `docker_engine`: it reads `npipe:////./pipe/NAME` as `//pipe/NAME` and falls back to Docker's pipe. So beside Docker it talks to Docker, not to Ashrigg.
- **A bind of the pipe itself** (`//./pipe/NAME`, as testcontainers-go mounts it for Ryuk, Testcontainers' cleanup container) is taken as the engine's socket in WSL.

### Where containers run on Windows

The service runs in WSL 2, in the distribution `ashrigg.exe run` uses. As for `run`, that distribution is set up on first use: it needs WSL 2 itself (from an administrator prompt, `wsl --install --no-distribution`, then restart), and the first use creates a WSL distribution named `ashrigg` under `%LOCALAPPDATA%\ashrigg\wsl`, once.

- **No listener in WSL.** The pipe only carries the connections there: nothing listens inside WSL and no TCP port is opened.
- **Bind mounts.** Bind mounts given as Windows paths (`-v C:\Users\me\app:/app`, `\\wsl$\ashrigg\...`) are taken as WSL mounts them (`/mnt/c/Users/me/app`), as `run`'s are. Inspect shows them that way.
- **Published ports.** Ports, TCP and UDP, listen on Windows itself at the address the container's port binds (`127.0.0.1` unless the request names another). The service carries their connections into WSL over the same stream, and a container's ports listen before `start` answers.

### Keep it running on Windows

It stays up until you stop it (Ctrl-C, or closing its terminal): Windows has no socket activation, and `--time` and `--install` don't apply. To have it at logon, start it from a Task Scheduler task.

Stopping it stops nothing else: containers keep running in WSL, and the next start sees them.

## Use the service on macOS

`ashrigg system service` serves `~/.ashrigg/run/docker.sock` (or the `unix:///path` you give). It carries each connection into Ashrigg's VM, which it starts first if it isn't running ([install](install.md#install-on-macos)), as Windows' pipe carries them into WSL.

Start it, then in another terminal:

```sh skip=macOS only
export DOCKER_HOST=unix://$HOME/.ashrigg/run/docker.sock
docker version
```

Checked on a Mac this way:

- `docker version`, a container with a fixed and with a random published port, and a bind from `$TMPDIR` read and written;
- testcontainers-node with Ryuk;
- the calls of VS Code's container client, and `devcontainer up` ([Dev containers](devcontainers.md));
- launchd's agent: started by a connection, gone once idle, and started again by the next one.

### Bind mounts and ports on macOS

| What | How it behaves |
|---|---|
| Your home directory, `/private/var/folders`, `/var/folders` | The VM shares them at their own paths, so bind mounts from them need no translation. `/private/var/folders` is where `$TMPDIR` is, and Testcontainers' files with it. |
| The same with `ASHRIGG_VM_HOME=read-only` | The home is shared read-only but for the project's directories, and of the temporary folders only your `$TMPDIR` ([Security](api-service-security.md#share-only-the-project-with-the-macs-vm)). |
| A bind from anywhere else (`/tmp`, `/Volumes`) | Isn't in the VM, and fails. |
| A bind of the socket itself, or of `/var/run/docker.sock` | Taken as the engine's socket in the VM (Ryuk). |
| Published ports | Listen on the Mac itself, as on Windows. |

As on Linux, it exits after `--time` seconds (5 by default) with no connection. It doesn't exit while a container's port is published, since those listeners are its own.

### Start it on demand with launchd

launchd, macOS's service manager, can listen on the socket and start the service at the first connection, as the systemd socket unit does on Linux:

```sh skip=macOS only
ashrigg system service --install
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/dev.ashrigg.api-service.plist
```

`--install` writes that user agent (launchd loads it at every login), with `--time` and the strict settings you give it ([Security](api-service-security.md)). Its output goes to `~/.ashrigg/run/service.log`.

The agent keeps the `ASHRIGG_CACHE`, `XDG_CACHE_HOME` and `ASHRIGG_VM*` settings of the shell that ran `--install`, since launchd gives its agents none of a shell's. Install it again after changing them.

Over SSH, with no one logged in at the Mac, `gui/` has no session to load it into. Mark the agent for the background session, then load it there:

```sh skip=macOS only
plutil -insert LimitLoadToSessionType -string Background ~/Library/LaunchAgents/dev.ashrigg.api-service.plist
launchctl bootstrap user/$(id -u) ~/Library/LaunchAgents/dev.ashrigg.api-service.plist
```

To change it:

1. Unload it: `launchctl bootout gui/$(id -u)/dev.ashrigg.api-service`.
2. Install it again with `ashrigg system service --install` and your new settings.
3. Load it again with `launchctl bootstrap`, as above.

Next: [Security](api-service-security.md), or [clients that work](api-service-clients.md).
