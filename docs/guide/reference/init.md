# `ashrigg init`: write ashrigg.yaml from a Dockerfile

`ashrigg init` reads the project's Dockerfile and writes the
`ashrigg.yaml` that builds the same service: the language and version,
the entrypoint, the port, the user. It prints what it took from each
line, what it replaced and what the image will differ in. No `RUN` line
runs, and nothing is downloaded.

```sh
cp -r examples/python-hello "$GUIDE_TMP/app"
rm -f "$GUIDE_TMP/app/ashrigg.yaml"
cat > "$GUIDE_TMP/app/Dockerfile" <<'EOF'
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
ENV PORT=8080
EXPOSE 8080
USER 1000
CMD ["python", "app.py"]
EOF
cd "$GUIDE_TMP" && ashrigg init app
```

```text
[init] runtime python:3.12 from FROM python:3.12-slim (line 1)
[init] user: 1000 from USER 1000 (line 8)
[init] entrypoint app.py from python app.py
[init] port 8080 from EXPOSE
[init] the Dockerfile's other lines:
[init]   line 2: WORKDIR /app: read: the stage's paths are relative to it
[init]   line 3: COPY requirements.txt .: replaced: the project's files go into the image at Ashrigg's app directory
[init]   line 4: RUN pip install --no-cache-dir -r requirements.txt: replaced: installs the dependencies; Ashrigg installs the lock's packages itself
[init]   line 5: COPY . .: replaced: the project's files go into the image at Ashrigg's app directory
[init]   line 6: ENV PORT=8080: PORT not carried over: Ashrigg sets it from port:
[init]   line 7: EXPOSE 8080: port: 8080
[init]   line 9: CMD ["python", "app.py"]: read for the image's start command
[init] what the image differs in from the Dockerfile's: nothing init can see in the start command's arguments, USER, the directories it gives an owner, VOLUMEs, files it writes from its own text, the port, a build stage's changes to what the image copies, CMake's definitions, .dockerignore, a static site's server routes and the language's version
[init] wrote app/ashrigg.yaml
```

The file it wrote:

```sh
cat "$GUIDE_TMP/app/ashrigg.yaml"
```

```text
app: app
runtime: python:3.12
entrypoint: app.py
port: 8080
user: "1000"
```

Then lock and build as for any project: `ashrigg lock app`, then
`ashrigg build app`. Commit `ashrigg.yaml` beside the Dockerfile.

You don't need `init` to build a Dockerfile: `ashrigg build -f
Dockerfile` translates it the same way each time, in memory. Run `init`
when you want the translation in a file you can read and change.

## Read the report

`init`'s lines come in three parts:

- **What it took:** `runtime`, `user:`, `entrypoint`, `port`, each with
  the line it came from.
- **The other lines:** each Dockerfile line, with what happened to it.
  `read` means `init` used it; `replaced` means Ashrigg does the same
  thing its own way (installing the lock's packages, copying the project).
- **What the image differs in:** where the image won't match the
  Dockerfile's, with the `ashrigg.yaml` key that restores each item. When
  there's nothing, it lists what it checked.

## Translate another Dockerfile, stage or build argument

```sh
mkdir -p "$GUIDE_TMP/staged"
cp examples/python-hello/app.py examples/python-hello/requirements.txt "$GUIDE_TMP/staged/"
cat > "$GUIDE_TMP/staged/Dockerfile.prod" <<'EOF'
ARG PY=3.12
FROM python:${PY}-slim AS base
WORKDIR /app
COPY . .
CMD ["python", "app.py"]
FROM base AS test
CMD ["python", "-m", "pytest"]
EOF
cd "$GUIDE_TMP" && ashrigg init staged -f staged/Dockerfile.prod --build-arg PY=3.13 --target base
```

```text
[init] ARG PY = "3.13" from the build arguments (line 1)
[init] runtime python:3.13 from FROM python:3.13-slim (line 2)
[init] entrypoint app.py from python app.py
[init] port 8080: the project's or Ashrigg's default, as nothing in the Dockerfile names one (no EXPOSE, and the command gives none); set port: to the one the service listens on, or 0 for a program that serves none
…
[init] wrote staged/ashrigg.yaml
```

`--build-arg` and `--target` mean what they mean to `docker build`. Without
`--target`, `init` translates the last stage. Here that stage runs tests,
which `init` refuses: an image runs a service.

## Options

| Argument | What it does |
| :--- | :--- |
| `[PATH]` | The project's directory [default: .] |

| Option | What it does |
| :--- | :--- |
| `-f, --file <FILE>` | The Dockerfile to read (default: PATH/Dockerfile) |
| `--build-arg <NAME=VALUE>` | NAME=VALUE for an ARG of the Dockerfile, as docker build takes it (repeatable) |
| `--target <STAGE>` | The stage to translate, as docker build --target (default: the last) |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `PATH/ashrigg.yaml already exists` | `init` never overwrites a configuration. Edit it, or move it aside and run `init` again. |
| `Cannot read PATH/Dockerfile: No such file or directory …` | There's no Dockerfile at PATH. A project with its lockfile builds without one (`ashrigg build`); name another Dockerfile with `-f`. |
| `The Dockerfile has steps Ashrigg cannot take over: line N: RUN … is not a step Ashrigg performs …` | A `RUN` line does something other than install locked dependencies or compile (a download piped to `sh`, say). Nothing is written. The message prints the `ashrigg.yaml` the rest maps to: write it by hand, and see [When to keep Docker](../when-to-keep-docker.md) for what Ashrigg doesn't do. |
| `The Dockerfile's command "python -m pytest" runs tests, and Ashrigg runs none; build the service's stage with --target, or …` | The last stage is a test stage. Name the service's stage with `--target`. |

Related: [Build your first image](../first-build.md),
[Configuration](../configuration.md), [`lock`](lock.md).
