# `ashrigg bench`: measure builds and starts

`ashrigg bench` builds a project several times and starts it several
times, and prints how long each step took: the first build, a rebuild with
nothing changed, the start of a program to its exit, or of a service to its
first HTTP 200, and, for Python, Node.js and Java services, saving a
snapshot and starting from it.

```sh
cp -r examples/python-hello "$GUIDE_TMP/app"
cd "$GUIDE_TMP" && ashrigg bench -f app --samples 3
```

```text
===================================================
ASHRIGG PERFORMANCE BENCHMARK HARNESS
===================================================
Cold build (empty cache, network fetch): … downloaded …, … dependency layer(s) written
Warm build (no changes, fresh output dir)    median … (n=3)
  Reproducible manifest: sha256:… ; zero new layers, zero bytes downloaded
--- OCI runtime: crun
…
Warm start to HTTP 200 (bytecode on)         median … (n=3)
…
--- Snapshot (rootless), warm-up: none
…
Restore: start to HTTP 200                   median … (n=3)
--- Snapshot (rootless), warm-up: GET /
…
Restore: start to HTTP 200                   median … (n=3)
Times include bundle preparation and OCI runtime create/start/delete. No target is asserted.
```

Each line gives the median, the fastest and the slowest of the samples.
The first build counts only once, and is a cold build only when the store
has never seen the project's packages. A rebuild that wrote a layer, used
the network or gave another image digest stops the bench with an error.

Times depend on the machine and on what else runs on it: compare runs
made on the same machine, one after the other, with nothing else busy.

## What it starts

- **A service** (a project with a port): every OCI runtime on `PATH`
  (crun, then runc) starts it to its first HTTP 200, with Python bytecode
  off and on, then the snapshot section saves a snapshot and starts from it,
  once with no warm-up request and once after `GET /`.
- **A program** (no port, as `examples/c-hello`, the default): each
  runtime starts it to its exit.

The service runs in this machine's own network, on its declared port: stop
anything else listening there first. This is a command for measuring your
own projects; `run` is what runs them.

## Only the snapshot

```sh skip=takes a minute or more; the same project as above
ashrigg bench -f app --snapshot-only --samples 5
```

## A changed dependency

For a Python, Node.js or Java project whose lock is a `lockfile.json`,
`--alt-lock` names a second lock that changes one package; the bench also
times the rebuild after that change and says how much it downloaded:

```sh skip=needs a second lockfile that changes one package
ashrigg bench -f app --alt-lock app/lockfile-bumped.json
```

## Options

| Option | What it does |
| :--- | :--- |
| `-f, --fixture <FIXTURE>` | The project to measure [default: examples/c-hello] |
| `--artifact <ARTIFACT>` | Package this executable instead of building the project (see `build --artifact`) |
| `--samples <SAMPLES>` | Samples per measurement [default: 5] |
| `--alt-lock <ALT_LOCK>` | A second lockfile that changes exactly one dependency (Python, Node.js and Java `lockfile.json` projects) |
| `--snapshot-only` | Python, Node.js and Java services: only measure saving and starting from a snapshot |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Port … is already in use; readiness would be measured against another process` | Something else listens on the service's port. Stop it, then run the bench again. |
| `No OCI runtime (crun or runc) found on PATH` | Install crun (or runc); `ashrigg doctor` says what's missing. |
| `--snapshot-only applies to Python, Node.js and Java fixtures` | The project is compiled, or has no service. Leave out `--snapshot-only`. |
| `Unchanged rebuild wrote new layers or used the network` | A rebuild with nothing changed should do neither. Something in the project changes at each build (a generated file, a timestamp); run `ashrigg build` twice and compare. |
| `Native benchmarking requires Linux and runc/crun` | `bench` runs on Linux only. |

Related: [`build`](build.md), [`run`](run.md), [`snapshot`](snapshot.md).
