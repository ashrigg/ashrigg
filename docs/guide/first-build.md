# Build an existing project

This page builds an image from a project you already have, with or without
a Dockerfile.

Ashrigg builds an image from the project's lockfiles, the files that pin
every dependency's exact version and hash. It doesn't run a Dockerfile's
`RUN` lines: each locked package is downloaded once, verified against its
hash, and becomes its own layer. The build itself has no network, except
where a project needs it and says so (see the last section).

```sh check=project:dockerfile-app
cd my-project
ashrigg init            # or: ashrigg init -f docker/Dockerfile.prod --target app
ashrigg build
```

```text
[init] runtime python:3.12 from FROM python:3.12-slim (line 1)
[init] entrypoint app.py from python app.py
[init] port 8080 from EXPOSE
[init] the Dockerfile's other lines:
…
[init] wrote ./ashrigg.yaml
…
[build] Python image sha256:… -> .ashrigg/oci-layout in …ms (no pip, no interpreter, no container execution)
```

`init` writes `ashrigg.yaml` from the Dockerfile and reports what it did
with each line; `build` then builds the image from it.

## Turn a Dockerfile into `ashrigg.yaml`

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`, the
file builds read from then on. It reports every Dockerfile line as mapped or
dropped, with the reason, so you can see what it left out.

Then it lists what the image will differ in from the Dockerfile's: a start
argument, the `USER`, a directory's owner, a `VOLUME`, the port, the
language's version and the like. Each comes with the `ashrigg.yaml` key
that keeps the Dockerfile's, or a note that no key does. `build -f` prints
the same list.

1. Run `ashrigg init` (the example above).
2. Review `ashrigg.yaml` and commit it beside the lockfiles.
3. If `init` refuses a step, its message names the line and what to write
   instead.

### Build without `ashrigg.yaml`

A `build` without `ashrigg.yaml` reads only the project's own files. From
the `Dockerfile`'s final stage it takes what `run` depends on, as Docker's
image has it (the start command and port only when the `Dockerfile`'s
language is the one Ashrigg detects):

- the start command (`ENTRYPOINT` and `CMD`, as `init` maps them) and the
  port (`EXPOSE`), so `run -p` reaches the port the Dockerfile names;
- `ENV`, except the toolchain's and paths' variables, such as `PATH` and
  `JAVA_HOME`, which Ashrigg sets itself;
- `USER`.

It prints what it took and left out. When the Dockerfile sets more (build
flags, packages, or steps `init` can't translate), the build prints one
note naming them. What each language
supports differs.

### Dockerfiles on a plain base

A Dockerfile whose final stage is on a base that is no language's (nginx, a
distribution, a vendor's image), in a project with no language Ashrigg
finds, becomes `runtime: base`. Its lines map like this:

| Dockerfile | `ashrigg.yaml` |
|---|---|
| the project files it copies | `files:` |
| a `WORKDIR` other than `/app` that files are copied into | `app-root:` |
| a `WORKDIR` nothing is copied into | `workdir:` |
| an `ADD` of local files that aren't archives | read as a `COPY` |
| the last `STOPSIGNAL` | `stop-signal:` |
| the last `HEALTHCHECK` | `healthcheck:`, kept where the image has the program it runs (see [Run an image](run.md), "Run it in the background") |

`files:` leaves out what the project's `.dockerignore` lists, as Docker's
build context does, and says so for each entry it leaves out whole.
A Dockerfile's own ignore file (`Dockerfile.prod.dockerignore` beside
`Dockerfile.prod`) is read in place of `.dockerignore` by `build -f` and
by `compose` for that Dockerfile, as `docker build` reads it. `init`
writes `ashrigg.yaml` for later builds that don't name the Dockerfile,
so it names the lines `.dockerignore` lacks: put them in `.dockerignore`.
Where the project has a `.ashriggignore`, it is read for the application
layer instead of either, and `files:` reads no ignore file: keep those
paths out of `files:` by hand.
Whatever `.dockerignore` says, the directories `.git/`, `.hg/`, `.svn/`,
`.venv/`, `venv/`, `__pycache__/` and `target/` stay out at any depth,
unless a `.dockerignore` `!` line names a path inside one (`!target/release/app.jar`)
or `.ashriggignore` takes one back (`!.venv/`). A broad line such as
`!src` doesn't bring back `src/.git/`, which `docker build` would copy.
A `COPY` pattern (`COPY *.conf /etc/app/`) becomes the files it matches,
and `COPY --parents` keeps their paths. `COPY --exclude` is left out with
a note, so put its paths in `.dockerignore` too. Ashrigg's own
`.ashrigg/` directory is never copied.

### System packages and set-id bits

`apt-get install` and `apk add` lines become `packages:`, locked by
`ashrigg lock` and installed from the base's own release. Their layers
leave set-id bits out, the file mode bits that make a program run with its
owner's rights. The build warns for each file:

```sh check=project:python-hello
echo 'packages: [sudo]' >> ashrigg.yaml
ashrigg lock > /dev/null
ashrigg build 2>&1 | grep -E 'set-id|Error'
```

```text
[packages] warning: /usr/bin/sudo is set-id (4755) in its package; the layer leaves set-id bits out
```

So `sudo`, `su` or `passwd` installed through `packages:` (or a translated
`apt-get install`) doesn't raise a process's rights in the image, where under
Docker it would. A Dockerfile that gives its user passwordless `sudo` needs
another way to run what it ran as root, such as `user:` or a step at build
time. Set-id bits in the base image's own layers are kept.

## Build from a Dockerfile each time

To build from the Dockerfile without writing `ashrigg.yaml`, as
`docker build -f` does, give it to `build` (and to `lock`, for the
lockfiles). This is the same translation, in memory, each time:

```sh check=project:dockerfile-app
ashrigg lock -f docker/Dockerfile.prod --target app
ashrigg build -f docker/Dockerfile.prod --target app --build-arg VERSION=1.2
```

Without `-f`, `--build-arg` and `--target` apply to the project's own
`Dockerfile` the same way, where it has no `ashrigg.yaml`.

`compose up` builds a service's `build.dockerfile` this way.

## Build a project without a Dockerfile

A project with a lockfile and a short `ashrigg.yaml` builds directly. This
is Ashrigg's Python example, from a copy of the `ashrigg/ashrigg`
repository ([the guide's conventions](README.md)):

```sh
cat examples/python-hello/ashrigg.yaml
ashrigg build examples/python-hello --out-dir "$GUIDE_TMP/python-hello"
ashrigg check --layout "$GUIDE_TMP/python-hello"
```

```text
app: python-hello
runtime: python:3.12
entrypoint: app.py
port: 8080
…
[build] Python image sha256:… -> …python-hello in …ms (no pip, no interpreter, no container execution)
[check] Verified 13 layer(s), config and manifest blob integrity for linux/amd64. This is not a full OCI conformance certification.
```

The first four lines are its `ashrigg.yaml`. The image is an OCI layout, the standard directory form of an image.
`--docker-tar FILE` also writes an archive for `docker load`.

A script with no dependency file needs only the runtime and the file to
run in `ashrigg.yaml`. A bare `runtime: python` (or `node`, `ruby`, `php`)
takes Ashrigg's default version:

```yaml
runtime: python
entrypoint: main.py
```

## Know what `.ashrigg/` holds

`ashrigg build` writes the image to `.ashrigg/oci-layout` in the directory
it runs in, not in the project it's given. So `ashrigg build services/api`
from a repository's root leaves the image in the root's `.ashrigg/`, where
`run` and `push` look for it then. Elsewhere they say so:

```sh check=exit:125
cd "$GUIDE_TMP" && ashrigg run 2>&1
```

```text
Error: No image at .ashrigg/oci-layout: `ashrigg run .` builds this directory's project and runs it, and `ashrigg build` writes its image there (`build -o DIR` to DIR); or name a project directory, an OCI layout or a registry image (registry.example.com/app:tag)
```

Two builds into the same layout take turns: the second prints
`[build] waiting for another build writing .ashrigg/oci-layout` and goes on
once the first is done. To build several services at once from one
directory, give each its own `-o`:

```sh skip=needs a repository with several services
ashrigg build services/api -o out/api &
ashrigg build services/web -o out/web &
wait
```

`.ashrigg/` in a project also keeps Ashrigg's working files.
It holds a `.gitignore` of its own, so nothing needs adding to the
project's. Rust, C, C++ and cgo builds keep their objects in
`.ashrigg/native`, so they need the project's directory writable, and a
read-only checkout is refused with a message saying so. Python, Node.js,
Ruby, Java and pure Go projects build from a read-only checkout.

## Choose where the image goes

`-o` (or `--output`) takes Docker's `type=…,dest=…` forms too:

| Option | What it does | Example |
|---|---|---|
| `-o DIR` | writes the OCI layout in DIR, which `run DIR` and `push` read | `-o out` |
| `-o type=oci,dest=FILE` | writes the OCI layout as a tar (also `docker save`'s format); `tar=false` writes the directory | `-o type=oci,dest=app.tar` |
| `-o type=docker,dest=FILE` | writes an archive for `docker load` | `-o type=docker,dest=app.tar` |
| `-o type=docker` or `-o type=image` | names the image in the store (as `-t`) | `-o type=image` |
| `-o type=local,dest=DIR` | writes the image's files | `-o type=local,dest=rootfs` |
| `-o type=tar,dest=FILE` | writes the image's files as a tar; `dest=-`, or `-o -`, writes stdout | `-o -` |

A bare `-o DIR` differs from Docker's, which writes the image's files. Here
it stays the layout, since `build -o DIR` and then `run DIR` is how these
pages run an image. Use `type=local,dest=DIR` for the files.

With several `--platform`s, each platform's files go below `linux_amd64/`
and `linux_arm64/`, as Docker's do. `type=registry` and `push=true` are
refused: build with `-t NAME --push`, or with `-t NAME` and then
`ashrigg push NAME`.

## Keep PHP's full base

A PHP image's base is the official FrankenPHP image without what only
compiling needs: gcc and the other build tools, PHP's source and headers,
`phpize`, `php-cgi`, `phpdbg` and the `docker-php-ext-*` scripts. Ashrigg
derives it on your machine from the pinned image and keeps it in the store.
Extensions listed in `php.extensions` are still compiled on the full base at
build time, and a library they link stays.

If your team installs extensions inside a running container (the
`docker-php-ext-install` way), those tools aren't there. Keep the official
base in `ashrigg.yaml`:

```yaml
php:
  full_base: true
```

The trimmed base also leaves out `php-config`, the `docker-php-source`
script and the packages only the build tools need (such as g++, make,
autoconf and pkg-config). PHP, its extensions and `php.ini` files, the shell
and every other package stay.

## Write a lockfile

`ashrigg lock` writes or refreshes the lockfile with the ecosystem's own
tool (uv, npm, pnpm, Poetry, pipenv, Maven, Gradle, go, cargo, dotnet,
Bundler), run on this machine, and says which version of the tool it used:

```sh check=project:python-uv
ashrigg lock
```

The committed lock is what a build reads. Two machines with the same lock
build the same image, byte for byte. Ashrigg reads each lockfile format
itself; a lock in a format it doesn't know is refused, and the message names
the formats it reads and the command that writes the lock again.

Where a tool isn't installed:

| Project | What `lock` does |
|---|---|
| Python, with no uv on `PATH` | downloads the uv release Ashrigg pins, checked against its SHA-256 |
| Node.js whose `package.json` names `packageManager` (pnpm, Yarn), with no lock yet | uses that package manager, through corepack when it isn't installed |
| Rust with no `rust-toolchain.toml`, and no cargo on `PATH` | locks and builds with stable's release, which it writes to `rust-toolchain.lock.json`: commit that file, and delete it to go back to the host's cargo |

## Give a build step the network

The steps that run the project's own build code run without the network:

- Python's, Node.js' and Ruby's build steps;
- Rust's build scripts;
- a C or C++ project's CMake configure step, its compile and make.

Some projects fetch things there anyway, such as a CMake script that clones
its dependencies or downloads a tool. A Dockerfile's `RUN` would let them.

Every build step, with the network or without, sees an empty home
directory: only the project, Ashrigg's store and the toolchains' directories
are there, so it can't read your SSH keys or registry credentials and send
them (a Dockerfile's `RUN` sees none of your files either). A step that
read a file of `~`, such as `~/.npmrc`, needs that setting in the project
or in a variable the step is given (`build_env`).

- **C and C++:** the steps run confined first. One that fails there runs
  again with the network, and the build warns that what it fetches isn't
  verified. The image's `dev.ashrigg.build-network` label records it.
  Files it writes into the project are named, and later builds warn about
  them until they're removed. `ashrigg lock` pins CMake's ExternalProject
  and FetchContent downloads, so those need no network at build.
- **The other languages:** the step fails, and the message names the
  setting.

The settings, per project in `ashrigg.yaml`:

| Option | What it does | Example |
|---|---|---|
| `build_network: true` under `rust`, `node` or `python` | the language's build step gets the network, warned and labeled | `rust: { build_network: true }` |
| `c: { build_network: true }` | the CMake and make steps get the network from the start, warned and labeled | `c: { build_network: true }` |
| `c: { build_network: false }` | the stricter choice: the CMake and make steps stay offline, and a step that fails there fails the build | `c: { build_network: false }` |

A step that needs the host's Unix sockets (an ssh or gpg agent, the Docker
socket) gets them with `build_unix_sockets: true` under `node`, `python` or
`frontend`. The project alone can't turn that on: the build also needs your
`--allow-unix-sockets` (or `ASHRIGG_ALLOW_UNIX_SOCKETS=1`), and without it
says so.

With `c: { build_network: true }` in `ashrigg.yaml`, the build warns:

```sh check=project:cpp-cmake
printf 'c:\n  build_network: true\n' > ashrigg.yaml
ashrigg build 2>&1 | grep c.build_network
```

```text
[c] warning: c.build_network: the project's CMake and make steps have the network, and what they download is not verified (the image's dev.ashrigg.build-network label records it)
```

## Use a private package registry

Lock and build reach a private registry (Maven servers, Gradle
`credentials`, cargo tokens, NuGet feeds, `.npmrc` variables, `.netrc`
logins for downloads) with your credentials, but send them only to hosts you
name yourself: in your own settings (`~/.m2/settings.xml`,
`~/.cargo/config.toml`, `~/.npmrc`, `~/.nuget/NuGet/NuGet.Config`, a
Gradle init script) or in `ASHRIGG_CREDENTIAL_HOSTS`:

```sh skip=needs a private registry
ASHRIGG_CREDENTIAL_HOSTS=npm.example.com,maven.example.com:8443 ashrigg lock
```

A request to a host only the project names goes without them, with a
warning:

```text
[credentials] warning: the project's .npmrc //npm.example.com/:_authToken not sent to npm.example.com: only the project names that host, and your credentials go only to hosts you name yourself; the request goes without them. If you trust npm.example.com, give the entry in your own ~/.npmrc, or add it to ASHRIGG_CREDENTIAL_HOSTS
```

| Entry in `ASHRIGG_CREDENTIAL_HOSTS` | Credentials go to |
|---|---|
| `host` | the host over HTTPS, on any port (and the loopback over HTTP) |
| `host:port`, or an `http://` URL | that host and port, plain HTTP included |

The list is comma- or space-separated. A Maven server's credentials go
only to the host of the URL your settings give its id. NuGet credential
providers are asked only for a feed you name (`ASHRIGG_NUGET_URL`, your
`NuGet.Config`), a listed host, or Azure Artifacts' and CodeArtifact's own
hosts. A project `.npmrc` whose `registry=${VAR}` URL holds a login is
ignored with the same warning: set such a registry in your own `~/.npmrc`.

Next: [Run an image](run.md), or [Push an image to a registry](push.md).
