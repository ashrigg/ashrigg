# `ashrigg doctor`: what this host has and lacks for each command

`ashrigg doctor` checks what Ashrigg's commands need on this host: the OCI
runtime, user namespaces, subordinate IDs, slirp4netns, CRIU for
`run --snapshot`, the store's free space and emulation for the other
platform. It changes nothing.

```sh
ashrigg doctor
```

```text
ashrigg … on linux/…, kernel …
…
ok      licence          …
```

The lines between depend on the host. On one that has everything, each
reads `ok`:

```text
ashrigg 1.0.1 on linux/x86_64, kernel 7.0.0-1020-azure
ok      runtime          /usr/bin/crun (crun version 1.14.1)
ok      user namespaces  unprivileged user namespaces allowed
ok      subordinate IDs  65536 UIDs from 165536, 65536 GIDs from 165536, newuidmap/newgidmap present
ok      slirp4netns      /usr/bin/slirp4netns
ok      snapshots        CRIU 4.3 (/usr/sbin/criu)
ok      store            /home/me/.cache/ashrigg: 334.1 GiB free
ok      build dirs       /var/tmp/ashrigg-rust
ok      emulation        linux/arm64 images run through qemu (binfmt_misc)
ok      licence          none (every free command works without one)
```

Each line starts with `ok`, `note` (it works, or will on first use, but
something is reduced) or `MISSING` (commands that start containers fail
without it). `doctor` exits 1 when a line is `MISSING`, else 0, so a
script can check a host with it. It has no options.

When an API service runs on the store, or `system service --install`
wrote its unit, an `api service` line shows its settings.

On macOS and Windows the report is shorter: `build` and `push` run
natively there (C and C++, PHP and Ruby's native extensions on the Linux
side), and the report says how `run` reaches Linux (WSL 2 on Windows,
followed by the Linux side's own report).

## What the lines mean

| Line | `note` or `MISSING`, and the fix |
| :--- | :--- |
| `runtime` | No crun or runc: on amd64 and arm64 the first build or `run` fetches Ashrigg's pinned crun (`note`); elsewhere install crun (`apt install crun`, `dnf install crun`). With runc, `--snapshot` needs crun. |
| `user namespaces` | `MISSING` when `user.max_user_namespaces` is 0, `kernel.unprivileged_userns_clone` is 0, AppArmor restricts them (Ubuntu), or creating one is refused (a Kubernetes pod's seccomp profile, a masked `/proc`). Raise the sysctl as root, or start the container or pod with the settings the message names. |
| `subordinate IDs` | No range in `/etc/subuid` and `/etc/subgid`, or no `newuidmap`/`newgidmap`: an image that runs as another user runs with your own IDs, and without `--snapshot`. Add a range as root (`usermod --add-subuids 100000-165535 --add-subgids 100000-165535 USER`) and install uidmap or shadow-utils. |
| `slirp4netns` | Not installed: on amd64 it is fetched the first time a run needs outbound network; elsewhere install slirp4netns. `-p` doesn't need it. |
| `snapshots` | No usable CRIU: `run --snapshot` runs without a snapshot. |
| `store` | `note` under 5 GiB free (`ashrigg gc --max-store-mib N` bounds the store); `MISSING` when the store can't be written (set `ASHRIGG_CACHE` to another directory) or no directory is known (`ASHRIGG_CACHE`, `XDG_CACHE_HOME` and `HOME` all unset). |
| `build dirs` | Where the toolchains and cargo targets go (`/var/tmp/ashrigg-*`, or the `ASHRIGG_*_DIR` variables), one line per file system. `note` on a tmpfs under 8 GiB, which a Rust or C/C++ build can fill: the variables move them to a disk. |
| `emulation` | The other platform's images build here, but run only with qemu-user registered with the F flag (`qemu-user-static`). |
| `api service` | `note` when the service runs dev container Features' install scripts (`--allow-devcontainer-features`): images built so are marked, and `push` refuses them. |

Related: [Install](../install.md), [Troubleshooting](../troubleshooting.md),
[`ashrigg gc`](gc.md), [`ashrigg version`](version.md).
