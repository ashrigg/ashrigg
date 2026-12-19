# C and C++

This page takes a C or C++ program from its source to a running image:
building it with or without a Dockerfile, the build files Ashrigg reads
(CMake, autotools, Make), the pinned compiler, C libraries from Debian,
vcpkg and elsewhere, the start command, running it, and the errors C and
C++ projects meet most.

```sh check=project:c-hello
ashrigg build
```

```text
[build-key] not eligible: Makefile builds
…
[compile] make (Makefile, CC=gcc (Debian 13's GCC 14.2.0-19) -ffile-prefix-map=…=., … jobs); static; base gcr.io/distroless/static-debian13@sha256:…
[phases] build-key=…ms c-toolchain=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 15 total; dependency layers: 0 (0 newly written); application layer new; downloaded … bytes
[build] Native image sha256:… -> .ashrigg/oci-layout in …ms (no Docker, no container execution)
```

The project's own build (here its `Makefile`) runs with Debian 13's GCC,
offline and confined. The image is a pinned distroless base and one layer
with the program. Which base depends on the program itself: a static
binary lands on `distroless/static-debian13`, a dynamic one on
`distroless/cc-debian13` (glibc 2.41, libgcc, libstdc++, zlib, libssl).
Before the image is written, Ashrigg checks that the loader would find
every library the program needs, at a version it has. Neither base has a
shell.

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`. The
`cpp-http` example keeps the Dockerfile it is compared with under
`bench/`:

```sh check=project:cpp-http
rm ashrigg.yaml
cp bench/Dockerfile Dockerfile
ashrigg init
cat ashrigg.yaml
```

```text
…
[init] wrote …ashrigg.yaml
app: …
runtime: c++
entrypoint: cpp-http
port: 8080
…
cpp:
  std: c++20
```

From the build stage, `init` takes:

| The Dockerfile has | `ashrigg.yaml` gets |
|---|---|
| `cc` or `g++` lines with `-std=`, `-D`, `-L`, `-l`, `-static` | `std`, `cflags` or `cxxflags`, `ldflags`, `libs`, `static` under `c:` or `cpp:` |
| `cmake -DNAME=VALUE ..` | `cmake_args` |
| `make NAME=VALUE`, `make build` | `make_args`, `make_targets` |
| `./configure --without-zlib` | `configure_args`; `--prefix`, `--host` and the compilers are left out with a note |
| The final stage's `apt-get install` | `packages:` |
| `vcpkg install` beside a `vcpkg.json` | nothing: the lock gives the libraries |
| A final stage's copy of project files (`COPY config ./config`) | `files:` |

The final stage's image is not carried over: Ashrigg picks the base from
the program. A `vcpkg install` without a `vcpkg.json` (ports named on the
command line) is refused: list them in a `vcpkg.json`.

## Build a project without a Dockerfile

A project with a `CMakeLists.txt`, a `Makefile`, autotools files or a
`main.c` builds with no `ashrigg.yaml`. Ashrigg picks the program and
says why:

```sh check=project:cpp-cmake
ashrigg build
```

```text
[build] entrypoint: cpp-cmake, chosen because it is CMakeLists.txt's first add_executable target (set entrypoint in ashrigg.yaml to choose another)
[build-key] miss …
[compile] cmake (CMakeLists.txt, CXX=g++ (Debian 13's GCC 14.2.0-19), CC=gcc (Debian 13's GCC 14.2.0-19)); dynamic: /usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2,/usr/lib/x86_64-linux-gnu/libc.so.6,/usr/lib/x86_64-linux-gnu/libgcc_s.so.1,/usr/lib/x86_64-linux-gnu/libm.so.6,/usr/lib/x86_64-linux-gnu/libstdc++.so.6.0.33; needs GLIBC_2.38; base gcr.io/distroless/cc-debian13@sha256:…
[phases] build-key=…ms c-toolchain=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 23 total; dependency layers: 0 (0 newly written); application layer new; downloaded … bytes
[build] Native image sha256:… -> .ashrigg/oci-layout in …ms (no Docker, no container execution)
```

| The project has | What builds, and the program |
|---|---|
| `CMakeLists.txt` | a CMake Release build of the program's target and what it depends on (not tests or benchmarks); the program is the first `add_executable` (or `qt_add_executable`) target; C++ unless `project()` lists its languages without `CXX` |
| `configure.ac`, `configure.in` or a committed `configure`, and no Makefile | `autoreconf -fi` (when there is no `configure` script), `./configure`, then `make`; the program is named after `AC_INIT`'s package (`GNU Hello` builds `hello`) |
| `Makefile` | `make -jN` with `CC` and `CXX` set; the program is the Makefile's default goal |
| `main.cpp` or `main.c`, and none of the above | each source at the root compiled by Ashrigg and linked |

A `CMakeLists.txt` wins over a `Makefile` and a `configure` script beside
it. When target names are computed, the build runs CMake's configure step
first and takes the executable from it, or lists several for
`entrypoint:`. The port is the one the sources name as `#define PORT N`
(or Crow's `.port(N)`, Drogon's listener) where none reads `PORT`, else
8080.

## Know what Ashrigg reads

| File | What Ashrigg does with it |
|---|---|
| `CMakeLists.txt`, `configure.ac`, `Makefile` | the project's own build, run offline and confined (above) |
| `system-packages.lock.json` | the Debian packages of `build-packages:` (headers, for the compile) and `packages:` (libraries, in the image) |
| `vcpkg.json`, `vcpkg.lock.json` | libraries from vcpkg, built from the lock |
| `apko.yaml`, `apko.lock.json` | libraries from Wolfi or Alpine packages, with `apk:` |
| `cmake-downloads.lock.json` | the files CMake's `FetchContent` and `ExternalProject` download, by URL and SHA-256 |
| `c-dependencies.lock.json` | libraries built from source under `c.dependencies` |

`ashrigg lock` writes each of them; commit them with the project. While
`ashrigg.yaml` names no `build-packages:`, `lock` reads the project's
`#include` lines, looks each header up in Debian's index, and records the
`-dev` package that has it and the library package the image needs:

```text
[lock] build-packages: libmicrohttpd-dev, which has microhttpd.h that the sources include (Debian's Contents index); name build-packages: in ashrigg.yaml to choose them yourself
[lock] packages: libmicrohttpd12t64, libmicrohttpd-dev's library, for the image
```

## Choose the compiler

By default the program is compiled with Debian 13's own GCC 14, the
release the bases are built from, not your machine's compiler. So the
program and its image are the same on any Linux machine. The build names
it on its `[compile]` line:

```text
[compile] g++ (Debian 13's GCC 14.2.0-19) …
```

The toolchain is GCC, binutils, make, CMake, Ninja, pkgconf and autotools,
from Debian's packages, locked inside Ashrigg. The first build downloads
them once (about 99 MiB), checks each file's hash and keeps them for later
builds; `ashrigg gc` removes them when no build used them lately.

| `ashrigg.yaml` or the environment has | The compiler |
|---|---|
| nothing | Debian 13's GCC 14, for your machine's own architecture |
| `CC` or `CXX` | that compiler, with your machine's tools |
| `zig: 0.13.0` | that zig release (`zig cc`, `zig c++`), downloaded and checked against its signature |
| `base:`, `apk:` or a `vcpkg.json` | your machine's compiler |
| `--platform linux/arm64` on an amd64 machine | `CC_aarch64_unknown_linux_gnu` (`CXX_` for C++), else zig |

The build steps see the toolchain as `/usr`: a program a step runs from
your `/usr` (`python3`, `perl`, `git`) isn't there. Name its Debian
package under `build-packages:`, or set `CC` and `CXX` to build with your
own compiler and `/usr`.

Debian's GCC needs unprivileged user namespaces. Where there are none (a
dev container without its settings, Kubernetes' `restricted` level), the
build warns and uses your compiler; the image then differs from another
machine's.

## Add C libraries

A library the program links needs its headers for the compile and its
shared library in the image. List the Debian packages, then lock:

```yaml
c:
  libs: [crypto]               # -lcrypto
build-packages: [libssl-dev]   # headers, for the compile only
packages: []                   # libraries the base lacks
```

`build-packages:` are given to the compile, CMake's `find_package`,
pkg-config and make, and never reach the image. The image takes a library
from the base (the glibc base has libssl3, zlib and libzstd) or from
`packages:`; the loader check fails the build naming a library neither
has. Run `ashrigg lock` after changing them, and commit
`system-packages.lock.json`.

Other places a library can come from:

| Source | Set up with |
|---|---|
| vcpkg | a `vcpkg.json` beside `CMakeLists.txt` ([below](#use-vcpkg)) |
| Wolfi or Alpine packages | `apk:` in `ashrigg.yaml` and an `apko.yaml`; `ashrigg lock` runs `apko lock`, so it needs apko on `PATH` |
| A tarball or git commit, built with CMake | `c.dependencies` (or `cpp.dependencies`), each `{ name, url }` or `{ name, git, commit }`, pinned by `ashrigg lock`; `{dependency:NAME}` in `cmake_args` and the flags is its built tree |
| CMake's `FetchContent` or `ExternalProject` `URL`s | nothing: `ashrigg lock` pins each download, and the build uses the verified copy |

```yaml
cpp:
  dependencies:
    - name: boringssl
      url: https://github.com/google/boringssl/archive/refs/tags/0.20250807.0.tar.gz
      targets: [ssl, crypto]
  cmake_args: ["-DLIBSSL_DIR={dependency:boringssl}"]
```

CMake's git downloads (`GIT_REPOSITORY`) aren't locked; the build warns.
Libraries the program opens with `dlopen` aren't checked at build time.

## Use vcpkg

A CMake project with a `vcpkg.json` gets its libraries from vcpkg, run
by Ashrigg from a lock. No vcpkg checkout or `VCPKG_ROOT` is needed:

```sh check=project:cpp-vcpkg
ashrigg build
```

```text
[build] entrypoint: cpp-vcpkg, chosen because it is CMakeLists.txt's first add_executable target (set entrypoint in ashrigg.yaml to choose another)
[build-key] not eligible: the compiler (c++) is not zig
…
[vcpkg] 4 port(s) from vcpkg's registry at … (/var/tmp/ashrigg-vcpkg/installed-…)
[compile] cmake (CMakeLists.txt, CXX=c++, CC=cc); dynamic: /usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2,/usr/lib/x86_64-linux-gnu/libc.so.6,/usr/lib/x86_64-linux-gnu/libgcc_s.so.1,/usr/lib/x86_64-linux-gnu/libm.so.6,/usr/lib/x86_64-linux-gnu/libstdc++.so.6.0.33; needs GLIBC_2.38; base gcr.io/distroless/cc-debian13@sha256:…
[phases] build-key=…ms vcpkg=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 23 total; dependency layers: 0 (0 newly written); application layer new; downloaded … bytes
[build] Native image sha256:… -> .ashrigg/oci-layout in …ms (no Docker, no container execution)
```

`ashrigg lock` writes `vcpkg.lock.json`: vcpkg's registry at the
manifest's `builtin-baseline` (else its latest release, and it says which
line to add), the vcpkg tool with its hash, and the ports of vcpkg's
plan. The build fetches the registry and the tool, downloads the ports'
sources with vcpkg's own hash checks, then builds them offline, as static
libraries, release only, and keeps them for later builds.

Your machine needs git, `tar`, `unzip`, `pkg-config` and a C and C++
compiler; the build names any that is missing. Only vcpkg's own registry
is supported, at a commit on its default branch, and ports build for your
machine's architecture only. A `vcpkg.json` for another platform's build
(Windows) is left out with `cpp: { vcpkg: false }`.

## Pass flags to the build

| Key under `c:` or `cpp:` | What it does | Example |
|---|---|---|
| `sources` | the files Ashrigg compiles itself, instead of make (default: every `*.c`, or `*.cpp`, `*.cc`, `*.cxx`, at the root) | `sources: [src/main.c, src/util.c]` |
| `std` | `cpp:` only: `-std=` | `std: c++20` |
| `cflags`, `cxxflags` | compiler flags, after Ashrigg's own and before the project's | `cflags: [-Wno-error=incompatible-pointer-types]` |
| `ldflags`, `libs` | link flags, and `-l` names | `libs: [curl, m]` |
| `static` | links statically | `static: true` |
| `cmake_args` | CMake definitions, `-DNAME=VALUE` only | `cmake_args: [-DWITH_TESTS=OFF]` |
| `make_args` | make's variables, `NAME=VALUE` only (not `CC` or `CXX`) | `make_args: [MUSL_BUILD=1]` |
| `make_targets` | the goals make builds instead of the default one | `make_targets: [build]` |
| `configure_args` | `./configure`'s options; `--host`, `--build`, `--target`, `--srcdir` and `--cache-file` are refused | `configure_args: [--without-zlib]` |

Changing any of them configures and makes again. A `Makefile` that fails
under `make -jN` is made once more with one job, with a warning.

## Give a build step the network

CMake's configure step and build, make and `./configure` run without the
network, writing only the project and a temporary directory. A step that
fails confined and shows a download, a clone or a name lookup runs again
with the network, and the build warns that what it fetched isn't
verified; the image's `dev.ashrigg.build-network` label records it.

| Setting | Effect |
|---|---|
| `c: { build_network: true }` | the steps have the network from the start, with the same warning |
| `c: { build_network: false }` | they stay offline; one that fails confined fails the build |

[Give a build step the network](../first-build.md#give-a-build-step-the-network)
covers the setting for every language.

## Set the start command

```yaml
app: cpp-http
runtime: c++
entrypoint: cpp-http
port: 8080
cpp:
  std: c++20
```

| Key | What it takes |
|---|---|
| `runtime` | `c` (or `cc:glibc`) or `c++` |
| `entrypoint` | the program, as the build writes it: a CMake target, the path make writes to |
| `args` | its arguments; they become the image's `Cmd` |
| `port` | the port it listens on, 8080 without it; the service gets `PORT` set to it |
| `files` | project files to put beside the program, as `COPY public ./public`, or `{ from, to }` |
| `c.outputs`, `cpp.outputs` | other files the build makes, put beside the program |

A CMake project's shared library targets the program needs go to
`/app/lib`, with `LD_LIBRARY_PATH` set. `ashrigg run IMAGE ARGS` replaces
`args`. The base has no shell, so `ashrigg exec NAME sh` finds none.

A program built elsewhere (in CI) is packaged with `ashrigg build
--artifact PATH`, with the same base choice and loader check.

## Run it

```sh check=project:cpp-cmake,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. A
program that prints and exits runs the same way:

```sh check=project:c-hello
ashrigg run .
```

```text
[build-key] not eligible: Makefile builds
[compile] make (Makefile, CC=gcc (Debian 13's GCC 14.2.0-19) -ffile-prefix-map=…=., … jobs); static; base gcr.io/distroless/static-debian13@sha256:…
[phases] build-key=…ms c-toolchain=…ms compile=…ms base=…ms resolve=…ms app-layer=…ms export=…ms
[layers] 15 total; dependency layers: 0 (0 newly written); application layer unchanged; downloaded … bytes
[build] Native image sha256:… -> …/image in …ms (no Docker, no container execution)
Hello from Ashrigg (C)!
```

In the background:

```sh check=project:cpp-cmake
ashrigg run -d --name hello-cpp -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-cpp
```

```text
hello-cpp
Hello from Ashrigg (C++20, CMake, libstdc++): exception caught = true, sorted = layers(6) locked(6) verified(8)
hello-cpp
```

[Run an image](../run.md) covers `-d`, volumes, limits and the rest.

## Start with `--snapshot`

```sh check=project:cpp-http,service
ashrigg run --snapshot -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the service and saves a
snapshot once it is idle and listening; later runs restore it instead of
starting the program. A C or C++ server starts in milliseconds, so it
gains only where its own start-up is slow (loading a model, filling a
cache).

C and C++ programs have no reseeding in restored copies: a generator
seeded before the snapshot (`srand`, a `std::mt19937`) continues the same
sequence in every copy. `getrandom()` and `/dev/urandom` read the kernel
and stay unique, so use them for anything secret.

## Fix common errors

### A library the image doesn't have

```text
Missing shared library in the image:
  libmicrohttpd.so.12 (needed by /app/hellobrowser; searched …)
Add the system packages that have them to `packages:` in ashrigg.yaml and run `ashrigg lock` (`build-packages:` reach only the compile, so a library linked through one is not in the image by itself)…
```

**Fix:** add the package it names (Debian names it after the soname) under
`packages:`, then `ashrigg lock`. A library the project's own build made
(libtool's `.libs/libfoo.so.0`) is named as such: link it statically
(`./configure --disable-shared`, which the configure step passes).

### CMake finds no package

```text
CMake's configure step found no ZLIB: add the Debian packages that have their headers and CMake or pkg-config files to build-packages: in ashrigg.yaml (usually lib<name>-dev; …) and run `ashrigg lock` (…); one wanted only for tests or documentation is often an option the project turns off, through cpp.cmake_args (such as the Dockerfile's -D flags)
```

**Fix:** add the `-dev` package under `build-packages:` and its library
under `packages:`, then `ashrigg lock`; or turn the option off with
`cmake_args`.

### GCC 14 refuses older code

```text
GCC 14 made these warnings errors (-Wincompatible-pointer-types), and the project's code predates it. To build it as older GCCs did: `cflags: [-Wno-error=incompatible-pointer-types]` under `c:` in ashrigg.yaml (GCC's -fpermissive covers them all), or set CC to an older compiler (…)
```

**Fix:** add the `cflags` it names, or set `CC` to the compiler the
project is built with.

### The compiler lacks part of the C++ standard library

```text
the C++ compiler, … (…), lacks part of the C++ standard library the project uses (…): the project likely needs a newer compiler (its Dockerfile or build script names the one it uses). Set CXX to a newer one, such as g++-14, or use zig's with `zig: 0.17.0` in ashrigg.yaml (…)
```

**Fix:** set `CXX` to a newer compiler, or `zig:` in `ashrigg.yaml`.

### A program the build runs isn't there

```text
The build ran `python3`, which this host has in /usr/bin but the build does not see: C and C++ build with Debian 13's toolchain as /usr (…). Add the Debian package that has it (`python3`) to `build-packages:` and run `ashrigg lock`, or set CC and CXX to build with the host's compiler and its /usr
```

**Fix:** add its Debian package (here `python3`) under
`build-packages:` and run `ashrigg lock`.

### Your machine's compiler builds instead of Debian's

```text
[c] warning: this host's compiler builds the program, not Debian 13's GCC 14… (the default base's): …; its image then differs from another machine's (…)
```

**Cause:** the machine can't make the user namespace the toolchain needs.

**Fix:** allow unprivileged user namespaces
([Ubuntu refuses user namespaces](../troubleshooting.md#ubuntu-refuses-user-namespaces)),
or set `CC` and `CXX` to the compiler you want.

### vcpkg has no lock

```text
vcpkg.json names the project's libraries, and Ashrigg runs vcpkg from a lock: run `ashrigg lock` (it writes vcpkg.lock.json, …)
```

**Fix:** run `ashrigg lock` and commit `vcpkg.lock.json`.

[Fix a problem](../troubleshooting.md#c-and-c) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
