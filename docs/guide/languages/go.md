# Go

This page takes a Go program from its source to a running image: building
it with or without a Dockerfile, what Ashrigg reads, the Go toolchain,
cgo and system packages, the start command, running it, and the errors Go
projects meet most.

```sh check=project:go-http
ashrigg build
```

```text
[build-key] miss …
[compile] go build -trimpath (linux/amd64, CGO disabled); 2 locked sources (2 downloaded, offline build); static; base gcr.io/distroless/static-debian13@sha256:…
[phases] build-key=…ms sources=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 15 total; dependency layers: 0 (0 newly written); application layer new; downloaded … bytes
[build] Native image sha256:… -> .ashrigg/oci-layout in …ms (no Docker, no container execution)
```

Ashrigg downloads the modules `go.sum` lists, checks each against its
hash, and has `go build` compile the program offline. The image is a
pinned distroless base and one layer with the program: a static binary on
`distroless/static-debian13`, or with cgo a glibc binary on
`distroless/cc-debian13`. Neither base has a shell.

## Build a new module

A directory with a `main.go` and nothing else is enough. `ashrigg lock`
runs `go mod init` and `go mod tidy`, and `build` names the program after
the module:

```sh
mkdir -p "$GUIDE_TMP/hello" && cd "$GUIDE_TMP/hello"
cat > main.go <<'EOF'
package main

import (
	"fmt"
	"net/http"
)

func main() {
	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		fmt.Fprintln(w, "Hello from Go")
	})
	http.ListenAndServe(":8080", nil)
}
EOF
ashrigg lock
ashrigg build
```

```text
…
[lock] go mod init hello (writes go.mod)
…
[build] entrypoint: hello, chosen because go.mod's module hello ends in it, as `go build` names the program (set entrypoint in ashrigg.yaml to choose another)
…
[build] Native image sha256:… -> … in …ms (no Docker, no container execution)
```

Without `ashrigg.yaml`, the program is named after the last element of
`go.mod`'s module path (before a `/v2`-style suffix), as `go build` names
it, and the port is 8080.

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`:

```sh check=project:go-dockerfile
ashrigg init
cat ashrigg.yaml
```

```text
[init] runtime go from FROM golang:1.24 (line 1)
[init] go: from RUN CGO_ENABLED=0 go build -ldflags "-s -w" -o /out/server . (line 6)
[init] entrypoint server from /app/server
[init] port 8080 from EXPOSE
[init] base from FROM gcr.io/distroless/static-debian13 (line 8)
[init] base gcr.io/distroless/static-debian13@sha256:… pinned by digest
[init] the Dockerfile's other lines:
…
[init] wrote ./ashrigg.yaml
app: go-http
runtime: go:1.24
entrypoint: server
port: 8080
base: gcr.io/distroless/static-debian13@sha256:…
go:
  ldflags: "-s -w"
```

From the build stage's `go build` (or `go install ./cmd/server`, the
project's own package), `init` takes the package, `-ldflags`
(with an `ARG`'s or `ENV`'s value filled in), `-tags` and
`CGO_ENABLED=1`. It leaves out a command's output in the flags
(`$(./hack/flags.sh)`) with a note, and refuses flags it can't map. A
`RUN make` is taken as the build, with a note that the Makefile's flags
aren't read. `RUN go mod download` is left to the build. A `go install`
of another module's program at a release (`…@v1.2.3`) is refused: name
its release file under `downloads:` instead.

## Know what Ashrigg reads

| File | What Ashrigg does with it |
|---|---|
| `go.mod` | the module, its `go` and `toolchain` lines, the program's name |
| `go.sum` | the lock: each module's `.zip` and `go.mod`, fetched and checked against its `h1:` hash |
| `go.work`, `go.work.sum` | a workspace: the root builds the module `go.package` names |

Modules come from `GOPROXY` as `go` reads it (`proxy.golang.org` by
default). Modules that `GOPRIVATE` or `GONOPROXY` match, or that a
`direct` entry reaches, are fetched by your `go` from version control, with
git's own credentials, and checked against `go.sum` the same way. A
private proxy's credentials come from its URL or `~/.netrc`. A warm
build makes no request.

`ashrigg lock` runs `go mod tidy`, which writes `go.sum`.

## Choose the Go toolchain

The program is compiled with `go build -trimpath -buildvcs=false`, so the
binary is the same from any checkout. Which `go` compiles it:

| `go.mod` has | Toolchain |
|---|---|
| `toolchain go1.X.Y` | that release, downloaded through `GOPROXY` and checked against the Go checksum database |
| `go 1.X.Y`, newer than your `go`, or no `go` on `PATH` | that release, the same way |
| `go 1.X` (1.21 or later) with no `go` on `PATH` | the newest `1.X.Y` release, kept for later builds; the build names the `toolchain` line that pins it |
| otherwise | your `go` |

The build says when it takes a release other than your `go`:

```text
[go-toolchain] go.mod's go line names go1.X.Y, and the host's go is go1.X.Z: building with the locked go1.X.Y (go: { toolchain: host } in ashrigg.yaml for the host's)
```

`go: { toolchain: host }` uses your `go` always, and
`go: { toolchain: go.mod }` the release `go.mod` names. A downloaded
toolchain is shared by later builds and removed by `ashrigg gc` once
unused. The toolchain works on Linux amd64 and arm64 hosts.

## Use cgo and system packages

`CGO_ENABLED=0` is the default: a static binary. A program that needs C
sets:

```yaml
go:
  cgo: true
```

cgo uses your C compiler (or zig, with `zig: 0.13.0`), and the program
lands on the glibc base. Headers and libraries a cgo package needs at
compile time go under `build-packages:`, and cgo's `pkg-config` finds them;
the library the program loads at run time goes under `packages:`:

```yaml
go:
  cgo: true
packages: [libyaml-0-2]
build-packages: [libyaml-dev]
```

A program that runs other programs (`git`, `curl`, a Python plugin)
needs a base that has a shell and a package manager's packages. Name a
Debian base by digest, and the packages:

```yaml
base: debian:trixie-slim@sha256:a72b4433de1cf7d6bae0c4cee74d0547f58601a643b3375f070c51600d63b6b2
packages: [git, python3-minimal]
```

Run `ashrigg lock` after changing `packages:` or `build-packages:`, and
commit `system-packages.lock.json`.

## Choose the package and its flags

| Key under `go:` | What it does | Example |
|---|---|---|
| `package` | the main package to build, when it isn't the module's root | `package: ./cmd/server` |
| `ldflags` | `go build -ldflags` | `ldflags: "-s -w -X main.version=1.2"` |
| `tags` | build tags, comma-separated or a list | `tags: [netgo, osusergo]` |
| `generate` | packages whose `//go:generate` directives run before the build, offline in a copy | `generate: ./internal/assets` |
| `plugins` | `-buildmode=plugin` packages built beside the program (needs `cgo: true`) | see below |
| `toolchain` | `host` or `go.mod` | `toolchain: host` |

`go generate` never runs unless `generate` names the packages: its output
is your code. A build that fails with `undefined:` next to such
directives says which `generate` would make the missing files.

A Go program that embeds a JavaScript frontend (`//go:embed` of its built
files) builds it first with `frontend:`; the compile sees the output
without anything being written into the project:

```yaml
frontend:
  path: web
  build: build
  output: [dist]
```

## Set the start command

```yaml
app: go-http
runtime: go:1.24
entrypoint: go-http
port: 8080
```

| Key | What it takes |
|---|---|
| `entrypoint` | the program's name, as `go build` makes it |
| `args` | its arguments; they become the image's `Cmd` |
| `port` | the port it listens on, 8080 without it |
| `files` | project files to put beside the program, as `{ from, to }` |

The service gets `PORT` set to `port`. `ashrigg run IMAGE ARGS` replaces
`args`. The base has no shell, so `ashrigg exec NAME sh` finds none.

## Run it

```sh check=project:go-http,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. A
program that prints and exits runs the same way:

```sh check=project:go-hello
ashrigg run .
```

```text
[build-key] miss …
[compile] go build -trimpath (linux/amd64, CGO disabled); static; base gcr.io/distroless/static-debian13@sha256:…
[phases] build-key=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 15 total; dependency layers: 0 (0 newly written); application layer new; downloaded … bytes
[build] Native image sha256:… -> …/image in …ms (no Docker, no container execution)
Hello from Ashrigg (Go)!
```

In the background:

```sh check=project:go-http
ashrigg run -d --name hello-go -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-go
```

```text
hello-go
Hello from Ashrigg (Go, chi): go…, request …
hello-go
```

The program sees its container's memory and CPU limits under
`/sys/fs/cgroup`, so Go sizes `GOMAXPROCS` by `--cpus`. [Run an
image](../run.md) covers `-d`, volumes, limits and the rest.

## Start with `--snapshot`

```sh check=project:go-http,service
ashrigg run --snapshot -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the service and saves a
snapshot once it is idle and listening; later runs restore it instead of
starting the program. A Go server starts in milliseconds, so it gains
little on its own. It matters for a Go program in front of a slower one.

Snapshot runs set `GODEBUG=multipathtcp=0` unless your `GODEBUG` sets
`multipathtcp` itself: Go 1.24 and later listen with MPTCP, which a
snapshot can't hold.

Go has no reseeding in restored copies: `math/rand`'s global generator
continues the same sequence in every copy. `crypto/rand` reads the
kernel and stays unique, so use it for anything secret.

## Fix common errors

### No program at the module's root

```text
go.mod's directory has no Go files: set go.package in ashrigg.yaml to the main package (./cmd/server)
```

**Fix:** set `go: { package: ./cmd/server }` to the main package the
message lists.

### No Go on this machine

```text
Could not start toolchain "go". Go is not installed here (…): add a `toolchain go1.X.Y` line to go.mod, and Ashrigg fetches that release, locked (…), or install Go
```

**Fix:** add a `toolchain` line to `go.mod`, or install Go. On macOS and Windows, install Go: Ashrigg fetches a `toolchain` release only on Linux hosts.

### A module that needs cgo

```text
[go] warning: go.mod requires github.com/mattn/go-sqlite3, which without cgo builds as a stub that fails at run time; set go.cgo: true in ashrigg.yaml if the program uses it
```

**Fix:** set `go: { cgo: true }`.

### No go.sum, or an entry missing from it

```text
Error: go.sum has no entry for a module the build needs (or there is no go.sum): run `ashrigg lock`, which writes go.sum with `go mod tidy`, and commit it; …
```

**Fix:** run `ashrigg lock` and commit `go.sum`. Go's own advice under it,
`go get`, doesn't apply: the build downloads only what `go.sum` pins.

### A module whose hash differs

```text
example.com/lib@v1.2.3 zip: h1:… does not match go.sum (h1:…)
```

**Cause:** the file fetched isn't the one `go.sum` locked.

**Fix:** check the proxy or the repository; if the change is wanted, run
`ashrigg lock` and review the new `go.sum`.

### A private module can't be fetched

```text
go mod download example.com/private@v0.1.0: … (git could not read the repository: check git's credentials for the host, a credential helper, ~/.netrc or an SSH key; prompts are off)
```

**Fix:** set `GOPRIVATE` for the module's host and give git credentials
for it (a credential helper, `~/.netrc` or an SSH key).

[Fix a problem](../troubleshooting.md#go) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
