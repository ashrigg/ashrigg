# Ashrigg

Ashrigg builds container images from a project's lockfiles, and runs them
on your machine with no daemon. It needs no Docker to build, push or run.

```sh skip=needs-an-installed-ashrigg
ashrigg doctor
ashrigg build
ashrigg run -p 8080:8080 .
```

`doctor` says what this host can run, `build` builds an image of the
project in the current directory, and `run` starts it.

## What it does

- **One layer per locked package.** Each wheel, npm package, jar, gem or
  crate becomes a layer of its own, checked against the lockfile's hash.
  Changing one dependency rebuilds, pushes and pulls one layer.
- **The same image on any machine.** The same project and lockfiles give
  the same image, byte for byte, on every Linux host we test.
- **No network and no install scripts at build time.** Every download
  happens before the build and is verified.
- **Snapshots.** `ashrigg run --snapshot` saves a snapshot of a ready
  service, and later runs restore it instead of starting the runtime
  again. Each restored copy gets fresh random state.
- **What Docker users expect:** `init` from a Dockerfile, `compose up`,
  `run -d`, `ps`, `logs`, `exec`, `login`, `pull`, `push`, `tag`,
  `images`, `save` and `load`, and a Docker API service for tools such as
  Testcontainers.

Python, Node.js, TypeScript and Bun, Java, Kotlin and Scala, Go, Rust,
C and C++, C# and F#, Ruby, PHP and static sites.

## Install

Ashrigg is one binary. [Install](docs/guide/install.md) has the download,
its checksum, and what `run` needs on Linux and macOS. Windows is coming
soon: what this page says about Windows describes that version.
[Get started](docs/guide/getting-started.md) builds and runs a first image.

## Known limitations

- `run`, snapshots and `compose` need Linux with user namespaces. On
  Windows they run through WSL 2, and on macOS in a small Linux VM that
  Ashrigg manages. Intel Macs are not checked yet. Ubuntu 23.10 and later
  need Ashrigg's AppArmor profile, which root loads once.
- A snapshot belongs to the host that saved it. On another kernel or CPU,
  the first `--snapshot` run saves a new one.
- A C# or F# service on the JIT starts without a snapshot; a NativeAOT
  build snapshots.
- On Windows and macOS, C and C++, PHP and Ruby's native extensions build
  on the Linux side: WSL 2 on Windows, and on macOS the VM with
  `ASHRIGG_VM=on`. Without it, C and C++ compile with zig and give another
  digest, and PHP and Ruby's native extensions are refused. C# and F#
  images built on Windows don't match Linux's digest yet. Java on
  Windows and macOS compiles with your own JDK.
- Images run as root unless `ashrigg.yaml` sets `user:`.
- Releases carry `SHA256SUMS`, not signatures.

[Decide when to keep Docker](docs/guide/when-to-keep-docker.md) lists what
Ashrigg does not cover: Windows container images, Swarm, `--gpus` and
Buildx bake.

## Documentation

The [user guide](docs/guide/README.md): a page per task, a page per
language and a reference page for every command.

## License

Proprietary: see [LICENSE](LICENSE) and the terms at
https://ashrigg.com/terms. Three folders have their own `LICENSE`:

- `examples/python-hello` and `examples/c-hello`: MIT-0
  ([examples/LICENSE](examples/LICENSE)).
- The Helm chart, `deploy/helm/ashrigg-builder`: you may copy and modify
  it to install and run Ashrigg Cluster.
- The dev container Feature, `devcontainer-features/src/ashrigg`: you may
  copy and modify it to install and run Ashrigg.

The third-party components keep their own licenses, listed in each
release's `THIRD_PARTY_LICENSES`.
