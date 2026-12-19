# Use Ashrigg with dev containers

This page covers two separate uses: running Ashrigg inside a dev
container, and building a dev container's image with Ashrigg.

A dev container is a development environment in a container, described by
`.devcontainer/devcontainer.json` and used by VS Code, the `devcontainer`
CLI, GitHub Codespaces and DevPod. Inside one, `ashrigg doctor` says what
works there, and why not:

```sh skip=needs-a-dev-container
ashrigg doctor
ashrigg init && ashrigg build
ashrigg run -p 8080:8080
```

## Run Ashrigg inside a dev container

1. Add the Ashrigg Feature to `.devcontainer/devcontainer.json`. (A
   Feature is an install script a dev container runs when it is built.)

   ```json
   {
     "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
     "features": {
       "./ashrigg": {}
     }
   }
   ```

   The Feature installs the release binary (checked against `SHA256SUMS`),
   CRIU where the distribution has it, and the three security settings
   `run` needs inside a container.
2. Until the Feature is published, copy `devcontainer-features/src/ashrigg/`
   from the `ashrigg/ashrigg` repository to `.devcontainer/ashrigg/`.
3. Rebuild the container, then run the commands above in it.

`init`, `lock`, `build` and `push` need nothing more than the binary; only
`run` needs the settings. `ashrigg doctor` says what works in that
container, and why not.

### Set the three security settings by hand

Without the Feature, add the settings as `runArgs` in
`devcontainer.json`. They loosen the dev container's own confinement, not
the host's: the dev container still runs as its user, with no added
capabilities, and the containers Ashrigg starts inside it get
Ashrigg's usual seccomp profile, masked paths and read-only root.

```json
{
  "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
  "runArgs": [
    "--security-opt", "seccomp=unconfined",
    "--security-opt", "apparmor=unconfined",
    "--security-opt", "systempaths=unconfined"
  ]
}
```

| Option | What it does | Example |
| :--- | :--- | :--- |
| `seccomp=unconfined` | Lifts Docker's default seccomp profile, which refuses `unshare` (user namespaces) and `keyctl` | `--security-opt seccomp=unconfined` |
| `apparmor=unconfined` | Lifts Docker's `docker-default` AppArmor profile, which denies every mount | `--security-opt apparmor=unconfined` |
| `systempaths=unconfined` | Unmasks the parts of `/proc` Docker hides, without which the kernel refuses a new `/proc` in a user namespace | `--security-opt systempaths=unconfined` |

Under rootless Podman, `seccomp=unconfined` and `systempaths=unconfined`
were enough. When a setting is missing, `run` names the settings in its
hint ([Troubleshooting](troubleshooting.md)). The same `devcontainer.json`
works in GitHub Codespaces, which passes `runArgs` to its Docker, and in
DevPod.

### Give `run`'s services outbound network

Docker and Podman don't give a dev container `/dev/net/tun`, which
`run`'s default network needs. Without it, a service runs with no outbound network, as
with `--net none`, and `run` warns:

```text
[run] warning: no outbound network for the service (this host has no /dev/net/tun, which slirp4netns needs; inside a Docker or Podman container (a dev container), start that container with --device /dev/net/tun); it runs as with --net none
```

Add the device to `runArgs` beside the three settings (the Feature can't
add it for you):

```json
{
  "runArgs": [
    "--security-opt", "seccomp=unconfined",
    "--security-opt", "apparmor=unconfined",
    "--security-opt", "systempaths=unconfined",
    "--device", "/dev/net/tun"
  ]
}
```

Published ports (`-p`) work either way; only the service's own
connections out need the device.

## Build the dev container's image with Ashrigg

A dev container's Dockerfile is often a base image and `apt-get install`
lines. `ashrigg init` turns that into `runtime: base`, with the base
pinned by digest and the packages locked:

```sh check=project:devcontainer-app,registry
cd .devcontainer
ashrigg init && ashrigg lock
ashrigg push ghcr.io/my-org/devcontainer:1 .
```

The `ashrigg.yaml` that `init` writes looks like this:

```yaml
app: node-java
runtime: base
base: mcr.microsoft.com/devcontainers/javascript-node@sha256:375f1ba34dab874ae487acb0b2bb3e9fd1b67fe3ea6e80c16e35713487f47c6a
packages: [gdb, clang-format, openjdk-21-jdk, maven]
```

Then point `devcontainer.json`'s `"image":` at the pushed image. VS Code,
the `devcontainer` CLI and Codespaces use it unchanged, and Features are
still applied on top of it when the container starts.

### Keep `sudo` working

The packages' layers leave set-id bits out (the file mode bits that let a
program such as `sudo` run with its owner's rights), with a warning listing
each file:

```text
[packages] warning: /usr/bin/sudo is set-id (4755) in its package; the layer leaves set-id bits out
```

So `sudo` installed through `packages:` (or a translated
`apt-get install sudo`) doesn't elevate in this image. A dev container
whose user needs `sudo` keeps it from the base image: the
`mcr.microsoft.com/devcontainers/*` bases have it, and the base image's own
set-id bits are kept. The same goes for `docker build` through the API
service, whose `apt-get install` lines become `packages:` too.

## Run dev containers with no Docker

The `devcontainer` CLI drives the `docker` command, and that command can
talk to `ashrigg system service` through `DOCKER_HOST`
([The Docker API service](api-service.md)).

This was checked once on Linux, on 2026-11-22, with devcontainer CLI
0.90.0 and the docker CLI 29.9.2:

- A `devcontainer.json` naming an `"image":` came up with
  `devcontainer up` and ran its `postCreateCommand`.
- `devcontainer exec` ran in it, with the workspace shared both ways.
- A second `up` found the same container.

On a Mac, through the service's socket into Ashrigg's VM, `devcontainer up`
and the calls VS Code's container client makes passed too
([On macOS](api-service-windows-macos.md#use-the-service-on-macos)).

On Linux, or in a WSL distribution of your own, install the `uidmap`
package (`shadow-utils` on Fedora) before you start the service. Without
it, a container can't switch to a non-root remote user, and `exec` says
so. If you install it while the service runs, restart the service,
then create the container again (in VS Code, rebuild the dev container).

### When the remote user's UID differs from yours

On Linux, the CLI's default `updateRemoteUserUID` changes the container
user's ID to yours, and this works. The service recognizes the small image
the CLI builds to change the UID, and makes the change itself without
running its `RUN` line. The workspace's files stay yours outside, and are
the remote user's inside (checked once, 2026-11-25: `node:22-alpine` with
`devcontainer up`, and `typescript-node:22` with the CLI's own
Dockerfile).

The first container of such an image unpacks the image once more, with its
files' owners:

| Measure (4-vCPU machine, 2026-11-29, 3 runs) | Time |
| :--- | :--- |
| Unpacking `javascript-node:22` with one Feature | 14 to 15 s |
| The whole cold `devcontainer up`, median | 62.1 s |
| The same with Docker's classic builder, base image already local | 119.1 s |

Later containers of the same image share that tree and start in about a
second. `ashrigg gc` removes it once no container has used it for its
age limit.

From Windows, the CLI leaves this step out, since its host isn't Linux.
The service takes it itself for a dev container whose remote user isn't
root: the remote user gets your user ID in WSL. A Windows folder's files,
which WSL gives your user, are then the remote user's inside, so `npm ci`
and other commands that change file modes work there.
`"updateRemoteUserUID": false` in `devcontainer.json` turns this off.

Where another user in the image already has your user ID, the update-UID
step leaves the remote user's UID as it is, as it does under Docker
("User with UID exists"). The workspace is then that other user's inside,
and the remote user can't change its files. spec-kit's configuration hits
this on a machine whose user is UID 1001: a Feature creates its
`devcontainer` user with 1001, and the remote user, `vscode`, keeps 1000
(2026-11-29).

### Turn on dev container Features

A Feature is an install script that downloads whatever it likes, so
Ashrigg can't check what it installs. The service runs Features' scripts
only when you start it with `--allow-devcontainer-features`:

```sh skip=needs the devcontainer CLI and a devcontainer.json with Features
ashrigg system service --allow-devcontainer-features &
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
export DOCKER_BUILDKIT=0
devcontainer up --workspace-folder . --buildkit never
```

Without the setting, a `devcontainer.json` with Features stops at the build
with a message naming the setting:

```text
This build runs dev container Features' install scripts (the devcontainer CLI's Features build), which Ashrigg's API service does only when started with --allow-devcontainer-features: the scripts download what they like, unverified, so the image is marked unverified and `ashrigg push` refuses it without --allow-unverified-features. Start the service with that setting, or remove the Features from devcontainer.json
```

With the setting on:

- Each Feature's script runs in a container of its own: rootless, in its
  own user namespace, with network, and with only the Feature's own files
  and the base image. Your home directory and the project aren't there.
- **Anything you open runs its Features.** Any repository you open with
  the `devcontainer` CLI or VS Code runs the scripts its
  `devcontainer.json` names, as Docker would. Leave the setting off if you
  open repositories you don't trust.
- The image is marked unverified in Ashrigg's store. No label in a
  Dockerfile can set or clear that mark, and images built on top of it
  carry it too. `ashrigg verify` and `ashrigg sbom` say so.
- `ashrigg push` and `ashrigg save` refuse a marked image unless you
  add `--allow-unverified-features`, which pushes it with a warning.
  `docker push` and `docker save` through the service refuse it and print
  the `ashrigg` command to use.
- A Feature's result is cached apart from Ashrigg's verified layers, so
  a rebuild doesn't run the script again, and a verified build never uses
  it.
- `ashrigg doctor` says when a running service, or the unit
  `system service --install` wrote, has the setting on:

  ```text
  note    api service      running on unix:///run/user/1000/ashrigg/docker.sock, --allow-devcontainer-features: dev container Features' install scripts run in its builds, unverified (their images are marked; `push` refuses them)
  ```

Only the API service takes this exception. `ashrigg build`,
`ashrigg compose`, the GitHub Action, the GitLab template and builds in
pods refuse a Features build whatever the settings. This was checked with
a local Feature in Ashrigg's tests, and by hand once with the `node`
Feature (2026-11-25).

### Build from a Dockerfile in `devcontainer.json`

A `"build":` with a Dockerfile goes through `init`'s translation, like any
`docker build` against the service, and is refused where it can't map a
`RUN` line. Builds need `DOCKER_BUILDKIT=0` in the environment as well
as the CLI's `--buildkit never`: the `docker` CLI builds through BuildKit by
default, which the service doesn't serve, and says so.

Where the translation needs a lock your project doesn't have (its
`apt-get install` lines become `packages:`, or a `requirements.txt` has no
pins), the service locks them as it builds, in its own copy of the build
context:

- Packages come from the base's Debian or Ubuntu release, with the
  release's signature checked, and Python packages with PyPI's hashes.
- Nothing is written into your project, and nothing of it runs.
- The build prints a warning with the command that commits the lock, since
  a later build may resolve newer versions, as Docker's does. Run it in
  the build context's directory:

  ```sh skip=needs a dev container project with a Dockerfile
  ashrigg lock . -f .devcontainer/Dockerfile
  ```

- The image is marked as built from such a lock in Ashrigg's store, as
  are images built on top of it. `push` and `save` warn and go on, and
  `verify`, `sbom` and the provenance say so.
- Only the service does this. `ashrigg build -f` refuses such a project,
  naming the files and that `ashrigg lock -f` command.

### Use VS Code's Dev Containers extension

VS Code's Dev Containers extension has been used with the service as its
engine, with Docker Desktop off: VS Code 1.150.0 and Dev Containers
0.491.0 on Windows 11, with a Windows folder and with a folder in a WSL
distribution (2026-12-15). The extension needs two things from the
`docker` client:

1. A docker context naming the service's socket, since the extension
   doesn't see a terminal's `DOCKER_HOST`:

   ```sh skip=needs the docker CLI and a running API service
   docker context create ashrigg --docker host=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
   docker context use ashrigg
   ```

2. No buildx plugin, since the extension builds with BuildKit whenever
   `docker buildx version` succeeds. Docker's static client binary has
   none. Where Docker's packages installed it, a stub
   `~/.docker/cli-plugins/docker-buildx` that exits 1 hides it from your
   `docker` command.

On Windows the extension also binds WSLg's Wayland socket into the
container. Where Ashrigg's WSL distribution has no WSLg, the container
starts without that bind, and the service prints a warning naming it.

Next: [The Docker API service](api-service.md), or [When to keep Docker](when-to-keep-docker.md).
