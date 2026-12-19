# `ashrigg lock`: write or refresh the project's locks

`ashrigg lock` writes the project's lockfile with its ecosystem's own tool
(uv, npm, pnpm, Poetry, pipenv, the Maven lockfile plugin, Gradle, go,
cargo, dotnet, Bundler), and the lock files of Ashrigg's own for inputs
no ecosystem lock covers. Commit what it writes: `build` reads the locks
and never writes them.

```sh
cp -r examples/python-hello "$GUIDE_TMP/lock-demo"
ashrigg lock "$GUIDE_TMP/lock-demo"
```

```text
[lock] uv pip compile requirements.txt --generate-hashes --quiet -o requirements.txt --python-version 3.12 (writes requirements.txt)
[lock] with uv …: the project doesn't pin it, so another version may write different bytes for the same resolution; required-version in uv.toml or pyproject.toml's [tool.uv] pins it
[lock] wrote requirements.txt
```

The first line is the command `lock` ran. The second says which version
of the tool wrote the lock: where the project pins none, another version
may write different bytes for the same packages. Pin it where the
message says (`required-version`, `packageManager`, `BUNDLED WITH`,
`rust-toolchain.toml`, `global.json`).

Where the host has no uv, `lock` downloads a pinned one, checked by its
SHA-256. [Install Ashrigg](../install.md) lists what `lock` needs on the
host for each language.

## See the command without running it

```sh
ashrigg lock "$GUIDE_TMP/lock-demo" --print
```

```text
[lock] uv pip compile requirements.txt --generate-hashes --quiet -o requirements.txt --python-version 3.12 (writes requirements.txt)
```

## Lock system packages

With `packages:` in `ashrigg.yaml`, `lock` also resolves the Debian
packages for both platforms and pins each `.deb` by its SHA-256, in
`system-packages.lock.json`:

```sh
printf 'packages: [curl]\n' >> "$GUIDE_TMP/lock-demo/ashrigg.yaml"
ashrigg lock "$GUIDE_TMP/lock-demo"
```

```text
…
[lock] packages on linux/amd64: 22 from debian:trixie (…)
[lock] packages on linux/arm64: 22 from debian:trixie (…)
[lock] packages: left out, as `apt-get install --no-install-recommends` would: bash-completion (recommended by curl); add those the image or build needs to packages:
[lock] wrote system-packages.lock.json
```

The time in brackets is the Debian archive snapshot the packages come
from: the same lock gives the same packages on every machine.
[Lockfiles Ashrigg reads and writes](../lockfiles.md) lists every file
`lock` may write.

## Lock what a Dockerfile needs

A project with a Dockerfile and no `ashrigg.yaml` locks as `init` would
translate the Dockerfile, in memory. No `RUN` line runs:

```sh
mkdir -p "$GUIDE_TMP/lock-df"
cp examples/python-hello/app.py examples/python-hello/requirements.txt "$GUIDE_TMP/lock-df/"
cat > "$GUIDE_TMP/lock-df/Dockerfile.prod" <<'EOF'
FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends curl
COPY . /app
CMD ["python", "/app/app.py"]
EOF
ashrigg lock "$GUIDE_TMP/lock-df" -f "$GUIDE_TMP/lock-df/Dockerfile.prod"
```

```text
…
[lock] ashrigg.yaml translated from …/Dockerfile.prod as `ashrigg init` would, in memory: nothing is written, and no RUN line runs
…
[lock] wrote system-packages.lock.json
```

It prints `init`'s translation of each line first. `build -f` with the
same Dockerfile then builds from these locks.

## Options

| Argument | What it does |
| :--- | :--- |
| `[PATH]` | The project's directory [default: .] |

| Option | What it does |
| :--- | :--- |
| `--print` | Print the command instead of running it |
| `-f, --file <FILE>` | As for this Dockerfile translated by `init`, in memory (PATH has no ashrigg.yaml); no RUN line runs |
| `--build-arg <NAME=VALUE>` | NAME=VALUE for an ARG of that Dockerfile (repeatable); without -f, of PATH/Dockerfile where PATH has no ashrigg.yaml |
| `--target <STAGE>` | That Dockerfile's stage (default: the last); without -f, as --build-arg |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Cannot tell the project's language (no pom.xml, build.gradle, package.json, …)` | The directory has no file `lock` recognizes: run it in the project's directory, or name that directory. |
| ``… `ashrigg lock` has just written these files, so running it again won't change this`` | The lock was written, but `build` would still refuse it, for the reason the message gives: fix that, not the lock. See [Fix a problem](../troubleshooting.md#ashrigg-lock-warns-that-the-build-would-still-refuse). |

Related: [Build your first image](../first-build.md),
[Lockfiles Ashrigg reads and writes](../lockfiles.md).
