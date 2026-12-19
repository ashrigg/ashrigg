# Run a Compose project

This page shows how `ashrigg compose` runs a Compose file without a
daemon, and what it does with each part of the file.

`ashrigg compose` reads a `compose.yaml` (or `compose.yml`,
`docker-compose.yaml`, `docker-compose.yml`) and starts each service with
Ashrigg's own `run`. Each service gets its own network namespace (its
own network stack) on one project bridge, as on Docker's project network:
services reach each other by name, and have outbound access.

This example is a web app built from its directory, and a PostgreSQL
database it waits for:

```sh
mkdir -p "$GUIDE_TMP/app"
cp -r examples/python-hello "$GUIDE_TMP/app/web"
cat > "$GUIDE_TMP/app/compose.yaml" <<'EOF'
services:
  web:
    build: ./web
    ports: ["8080:8080"]
    environment:
      DATABASE_URL: postgres://app:${DB_PASSWORD:-secret}@db:5432/app
    depends_on:
      db:
        condition: service_healthy
  db:
    image: postgres:16
    environment:
      POSTGRES_USER: app
      POSTGRES_PASSWORD: ${DB_PASSWORD:-secret}
    healthcheck:
      test: ["CMD", "pg_isready", "-U", "app", "-h", "127.0.0.1"]
      interval: 2s
      start_period: 30s
    volumes:
      - data:/var/lib/postgresql/data
volumes:
  data:
EOF
ashrigg compose -f "$GUIDE_TMP/app/compose.yaml" config
```

```text
name: app
db:
  ashrigg run --add-host db:10.89.0.2 --add-host web:10.89.0.3 -e POSTGRES_PASSWORD=secret -e POSTGRES_USER=app --volume …/volumes/app_data/_data:/var/lib/postgresql/data:rw --volume-copy-up /var/lib/postgresql/data --health-argv '["pg_isready","-U","app","-h","127.0.0.1"]' --health-interval 2s --health-start-period 30s docker.io/library/postgres:16
web:
  ashrigg run --add-host db:10.89.0.2 --add-host web:10.89.0.3 -e DATABASE_URL=postgres://app:secret@db:5432/app -p 8080:8080 <built from …/app/web>
```

`config` prints each service as the `ashrigg run` line it becomes,
without starting anything. It is a quick way to see how a file is read.
Under a service's line, a `note:` line says what Ashrigg ignores or
changes. For a service with `container_name: mydb`:

```text
db:
  ashrigg run --add-host db:10.89.0.2 … docker.io/library/postgres:16
  note: container_name ignored
```

`config -q` checks the file and prints nothing; `--services`, `--volumes`,
`--images` and `--profiles` print only those names.

## Start, inspect and stop the services

```sh check=in:app
ashrigg compose up -d
ashrigg compose ps
ashrigg compose logs
ashrigg compose exec -T db psql -U app -c 'select 1'
ashrigg compose down
```

```text
…
[compose] building web from …/app/web
…
[compose] started db
…
[compose] started web
…
[compose] running in the background (PID …); `ashrigg compose logs -f` follows the output, `ashrigg compose down` stops it
SERVICE   STATUS              PID…PORTS
…
…?column?…
----------
        1
(1 row)

[compose] stopping PID …
[compose] stopped
[compose] removed the services' writable layers
```

1. `up -d` builds and starts the services in the background. The first
   time, it pulls `postgres:16` before the build (`Unable to find image
   'docker.io/library/postgres:16' locally; pulling it`). Once every
   service has started, it ends with:

   ```text
   [compose] started db
   [compose] started web
   [compose] running in the background (PID …); `ashrigg compose logs -f` follows the output, `ashrigg compose down` stops it
   ```

2. `ps` lists the running services (`-a`: the exited ones too), and `logs`
   prints their output.
3. `exec` runs a command in a running service, here `psql` in `db`. As
   `docker compose exec`, it takes this shell's input, and a terminal where
   stdin is one; `-T` gives it none, for scripts.
4. `down` stops the project and removes what the services wrote:

   ```text
   [compose] stopping PID …
   [compose] stopped
   [compose] removed the services' writable layers
   ```

`up -d` waits 2 s after the last service starts. If Ashrigg could not start
a service (its host port in use, or below 1024), it fails with exit 1 and
names it, as Docker Compose does; the others keep running until `down`.

`up -d` on a project that is up changes nothing while the file is the same
(exit 0), and starts a service that has exited again. Changed settings are
refused, naming them: `down`, then `up -d`, applies them (Docker Compose
recreates those services in place). While another `up` of the project is
still starting a service, `up -d` waits for it.

### Choose how `up` runs

| Option | What it does |
| :--- | :--- |
| `up --wait` | as `-d`, then waits until every service runs, and is healthy where it has a healthcheck (`--wait-timeout SECONDS`) |
| `up --abort-on-container-exit`, `--exit-code-from SERVICE` | stops every service once one exits, with its exit code |
| `up --abort-on-container-failure` | the same, once one exits with a code other than 0 |
| `up --force-recreate` | stops a running `up` first; each writable layer starts again from its image |
| `up --no-recreate` | leaves a running `up`'s services as they are |
| `up --pull always` | pulls the images every time (`missing`, the default, or `never`) |
| `up --no-log-prefix`, `logs --no-log-prefix` | prints each line as the service wrote it, without the service's name in front |
| `logs -f`, `logs --tail N` | follows the output, or prints each service's last N lines; there are no `-t` or `--since`, as the log keeps no times |
| `down -v` | removes the project's named and anonymous volumes too, never an external one or another project's |
| `down --rmi local` | removes the images built for the services (`all`: their `image:`s too) |
| `down -t`, `stop -t`, `restart -t` | seconds each service has before it is killed; default its `stop_grace_period`, else 10 |

`--build`, `--remove-orphans`, `-V`, `--no-color`, `--quiet-pull` and `-y`
are taken and change nothing.

### Manage the running services

| Command | What it does |
| :--- | :--- |
| `compose stop [SERVICE...]` | stops services and keeps them for `start`; none named: the whole `up` ends, the writable layers kept |
| `compose start [SERVICE...]` | starts stopped services again (none running: `up -d`, the writable layers as they were) |
| `compose restart [SERVICE...]` | stops and starts them, without waiting for their dependencies |
| `compose kill [-s SIGNAL]` | signals the running services (KILL by default); one it ends stays stopped |
| `compose rm [-f] [-s] [-v]` | removes stopped services' writable layers (`-v`: their anonymous volumes) |
| `compose run SERVICE [COMMAND]` | runs a one-off container of the service, below |
| `compose ps [--services] [--status STATE] [--format]` | lists the services |
| `compose top [SERVICE...]` | prints their processes |
| `compose port SERVICE PORT` | prints the host address a service publishes PORT on (`--protocol udp`) |
| `compose ls [-a] [-q]` | lists the projects whose `up` runs (`-a`: stopped ones too) |
| `compose build`, `compose pull` | builds or pulls the services' images without starting them |
| `compose lock [SERVICE...]` | writes or refreshes each built service's lock, below |
| `compose version` | prints Ashrigg's version (`--short`, `--format json`) |

The services `up` starts belong to `up`: `ashrigg ps` doesn't list them,
and `ashrigg exec`, `logs`, `rename` and `network connect` with a name such
as `myapp-web-1` answer `No container myapp-web-1`. Use `compose exec`,
`compose logs` and the commands above. A `compose run` one-off is an
ordinary container, which `ashrigg ps -a` lists. There is no `compose cp`:
to get a file to a service, put it in a directory the service binds.

These options go before the command, as Docker Compose's:

| Option | What it does |
| :--- | :--- |
| `-f FILE` | the Compose file |
| `-p NAME` (`COMPOSE_PROJECT_NAME`) | the project's name; default the file's `name:`, else its directory's |
| `--profile NAME` (`COMPOSE_PROFILES`) | also the services of that profile (`*`: every one) |
| `--env-file FILE` | variables from FILE instead of the project directory's `.env` |
| `--project-directory DIR` | where relative paths and `.env` start from |

As in Docker Compose, `COMPOSE_PROJECT_NAME` and `COMPOSE_PROFILES` may
also be set in the project's `.env`: a flag wins over the environment,
and the environment over `.env`.

A service whose profiles you haven't enabled is left out unread, as
Docker Compose leaves it. So a service Ashrigg refuses there, such as a
GPU service under `profiles: [gpu]`, or one whose `env_file` doesn't
exist yet, doesn't stop the others. Enabling its profile, naming it, or
a `depends_on` on it gives its refusal.

### Run a one-off command

```sh skip=needs the example project running
ashrigg compose run --rm web python -c 'print("hi")'
```

`compose run` starts a new container of the service in the foreground, on
the running `up`'s network (an address of its own, the services by name).
With no `up` running, it first starts the service's dependencies with
`up -d`; `--no-deps` doesn't. It takes `--rm`, `--service-ports`, `-p`,
`-e`, `-v`, `--entrypoint` (its words split on spaces), `-u`, `-w`,
`--name` and `-T`. Without `--rm` the container is kept as
`PROJECT-SERVICE-run-HEX` (`ashrigg ps -a` lists it). `-d` is not
supported: `up -d SERVICE` runs a service in the background.

## Start services in order

Services start in `depends_on` order. Where the file asks, Ashrigg waits
for `service_healthy` (the service's `healthcheck` passes) and
`service_completed_successfully` (the service has exited with code 0). In
the example above, `web` starts once `db` answers `pg_isready`.
The check names `-h 127.0.0.1` because the postgres image first starts
a temporary server for its setup, which answers on its socket only;
without `-h`, the check can pass before the real server is up, with
Docker Compose too.

The healthcheck can be the compose file's, the pulled image's own, or the
`healthcheck:` in a built service's `ashrigg.yaml`. A service built from a
Dockerfile has none of its own (its `HEALTHCHECK` is not carried over), so
give it a `healthcheck` in the compose file.

`start_period: 30s` gives PostgreSQL's first `initdb` time: on a busy
machine it can outlast three checks 2 s apart, and `service_healthy` then
fails, as under Docker Compose.

A service that fails within seconds of a dependency it waits for only to
start gets a hint naming both fixes: `depends_on: {db: {condition:
service_healthy}}` with a healthcheck, or `restart: on-failure`. Ashrigg's
images start faster than a `cargo run` or `npm install` in a Dockerfile's
command, so a race Docker hides can show.

## Restart a service that exits

`restart:` (`no`, `always`, `unless-stopped`, `on-failure[:N]`) starts a
service again when it exits, after Docker's delay: 100 ms, doubled each
time up to a minute.

## Keep a service's files between runs

As with Docker's containers, what a service writes outside its volumes:

- is kept across `compose restart` and the next `up`;
- starts again from the image when the service's settings or image
  changed;
- goes at `compose down`.

When the settings changed, `up` says so:

```text
[compose] web: its configuration changed: its writable layer starts again from the image
```

**Named volumes** (such as `data` in the example) are volumes of the
store, named `<project>_<key>` as Docker Compose names them (or by the
volume's `name:`). `ashrigg volume ls` lists them, with Docker Compose's
labels.

- They outlive the project's directory. `down -v` removes the project's
  own (those labelled with its name), never an external one, nor one a
  `name:` points at that another project or `volume create` made: it
  says `kept volume NAME` instead.
- `external: true` needs the volume made first (`ashrigg volume create`).
- Two projects whose directories share a name share them, as in Docker.
- A volume a running `up` mounts is refused by `volume rm`, `volume prune`
  and `down -v`, "in use by compose project NAME's up", with how to stop it.
- A volume name starts with a letter or digit and holds only letters,
  digits, `_`, `.` and `-`.

**Anonymous volumes** (`- /path`) start with the image's files at each
`up`, and go with `down -v`.

**An image's own volumes** (`VOLUME` in its Dockerfile, such as a
database's data directory) are in the service's writable layer, on disk:
kept from one `up` to the next until `down`, and started again from the
image when the service's configuration or image changes (Docker carries
them over to the new container).

The rest of a project's state (its log, generated secrets and configs, kept
layers) is in the store too, under `compose/`. `ashrigg gc` removes it once
the project's directory is gone.

## Build a service from its directory

**`build:`** builds the context directory as an Ashrigg project, from its
lockfiles and `ashrigg.yaml`. Where the context has no `ashrigg.yaml`, `up`
translates its Dockerfile as `ashrigg init` would (below); `ashrigg init`
there writes that translation once ([Build](first-build.md)).

```sh skip=needs a project with services to lock
ashrigg compose lock
```

`compose lock [SERVICE...]` writes or refreshes each built service's lock,
as `ashrigg lock` does, with the service's Dockerfile, args and target. It
replaces one `ashrigg lock DIR -f FILE --target T` per service; a service
that needs a lock names the exact command. Docker Compose has no such
command.

### Build from a Dockerfile, without `init`

`build.dockerfile`, `build.args` and `build.target` work where the context
has no `ashrigg.yaml`:

```yaml
services:
  web:
    build:
      context: ./web
      dockerfile: Dockerfile
      args:
        PYTHON_VERSION: "3.13"
      target: runtime
```

- `up` translates the Dockerfile (the one named, else the context's
  `Dockerfile`) as `ashrigg init` would, in memory, at each `up`. `args`
  are its `ARG` values and `target` its stage.
- It prints what each line became and writes nothing. No `RUN` line runs,
  and the inputs are verified as for any build:

  ```text
  …
  [compose] web: the Dockerfile's other lines:
  [compose] web:   line 2: WORKDIR /app: read: the stage's paths are relative to it
  …
  [compose] web: builds /home/me/shop/web/Dockerfile as `ashrigg init` translates it, in memory: nothing is written, and no RUN line runs
  ```

- A **named** Dockerfile that `init` can't translate is refused, with
  `init`'s message. An **unnamed** one leaves the context to detection, as
  before.
- Where the build asks for a lock (`packages:` need
  `system-packages.lock.json`), the error names
  `ashrigg lock CONTEXT -f DOCKERFILE`, which locks with the same
  translation.
- A context with an `ashrigg.yaml` builds from it, and a named Dockerfile
  is then noted and ignored:

  ```text
  note: build.dockerfile Dockerfile.dev is not translated: ./web has an ashrigg.yaml, which is what Ashrigg builds
  ```

- An Alpine Dockerfile's `apk` lines need the `apko.yaml` that `init`
  writes, so there `up` asks for `ashrigg init` once.
- `build.dockerfile_inline` and `build.additional_contexts` are refused.
  Save the inline text as a Dockerfile in the context and name it with
  `build.dockerfile`; copy what another context holds into this one.
- A service whose `command:` runs a devDependency's program (`npm run
  start-watch` running nodemon) keeps the devDependencies, where its
  Dockerfile's install keeps them. A dev server's image with no `NODE_ENV`
  gets `node: { node_env: unset }`, as Docker's `node` base sets none
  ([ashrigg.yaml](configuration.md#what-init-writes-from-a-dockerfile)).

### Choose what a built service runs

A built service's `command` runs as the program, as it would replace the
Dockerfile's `CMD` under Docker. (Ashrigg's image starts the application
from its entrypoint.) A note says which way it was read:

```text
[compose] api: command runs as the program, as it replaces the Dockerfile's CMD (Ashrigg's image starts the application from its entrypoint)
```

- The `command` is the entrypoint's arguments instead when the context's
  Dockerfile has an `ENTRYPOINT`, or when the command starts with a flag.
- Where the project names no entrypoint Ashrigg finds (no start script,
  no `main.py`), the build takes the project file the command runs
  (`node serve.js`, `./bin/start.sh`), and says so:

  ```text
  [compose] api: building with entrypoint serve.js, the project file its command runs, as the project names none of its own
  ```

- A command that runs no project file (`tail -f /dev/null`) needs
  `entrypoint:` in an `ashrigg.yaml` ([ashrigg.yaml](configuration.md)),
  as the build's message says.

## Use an image from a registry

**`image:`** is pulled as `ashrigg run REF` pulls it, once, when `up`
starts. Docker Hub names are completed: `postgres:16` is
`docker.io/library/postgres:16`.

Each service keeps the image it started with, as Docker Compose's
containers do: a restart (its `restart:` policy, or `compose restart`)
runs the same image even if the name was pulled again meanwhile. The
next `up` picks up the new image and starts the service's writable
layer afresh.

A `platform` other than the host's is refused, since services run
natively:

```text
Error: In compose.yaml

Caused by:
    0: Service arm
    1: platform linux/arm64 is not this host's (linux/amd64); Ashrigg runs services natively for the host
```

## Publish ports

| Option | What it does | Example |
| :--- | :--- | :--- |
| A port without a host IP | Published on 127.0.0.1, not on every interface as Docker does | `"8080:8080"` |
| A port with `0.0.0.0` | Published on all interfaces | `"0.0.0.0:8080:8080"` |
| A container port alone | Published on a free port, as Docker Compose does; `compose ps` and `compose port` show it. (`ashrigg run -p 8080` keeps host port 8080) | `"80"`, or `target: 80` without `published` |
| An empty host port | Published on a free port, as Docker does, with a note; `run` prints the port it got | `"${PORT}:80"` with `PORT` unset |
| A port range | Publishes each port, as Docker does; the two ranges must be the same length | `"8000-8002:9000-9002"`, or `"8000-8002"` alone |

The note for an empty host port, as `compose config` prints it under the
service (the empty port reads as 0):

```text
  note: port 0:80 has no host port (an unset variable?): it is published on a free one, as Docker does, which `run` prints
```

## Mount files, secrets and configs

- **A bind mount's source that doesn't exist** is created as a directory
  at `up`, as Docker does, with a note:

  ```text
  note: /home/me/app/data does not exist: `up` creates it as a directory, as Docker does (create it first if the service expects a file there)
  ```

  With `bind: create_host_path: false`, `up` refuses instead.
- **A volume's `cached`, `delegated` and `consistent`** options change
  nothing, as on Linux under Docker.
- **`secrets` and `configs`** work as Docker Compose reads them without
  Swarm (Docker's cluster mode). The source is a `file:`, a variable's
  value (`environment:`), or, for a config, its `content:`. It is bound
  read-only at `/run/secrets/NAME` for a secret, at `/NAME` for a config,
  or at the entry's `target`.
- **`external` secrets and configs** live in Swarm's or a platform's store,
  and are refused:

  ```text
  Error: In compose.yaml

  Caused by:
      secrets db_password is external: it lives in Swarm's or a platform's store, which ashrigg compose doesn't read; give it a file: here
  ```

- **`uid`, `gid` and `mode`** on a secret or config are noted and ignored:

  ```text
  note: secrets db_password: uid, gid and mode ignored: the file keeps its own
  ```

A secret read from a file:

```yaml
services:
  db:
    image: postgres:16
    secrets: [db_password]
secrets:
  db_password:
    file: ./db_password.txt
```

## Choose a service's network

| Option | What it does | Example |
| :--- | :--- | :--- |
| `network_mode: service:NAME` | Shares that service's network, as Docker does. The service starts after it, and its ports are published on it | `network_mode: service:vpn` |
| `network_mode: none` | Leaves the service without a network | `network_mode: none` |
| `network_mode: host` | Puts the service on the host's network, where the other services don't reach it by name. Its `ports` are ignored, with a note | `network_mode: host` |
| `network_mode: bridge` | The project's network | `network_mode: bridge` |
| `network_mode: container:NAME` | Refused: there is no container outside the project | |
| `extra_hosts: NAME:host-gateway` | The host's address, as Docker's. A host service answers there if it listens on all interfaces (0.0.0.0), not on 127.0.0.1 alone (`run` says so) | `extra_hosts: ["host.docker.internal:host-gateway"]` |
| `links` | An alias becomes a host name too | `links: ["db:database"]` |
| `hostname` | Sets the service's host name, as `run --hostname` | `hostname: web1` |
| `dns`, `dns_search`, `dns_opt` | Replace those lines of the service's `/etc/resolv.conf`, as `run --dns`, `--dns-search` and `--dns-option` | `dns: 1.1.1.1` |

The notes and refusal for `network_mode`:

```text
  note: ports ignored with network_mode host: the service uses the host's ports
  note: network_mode host: the host's network; the other services do not reach it by name, nor it them
```

```text
Error: In compose.yaml

Caused by:
    0: Service app
    1: network_mode container:vpn shares a container outside this project, which Ashrigg does not have; use service:NAME for one of the project's services
```

## Reuse parts of a file

These are read as Docker Compose reads them:

- **YAML merge keys:** `<<: *defaults` from an `x-` anchor, an anchor
  that merges another in turn, and lists such as `<<: [*base, *logging]`,
  where the first entry wins.
- **`extends`:** a service of the same file, or of `extends.file`, whose
  relative paths stay that file's. Lists such as `ports` and `volumes` add
  to the base's, `environment` and `labels` merge key by key, and
  `command` or `image` replace the base's. Unlike Docker Compose, a chain
  of `extends` may be 32 services long at most: a longer one is refused,
  naming the service where it stopped.
- **`include`:** brings in another file's services, volumes, secrets and
  configs. Its relative paths are from its own directory (or
  `project_directory`), and its variables from that directory's `.env`
  (or its `env_file`). A service defined in both files is refused, as in
  Docker Compose.
- **`compose.override.yaml`:** without `-f`, the first of
  `compose.override.yml`, `compose.override.yaml`,
  `docker-compose.override.yml` and `docker-compose.override.yaml` beside
  the compose file is merged over it, as Docker Compose does: a service in
  both merges as under `extends`, new services are added, and its
  relative paths are the project directory's. With `-f`, only that file
  is read. Docker Compose also merges several `-f` files; Ashrigg reads
  one and refuses a second `-f`, so merge them into one file.
- **Variables** are interpolated as Compose does, from the environment and
  then `.env`. In the example above, `${DB_PASSWORD:-secret}` is
  `secret` unless `DB_PASSWORD` is set.
- **`env_file`** lines are read as Compose reads them: `${NAME}` comes
  from the environment and then the file's earlier lines (single quotes
  keep a `$` as it is), a bare `NAME` takes the environment's value (or is
  left out), and ` #` starts a comment. In the long form,
  `- path: local.env` with `required: false` skips a file that doesn't
  exist. Unlike Docker Compose, an env file's values may come to 16 MiB
  in all, and one interpolated value to 16 MiB: past that, Ashrigg
  refuses the file and names the line. All the services' environments,
  secrets and configs written from variables, and the services' merged
  `extends` definitions, may come to 64 MiB in all.

```yaml
x-defaults: &defaults
  environment:
    LOG_LEVEL: info
services:
  web:
    <<: *defaults
    build: ./web
  worker:
    extends: web
    command: ["python", "worker.py"]
```

## Set limits and other run options

| Option | What it does | Example |
| :--- | :--- | :--- |
| `read_only: true` | Makes the service's root file system read-only, as `run --read-only`. Without it the root is writable, as under Docker Compose | `read_only: true` |
| `mem_limit` | `run --memory`, with its warning where the limit can't be set | `mem_limit: 512m` |
| `cpus` | `run --cpus`, with its warning where the limit can't be set | `cpus: 1.5` |
| `cpu_shares` | `run --cpu-shares`, with its warning where the limit can't be set | `cpu_shares: 512` |
| `shm_size` | `run --shm-size`, with its warning where the limit can't be set | `shm_size: 256m` |
| `memswap_limit` | `run --memory-swap` | `memswap_limit: 1g` |
| `pids_limit`, `cpuset`, `cpu_period`, `cpu_quota`, `mem_reservation`, `oom_score_adj` | `run`'s flags of those names | `pids_limit: 200` |
| `blkio_config` | `weight` and the per-device weights and limits, as `run --blkio-weight` and its kin | `blkio_config: { weight: 300 }` |
| `sysctls` | `run --sysctl`; a `net.*` one is left out with a note | `sysctls: { kernel.shmmax: 1073741824 }` |
| `stop_signal`, `stop_grace_period` | the signal `stop` and `down` send, and the time before they kill | `stop_grace_period: 30s` |
| `ipc`, `uts`, `pid` | `host` (and `ipc: none`), as `run --ipc`, `--uts`, `--pid` | `ipc: host` |
| `cgroup`, `userns_mode` | `cgroup: host` or `private`; `userns_mode: host` only | `cgroup: private` |
| `domainname`, `annotations` | `run --domainname` and `--annotation` (no `run.oci.*`, `org.criu.*` or `krun.*` key: [how `run` differs](run.md#know-how-run-differs-from-docker)) | `domainname: example.com` |
| `ulimits` | `run --ulimit`, a number or `soft` and `hard` each | `ulimits: { nofile: { soft: 65536, hard: 65536 } }` |
| `privileged: true` | `run --privileged`, with its warning: every capability inside the container's user namespace and no seccomp profile, but no host devices and nothing your own user can't do; `ASHRIGG_REFUSE_PRIVILEGED=1` refuses it | `privileged: true` |
| `group_add` | `run --group-add`: groups by name from the image's `/etc/group`, or by number | `group_add: [audio]` |
| `pull_policy` | `always`, `never` or `missing` (`if_not_present` and `build` are `missing`), as `run --pull`; `up --pull` wins. `daily`, `weekly` and `every_12h` pull a missing image only, with a note | `pull_policy: always` |

## Give services fixed addresses

```yaml
services:
  dns:
    image: coredns/coredns:1.11.1
    networks:
      cluster: { ipv4_address: 172.29.0.10 }
  node:
    build: .
    dns: [172.29.0.10]
    networks: [cluster]
networks:
  cluster:
    ipam:
      config:
        - subnet: 172.29.0.0/16
```

Every service of a project is on one network. A top-level network's
`ipam` subnet (and its `gateway`, else the subnet's first usable address, such as `172.29.0.1`) becomes
that network's, and a service's `ipv4_address` on it is the service's
address; the others take the next free ones. An address outside the
subnet, the gateway, or one two services give is refused, as Docker
refuses it. Addresses on a network with no `ipam` subnet, on more than one
network, or on a subnet over `10.0.2.0/24` (the network Ashrigg's outbound
traffic goes through; another `10.0.N.0/24` on a host whose own routes use
that one) are left out with a note, and those services take addresses as
usual. A gateway on the subnet's network or broadcast address, and a subnet in
the loopback, link-local, multicast or reserved blocks, are refused. The rest of `networks` (aliases, a second network) is
ignored with a note.

A network with `external: true` or `external: {name: …}` (one a reverse
proxy's project shares, say) is not joined, and each service on it says
so with a note; that includes `default` made external, for services that
name no network. Docker
Compose attaches the service to that network, and refuses when it
doesn't exist; here other projects' services can't reach this one
through it, so publish a port (`ports:`) for them instead.

Because there is one network, services that a file puts on separate
networks can reach each other: a file can't keep its front end away from
its database that way. A network with `internal: true` has no outbound
access when every service is only on internal networks, as on Docker;
`compose config` then prints `network: internal (no outbound access)`.
Published `ports:` still answer on the host there, where Docker leaves an
internal-only service unpublished. In a file that mixes internal and
other networks, the one network keeps its way out, and each service
that is only on internal networks says so with a note.

With `ASHRIGG_NETWORK=none` in the environment of `compose up`, the
project's network has no outbound access either, as `run` has none. A
project already up keeps the network it started with: `up -d` and
`compose run` then refuse, naming `compose down`, then `up`.

## Know which projects don't start unchanged

Most Compose files that start under Docker start here as they are. Three
kinds don't, by design:

| What stops `up` | Examples | What to do |
| :--- | :--- | :--- |
| A built service's Dockerfile has `RUN` steps that `init` doesn't take over. Ashrigg runs no `RUN` line, and the message names the line | a global `npm install`, `curl … \| sh`, `sed` on a config file | move what the step does into the service's `ashrigg.yaml` (its packages, its build), or run that project with `docker compose` |
| A built service's inputs aren't locked yet | an unpinned `requirements.txt`, a git dependency with no checksum | run `ashrigg compose lock` once, commit the locks it writes, then `up` |
| A bind source is missing, and only root could create it. Docker's daemon creates it as root; Ashrigg runs as you | `/path/to/config`, `/env/redis.conf` | create it yourself, or point the bind at a path under the project. Ashrigg creates missing sources that your user can create |

## Know what Ashrigg ignores or refuses

Keys Ashrigg doesn't act on (`container_name`, `labels`, `networks` but
for its addresses and `internal`, `stdin_open`, `tty`) are ignored with a note. So are `mem_swappiness` and
`oom_kill_disable` (cgroup v2 has no such setting), `attach: false`,
`deploy` and `develop` (for `docker compose watch`):

```text
  note: networks ignored
  note: deploy ignored (Swarm's replicas, placement and limits): one container, without limits
  note: develop ignored: it configures `docker compose watch`, which ashrigg compose doesn't have
```

GPUs (`gpus:`, or `deploy.resources.reservations.devices`) are refused:
Ashrigg doesn't give containers GPUs yet ([When to keep
Docker](when-to-keep-docker.md#gpus)).

pgAdmin's image listens on 8080 under Ashrigg, not 80: no-new-privileges
strips the file capability it binds port 80 with. Publish 8080, as the hint
says.

Some keys are still refused by name. The message says to remove the key,
or to run that project with `docker compose`:

```text
`KEY` is not supported by ashrigg compose; remove it, or run this project with docker compose
```

A key that isn't in Compose at all is usually a typo. The message names
the nearest key, where one is close:

```text
Service web
`imagee` is not a compose key; did you mean `image`?
```

Next: [Dev containers](devcontainers.md), or [When to keep Docker](when-to-keep-docker.md).
