# `ashrigg build`: build an image from a project's locks

`ashrigg build` builds an OCI image of a project from its lockfiles,
with no daemon and no network in the build itself. Each locked package
is downloaded once, checked against its hash, and becomes its own layer,
so a dependency change rebuilds one layer.

```sh
cp -r examples/python-hello "$GUIDE_TMP/app"
cd "$GUIDE_TMP" && ashrigg build app -t my-app:1
```

```text
[phases] base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 13 total; dependency layers: 7 (7 newly written); application layer new; downloaded … bytes
[build] Python image sha256:… -> .ashrigg/oci-layout in …ms (no pip, no interpreter, no container execution)
[build] named docker.io/library/my-app:1 -> sha256:…
```

`-t` names the image in the store, so `ashrigg run my-app:1`, `ashrigg
push my-app:1` and `ashrigg images` find it. The build also writes an OCI
layout, `.ashrigg/oci-layout` in the current directory unless `-o` says
otherwise; `run` and `push` read a layout too.

## Build again

Nothing changed, so nothing is downloaded or written again:

```sh
cd "$GUIDE_TMP" && ashrigg build app -t my-app:1
```

```text
[phases] base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 13 total; dependency layers: 7 (0 newly written); application layer unchanged; downloaded 0 bytes
[build] Python image sha256:… -> .ashrigg/oci-layout in …ms (no pip, no interpreter, no container execution)
[build] named docker.io/library/my-app:1 -> sha256:…
```

The digest is the same as the first build's: the same project and locks
give the same image.

## Write the image somewhere else

```sh
cd "$GUIDE_TMP"
ashrigg build app -o type=docker,dest=app.tar
ashrigg build app -o type=oci,dest=app-oci.tar
ashrigg build app -o type=local,dest=rootfs
ls
```

```text
…
[build] docker load archive ashrigg-app:latest -> app.tar
…
[build] OCI layout tar ashrigg-app:latest -> app-oci.tar
…
[build] files of ashrigg-app:latest (amd64) -> rootfs
app
app-oci.tar
app.tar
…
rootfs
```

`-o` takes Docker's forms: `type=docker` writes a `docker load` archive,
`type=oci` an OCI layout tar (`tar=false` for the directory), and
`type=local` the image's files. A bare `-o DIR` is the OCI layout, where
Docker's is the files. Without `-t`, the archives name the image
`ashrigg-app:latest`.

## Build for both platforms

```sh
cd "$GUIDE_TMP" && ashrigg build app --platform linux/amd64,linux/arm64 -t my-app:multi
```

```text
…
[build] image index sha256:… -> .ashrigg/oci-layout (linux/amd64 sha256:…, linux/arm64 sha256:…)
[build] named docker.io/library/my-app:multi -> sha256:…
```

With two platforms the layout holds an image index, which `push` sends as
one multi-platform image. Without `--platform`, the build is for the
host's architecture, as Docker's is.

## Build from a Dockerfile

`-f` builds from a Dockerfile, translated as [`init`](init.md) would, in
memory. No `RUN` line runs, and nothing is written beside the project:

```sh
mkdir -p "$GUIDE_TMP/df"
cp examples/python-hello/app.py examples/python-hello/requirements.txt "$GUIDE_TMP/df/"
cat > "$GUIDE_TMP/df/Dockerfile" <<'EOF'
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
EXPOSE 8080
CMD ["python", "app.py"]
EOF
cd "$GUIDE_TMP" && ashrigg lock df && ashrigg build df -f df/Dockerfile -t from-dockerfile:1
```

```text
…
[build] runtime python:3.12 from FROM python:3.12-slim (line 1)
[build] entrypoint app.py from python app.py
[build] port 8080 from EXPOSE
[build] the Dockerfile's other lines:
…
[build] ashrigg.yaml translated from df/Dockerfile as `ashrigg init` would, in memory: nothing is written, and no RUN line runs
…
[build] named docker.io/library/from-dockerfile:1 -> sha256:…
```

`--build-arg` and `--target` give the Dockerfile's arguments and stage, as
for `docker build`. Without `-f`, a project with no `ashrigg.yaml` builds
from its own files, and takes only the Dockerfile's final start command,
port, `ENV` and `USER`.

## Options

| Argument | What it does |
| :--- | :--- |
| `[PATH]` | The project directory [default: .] |

| Option | What it does |
| :--- | :--- |
| `-t, --tag <TAG>` | Name the image NAME[:TAG] in the store, as Docker's `-t`; repeat it for more names |
| `-o, --out-dir <DIR\|type=…>` | Where to write the image: a directory for the OCI layout (default `.ashrigg/oci-layout`), or Docker's `type=oci`, `type=docker`, `type=image`, `type=local` and `type=tar` forms |
| `--docker-tar <FILE>` | Also write a `docker load` archive |
| `--artifact <FILE>` | Package a Linux executable built elsewhere (one platform), or a directory holding it and its libraries |
| `--platform <PLATFORMS>` | `linux/amd64`, `linux/arm64`, or both, comma-separated (default: the host's) |
| `--audit [<LEVEL>]` | Audit the image's packages after the build and fail on a finding at LEVEL or above (default high) |
| `--audit-include-unfixed` | With `--audit`: also fail on findings with no fixed version |
| `--audit-report <FILE>` | Write the audit's report (JSON, by platform) to FILE; audits even without `--audit`, which alone decides whether to fail |
| `--strict-reproducibility` | Fail where a step can't be made reproducible, instead of warning |
| `--strict-maintainer-scripts` | Refuse packages with maintainer scripts on a base without dpkg, instead of unpacking them with a warning |
| `--dependency-layers <N>` | At most N dependency layers: fewer layers for nodes to unpack after a change, more bytes per change |
| `--label <KEY=VALUE>` | A label on the image's config, as Docker's `--label` (repeatable) |
| `--metadata-file <FILE>` | Write the image's digest and name as JSON, as buildx's `--metadata-file` |
| `--iidfile <FILE>` | Write the image's ID, as Docker's `--iidfile` |
| `--push` | Push the image to the name `-t` gives after the build |
| `--load` | Name the image in the store, as Docker's `--load` |
| `-q, --quiet` | Only the image's ID on stdout |
| `-f, --file <FILE>` | Build from this Dockerfile, translated in memory; no `RUN` line runs |
| `--build-arg <NAME=VALUE>` | A value for one of the Dockerfile's `ARG`s (repeatable) |
| `--target <STAGE>` | The Dockerfile's stage to build (default: the last) |

`build` also takes Docker's engine and builder flags, so scripts written
for `docker build` run unchanged:

| Flags | What happens |
| :--- | :--- |
| `--no-cache`, `--no-cache-filter` | Taken: a cached layer is keyed by every input it's made of, so it holds the bytes a fresh build would make |
| `--pull` | Taken: bases are pinned by digest in the lock (`ashrigg lock` moves them) |
| `--progress` | Taken: the build's lines are plain whatever the type |
| `--rm`, `--force-rm` | Taken: there are no intermediate containers |
| `--cache-from`, `--cache-to` | Docker's build cache; Ashrigg's shared layer cache is `ASHRIGG_LAYER_CACHE` |
| `--sbom`, `--provenance`, `--attest` | Attestations: with `--push`, the SBOM is attached as `ashrigg push --sbom` attaches it; `--provenance` with `--push` is refused before the build (push the project with `ashrigg push REF PROJECT --provenance`); without `--push`, the build's note says how |
| `--network`, `--secret`, `--ssh`, `--add-host`, `--ulimit`, `--shm-size`, memory and CPU limits, `--security-opt`, `--cgroup-parent`, `--isolation`, `--allow` | Settings for `RUN` lines, and no `RUN` line runs |
| `--squash`, `--compress`, `--builder`, `--disable-content-trust` | Docker engine and builder settings, with no engine here |
| `--annotation`, `--build-context` | Not applied, with a warning: annotations aren't written to the manifest (a `--label` is written to the config), and a Dockerfile's `COPY --from=` takes a stage or an image, not a named context |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `No project Ashrigg can build in DIR: no lockfile or build file it detects a language by …` | DIR has no `package.json`, `pyproject.toml`, `go.mod` and so on. Build the directory that has one, or set `runtime:` and `entrypoint:` in `ashrigg.yaml`. |
| `No project Ashrigg can build in DIR: its package.json is beside pom.xml and is the application only when it names a file that exists, and …` | Beside another language's build file, a `package.json` is the application only when the file it starts exists, and the other file doesn't build an application either. The rest of the message says what was missing. Set `entrypoint:` (and `node: build:` for a build step) in `ashrigg.yaml`, or build the directory with the application. |
| `package.json declares dependencies but there is no package-lock.json; create one with ashrigg lock …` | The build reads the lockfile and never writes it. Run [`ashrigg lock`](lock.md) and commit what it writes. Other languages say the same of their locks. |
| `… run ashrigg lock` | A lock is missing an entry the build needs, or is older than the project's files. Run `ashrigg lock` again. If `lock` says the build would still refuse, see [Fix a problem](../troubleshooting.md#ashrigg-lock-warns-that-the-build-would-still-refuse). |
| ``--provenance with `build --push`: a statement records the project's inputs …`` | A provenance statement records the project, and a build's own options (`-f`, `--build-arg`, `--label`) aren't among its inputs. Push the project with [`ashrigg push REF PROJECT --provenance`](push.md#attach-an-sbom-or-provenance) (a Dockerfile project needs its `ashrigg.yaml`: [`ashrigg init`](init.md) writes it), or build without `--provenance`. |

More refusals, by language and step, are in [Fix a problem](../troubleshooting.md).

Related: [Build your first image](../first-build.md),
[Configuration](../configuration.md), [`lock`](lock.md), [`init`](init.md),
[`push`](push.md).
