# Configure a build with ashrigg.yaml

This page lists every key of `ashrigg.yaml`, the file that tells
Ashrigg what its detection gets wrong.

Most projects need no `ashrigg.yaml`: `build` reads the lockfiles and
the project's own files, and `init` writes one from a Dockerfile. When you
do write one, set only what detection gets wrong. Whatever the file leaves
out is detected from the project's files. With an `ashrigg.yaml`, a build
no longer reads the `Dockerfile`: set `entrypoint:`, `port:`, `env:` and
`user:` here, or run `init`, which writes them from it.

A short `ashrigg.yaml` for a Python app:

```yaml
runtime: python:3.13
entrypoint: app.py
port: 5000
packages: [libpq5]
user: "1000"
```

A complete example, using only keys this page lists:

```yaml
app: my-app
runtime: python:3.13
entrypoint: app.py
args: [--workers, "4"]
port: 5000
env:
  LOG_LEVEL: info
health: /healthz
user: "1000"
packages: [libpq5, curl]
build-packages: [libpq-dev]
volumes: [/srv/data]
labels:
  team: tools
stop-signal: SIGINT
healthcheck:
  test: ["CMD-SHELL", "curl -f http://localhost:5000/ || exit 1"]
  interval: "5s"
  retries: 3
```

Put the file in the project's directory, next to its lockfiles, and build
as usual:

```sh skip=example project
ashrigg build .
```

The build reads the file, and everything it leaves out is detected.

## Fix a key Ashrigg doesn't read

A key Ashrigg doesn't read changes nothing, and `build` says so with a
warning that names the nearest key it does read. A misspelled `pakages:`
reads "did you mean `packages`?".

```yaml
pakages: [libpq5]   # warned about, and changes nothing
```

## Know which keys are refused

A key that would loosen a container's confinement (`privileged`,
`security_opt`, `no_new_privileges`) is refused: only `ashrigg run`'s
own command line can do that.

```yaml
privileged: true
```

```text
Error: ashrigg.yaml sets privileged: a project file can't change a container's no-new-privileges or privileges; remove it (to run setuid programs such as su in one container, start it with `ashrigg run --security-opt no-new-privileges=false`)
```

## Security settings

The settings that make Ashrigg stricter, or looser, are yours, not the
project's: they are flags and environment variables, and no `ashrigg.yaml`
key sets them.

```sh skip=example settings
export ASHRIGG_REQUIRE_SANDBOX=1 ASHRIGG_NETWORK=none
ashrigg build .
```

| Setting | What it does |
| :--- | :--- |
| `--require-sandbox`, `ASHRIGG_REQUIRE_SANDBOX=1` | refuses any build step this host can't confine (no unprivileged user namespaces; macOS and Windows natively) instead of running it with a warning, and a `lock` in which uv would run the project's build backend unconfined |
| `--allow-unix-sockets`, `ASHRIGG_ALLOW_UNIX_SOCKETS=1` | lets a step the project gives `build_unix_sockets: true` make Unix sockets, which reach the host's (the Docker socket, ssh-agent); without it such a step is refused |
| `ASHRIGG_NETWORK=none` | runs containers with no network unless `run --net` gives one; the default is outbound access |
| `ASHRIGG_READ_ONLY=1` | gives containers a read-only root by default |
| `ASHRIGG_REFUSE_PRIVILEGED=1` | refuses `run --privileged`, `--cap-add ALL` and `--security-opt seccomp=unconfined` before the container starts, and so compose's `privileged: true`, and `exec --privileged`; an API service started with it set refuses as with `--refuse-privileged` |
| `ASHRIGG_PUBLISH_LOOPBACK=false` | leaves a service that listens only on the container's loopback unpublished, as Docker's `-p` |
| `system service --refuse-privileged` | the API service refuses privileged containers and execs (`--privileged`, `CapAdd: ALL`, `seccomp=unconfined`) |
| `system service --isolate-default-network`, `--no-new-privileges` | the API service's other strict settings ([Secure the Docker API service](api-service-security.md)) |

## Set the app

| Key | What it does | Example |
| :--- | :--- | :--- |
| `app` (or `name`, `app_name`) | The image's name; without it, the directory's name | `app: my-app` |
| `runtime` | The language and its version: `python:3.13`, `node:24`, `bun`, `go`, `rust`, `c`, `c++`, `java:21`, `ruby:3.4`, `php:8.4`, `dotnet:10`; or `static` (a static site) and `base` (the base image with packages, no language). Without a version, Ashrigg's default: `runtime: python` with `entrypoint: main.py` builds a script with no dependency file | `runtime: node:24` |
| `entrypoint` | The program to start, relative to the app. As a list, the program and its own words, which stay before the arguments given to `run`, as a Dockerfile's `ENTRYPOINT` keeps them | `entrypoint: app.py`, `entrypoint: [app.py, --fixed]` |
| `args` | Its arguments: the image's `Cmd`, which arguments given to `run` replace | `args: [--workers, "4"]` |
| `port` | The port it listens on (without it: 8080, or the `Dockerfile`'s `EXPOSE` when there is no `ashrigg.yaml`) | `port: 5000` |
| `env` | Environment variables of the image | `env: { LOG_CHANNEL: stderr }` |
| `base` | A base image by digest (`name@sha256:…`) instead of the one Ashrigg picks | `base: debian:trixie-slim@sha256:a72b4433de1cf7d6bae0c4cee74d0547f58601a643b3375f070c51600d63b6b2` |
| `health` | An HTTP path for the readiness probe of the Deployment that `--k8s-manifest` writes ([Kubernetes](kubernetes.md)) | `health: /healthz` |

## Set up the image

| Key | What it does | Example |
| :--- | :--- | :--- |
| `user` | The user it runs as, as Docker's `USER`: `uid`, `uid:gid`, a name, or a variable the base image's Env sets (`"$APP_UID"`, .NET's: 1654, also for a NativeAOT program) | `user: "1000"` |
| `users` | Users to add, as `useradd --create-home`: `name`, `uid` (without it, the first free from 1000, as `useradd` picks it), `gid`, `home`, `shell`, `non-unique`, `system` (a system account: without `uid`, the highest free below 1000, as `useradd -r` picks it) | `users: [{ name: dev, uid: 1001, shell: /bin/bash }]` |
| `packages` | Debian or Ubuntu packages from the base's release, locked by `ashrigg lock` | `packages: [libpq5]` |
| `build-packages` | Packages for confined compiles only, not in the image | `build-packages: [libssl-dev]` |
| `package-sources` | Third-party apt repositories: `name`, `url`, `suite`, `components`, `key`, `fingerprint`, `packages` | see below |
| `accept-eulas` | Packages whose license prompt you accept; such a package is refused without it | `accept-eulas: [msodbcsql18]` |
| `debconf` | Answers for the packages' install questions, one `debconf-set-selections` line each | `debconf: ["locales locales/default_environment_locale select de_DE.UTF-8"]` |
| `strict-reproducibility` | Fail where a package's install can't be made reproducible, instead of warning | `strict-reproducibility: true` |
| `strict-maintainer-scripts` | Refuse packages with install scripts on a base without dpkg, instead of warning | `strict-maintainer-scripts: true` |
| `keep-generated-secrets` | Keep the keys install scripts generate (SSH host keys) in the image, shared by every container | `keep-generated-secrets: true` |
| `downloads` | Files fetched into the image, each checked by SHA-256: `url`, `to`, `sha256`, `extract`, `executable`, `architecture`, `owner` | see below |
| `files` | Project files at other image paths, as `COPY`: a path, or `{ from, to }`. `../` reaches up to the top of the Git work tree that holds the project, not past it, and not at all outside Git or where that work tree holds your home directory. A file over 2 GiB, or not a regular file, is refused | `files: [{ from: deploy/nginx.conf, to: /etc/nginx/conf.d/ }]` |
| `app-root` | Where the app expects its files, when not `/app` (a link to `/app`) | `app-root: /var/www/motionui` |
| `workdir` | Docker's `WORKDIR` for an image that keeps no files there (a plain base's): the working directory, made where the base has none. Not with `app-root` | `workdir: /srv` |
| `volumes` | Docker's `VOLUME`: directories where a container keeps its data | `volumes: [/srv/data]` |
| `labels` | Docker's `LABEL`. Labels under `dev.ashrigg.` are Ashrigg's own records of the build: they are ignored with a warning, and a base image's aren't copied into the image | `labels: { team: tools }` |
| `stop-signal` | Docker's `STOPSIGNAL` | `stop-signal: SIGINT` |
| `healthcheck` | Docker's `HEALTHCHECK`: `test`, `interval`, `timeout`, `start-period`, `start-interval`, `retries`; `from-dockerfile: true` (written by `init`) leaves the check out, with a warning, when the image lacks the program it runs | see the complete example above |
| `init` | `false` leaves out Ashrigg's init (PID 1, which forwards signals and reaps processes) | `init: false` |
| `dependency-layers` | At most this many dependency layers, for clusters that unpack many layers slowly ([Kubernetes](kubernetes.md)) | `dependency-layers: 8` |

### Add a third-party apt repository

`package-sources` adds a vendor's repository; `accept-eulas` accepts the
license prompt of a package from it:

```yaml
packages: [msodbcsql18]
package-sources:
  - name: microsoft
    url: https://packages.microsoft.com/debian/12/prod
    suite: bookworm
    components: [main]
    key: https://packages.microsoft.com/keys/microsoft.asc
    fingerprint: BC528686B50D79E339D3721CEB3E94ADBE1229CF
accept-eulas: [msodbcsql18]
```

### Fetch a file into the image

```yaml
downloads:
  - url: https://github.com/entropia/tip-toi-reveng/releases/download/1.8.1/tttool-1.8.1.zip
    extract: tttool
    to: /usr/local/bin/tttool
    executable: true
```

## Configure a language

Each section is read only by its language's build. Every section but
`node:` refuses a key it doesn't know; unknown keys in `node:` are warned
about.

| Section | What it does: its keys | Example |
| :--- | :--- | :--- |
| `python:` | Python's build: `build`, `build_env`, `build_network`, `build_unix_sockets`, `build_requirements`, `bytecode`, `groups`, `extras`, `path_packages`, `dependencies` | `python: { path_packages: [../open-security-shared] }` |
| `glibc` | Beside `python:`: a custom `base:`'s glibc, for choosing wheels | `glibc: "2.41"` |
| `node:` | Node.js's build: `build`, `build_env`, `build_network`, `build_unix_sockets`, `ignore_scripts`, `prebuilt`, `workspace`, `output`, `production_dependencies`, `keep_dev`, `dependencies`, `node_env` | `node: { build: build, keep_dev: [tsyringe] }` |
| `bun:` | Bun's image: `image` (`slim` or `distroless`), `compile` | `bun: { image: distroless }` |
| `frontend:` | A JavaScript frontend built first (Python, PHP, Ruby, Go, Rust, Java, C and C++, .NET, static sites): `path`, `build`, `output`, `build_env`, `build_network`, `build_unix_sockets`, `after_build` | `frontend: { build: build, output: [public/build] }` |
| `java:` | Java's build: `options`, `classes`, `sources`, `resources`, `kotlin_sources`, `repositories`, `jar`, `jdk`, `jetty` (`modules`, `webapp`) | `java: { jetty: { modules: [ee10-deploy, ee10-annotations] } }` |
| `go:` | Go's build: `cgo`, `package`, `ldflags`, `tags`, `toolchain`, `plugins`, `generate` | `go: { package: ./cmd/syncthing }` |
| `rust:` | Rust's build: `target`, `toolchain`, `features`, `package`, `default_features`, `build_network`, `build_env`, `build_downloads` | `rust: { features: tls }` |
| `c:`, `cpp:` | C and C++ builds: `sources`, `cflags` (`cpp:`: `cxxflags`, `std`), `ldflags`, `libs`, `static`, `cmake_args`, `make_args`, `make_targets`, `configure_args`, `outputs`, `dependencies`, `build_network`, `vcpkg` | `cpp: { std: c++20, cxxflags: [-Wall] }` |
| `apk:` | Locked Wolfi packages for C dependencies: `lock`, `runtime` | `apk: { lock: apko.lock.json, runtime: [ca-certificates-bundle] }` |
| `zig:` | A zig release as the C and C++ compiler | `zig: 0.13.0` |
| `ruby:` | Ruby's build: `build`, `build_unix_sockets`, `build_image` (`build_network` is refused: not supported yet) | `ruby: { build: SECRET_KEY_BASE_DUMMY=1 bin/rails assets:precompile }` |
| `php:` | PHP's build: `build`, `build_unix_sockets`, `extensions`, `root`, `full_base` (`build_network` is refused: not supported yet) | `php: { full_base: true }` |
| `dotnet:` | `properties` (MSBuild's `/p:`), `k8s_snapshot` (lets `push --k8s-snapshot` capture a JIT app, [Kubernetes](kubernetes.md)) | `dotnet: { properties: [LibraryRestore=false] }` |
| `static:` | A static site: `root`, `fallback`, `trunk` (`path`, `version`, `rust`, `build_env`) | `static: { fallback: index.html }` |

A static site with a frontend built first:

```yaml
app: my-site
runtime: static
frontend:
  build: build
  output: [dist]
static:
  fallback: index.html
```

### Pass variables and sockets to a build step

A language's own build step (`node.build`, `python.build`,
`frontend.build`, and cargo under `rust.build_network`) sees a fixed
environment, an empty home directory, and the host variables its
`build_env` lists:

```yaml
node:
  build: build
  build_env: [VITE_*, SENTRY_AUTH_TOKEN, API_URL=https://api.example.com]
```

- `NAME` passes that variable, `PREFIX_*` every variable with the prefix,
  and `NAME=default` the variable or else the default.
- `PREFIX_*` leaves out names that hold `TOKEN`, `SECRET`, `PASSWORD`,
  `PASSWD` or `CREDENTIAL` in any case, and `JWT`, private keys and
  connection strings; list such a variable by its exact name. `API_KEY`
  names pass, for a frontend's public keys.
- Under `rust.build_network`, cargo's own secret variables
  (`CARGO_REGISTRY_TOKEN`, `CARGO_REGISTRY_SECRET_KEY`) never reach build
  scripts.
- A setting the step read from `~` (`~/.npmrc`) belongs in the project, or
  in a variable `build_env` lists.
- `build_unix_sockets: true` takes effect only with your
  `--allow-unix-sockets` ([Security settings](#security-settings)); the
  project alone can't turn it on.

### Keep a language's paths inside the repository

Paths a project names for its build must resolve inside the Git work tree
that holds it (outside Git: inside the project): Python's local packages
(`python.path_packages`, a path dependency in a lock, a local wheel),
`java.jar` and a runnable jar's `Class-Path` jars, `java.sources` and the
other Java directories. A link that leads out is refused, naming where it
resolves.

### Node.js settings detection fills in

- A project `.npmrc` with `ignore-scripts=true` (Yarn 2+:
  `enableScripts: false`) means `node.ignore_scripts: true`, unless
  `ashrigg.yaml` says otherwise.
- `node.keep_dev` keeps devDependencies in the image, for a start command
  that runs one (a dev server, `react-scripts start`).
- `node.node_env: unset` leaves `NODE_ENV` unset; otherwise Ashrigg's
  Node.js images set `NODE_ENV=production`.

## What `init` writes from a Dockerfile

```sh skip=example project
ashrigg init
```

`init` writes `ashrigg.yaml` (and `apko.yaml` for Alpine's `apk` lines)
from the project's Dockerfile, and prints what each line became. It never
writes through what is there: anything at `ashrigg.yaml`, a link included,
stops it ("… already exists"), and an `apko.yaml` there is kept, with a
note.
Without a Dockerfile, `init` says a project with its lockfile builds
without one.

| In the Dockerfile | In `ashrigg.yaml` |
| :--- | :--- |
| `CMD npm run dev` (`yarn dev`, `pnpm run dev`) | the `dev` script's command, when it is `node FILE` or a dependency's program |
| `CMD npx BIN` (`pnpm exec`, `yarn exec`, `bunx`) | the installed program of that dependency |
| `ENV PORT=N` with no `EXPOSE` | `port: N` |
| A known dev server with no port of its own | its default as `port:` (ng 4200, Vite 5173, react-scripts, Next and Nuxt 3000, Astro 4321, Gatsby 8000, Vue CLI and webpack 8080) |
| A dev server, with `npm ci` keeping devDependencies | `node: { keep_dev: [...] }` with every devDependency, and `node_env: unset` where the Dockerfile sets no `NODE_ENV` |
| A web server's image with only its configuration copied in (`FROM nginx` and `COPY nginx.conf /etc/nginx/...`) | `runtime: base`, with the files as `files:` |
| A language's image that copies nothing from the project (`FROM php:8.5-apache`, the code mounted as a volume) | `runtime: base` with that command |
| `HEALTHCHECK` | `healthcheck:` with `from-dockerfile: true`: the build keeps it where the image has the program it runs, else leaves it out with a warning ([Run](run.md#check-a-containers-health)) |
| `java -jar app.jar` | the jar, which must be inside the project's Git work tree |

Where the Dockerfile's program is in a directory below the project, `init`
writes the file there, inside the project. `compose up` and
`build -f Dockerfile` make the same translation in memory, without writing
it.

Next: [Build an existing project](first-build.md), or [Troubleshooting](troubleshooting.md).
