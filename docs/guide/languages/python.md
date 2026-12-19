# Python

This page takes a Python project from its source to a running image:
building it with or without a Dockerfile, the lockfiles Ashrigg reads, the
Python version, system packages, the start command, running it, and the
errors Python projects meet most.

```sh check=project:python-hello
ashrigg build
```

```text
[phases] base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 13 total; dependency layers: 7 (7 newly written); application layer new; downloaded … bytes
[build] Python image sha256:… -> .ashrigg/oci-layout in …ms (no pip, no interpreter, no container execution)
```

The image is Python's official slim image, pinned by digest, with one
layer per locked wheel and one for your code. It has no pip and no
virtual environment: each wheel is downloaded once, checked against the
lock's hash and installed by Ashrigg.

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`, which
builds read from then on:

```sh check=project:dockerfile-app
ashrigg init
cat ashrigg.yaml
```

```text
…
[init] wrote …ashrigg.yaml
app: …
runtime: python:3.12
entrypoint: app.py
port: 8080
…
```

`init` takes the Python version from the `FROM` line, the start command
from `CMD`, and the port from `EXPOSE`. It drops the
`pip install -r requirements.txt` line: the build installs what
`requirements.txt` locks itself, and the same goes for `uv sync`,
`poetry install` (with `poetry config` and `poetry export` before it) and
`pipenv install --deploy`. It reports what it did with every line;
[Build an existing project](../first-build.md) covers what it maps.

Commit `ashrigg.yaml` beside the lockfile, then build:

```sh check=project:dockerfile-app
ashrigg init
ashrigg build
```

```text
…
[build] Python image sha256:… -> … in …ms (no pip, no interpreter, no container execution)
```

## Build a project without a Dockerfile

A project with a lockfile builds with no `ashrigg.yaml` at all. Ashrigg
picks the start command and says why:

```sh check=project:python-uv
ashrigg build
```

```text
[build] entrypoint: app.py, chosen because it is the first of app.py and main.py at the root (set entrypoint in ashrigg.yaml to choose another)
[python] not installed, as `uv sync --no-dev` leaves them out: group dev; python.groups or python.extras in ashrigg.yaml installs them
[phases] base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 24 total; dependency layers: 18 (15 newly written); application layer new; downloaded … bytes
[build] Python image sha256:… -> .ashrigg/oci-layout in …ms (no pip, no interpreter, no container execution)
```

It chooses the first of these that the project has:

| The project has | The image starts |
|---|---|
| A `Procfile` whose `web:` line is `python FILE.py`, `python -m MODULE` or a module such as `gunicorn` | that command; `$PORT` in it becomes the image's port |
| `app.py`, then `main.py` | that file, with `python` |
| `app.py` or `main.py` that only defines a FastAPI, Starlette or Litestar app, with uvicorn locked | `uvicorn MODULE:app` (or `fastapi run` where `fastapi[standard]` is locked), on port 8000 |
| The same with a Flask app | `gunicorn MODULE:app` where gunicorn is locked, else Flask's own `flask --app MODULE:app run` with a warning; port 8000 |
| A Django project (`manage.py`) with neither file | gunicorn on its `wsgi` module, else uvicorn on its `asgi` module, else `manage.py runserver` with a warning; port 8000 |
| One `[project.scripts]` entry in `pyproject.toml` | that entry, such as `svc:main`, run as its console script would |

Without any of these, the build stops and asks for `entrypoint` in
`ashrigg.yaml`. The image's name is `[project] name` from
`pyproject.toml`, else the directory's. The port is 8080 unless a server
above sets 8000.

A project in the `src` layout (the one `uv init --package` writes) gets
`/app/src` on `PYTHONPATH` before `/app`; the project itself isn't
installed.

## Know which lockfiles Ashrigg reads

Ashrigg reads the first of these the project has:

| Lockfile | Written by | What goes in the image |
|---|---|---|
| `requirements.txt`, every line pinned with `==` and `--hash` | `uv pip compile --generate-hashes`, `pip-compile --generate-hashes`, or `ashrigg lock` | every line whose markers hold for the image's Python |
| `uv.lock` | `uv lock` | the project's dependencies, as `uv sync --no-dev` installs them |
| `poetry.lock`, lock-version 2.1 | Poetry 2 | the `main` group, as `poetry install --only main` installs it |
| `Pipfile.lock` | pipenv | its `default` section, as `pipenv sync` installs it |

Each package is fetched from the index the lock names, or from your own
index when you set one (`PIP_INDEX_URL`, `UV_DEFAULT_INDEX`, uv's
`uv.toml` or pip's `pip.conf`). Only the lock's hashes decide what is
accepted, so a mirror can fail to serve a file but can't change one.

Dependency groups and extras are left out, and the build names them.
Add them in `ashrigg.yaml`, as `uv sync --group` and `--extra` (or
Poetry's `--with` and `--extras`) do:

```yaml
python:
  groups: [worker]
  extras: [postgres]
```

A uv workspace member, `path` dependencies and git or URL sources in the
lock work too. A local package `requirements.txt` can't name (a shared
library beside the project) goes under `python.path_packages`:

```yaml
python:
  path_packages: [../shared-lib]
```

## Write or refresh the lock

`ashrigg lock` writes the lock with the project's own tool:

```sh check=project:python-uv
ashrigg lock
```

```text
[lock] uv lock --quiet (writes uv.lock)
[lock] with uv …: the project doesn't pin it, so another version may write different bytes for the same resolution; required-version in uv.toml or pyproject.toml's [tool.uv] pins it
[lock] wrote uv.lock
```

The first row that matches decides:

| Project | What `lock` runs |
|---|---|
| `requirements.txt` or `requirements.in` | uv. Without hashes, it writes a pinned `requirements.txt` with hashes, and your file becomes `requirements.in`; with hashes, it keeps every pin and refreshes the hashes |
| `Pipfile` | your `pipenv` |
| `poetry.lock`, or `pyproject.toml` with `[tool.poetry]` | your `poetry` |
| otherwise `uv.lock`, `pyproject.toml` or `setup.py` | uv; with no uv on `PATH`, the uv release Ashrigg pins, downloaded and checked against its SHA-256 |

Where the build backend gives the metadata (`dynamic` dependencies, a
`setup.py`), `lock` asks the backend itself, offline and confined, and
records the answer in `tool-facts.lock.json`. Commit that file with the
lock.

## Choose the Python version

The pinned versions are 3.11, 3.12, 3.13, 3.14 and 3.15. The first of
these decides:

1. `runtime: python:3.13` in `ashrigg.yaml`;
2. `.python-version` (its major.minor); in a uv workspace member, the
   nearest one up to the workspace's root, as uv takes it; else a
   Pipfile's `python_version`; else, for a project in a folder of its
   repository, the nearest `.python-version` above it in the Git work
   tree, when it names a pinned version the project's range allows;
3. 3.12, the default, when `requires-python` in `pyproject.toml` allows
   it (or, with no `requires-python`, Poetry's
   `[tool.poetry.dependencies] python` range);
4. else the newest pinned version that range allows.

```sh check=project:python-uv
echo 3.13 > .python-version
ashrigg build
```

```text
[build] entrypoint: app.py, chosen because it is the first of app.py and main.py at the root (set entrypoint in ashrigg.yaml to choose another)
[python] not installed, as `uv sync --no-dev` leaves them out: group dev; python.groups or python.extras in ashrigg.yaml installs them
[python] built markupsafe-2.1.5-cp313-cp313-manylinux_2_17_x86_64.whl from MarkupSafe-2.1.5.tar.gz with Python 3.13.…
[phases] base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 24 total; dependency layers: 18 (18 newly written); application layer new; downloaded … bytes
[build] Python image sha256:… -> .ashrigg/oci-layout in …ms (no pip in the image; sdists built on the host, no container execution)
```

This lock's MarkupSafe has no wheel for 3.13, so the build makes one from
its source release with your `python3.13`, as the `[python] built` line
says.

With a `uv.lock`, a version for which some package has no wheel gives way
to the newest allowed version that has wheels for all of them, and the
build says so. Markers in the lock are evaluated for the image's
Python, not your machine's.

## Add system packages

A wheel that loads a system library (`libpq.so.5`, `libvips`) needs that
library in the image. List its Debian package under `packages:`, then
lock and build:

```yaml
packages: [libpq5]
```

```sh check=project:python-hello
printf 'packages: [tini]\n' >> ashrigg.yaml
ashrigg lock
ashrigg build
```

```text
[lock] uv pip compile requirements.txt --generate-hashes --quiet -o requirements.txt --python-version 3.12 (writes requirements.txt)
[lock] with uv …: the project doesn't pin it, so another version may write different bytes for the same resolution; required-version in uv.toml or pyproject.toml's [tool.uv] pins it
[lock] wrote requirements.txt
[lock] packages on linux/amd64: 1 from debian:trixie (…)
[lock] packages on linux/arm64: 1 from debian:trixie (…)
[lock] wrote system-packages.lock.json
[packages] 1 package(s): their layer reused (the lock's hashes, the base and the options unchanged; the .debs not read again)
[phases] base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 14 total; dependency layers: 7 (0 newly written); application layer new; downloaded … bytes
[build] Python image sha256:… -> .ashrigg/oci-layout in …ms (no pip, no interpreter, no container execution)
```

`ashrigg lock` resolves the packages, with their dependencies, against the
base's own Debian release and writes `system-packages.lock.json`. Commit
it. The build installs them in one layer above the base. The build warns
when a locked Python package loads a library the image lacks, and names the
package to add.

## Build packages that ship only as source

A package with no wheel for the image's Python but a locked source
distribution (an sdist) is built into a wheel on your machine, confined,
with uv (or pip) and your Python of the image's version: `python3.12` on
`PATH` for a 3.12 image, or one uv manages. A compiled extension uses
your C compiler, and the wheel is kept, so later builds don't build it
again.

Headers the compile needs go under `build-packages:`. They are used for
the compile only and never reach the image. The library the extension
links still goes under `packages:`:

```yaml
packages: [libldap2]
build-packages: [libldap-dev, libsasl2-dev]
```

The compiled wheel must work with the image's glibc and libraries; the
build checks each library it links against the base, and stops naming any
that is missing or too old.

## Set the start command

`ashrigg.yaml` names the start command when detection gets it wrong:

```yaml
runtime: python:3.12
entrypoint: uvicorn
args: ["app:app", "--host", "0.0.0.0", "--port", "8080", "--workers", "2"]
port: 8080
```

| Key | What it takes |
|---|---|
| `entrypoint` | a file of the project (`app.py`, run with `python`), a module (`gunicorn`, run as `python -m gunicorn`), or a `[project.scripts]` value such as `svc:main` |
| `args` | its arguments, a list taken as written (no `$PORT`); they become the image's `Cmd` |
| `port` | the port the service listens on, 8080 without it |

An `entrypoint` set without `args` drops the arguments detection found. A
shell script whose `#!` line names another interpreter runs as itself.

`ashrigg run` changes them for one run: arguments after the image replace
`args`, and `--entrypoint` replaces the program. The image's entrypoint
holds the whole command, so `ashrigg run IMAGE sh` passes `sh` to your
service; use `--entrypoint` for another program:

```sh check=project:python-hello
ashrigg build -t hello-py:1 .
ashrigg run --rm --entrypoint python3 hello-py:1 -c 'import flask; print(flask.__version__)'
```

```text
[phases] base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 13 total; dependency layers: 7 (0 newly written); application layer unchanged; downloaded … bytes
[build] Python image sha256:… -> .ashrigg/oci-layout in …ms (no pip, no interpreter, no container execution)
[build] named docker.io/library/hello-py:1 -> sha256:…
3.0.3
```

## Run a build step

A Django project's `collectstatic`, or another command a Dockerfile's
`RUN` ran before the image was done, goes under `python.build`:

```sh check=project:python-django
cat ashrigg.yaml
```

```text
app: python-django
runtime: python:3.12
entrypoint: serve.py
port: 8080
python:
  # Run on the host with the locked wheels; its output goes into the image.
  build: python manage.py collectstatic --noinput
```

The command runs on your machine with your Python of the image's
version, in a copy of the project, with the locked wheels installed in a
virtual environment of its own. What it writes goes into the image. It
runs without the network and sees an empty home directory and a fixed
environment:

| Key under `python:` | What it does |
|---|---|
| `build` | the command, run with `sh -c` |
| `build_env` | host variables the command gets: `NAME`, `PREFIX_*`, `NAME=default` |
| `build_network: true` | gives the command the network, with a warning |

An unchanged project reuses the last result instead of running the
command again. A JavaScript frontend the project serves builds first
with `frontend:` ([Configure a build with ashrigg.yaml](../configuration.md#configure-a-language)).

## Run it

`ashrigg run` builds the project if needed and starts it:

```sh check=project:python-hello,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. To
run it in the background and call it:

```sh check=project:python-hello
ashrigg run -d --name hello-py -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-py
```

```text
hello-py
Hello from Ashrigg (Python)
hello-py
```

The service runs from `/app` with `PYTHONPATH` set and
`PYTHONDONTWRITEBYTECODE=1`. [Run an image](../run.md) covers `-d`,
volumes, limits and the rest.

## Start faster with `--snapshot`

```sh check=project:python-hello,service
ashrigg run --snapshot -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the service and saves a
snapshot once it is idle and listening. Later runs restore it instead of
starting Python and importing your modules again.

Each restored copy gets fresh random state: `random`, `tempfile` names,
OpenSSL's generator and numpy's global generator are reseeded before it
serves. gunicorn's and uvicorn's workers are covered. Two things are the
same in every copy: Python's hash seed, and any secret the service made
before the snapshot. A service started with `python -I` is not reseeded.

Code that must run in each copy (reconnecting to a database) registers a
callback:

```python
try:
    import ashrigg_snapshot
except ImportError:
    ashrigg_snapshot = None

if ashrigg_snapshot:
    @ashrigg_snapshot.after_restore
    def reconnect():
        db.reconnect()
```

[Snapshots] (../snapshots.md) says what
the snapshot needs and how to move it to another host.

## Fix common errors

### A requirements file without hashes

```text
requirements.txt line 1: flask==3.0.3: missing --hash=sha256:...; run `ashrigg lock`, which writes a pinned requirements.txt with hashes (the file you have becomes requirements.in), or write it with `uv pip compile --generate-hashes`
```

**Fix:** run `ashrigg lock` and commit both files. A line without `==`
says "dependency must be pinned with ==" with the same fix.

### Dependencies with no lock

```text
pyproject.toml declares dependencies but there is no requirements.txt, uv.lock or poetry.lock; create one with `ashrigg lock` (`uv lock`, or `poetry lock` for Poetry)
```

**Fix:** run `ashrigg lock`. A project whose dependencies only its
`setup.py` or a dynamic `pyproject.toml` gives is refused the same way.

### A Python version the project doesn't allow

```text
.python-version 3.10 is outside requires-python ">=3.12"
```

**Fix:** name a version `requires-python` allows in `.python-version` or
`runtime:`. A `requires-python` that allows none of the pinned versions
asks for `runtime` and `base` in `ashrigg.yaml`.

### No start command found

```text
No entrypoint found (Procfile web process, app.py, main.py or [project.scripts]); set entrypoint in ashrigg.yaml
```

**Fix:** set `entrypoint:` (and `args:`) in `ashrigg.yaml`. Several
`[project.scripts]` entries stop the build the same way, naming them.

### The service exits at once

```text
[build] entrypoint: main.py, chosen because it is the first of app.py and main.py at the root (set entrypoint in ashrigg.yaml to choose another); warning: it only defines the FastAPI app `app` and never serves it, so it would exit at once: lock uvicorn (it then starts the app), or set `entrypoint: uvicorn`, `args: [main:app, --host, 0.0.0.0, --port, "8000"]` and `port: 8000` in ashrigg.yaml
```

**Cause:** the file defines an app and never serves it, and no server is
locked.

**Fix:** add uvicorn to the project and lock, or set the three keys the
warning names. (A Flask app with Flask locked starts with Flask's own
server instead, with a warning to add gunicorn.)

### A library the image doesn't have

```text
[python] warning: the locked package … loads libpq.so.5 when it is imported, which … does not have: add libpq5 to packages: in ashrigg.yaml and run `ashrigg lock` …
```

**Fix:** add the package it names under `packages:`, then run
`ashrigg lock` and build again.

### A source package needs your Python

```text
Building … from its source distribution runs on the host's Python 3.12, which is not on PATH (python3.12); install it, for example `uv python install 3.12`
```

**Fix:** install that Python version, or lock a package version that has
a wheel for the image's Python.

### A source package needs a header

```text
…: building a wheel from … failed (…); its C code includes lber.h, which this host does not have: list the library's development package under build-packages: and the library under packages: (…)
```

**Fix:** add the `-dev` package under `build-packages:` and the library
under `packages:`, then `ashrigg lock`.

[Fix a problem](../troubleshooting.md#python) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
