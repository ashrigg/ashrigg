# Rust

This page takes a Rust program from its source to a running image:
building it with or without a Dockerfile, what Ashrigg reads, the Rust
toolchain, the target and C code, build scripts, the start command,
running it, and the errors Rust projects meet most.

```sh check=project:rust-axum
ashrigg build
```

```text
[build-key] miss …
[compile] cargo (x86_64-unknown-linux-gnu, release); 40 locked sources (40 downloaded, offline build); dynamic: /usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2,/usr/lib/x86_64-linux-gnu/libc.so.6,/usr/lib/x86_64-linux-gnu/libgcc_s.so.1,/usr/lib/x86_64-linux-gnu/libm.so.6; needs GLIBC_2.35; base gcr.io/distroless/cc-debian13@sha256:…
[phases] build-key=…ms sources=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 23 total; dependency layers: 0 (0 newly written); application layer new; downloaded … bytes
[build] Native image sha256:… -> .ashrigg/oci-layout in …ms (no Docker, no container execution)
```

Ashrigg downloads the crates `Cargo.lock` lists, checks each against the
lock's checksum, and has `cargo build --release --offline` compile the
program. The image is a pinned distroless base and one layer with the
program: a static musl binary on `distroless/static-debian13` by default,
or a glibc binary on `distroless/cc-debian13`. Neither base has a shell.

## Build a new project

A `Cargo.toml` and a `src/main.rs` are enough. `ashrigg lock` writes
`Cargo.lock`, and `build` names the program after the package:

```sh
mkdir -p "$GUIDE_TMP/hello/src" && cd "$GUIDE_TMP/hello"
cat > Cargo.toml <<'EOF'
[package]
name = "hello"
version = "0.1.0"
edition = "2021"
EOF
cat > src/main.rs <<'EOF'
use std::io::{Read, Write};
use std::net::TcpListener;

fn main() {
    let listener = TcpListener::bind("0.0.0.0:3000").unwrap();
    for stream in listener.incoming() {
        let mut stream = stream.unwrap();
        let _ = stream.read(&mut [0; 1024]);
        let _ = stream.write_all(b"HTTP/1.1 200 OK\r\nContent-Length: 15\r\n\r\nHello from Rust");
    }
}
EOF
ashrigg lock
ashrigg build
```

```text
[lock] cargo update --workspace (writes Cargo.lock)
[lock] with cargo …: the project doesn't pin it, so another version may write different bytes for the same resolution; rust-toolchain.toml pins it
[lock] wrote Cargo.lock
[build] entrypoint: hello, chosen because it is Cargo.toml's package name, the binary cargo builds by default (set entrypoint in ashrigg.yaml to choose another)
[build] port: 3000, from src/main.rs's address "0.0.0.0:3000", which does not read PORT (set port in ashrigg.yaml to choose another)
[build-key] miss …
[compile] cargo (x86_64-unknown-linux-musl, release); static; base gcr.io/distroless/static-debian13@sha256:…
[phases] build-key=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 15 total; dependency layers: 0 (0 newly written); application layer new; downloaded … bytes
[build] Native image sha256:… -> .ashrigg/oci-layout in …ms (no Docker, no container execution)
```

Without `ashrigg.yaml`, the program and the image are named after
`[package] name`. The port is 8080, unless `src/main.rs` binds one
all-interfaces address such as `"0.0.0.0:3000"` or `"[::]:3000"` and
never reads `PORT`; then that port is the image's, and the build says so.

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`:

```sh check=project:rust-dockerfile
ashrigg init
cat ashrigg.yaml
```

```text
[init] runtime rust from FROM rust:1.88 (line 1)
[init] runtime: rust, with no version: Rust's comes from rust-toolchain.toml (or rust-toolchain) where the project has one, else the host's cargo, and not from the Dockerfile's FROM …
[init] command "rust-axum" kept as the project's entrypoint rust-axum
[init] port 8080 from EXPOSE
[init] rust.target: x86_64-unknown-linux-gnu, as the Dockerfile builds with glibc (rust:1.88, line 1) for a glibc base: Ashrigg's default is a static musl build (the same target for arm64's aarch64)
…
[init] wrote ./ashrigg.yaml
app: rust-axum
runtime: rust
entrypoint: rust-axum
port: 8080
base: docker.io/library/debian@sha256:…
rust:
  target: x86_64-unknown-linux-gnu
```

From the build stage's `cargo build`, `init` takes `-p`, `--features`
(or `-F`) and `--no-default-features`. It leaves out the flags Ashrigg
sets itself or that don't change the program (`--release`, `--locked`,
`--target`, `--bin`, `-j`), and refuses the others: `--all-features`, a
profile other than `release`, a value through a variable
(`--features ${DB}`), and two builds with different flags.

A cargo-chef Dockerfile works the same way: `init` leaves out
`cargo chef prepare` and `cargo chef cook`, since Ashrigg builds each
dependency from `Cargo.lock` into a layer of its own and keeps it, and
reads the `cargo build` after them.

`init` writes `runtime: rust` with no version: the toolchain comes from
the project (below), not from the Dockerfile's `FROM rust:1.X`. A version
written after `rust:` in `ashrigg.yaml` is not used.

## Know what Ashrigg reads

| File | What Ashrigg does with it |
|---|---|
| `Cargo.toml` | the package, its features, the program's name; `[workspace]` |
| `Cargo.lock` | the lock (version 3 or 4): each crate fetched and checked against its `checksum` |
| `Cargo.hashes.json` | the content hash of each git dependency's tree, written by `ashrigg lock` |
| `rust-toolchain.toml`, `rust-toolchain` | the Rust release to build with |
| `rust-toolchain.lock.json` | the release a moving channel (`stable`, `1.99`) stands for, written by `ashrigg lock` |
| `.cargo/config.toml` | mirrors and private registries, as cargo reads them |

Crates come from crates.io, or from the mirror or registry cargo's own
configuration names (`[source.crates-io] replace-with`, `[registries]`,
`CARGO_REGISTRIES_<NAME>_TOKEN`, `CARGO_HOME/credentials.toml`). The
lock's checksum decides what is accepted, so a mirror can't change a
crate. A warm build makes no request. [Build behind a company mirror or
proxy](../mirrors.md#point-each-language-at-its-mirror) shows the
settings.

A git dependency has no checksum in `Cargo.lock`, so `ashrigg lock`
fetches each repository once at its commit, with your git credentials,
and records a hash of its whole tree in `Cargo.hashes.json`. The build
checks the tree against it. Commit both files. A repository's
submodules are fetched at the commits it records.

`ashrigg lock` runs `cargo update --workspace`, which brings `Cargo.lock`
in line with the manifests without upgrading dependencies.

## Choose the Rust toolchain

| The project has | Toolchain |
|---|---|
| `rust-toolchain.toml` (or `rust-toolchain`) naming a release, `1.99.0` | that release, downloaded from `static.rust-lang.org` and checked against its SHA-256 |
| a moving channel there (`stable`, `1.99`) and `rust-toolchain.lock.json` | the release the lock records, the same way |
| a moving channel and no lock | your `cargo`, through rustup |
| no toolchain file and no `cargo` on `PATH` | `ashrigg lock` records stable's release in `rust-toolchain.lock.json`, and builds take it |
| otherwise | your `cargo` |

With a lock for a moving channel, the build says which release it takes:

```text
[rust-toolchain] rust-toolchain.toml's channel "1.99" is 1.99.1, from rust-toolchain.lock.json
```

A relock keeps that release until the channel in the file changes; delete
`rust-toolchain.lock.json` to move to the channel's newest. `rust:
{ toolchain: host }` builds with your `cargo` always. The toolchain
file's `targets` add their standard libraries, and `rust-src` in its
`components` adds the library sources; its other components are left
out. A downloaded toolchain is shared by later builds and removed by
`ashrigg gc` once unused. It works on Linux amd64 and arm64 hosts.

A toolchain file that names a toolchain by path, or a project
`.cargo/config.toml` that names a credential provider, is refused:
Ashrigg runs no compiler or program the project chooses on your machine.

## Choose the target

| `rust.target` | Image |
|---|---|
| `x86_64-unknown-linux-musl` (the default) | a static binary on `distroless/static-debian13` |
| `x86_64-unknown-linux-gnu` | a glibc binary on `distroless/cc-debian13`, checked against the base's loader and libraries |

```yaml
rust:
  target: x86_64-unknown-linux-gnu
```

`rust.target` names the C library; the platform names the architecture.
`ashrigg build --platform linux/arm64` compiles
`aarch64-unknown-linux-musl` (or `-gnu`). With your `cargo`, the target's
standard library must be installed (`rustup target add
x86_64-unknown-linux-musl`); a release named in `rust-toolchain.toml`
brings its own.

## Use C code and system packages

A build script that compiles C (the `cc` crate: `ring`, most `-sys`
crates) needs a C compiler for the target. Without `rust.target` or
`zig:`, a `Cargo.lock` with `cc` builds for the gnu target with your C
compiler, as a Dockerfile's `cargo build` does, and the build says so:

```text
[rust] Cargo.lock has cc, so a build script compiles C, and musl has no C compiler here without zig: building for x86_64-unknown-linux-gnu with the host's C compiler, a glibc program on the glibc base; set zig: 0.13.0 (musl, static) or rust.target in ashrigg.yaml to choose
```

For a static musl binary, lock zig as the C compiler:

```yaml
zig: 0.13.0
```

A `-sys` crate that finds its C library through `pkg-config` gets the
library's Debian `-dev` package under `build-packages:`, on the gnu
target. The library the program loads at run time goes under
`packages:`, unless the base has it:

```yaml
rust:
  target: x86_64-unknown-linux-gnu
build-packages: [libpcap-dev]
packages: [libpcap0.8t64]
```

`openssl-sys` without its `vendored` feature takes this route on its
own: the build targets gnu with `libssl-dev`, and the glibc base has
`libssl3`. Setting `rust.target` opts out. Build scripts that run a
program from a build package (`protoc` for prost or tonic) find it at its
path: `build-packages: [protobuf-compiler]`.

On Windows, a gnu target builds in WSL 2, which links it with Ubuntu's
gcc as a Linux host does: Windows has no C compiler for Linux. WSL 2 has
no cargo, so the build takes the release `rust-toolchain.toml` names, or
the one `ashrigg lock` records in `rust-toolchain.lock.json` (stable's,
when no file names one): run `ashrigg lock` and commit the file. With
`zig:` set, the build links with zig on Windows instead. The program is
linked with the distribution's gcc and glibc, so its digest matches a
Linux host's only where that host has the same ones. Without WSL 2, only
the musl target without C code, or zig, builds there.

Build packages are used for the compile only and never reach the image.
Run `ashrigg lock` after changing `packages:` or `build-packages:`, and
commit `system-packages.lock.json`.

## Choose the package and features

| Key under `rust:` | What it does | Example |
|---|---|---|
| `package` | cargo's `--package`: the workspace member to build | `package: server` |
| `features` | cargo's `--features`, comma- or space-separated (one string, not a list) | `features: sqlite,s3` |
| `default_features` | `false` is cargo's `--no-default-features` | `default_features: false` |
| `target` | the target, above | `target: x86_64-unknown-linux-gnu` |
| `toolchain` | `host` or `rust-toolchain.toml` | `toolchain: host` |

A workspace builds from its root with `rust.package`, or from the
member's directory, which reads the root's `Cargo.lock`. A virtual
workspace (no `[package]`) needs `rust.package` and `entrypoint`; the
build names its members that have a binary.

A program that embeds a JavaScript frontend (rust-embed's `#[folder]`,
`include_bytes!`) builds it first with `frontend:`; the compile sees the
output without anything being written into the project:

```yaml
frontend:
  path: web
  build: build
  output: [web/dist]
```

## Handle build scripts that download

Build scripts and proc macros run confined: no network, and files
read-only outside cargo's target directory. A build script that
downloads fails, and the message names three ways out:

- vendor what it fetches into a crate of the lock;
- lock the file, when the script takes its URL from a variable
  (`rust.build_downloads`, below);
- give the build scripts the network (`rust.build_network: true`); what
  they download is then not verified, every build warns, and the image is
  labeled.

```yaml
rust:
  build_downloads:
    SWAGGER_UI_DOWNLOAD_URL: https://github.com/swagger-api/swagger-ui/archive/refs/tags/v5.32.6.zip
```

`ashrigg lock` fetches each file and records its SHA-256 in
`downloads.lock.json`; check it against the publisher's. The build sets
the variable to the checked copy's `file://` URL. A script that reads a
path takes `{ url: https://…, as: path }`, and one that reads an unpacked
archive `{ url: https://…, as: directory }`.

With `build_network`, cargo and its build scripts see a fixed
environment, not yours; list what they read under `rust.build_env`.
sqlx's query macros, which reach a database while compiling, are the
common case:

```yaml
rust:
  build_network: true
  build_env: [DATABASE_URL]
```

Without the network, commit sqlx's offline data instead (`cargo sqlx
prepare` writes `.sqlx/`); the build reads it with `SQLX_OFFLINE=true`.

## Set the start command

```yaml
app: rust-axum
runtime: rust
entrypoint: rust-axum
port: 8080
```

| Key | What it takes |
|---|---|
| `entrypoint` | the binary's name, as cargo makes it (a `[[bin]] name` other than the package's needs it) |
| `args` | its arguments; they become the image's `Cmd` |
| `port` | the port it listens on, 8080 without it |
| `files` | project files to put beside the program, as `{ from, to }` |

The service gets `PORT` set to `port`. `ashrigg run IMAGE ARGS` replaces
`args`. The base has no shell, so `ashrigg exec NAME sh` finds none.

## Run it

```sh check=project:rust-axum,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. A
program that prints and exits runs the same way:

```sh check=project:rust-hello
ashrigg run .
```

```text
[build-key] miss …
[compile] cargo (x86_64-unknown-linux-musl, release); static; base gcr.io/distroless/static-debian13@sha256:…
[phases] build-key=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 15 total; dependency layers: 0 (0 newly written); application layer new; downloaded … bytes
[build] Native image sha256:… -> …/image in …ms (no Docker, no container execution)
Hello from Ashrigg (Rust)!
```

In the background:

```sh check=project:rust-axum
ashrigg run -d --name hello-rust -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-rust
```

```text
hello-rust
Hello from Ashrigg (Rust, axum): pid 2
hello-rust
```

[Run an image](../run.md) covers `-d`, volumes, limits and the rest. A
compile cache in a registry speeds up builds on fresh CI runners:
[Build and push in CI](../ci.md#use-another-ci-system) lists
`ASHRIGG_COMPILE_CACHE`.

## Start with `--snapshot`

```sh check=project:rust-axum,service
ashrigg run --snapshot -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the service and saves a
snapshot once it is idle and listening; later runs restore it instead of
starting the program. A Rust server starts in milliseconds, so it gains
little on its own; it matters for one that loads a lot at start.

Rust has no reseeding in restored copies. Random numbers read from the
kernel each time (`getrandom`, `OsRng`) stay unique, and so does rustls'
default provider, aws-lc-rs. A generator the program seeded before the
snapshot (`rand`'s thread-local one, the keys `HashMap` hashes with)
continues the same way in every copy; use the kernel's randomness for
anything secret.

## Fix common errors

### No `Cargo.lock`

```text
…/Cargo.toml has no Cargo.lock, so Ashrigg has no locked crates to fetch and verify, and cargo cannot resolve the dependencies offline: run `ashrigg lock`, which writes it in … (cargo, with the network), and keep it with the project (…)
```

**Fix:** run `ashrigg lock` and commit `Cargo.lock`.

### No cargo on this machine

```text
This Rust project builds with the host's cargo, and there is no cargo on PATH: install Rust (rustup, https://rustup.rs), or run `ashrigg lock`, which records stable's release in rust-toolchain.lock.json for builds to download and check (or name a release in rust-toolchain.toml, `[toolchain] channel = "1.99.0"`)
```

**Fix:** run `ashrigg lock` and commit `rust-toolchain.lock.json`, name a
release in `rust-toolchain.toml`, or install Rust.

### No standard library for the target

```text
The host's Rust toolchain has no standard library for x86_64-unknown-linux-musl: run `rustup target add x86_64-unknown-linux-musl` (with `--toolchain <channel>` for the one rust-toolchain.toml names), or name a release such as 1.99.0 in rust-toolchain.toml, so Ashrigg downloads that toolchain with the target
```

**Fix:** run the `rustup target add` it names, or name a release in
`rust-toolchain.toml`.

### No C compiler for musl

```text
A build script compiles C for x86_64-unknown-linux-musl and found no C compiler for musl: set zig: 0.13.0 in ashrigg.yaml (its musl compiler is used), set CC_x86_64_unknown_linux_musl, or set rust.target to x86_64-unknown-linux-gnu
```

**Fix:** add `zig: 0.13.0` for a static binary, or set the gnu target.

### A `-sys` crate finds no C library

```text
A -sys crate's build script found no C library for x86_64-unknown-linux-gnu: name the library's Debian development package in build-packages: (for OpenSSL, build-packages: [libssl-dev]; the cc base has libssl3), or for OpenSSL turn on the openssl crate's vendored feature or use rustls
```

**Fix:** add the `-dev` package under `build-packages:` (and the library
under `packages:` if the base lacks it), then `ashrigg lock`.

### A build script needs the network

```text
A build script or proc macro failed, and they run confined: no network (unless rust.build_network), and files read-only outside cargo's target directory (…). One that downloads or writes elsewhere fails here; vendor what it fetches into a crate of the lock, lock a file it downloads from a URL its environment names with `rust: { build_downloads: { VARIABLE: https://… } }` (…), or set `rust: { build_network: true }` in ashrigg.yaml (what it downloads is then not verified)
```

**Fix:** one of the three it names, preferring `build_downloads`; see
[Handle build scripts that download](#handle-build-scripts-that-download).

### A virtual workspace

```text
Cargo.toml is a virtual workspace (no [package]), whose default build may make no program (members with a binary: …); set rust.package to the member and entrypoint to its binary in ashrigg.yaml, or build the member's directory
```

**Fix:** set `rust: { package: … }` and `entrypoint:`, or build from the
member's directory.

### sqlx can't reach its database

```text
sqlx's query macros reach a database at compile time, and a build reaches none: commit its offline data (`cargo sqlx prepare` writes .sqlx/), which the build then reads with SQLX_OFFLINE=true
```

**Fix:** run `cargo sqlx prepare` and commit `.sqlx/`.

[Fix a problem](../troubleshooting.md#rust) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
