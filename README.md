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

## Use it in GitHub Actions

This workflow builds the project in your repository and pushes the image
to GitHub's registry. It needs no Docker daemon, no login step, and no
license. Save it as `.github/workflows/image.yml`, and put your own image
name in `tags`, in lowercase:

```yaml
name: image
on: push
permissions:
  contents: read
  packages: write        # push the image and the caches
jobs:
  image:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - uses: ashrigg/ashrigg@eb4885bbb13ae4b062fdc1bbca6fd9e9ef7d61bb # v1.0.1
        id: image
        with:
          context: .
          tags: ghcr.io/your-org/app:${{ github.sha }}
          push: true
      - run: echo "${{ steps.image.outputs.pushed }}"
```

- **Already using `docker/build-push-action`?** The main inputs are the
  same, so usually only the `uses:` line changes. If Ashrigg can't build
  the project and there is a Dockerfile, the action builds it with Docker
  instead and says so.
- **Each run also gives you** an SBOM and a provenance statement attached
  to the pushed image, and a list of known vulnerabilities in the job
  summary.
- **The commit after the `@`** fixes both the action and the Ashrigg
  release it runs. `ashrigg/ashrigg@v1` works too, and moves to each new
  1.x release by itself.
- It runs on Linux runners, x86_64 and arm64.

Every input, the caches, and other CI systems:
[Build in CI](https://ashrigg.com/docs/ashrigg/ci).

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
  Ashrigg manages. Ubuntu 23.10 and later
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
