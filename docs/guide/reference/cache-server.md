# `ashrigg cache-server`: a compile cache for sccache

sccache caches Rust's and C/C++'s compiles. `ashrigg cache-server` gives it
a cache to keep them in: Ashrigg's store and, if you like, a registry
repository that every machine and CI job shares. It is the same cache
[`ashrigg gocacheprog`](gocacheprog.md) gives Go.

```sh skip=runs until Ctrl-C
ashrigg cache-server
```

```text
SCCACHE_WEBDAV_ENDPOINT=http://127.0.0.1:4226/
SCCACHE_WEBDAV_TOKEN=…
```

It serves on 127.0.0.1 until Ctrl-C or SIGTERM, and prints the two
variables sccache needs. Set them in the shell that builds:

```sh skip=compiles a Rust project
export SCCACHE_WEBDAV_ENDPOINT=http://127.0.0.1:4226/
export SCCACHE_WEBDAV_TOKEN=…
RUSTC_WRAPPER=sccache cargo build
```

The token is new each time the server starts, and a request without it is
refused, so other users of the machine can't write to your cache. When it
stops, the server prints one line on its standard error: how many outputs
it found in the store, how many it fetched from the registry, how many it
missed and how many new ones it kept.

`ashrigg build` sets up the same cache for Rust and C/C++ projects by
itself when `ASHRIGG_COMPILE_CACHE` is set and sccache is installed;
`cache-server` is for builds you run yourself. On Windows, Ashrigg builds
Rust's gnu target and C/C++ in WSL 2, where Windows' own sccache can't
serve them: those builds run without the compile cache, with a warning.

## Run it from a script

`--port 0` takes any free port; the printed endpoint names it. This starts
the server in the background, stores one entry, reads it back and stops
the server:

```sh
ashrigg cache-server --port 0 > "$GUIDE_TMP/cache.env" &
server=$!
until grep -q TOKEN "$GUIDE_TMP/cache.env"; do sleep 0.1; done
set -a; . "$GUIDE_TMP/cache.env"; set +a
echo hello > "$GUIDE_TMP/entry"
curl -s -H "Authorization: Bearer $SCCACHE_WEBDAV_TOKEN" -T "$GUIDE_TMP/entry" "${SCCACHE_WEBDAV_ENDPOINT}demo/entry"
curl -s -H "Authorization: Bearer $SCCACHE_WEBDAV_TOKEN" "${SCCACHE_WEBDAV_ENDPOINT}demo/entry"
kill "$server"
wait "$server"
```

```text
hello
```

| Option | What it does |
| :--- | :--- |
| `--port <PORT>` | The port on 127.0.0.1 [default: 4226]; 0 for any free one |
| `--cache <CACHE>` | `local` or a registry repository (host/repo[:tag]); default ASHRIGG_COMPILE_CACHE, else local |
| `--push` | Push new outputs on Ctrl-C or SIGTERM (also ASHRIGG_COMPILE_CACHE_PUSH=1) |

## Share the cache through a registry

```sh skip=needs a registry login
ashrigg cache-server --cache ghcr.io/my-org/rust-cache --push
```

With a registry repository, an output the store doesn't hold is fetched
from the registry. New outputs are pushed there only with `--push` (or
`ASHRIGG_COMPILE_CACHE_PUSH=1`), when the server stops. It logs in with the
credentials `ashrigg login` saved. Push only from trusted builds (the
default branch's), and let the others read.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Cannot listen on 127.0.0.1:… (--port names another; 0 takes any free one)`, then `Address already in use (os error 98)` | Another program, or another `cache-server`, has the port: stop it, or give `--port`. |
| `Cannot listen on 127.0.0.1:…`, then `Permission denied (os error 13)` | Ports below 1024 are privileged: give a higher `--port`. |
| `[compile-cache] push failed: …` | `--push` could not push the new outputs (no login, no push right): `ashrigg login` to the registry. The outputs stay in the store. |
| `Invalid repository name in … (lowercase letters, digits and . _ - only)` | `--cache` or `ASHRIGG_COMPILE_CACHE` is neither `local` nor a repository: write it as `host/repo[:tag]`. |
| `A compile cache is addressed by tag, not digest: …` | Give the repository with a tag, or none, not `@sha256:…`. |

Related: [Use another CI system](../ci.md#use-another-ci-system) (the
cache's variables), [`ashrigg gocacheprog`](gocacheprog.md),
[`ashrigg login`](login.md).
