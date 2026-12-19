# `ashrigg generate`: a systemd unit that keeps a service running

`generate systemd` writes a systemd user unit for a service: systemd starts
`ashrigg run` in the foreground, restarts it, keeps its output in the
journal and, once lingering is on, starts it at boot. With no daemon, this
is how a container comes back after a reboot.

```sh
ashrigg generate systemd --name hello -- -p 8080:8080 examples/python-hello
```

```text
# Written by `ashrigg generate systemd` …; it replaces this file when run with --install again.
[Unit]
Description=Ashrigg: hello (ashrigg run examples/python-hello)
Wants=network-online.target
After=network-online.target

[Service]
Type=notify
NotifyAccess=main
WorkingDirectory=…
…
ExecStartPre=-… rm -f hello
ExecStart=… run --name hello --rm -p 8080:8080 examples/python-hello
Restart=on-failure
TimeoutStartSec=infinity
KillMode=mixed
KillSignal=SIGTERM
TimeoutStopSec=30
SuccessExitStatus=143

[Install]
WantedBy=default.target
```

Without `--install`, the unit is printed and nothing is written. Give
`run`'s arguments after `--`, without `-d`, `-t` or `-i`: the unit runs
`run` in the foreground, and it is ready (`Type=notify`) once the
container exists, or once its health check passes.

The unit runs in the directory you ran `generate` in (`WorkingDirectory`),
names the `ashrigg` binary by its full path, and keeps `ASHRIGG_CACHE` and
`XDG_CACHE_HOME` if they are set (`Environment=`). The container is named
after the unit and removed when it ends (`--name NAME --rm`), so
`ashrigg ps`, `logs` and `exec hello` find it while it runs; what a killed
run left behind is removed before the next start (`ExecStartPre`).

## Options

| Argument | What it does |
| :--- | :--- |
| `[ARGS]...` | `run`'s arguments, after `--`: options, the project, layout or image, and its command |

| Option | What it does |
| :--- | :--- |
| `--name <NAME>` | The unit's NAME (default: the image's or project's name) |
| `--restart <RESTART>` | When systemd starts it again: no, on-failure, always, or unless-stopped (as always: a stopped unit stays stopped) [default: on-failure] |
| `--install` | Write it to ~/.config/systemd/user and reload the user manager (it replaces only a unit this command wrote) |
| `--compose` | A unit for the compose project (`compose up`) instead of `run` |
| `-f, --file <FILE>` | The compose file, with --compose (default: the directory's) |

The unit is `ashrigg-NAME.service`.

## Write a unit for a compose project

```sh
cd "$(mktemp -d)"
cat > compose.yaml <<'EOF'
name: shop
services:
  web:
    image: alpine:3.21
    command: sleep infinity
EOF
ashrigg generate systemd --compose > ashrigg-shop.service
grep -E '^(Description|ExecStart)=' ashrigg-shop.service
```

```text
Description=Ashrigg: shop (ashrigg compose up (…/compose.yaml))
ExecStart=… compose -f …/compose.yaml up
```

With `--compose`, the unit runs `compose up` for the project's file, by
its full path, and is named after the project. It is ready once every
service has started.

## Install the unit

```sh skip=writes to your systemd user units
ashrigg generate systemd --install --restart always --name hello -- -p 8080:8080 examples/python-hello
systemctl --user enable --now ashrigg-hello
journalctl --user -u ashrigg-hello -f
```

`--install` writes `~/.config/systemd/user/ashrigg-hello.service`, runs
`systemctl --user daemon-reload`, and prints the `systemctl` and
`journalctl` lines to use, then whether lingering is on: without it, a
user's units start at login, not at boot (`loginctl enable-linger`). It
replaces a unit only if this command wrote it. Run it again after you move
the `ashrigg` binary or the project.

These are plain unit files, not Podman's Quadlet, whose generator only root
can install.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``Give `run`'s arguments after `--`: ashrigg generate systemd --name web -- -p 8080:8080 PROJECT`` | Put the image or project, and `run`'s options, after `--`, or give `--compose`. |
| ``Leave out -d: systemd supervises the service, so `run` stays in the foreground`` | Drop `-d`; also `-t` and `-i`, as a unit has no terminal. |
| `./app does not exist in /home/me, where the unit runs: give the project directory or OCI layout as a path from here, or an image` | Run `generate` in the directory the path is relative to, or give a path that exists from here. |
| ``--compose takes no `run` arguments`` | Leave out the arguments after `--`. |
| `No compose file here (compose.yaml, compose.yml, docker-compose.yaml, docker-compose.yml); pass -f FILE` | Run it in the project's directory, or give `-f FILE`. |
| ``--name "a b": a letter or digit, then letters, digits, `_`, `.` and `-` `` | Choose a name of those characters. |
| `--restart "sometimes": no, on-failure, always or unless-stopped` | Use one of those. |
| `… exists and was not written by Ashrigg; choose another --name` | `--install` won't replace a unit of yours: choose another name. |

Related: [Run it as a systemd service](../run.md#run-it-as-a-systemd-service),
[Compose](../compose.md),
[the API service's socket unit](../api-service.md#start-the-service-on-demand-with-systemd).
