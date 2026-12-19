# `ashrigg gocacheprog`: a Go build cache in the store or a registry

`go` keeps its build cache wherever `GOCACHEPROG` says. Pointed at
`ashrigg gocacheprog`, it keeps it in Ashrigg's store and, if you like, in
a registry repository that every machine and CI job shares.

```sh skip=compiles a Go program
GOCACHEPROG="ashrigg gocacheprog" go build ./...
```

```text
[compile-cache] go: … local hits, 0 registry hits (0 bytes), … misses, … puts
```

When `go` is done, the cache prints one line: how many outputs it found in
the store, how many it fetched from the registry, how many it missed and
how many new ones it kept. `ashrigg build` sets this up by itself for Go
projects when `ASHRIGG_COMPILE_CACHE` is set; `gocacheprog` is for `go`
commands you run yourself.

`go` starts the program and talks to it on its standard input and output;
you never run it on its own, except to see that it answers:

```sh
echo '{"ID":1,"Command":"close"}' | ashrigg gocacheprog
```

```text
{"ID":0,"KnownCommands":["get","put","close"]}
{"ID":1}
```

## Share the cache through a registry

```sh skip=needs a registry login
export ASHRIGG_COMPILE_CACHE=ghcr.io/my-org/go-cache
GOCACHEPROG="ashrigg gocacheprog --push" go build ./...
```

With a registry repository, an output the store doesn't hold is fetched
from the registry, and with `--push` the new outputs are pushed there when
`go` closes the cache. It logs in with the credentials `ashrigg login`
saved. Push only from trusted builds (the default branch's), and let the
others read.

| Option | What it does |
| :--- | :--- |
| `--cache <CACHE>` | `local` or a registry repository (host/repo[:tag]); default ASHRIGG_COMPILE_CACHE, else local |
| `--push` | Push new outputs when the go command closes the cache (also ASHRIGG_COMPILE_CACHE_PUSH=1) |

The same cache serves Rust and C/C++ through sccache:
[`ashrigg cache-server`](cache-server.md).

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `[compile-cache] push failed: …` | `--push` could not push the new outputs (no login, no push right): `ashrigg login` to the registry. `go` was still answered, and the new outputs stay in the store. |
| `Invalid repository name in … (lowercase letters, digits and . _ - only)` | `--cache` or `ASHRIGG_COMPILE_CACHE` is neither `local` nor a repository: write it as `host/repo[:tag]`. |
| `A compile cache is addressed by tag, not digest: …` | Give the repository with a tag, or none, not `@sha256:…`. |
| `Bad GOCACHEPROG request …` | Something other than `go` wrote to it: only `go` should start it. |

Related: [Use another CI system](../ci.md#use-another-ci-system) (the
cache's variables), [`ashrigg cache-server`](cache-server.md),
[`ashrigg login`](login.md).
