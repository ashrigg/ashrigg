# Lockfiles Ashrigg reads and writes

This page lists the lockfile formats Ashrigg reads, and the lock files
`ashrigg lock` writes beside them.

## The lockfiles Ashrigg reads

Ashrigg reads each ecosystem's lockfile itself, without running its tool.
It reads only the formats in this table, and never a lock in part: a lock
in another format is refused, and the message names the formats it reads
and the command that writes the lock again.

| Lockfile | Versions read | Written by |
|---|---|---|
| `package-lock.json` | 2, 3 | npm 7 and later (3 from npm 9; npm 12.2.3 writes 3) |
| `pnpm-lock.yaml` | 9.0 | pnpm 9 and later (pnpm 12.23.0 writes 9.0) |
| `yarn.lock`, Yarn 1 | v1 | Yarn 1 |
| `yarn.lock`, Yarn 2 and later | 4 to 10 | Yarn 2 and later (Yarn 4.19.0 writes 10) |
| `bun.lock` | 0 to 2 | Bun 1.2 and later (Bun 1.4.5 writes 2); the binary `bun.lockb` of older Bun is refused, with the command that writes `bun.lock` |
| `uv.lock` | version 1, revision 5 or older | uv (revision 5: uv 0.13.5 to 0.13.9) |
| `poetry.lock` | 2.1 | Poetry 2 (2.5.2 writes 2.1) |
| `Pipfile.lock` | 6 | pipenv |
| `Cargo.lock` | 3, 4 | cargo 1.53 and later |
| `Gemfile.lock` | GEM, GIT, PATH, PLATFORMS, DEPENDENCIES, CHECKSUMS, RUBY VERSION, BUNDLED WITH | Bundler 2 and 4 |
| `composer.lock` | major 1 or 2, or absent | Composer 1.10 and later, and Composer 2 |
| `packages.lock.json` | 1, 2 | NuGet in the .NET SDK (`dotnet restore --use-lock-file`; SDK 11.0.100 writes 1) |
| Maven `lockfile.json` | 1, or absent | maven-lockfile 5 (`ashrigg lock` runs 5.18.8; locks from 5.18.5 and 5.19.0 read too) |
| `gradle.lockfile` | `group:name:version=configurations`, `empty=` | Gradle 6.0 and later (`--write-locks`) |

`Gemfile.lock` and `gradle.lockfile` have no format number: an unknown
section, or a line not in the form above, is refused. `composer.lock` is
refused when its `plugin-api-version` major is above 2.

The committed lock is the build's input. A lock Ashrigg reads builds the
same image on any machine, whatever tool versions that machine has.
`ashrigg lock` prints the tool and version it used.

### When a lock's format isn't one Ashrigg reads

The build refuses it:

```text
package-lock.json lockfileVersion 1 is not supported; regenerate it with npm >= 7 (lockfileVersion 2 or 3)
```

Write the lock with a tool version that writes a format in the table: a
newer tool for an old format, as here, or an older one until Ashrigg reads
a new format. Each refusal says how: the tool's lock command, or
the project's pin of the tool's version (`required-version`,
`packageManager`, `BUNDLED WITH`, `rust-toolchain.toml`, `global.json`).

## The lock files Ashrigg writes

`ashrigg lock` also writes files of its own beside the ecosystem's locks,
for inputs no ecosystem lock covers. **Commit them with the project:** like
the ecosystem's locks, they are the build's input.

`build` never writes them. Where one is missing or no longer matches the
project, `build` refuses (or warns, where the table says so) and names
`ashrigg lock`.

| File | Written when | What it pins | If it's missing or out of date |
|---|---|---|---|
| `system-packages.lock.json` | `packages:` or `build-packages:`, or C/C++ headers the base lacks | each `.deb`'s version, pool path, size and SHA-256 per platform; the base by digest; the archive snapshot's time; each `package-sources:` key's fingerprint | refused: the requested lists must match ashrigg.yaml and the release the base's |
| `downloads.lock.json` | `downloads:` or `rust.build_downloads` | the SHA-256 of each URL ashrigg.yaml gives no `sha256:` for, pinned on first use with a warning | an entry with neither is refused |
| `vcpkg.lock.json` | `vcpkg.json` beside `CMakeLists.txt` | the registry's commit and content hash, the vcpkg release's assets by SHA-512, the ports, a hash of `vcpkg.json` and its configuration | refused, also when the manifest changed |
| `tool-facts.lock.json` | a fact only the project's tool can give (Python's dynamic metadata, MSBuild properties, Gradle's model) | the tool's answer, and a SHA-256 of each file it came from | a changed file warns, and the recorded answer is used |
| `msbuild-sdks.lock.json` | `global.json` names MSBuild SDKs from NuGet | each SDK's version and content hash | refused |
| `dotnet-packs.lock.json` | the restore downloads targeting, runtime or apphost packs | each pack's version and content hash | a hint to lock |
| `libman.lock.json` | a project uses LibMan's build package | each library's files by URL and SHA-256, checked against the provider's | refused |
| `cmake-downloads.lock.json` | CMake's `ExternalProject_Add` or `FetchContent` | each download's SHA-256, checked against `URL_HASH` where given | files not in it are left to CMake, with a warning |
| `c-dependencies.lock.json` | `c.dependencies` or `cpp.dependencies` with a tarball | each tarball's SHA-256 (git dependencies are pinned by `commit:`) | refused |
| `rust-toolchain.lock.json` | `rust-toolchain.toml` names a moving channel (`stable`, `1.89`) | the release that channel meant at the lock | a changed channel warns, and the host's cargo builds |
| `ruby-base.lock.json` | the Gemfile asks for a Ruby patch release the pinned base lacks | the `ruby:X.Y.Z-slim` and `ruby:X.Y.Z` images by digest | a changed version warns, and the pinned base builds |
| `next-fonts.lock.json` | the code calls `next/font/google` | each font's CSS and files by SHA-256 | missing warns (`next build` would need the network); a font not in it is refused |
| `trunk.lock.json` | `static.trunk` | trunk, Rust, wasm-bindgen and wasm-opt, each file's SHA-256 per platform | refused |
| `processors.lockfile.json` | Maven's `annotationProcessorPaths` | the processor jars, in maven-lockfile's form | changed paths warn |
| `protoc.lockfile.json` | `protobuf-maven-plugin` | protoc and its plugins, by URL and SHA-256 | refused when `.proto` files are generated |
| `Cargo.hashes.json`, `Gemfile.hashes.json`, `package.hashes.json`, `composer.hashes.json` | git dependencies (and Yarn 2's registry, Prisma's engines, Composer's dists and PECL extensions) | a content hash of each, which the ecosystem's lock lacks | a dependency with no hash is refused |

`apko.lock.json` is apko's own (`apko lock`), which `ashrigg lock` runs
when `apko.yaml` and `apk:` are there.

`lock` also completes npm and Yarn locks in place: it fills missing
`resolved` and `integrity` values, and upgrades SHA-1-only integrities to
SHA-512. It copies a requirements file without hashes to `requirements.in`
before `uv pip compile` rewrites it.

## Don't commit `.ashrigg/`

`.ashrigg/` in the project holds the build's own state: the default OCI
layout, native builds' objects and `lock`'s scratch files. Add it to
`.gitignore`. Builds and provenance leave it out.

See also: [Fix a problem](troubleshooting.md).
