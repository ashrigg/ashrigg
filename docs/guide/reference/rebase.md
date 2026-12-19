# `ashrigg rebase`: move an image onto a new base

`ashrigg rebase` moves an image Ashrigg built onto a new base, a patched
one say, without rebuilding: the base's layers are swapped, and the
application's layers are reused byte for byte.

```sh
cp -r examples/python-hello "$GUIDE_TMP/app"
cd "$GUIDE_TMP" && ashrigg build app -o app-layout > /dev/null
ashrigg rebase app-layout --base python:3.12-slim-bookworm -o rebased
```

```text
[rebase] 4 base layer(s) replaced by 4, 9 application layer(s) reused unchanged
[rebase] sha256:… -> sha256:… (rebased) in …ms after …ms resolving the bases; no layer was read, rebuilt or recompressed
```

`--base` takes `name@sha256:…`, or `name:tag`, which is resolved and
pinned. The result is a new OCI layout, which `run` and `push` read. The
project's lock still names the old base: run `ashrigg lock` to move it,
so the next build starts from the new one too.

## Another runtime version is refused

The application's layers were built for one version of the language's
runtime. Where the new base has another Python minor, Java feature release
or Node.js major, `rebase` stops:

```sh check=exit:1
cd "$GUIDE_TMP" && ashrigg rebase app-layout --base python:3.13-slim -o rebased-313 2>&1
```

```text
Error: The application layers were built for PYTHON_VERSION … (ABI 3.12), the new base has "…"; rebuild, or pass --force
```

Rebuild for the new version, or pass `--force` if you know the layers run
on it.

## Rebase a pushed image and push the result

```sh skip=needs a registry with the image
ashrigg rebase ghcr.io/my-org/app:1 --base python:3.12-slim --push ghcr.io/my-org/app:1-patched
```

Layers the registry already holds are neither checked nor sent again. A
rebased image carries no provenance statement: `verify` reports it as
having none.

## Options

| Argument | What it does |
| :--- | :--- |
| `[IMAGE]` | The OCI layout, or a registry image (`host/repo:tag`), that Ashrigg built [default: .ashrigg/oci-layout] |

| Option | What it does |
| :--- | :--- |
| `--base <BASE>` | The new base: `name@sha256:…`, or `name:tag` (resolved and pinned) |
| `-o, --out-dir <OUT_DIR>` | Where to write the rebased layout [default: .ashrigg/oci-layout-rebased] |
| `-t, --tag <TAG>` | The rebased image's name in the layout [default: ashrigg-app:latest] |
| `--force` | Rebase even where the language runtime's version differs (Java feature release, Python major.minor, Node.js major) |
| `--push <REFERENCE>` | Then push the rebased image, such as `ghcr.io/org/app:v2` |
| `-u, --username <USERNAME>` | The user name for the push target (as `push --username`) |
| `--password-stdin` | Read the password or token for `--username` from stdin |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `The application layers were built for … the new base has …; rebuild, or pass --force` | The new base has another runtime version. Rebuild, or pass `--force`. |

Related: [`build`](build.md), [`push`](push.md), [`lock`](lock.md).
