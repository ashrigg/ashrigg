# `ashrigg compose`: run the services of a compose.yaml

`ashrigg compose` reads a Compose file and starts each service with
Ashrigg's own `run`, with no daemon. The services share one project
network, as on Docker's: they reach each other by name, and have outbound
access.

```sh
mkdir -p "$GUIDE_TMP/demo"
cd "$GUIDE_TMP/demo"
cat > compose.yaml <<'EOF'
services:
  web:
    image: busybox
    command: httpd -f -p 8080 -h /etc
    ports: ["18080:8080"]
  worker:
    image: alpine:3.21
    command: sh -c 'echo worker ready; sleep 300'
    depends_on: [web]
EOF
ashrigg compose up -d
ashrigg compose ps
```

```text
…
[compose] started web
[compose] started worker
…
[compose] running in the background (PID …); `ashrigg compose logs -f` follows the output, `ashrigg compose down` stops it
SERVICE   STATUS    PID…PORTS
web       running   …   18080:8080
worker    running   …
```

`up -d` pulls the images it lacks, starts `web`, then `worker` (it
`depends_on` web), and returns once both run. The other examples on this
page run in the same directory, `demo`, so `compose` finds its
`compose.yaml` there.

These options go before the subcommand, as Docker Compose's:

| Option | What it does |
| :--- | :--- |
| `-f, --file <FILE>` | The compose file (default: compose.yaml, compose.yml, docker-compose.yaml or docker-compose.yml in the current directory, with compose.override.yaml or its kin there merged over it, as Docker Compose's) |
| `--profile <PROFILE>` | Also start the services of this profile (`*`: every one; also COMPOSE_PROFILES, from the environment or `.env`) |
| `-p, --project-name <PROJECT_NAME>` | The project's name (default: the file's `name:`, else its directory's; also COMPOSE_PROJECT_NAME, from the environment or `.env`) |
| `--env-file <FILE>` | Variables from this file instead of the project directory's `.env` |
| `--project-directory <DIR>` | Where relative paths and `.env` start from (default: the compose file's directory) |

## Start the services

```sh
mkdir -p "$GUIDE_TMP/hello"
cat > "$GUIDE_TMP/hello/compose.yaml" <<'EOF'
services:
  hello:
    image: alpine:3.21
    command: echo hello from compose
EOF
ashrigg compose -f "$GUIDE_TMP/hello/compose.yaml" up
```

```text
…
[compose] started hello
hello | hello from compose
[compose] hello exited with code 0
```

Without `-d`, `up` stays in the foreground and prints each service's
output with its name in front, until the services exit or Ctrl-C stops
them. With `-d` (the first example) it runs in the background.
`[SERVICES]...` starts only those services and what they depend on.

| Option | What it does |
| :--- | :--- |
| `-d, --detach` | Run in the background once every service has started (`compose logs` prints the output; `compose down` stops it) |
| `--wait` | As -d, then wait until every service runs, and is healthy where it has a healthcheck |
| `--wait-timeout <SECONDS>` | --wait's limit, in seconds |
| `--abort-on-container-exit` | Stop every service once one exits, and exit with its code |
| `--exit-code-from <SERVICE>` | Like --abort-on-container-exit, exiting with this service's code |
| `--abort-on-container-failure` | Stop every service once one fails (exits with a code other than 0), and exit with its code |
| `--force-recreate` | Start afresh: a running `up` of the project is stopped first, and each service's writable layer starts again from its image |
| `--no-recreate` | Leave a running `up`'s services as they are, even where the file has changed since |
| `--no-log-prefix` | Each line as the service wrote it, without `SERVICE \| ` |
| `--pull <POLICY>` | When to pull the services' images: `missing` (the default), `always` or `never` |
| `--build` | No effect: Ashrigg builds each `build:` service at every `up` (an unchanged one from its caches) |
| `--no-color` | No effect: Ashrigg's output has no colours |
| `--remove-orphans` | No effect: an `up` starts the file's services only, and `down` stops them all |
| `-V, --renew-anon-volumes` | No effect: anonymous volumes are filled afresh from the image at each `up` already |
| `-y, --yes` | No effect: there is nothing to confirm |
| `--quiet-pull` | No effect: pulls print one line each |

Docker Compose's `up --no-start` and `up --scale` have no equivalent: a
service runs one container, and `up` starts it.

`up -d` on a project that is already up changes nothing while the file is
the same. A changed setting is refused, naming the service: `compose
down`, then `up -d`, applies it (Docker Compose recreates the service in
place).

## List the services

```sh check=in:demo
ashrigg compose ps --format '{{.Service}}: {{.State}}'
```

```text
web: running
worker: running
```

| Option | What it does |
| :--- | :--- |
| `-a, --all` | The stopped (exited) services too |
| `--services` | The services' names only |
| `--status <STATE>` | Only services in this state: running, restarting, exited or created (waiting to start) |
| `--filter <status=STATE>` | status=STATE, as --status |
| `--format <FORMAT>` | `table`, `table TEMPLATE`, `json` or a Go template for each service (.Name, .Service, .State, .Status, .Health, .ExitCode, .Ports, .Pid) |

There is no `-q`. A service's container is the `up`'s own, not one
`ashrigg ps` lists or `ashrigg logs`, `exec` or `stop` take by its name:
use `compose logs`, `compose exec`, `compose stop` and the rest with the
service's name (`--services` lists them).

The PID column is the PID of the service's `ashrigg run`. With no `up`
running, `ps` prints `[compose] not running`.

## Read the output

```sh check=in:demo
ashrigg compose logs worker
```

```text
…
worker | worker ready
```

`logs` prints what the services of the last `up -d` wrote, with
`[compose]` lines saying when each started and stopped, and where an image
was pulled first, the pull's lines (`Unable to find image … locally`).
Name services to see only theirs.

| Option | What it does |
| :--- | :--- |
| `-f, --follow` | Keep printing new output until that `up` ends |
| `-n, --tail <N>` | Only each service's last N lines (`all`: every line) |
| `--no-log-prefix` | Each line as the service wrote it, without `SERVICE \| ` |
| `--no-color` | No effect: Ashrigg's output has no colours |

There are no `-t` or `--since`: the log keeps no times.

## Run a command in a running service

```sh check=in:demo
ashrigg compose exec -T worker cat /etc/alpine-release
ashrigg compose exec -T worker wget -qO- http://web:8080/hostname
```

```text
3.21.…
…
```

The second command reaches `web` by its name. As `docker compose exec`,
`exec` gets this shell's input, and a terminal where stdin is one; `-T`
gives it none, for scripts and pipes.

| Option | What it does |
| :--- | :--- |
| `-T, --no-TTY` | Give the command no terminal, as `docker compose exec -T` (for scripts and pipes) |
| `-t, --tty` | Give the command this terminal (the default where stdin is one) |
| `-i, --interactive` | Keep stdin open (the default, as `docker compose exec`'s) |
| `-e, --env <NAME=VALUE>` | Set a variable (NAME=VALUE, or NAME for this shell's value) |
| `-u, --user <USER[:GROUP]>` | Run as this user (name or UID, with an optional :group) |
| `-w, --workdir <DIR>` | Run in this directory inside the container |

## Find a published port

```sh check=in:demo
ashrigg compose port web 8080
```

```text
127.0.0.1:18080
```

It prints the host address the service publishes container port 8080 on.

| Option | What it does |
| :--- | :--- |
| `--protocol <PROTOCOL>` | tcp (the default) or udp |
| `--index <INDEX>` | The container's index: Ashrigg runs one per service, so only 1 |

## List the services' processes

```sh check=in:demo
ashrigg compose top worker
```

```text
demo-worker-1
UID                 PID                 PPID                C                   STIME               TTY                 TIME                CMD
…sleep 300

```

Each service's container name, then `ps -ef`'s columns for its
processes. Without a name, every running service.

## Run a one-off command

```sh check=in:demo
ashrigg compose run --rm worker echo one-off
```

```text
one-off
```

`compose run` starts a new container of the service in the foreground, on
the running `up`'s network. With no `up` running, it first starts the
service's dependencies with `up -d`. Without `--rm`, the container is
kept, and `ashrigg ps -a` lists it.

| Option | What it does |
| :--- | :--- |
| `--rm` | Remove the container when it ends |
| `--no-deps` | Don't start the service's dependencies |
| `--service-ports` | Publish the service's own ports (by default a one-off publishes none) |
| `-p, --publish <[IP:]HOST:CONTAINER>` | Publish a port (as `run -p`) |
| `-e, --env <NAME=VALUE>` | Set a variable (NAME=VALUE, or NAME for this shell's value) |
| `-v, --volume <SOURCE:TARGET>` | Bind a volume (as `run --volume`) |
| `--entrypoint <ENTRYPOINT>` | The program to start instead of the service's entrypoint (its words split on spaces) |
| `-u, --user <USER[:GROUP]>` | Run as this user (name or UID, with an optional :group) |
| `-w, --workdir <DIR>` | Run in this directory inside the container |
| `--name <NAME>` | The container's name (default PROJECT-SERVICE-run-HEX) |
| `-T, --no-TTY` | Give the command no terminal (for scripts and pipes) |
| `-d, --detach` | Not supported: a one-off runs in the foreground (`compose up -d SERVICE` runs a service in the background) |
| `-i, --interactive` | No effect: stdin is kept open, as Docker Compose's default |
| `--build` | No effect: Ashrigg builds a `build:` service at every run (an unchanged one from its caches) |

## Stop, start and restart services

```sh check=in:demo
ashrigg compose stop worker
ashrigg compose start worker
ashrigg compose restart worker
```

```text
[compose] stopped worker
[compose] started worker
[compose] restarted worker
```

`stop` keeps the service's writable layer for `start`. `stop` with no
service named ends the whole `up`; `start` then starts it again in the
background, the writable layers as they were. `restart` doesn't wait for
the service's dependencies.

`stop` and `restart`:

| Option | What it does |
| :--- | :--- |
| `-t, --timeout <SECONDS>` | Seconds each has after the stop signal before it is killed (default: its stop_grace_period, else 10) |

## Send a signal

```sh check=in:demo
ashrigg compose kill -s HUP web
```

```text
[compose] web: signal HUP sent
```

A service the signal ends stays stopped, whatever its restart policy.

| Option | What it does |
| :--- | :--- |
| `-s, --signal <SIGNAL>` | The signal: a name (KILL, SIGHUP) or a number [default: KILL] |

## Remove a stopped service's container

```sh check=in:demo
ashrigg compose stop worker
ashrigg compose rm -f worker
```

```text
[compose] stopped worker
Removed demo-worker-1
```

`rm` removes the writable layer `stop` kept: the next `start` begins from
the image. With nothing stopped it prints `No stopped containers`.

| Option | What it does |
| :--- | :--- |
| `-f, --force` | Without asking first |
| `-s, --stop` | Stop the services first |
| `-v, --volumes` | Their anonymous volumes too |

## List the projects

```sh check=in:demo
ashrigg compose ls
```

```text
NAME   STATUS…CONFIG FILES
demo   …running(1)…/demo/compose.yaml
```

STATUS counts the services in each state; `web` still runs.

| Option | What it does |
| :--- | :--- |
| `-a, --all` | The stopped projects too (those with containers kept) |
| `-q, --quiet` | The names only |
| `--format <FORMAT>` | `table` (the default) or `json` |
| `--filter <name=TEXT>` | name=TEXT: the projects whose name holds TEXT |

## Stop the project

```sh check=in:demo
ashrigg compose down
```

```text
[compose] stopping PID …
[compose] stopped
[compose] removed the services' writable layers
```

`down` stops the running `up`, detached or not, and its services, and
removes what they wrote and their output: `compose logs` shows nothing
afterwards, as Docker Compose's.

| Option | What it does |
| :--- | :--- |
| `-v, --volumes` | Also remove the named volumes (their data is lost) |
| `-t, --timeout <SECONDS>` | Seconds each service has after the stop signal before it is killed (default: its stop_grace_period, else 10) |
| `--rmi <TYPE>` | Also remove images: `local` those built for the services, `all` their `image:`s too |
| `--remove-orphans` | No effect: `down` stops the services of the running `up`, whatever the file holds now |

## Pull the images

```sh check=in:demo
ashrigg compose pull -q
```

`pull` fetches the images of the services without `build:` (or of those
named), without starting anything. With `-q` it prints nothing, as
`docker compose pull -q`; without it, one `[pull]` line each.

| Option | What it does |
| :--- | :--- |
| `-q, --quiet` | Print nothing |
| `--ignore-pull-failures` | Say a failed pull and go on with the rest |

## Build the images

```sh skip=builds the services' projects
ashrigg compose build
```

`build` builds the services that have `build:` (or those named) as `up`
builds them, without starting anything. A file with no `build:` service
builds nothing.

## Push a service's image

```sh skip=needs a registry
ashrigg push registry.example.com/app/web:1 ./web --platform linux/amd64
```

There is no `compose push` or `compose build --push`. `compose build`
keeps each image in the project's own store, not under the service's
`image:` name as Docker Compose tags it. So push each service's project
with `ashrigg push`, naming its `image:` and its `build:` directory. Give
`--platform` where the service sets `platform:`.

Docker Compose's `attach`, `bridge`, `commit`, `cp`, `create`, `events`,
`export`, `images`, `pause`, `unpause`, `publish`, `push`, `scale`,
`stats`, `volumes`, `wait` and `watch` have no `ashrigg compose`
equivalent.

## Check the file

```sh check=in:demo
ashrigg compose config
```

```text
name: demo
web:
  ashrigg run --add-host web:… --add-host worker:… -p 18080:8080 docker.io/library/busybox -- httpd -f -p 8080 -h /etc
worker:
  ashrigg run --add-host web:… --add-host worker:… docker.io/library/alpine:3.21 -- sh -c 'echo worker ready; sleep 300'
```

`config` prints each service as the `ashrigg run` it becomes, without
starting anything. Under a service, a `note:` line says what Ashrigg
ignores or changes in it.

| Option | What it does |
| :--- | :--- |
| `-q, --quiet` | Check the file only, printing nothing |
| `--services` | The services' names (those the profiles enable) |
| `--volumes` | The top-level volumes' names |
| `--images` | Each service's image (a built one as `PROJECT-SERVICE`) |
| `--profiles` | Every profile the services name |

## Lock the built services

```sh skip=builds the services' projects
ashrigg compose lock
```

`lock` writes or refreshes the lock of each service `up` builds, as
`ashrigg lock` does for one project. It is Ashrigg's own; Docker Compose
has none.

## Show the version

```sh
ashrigg compose version --short
```

```text
…
```

`compose version` prints Ashrigg's version, as `docker compose version`
prints Docker Compose's.

| Option | What it does |
| :--- | :--- |
| `--short` | The version alone |
| `-f, --format <FORMAT>` | `pretty` (the default) or `json` |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `No compose file here (compose.yaml, compose.yml, docker-compose.yaml, docker-compose.yml); pass -f FILE` | Run it in the project's directory, or name the file with `-f`. |
| `-f is given 2 times: ashrigg compose reads one compose file …` | Docker Compose merges several `-f` files; Ashrigg reads one. Merge them into one file, or put the second in `compose.override.yaml` beside the first and give no `-f`. |
| `` No `compose up` is running for this project; `ashrigg compose up -d` starts one `` | `exec` and `port` need the project up: `ashrigg compose up -d`. |
| `` compose up is not running for this project; `ashrigg compose up` starts the services `` | The same for `restart`. |
| `` Service web is not running (`ashrigg compose ps -a`) `` | The service has exited or was stopped: `compose start web`. |
| `No port 9999/tcp published for service web` | The service publishes no such container port: `compose ps` shows its ports. |
| `nosuch is not a service`, `No service nosuch in the compose file` | `compose config --services` lists the services. |
| `compose run -d: a one-off runs in the foreground here; …` | Use `compose up -d SERVICE` for a service in the background. |
| `compose up is already running for this project (PID …), and web is not running with the file's settings now: …` | The file changed under a running project, or `--profile` named a service it hasn't started: `compose down`, then `compose up -d` (with the profile). |
| `Services web and api both publish …` | Two services take one host port: change one of them. |
| `` `…` is not supported by ashrigg compose; remove it, or run this project with docker compose `` | A key Ashrigg has no equivalent for: remove it from the file. |
| `` `…` is not a compose key; did you mean `…`? `` | A typo: no Compose file has that key. Correct it to the key named. |

Related: [Run a Compose project](../compose.md), [`ashrigg run`](run.md),
[`ashrigg exec`](exec.md), [`ashrigg logs`](logs.md).
