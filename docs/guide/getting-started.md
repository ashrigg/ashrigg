# Get started

This page installs Ashrigg, builds and runs a first image, and says what
to read next.

```sh skip=needs-an-installed-ashrigg
ashrigg doctor
ashrigg build
ashrigg run -p 8080:8080 .
```

`doctor` says what this host can run. `build` builds an image of the
project in the current directory from its lockfiles, and `run` starts it,
publishing its port 8080 on `127.0.0.1:8080`.

## Install Ashrigg

Ashrigg is one binary. On Linux x86_64:

```sh skip=release-download
version=v1.0.0
base=https://github.com/ashrigg/ashrigg/releases/download/$version
curl -fsSLO "$base/ashrigg-linux-x86_64"
curl -fsSLO "$base/SHA256SUMS"
sha256sum -c --ignore-missing SHA256SUMS
sudo install -m 755 ashrigg-linux-x86_64 /usr/local/bin/ashrigg
```

1. Download the binary and the release's `SHA256SUMS`.
2. Check the binary: `sha256sum` prints `ashrigg-linux-x86_64: OK`.
3. Install it on your `PATH`.

`build` and `push` need nothing else. `run` needs an OCI runtime and a few
other parts on Linux, and a one-time setup on macOS (Windows is coming
soon):
[Install](install.md) lists them for each system.

## Check your host

`ashrigg doctor` checks the OCI runtime, user namespaces, subordinate
IDs, slirp4netns, CRIU, the store's free space and emulation for the other
platform. It changes nothing, and it exits 1 when something `run` needs is
missing. On a Linux host with everything in place:

```text
ashrigg 1.0.0 on linux/x86_64, kernel 6.8.0
ok      runtime          /usr/bin/crun (crun version 1.14.1)
ok      user namespaces  unprivileged user namespaces allowed
ok      subordinate IDs  65536 UIDs from 100000, 65536 GIDs from 100000, newuidmap/newgidmap present
ok      slirp4netns      /usr/bin/slirp4netns
ok      snapshots        CRIU 4.3 (/usr/sbin/criu)
ok      store            /home/u/.cache/ashrigg: 50.0 GiB free
ok      build dirs       /var/tmp/ashrigg-rust
ok      emulation        linux/arm64 images run through qemu (binfmt_misc)
ok      licence          none (every free command works without one)
```

## Build your project

Run these in the project's directory:

1. `ashrigg init`, if the project has a Dockerfile: it writes
   `ashrigg.yaml` from it, and reports what it did with each line.
2. `ashrigg lock`, if the project has no lockfile yet: it writes one with
   the ecosystem's own tool ([Install](install.md#install-what-lock-needs)).
3. `ashrigg build`: it builds the image from the project's lockfiles.
   Each locked package is downloaded once and checked against its hash,
   and most get a layer of their own.
4. `ashrigg run -p 8080:8080 .`: it runs the image on your machine, with
   no daemon.

## Read next

| To | Read |
| :--- | :--- |
| Build a project with or without a Dockerfile | [Build an existing project](first-build.md) |
| Run in the background or as a service | [Run an image](run.md) |
| Push to a registry | [Push an image to a registry](push.md) |
| Build in CI | [Build and push in CI](ci.md) |
| Deploy to Kubernetes | [Deploy to Kubernetes](kubernetes.md) |
| Fix a failing build or run | [Fix a problem](troubleshooting.md) |
