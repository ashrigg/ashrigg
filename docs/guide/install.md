# Install Ashrigg

This page installs Ashrigg and checks what your machine can run.

Ashrigg is one binary. On Linux, download it with the release's
`SHA256SUMS` file, check it, and install it:

```sh skip=release-download
version=v1.0.0
base=https://github.com/ashrigg/ashrigg/releases/download/$version
curl -fsSLO "$base/ashrigg-linux-x86_64"
curl -fsSLO "$base/SHA256SUMS"
sha256sum -c --ignore-missing SHA256SUMS
sudo install -m 755 ashrigg-linux-x86_64 /usr/local/bin/ashrigg
sudo ln -s ashrigg /usr/local/bin/ashr
```

`sha256sum` prints `ashrigg-linux-x86_64: OK` when the file matches. The
last line adds the short name `ashr`: `ashr build` is `ashrigg build`.

## Choose a build

Each release has builds for these systems, with a `SHA256SUMS` file. Check
the binary against it before you use it.

| System | File |
|---|---|
| Linux x86_64 and arm64 (glibc 2.28 or newer) | `ashrigg-linux-x86_64`, `ashrigg-linux-arm64` |
| Windows x86_64 | `ashrigg-windows-x86_64.exe` |
| macOS x86_64 and Apple Silicon | `ashrigg-macos-x86_64`, `ashrigg-macos-arm64` |

## Install on Linux

1. Download the binary and `SHA256SUMS` (the commands above).
2. Check the binary against `SHA256SUMS` with `sha256sum -c`.
3. Install it on your `PATH`, here `/usr/local/bin`, and link `ashr` to
   it if you want the short name.

Ashrigg's install script, `install.sh` in the `ashrigg/ashrigg`
repository, does the same for the machine it runs on: it downloads and
checks the binary, installs it with the `ashr` link, and loads the
AppArmor profile where the host needs one. Without an argument it installs
the latest release; `sh install.sh v1.0.0` installs that one:

```sh skip=release-download
curl -fsSLO https://raw.githubusercontent.com/ashrigg/ashrigg/main/install.sh
sh install.sh
```

### Install without root

Without root, `install -D -m 755 ashrigg-linux-x86_64 ~/.local/bin/ashrigg`
works for `build` and `push`. On Ubuntu 23.10 and later, `run` then needs
an AppArmor profile for that exact path, which root loads: the release's
profile attaches only to directories that only root can write. Run as a
user, the install script writes that profile beside the binary's
directory and prints the two commands root runs to load it.

### Install what `run` needs

`build` and `push` need nothing else. For `run`, `--snapshot` and `compose`,
the host needs:

- an OCI runtime (crun or runc), the program that starts containers;
- subordinate IDs (`uidmap`), the extra user and group IDs a rootless
  container maps;
- slirp4netns, which gives a container its network without root;
- CRIU, for `--snapshot`;
- on Ubuntu 23.10 and later, Ashrigg's AppArmor profile.

The packages for each distribution:

| Distribution | Install the runtime parts |
|---|---|
| Ubuntu 24.04 | `sudo apt install crun uidmap slirp4netns`; CRIU from CRIU's PPA (`sudo add-apt-repository ppa:criu/ppa && sudo apt install criu`); the AppArmor profile below |
| Debian 13 | `sudo apt install crun criu uidmap slirp4netns` |
| Fedora 44 | `sudo dnf install crun criu shadow-utils slirp4netns` |
| Rocky Linux 10.3, AlmaLinux 10.3 | `sudo dnf install crun criu shadow-utils slirp4netns` |
| openSUSE Leap 16.0 | `sudo zypper install criu slirp4netns` (no crun package: Ashrigg fetches it); with its CRIU 4.1, `--snapshot` of a Java service saves nothing, and the service starts normally instead |
| Amazon Linux 2023 | `sudo dnf install criu` (no crun or slirp4netns packages: Ashrigg fetches both); its CRIU 3.17.1 is older than the 3.18 snapshots need, so Ashrigg fetches Debian's CRIU once, checked by SHA-256, and says so |

### Load the AppArmor profile on Ubuntu

Ubuntu 23.10 and later restrict unprivileged user namespaces, which `run`,
`--snapshot` and `compose` create. The release's `ashrigg.apparmor`
profile allows them and confines nothing. Builds need it only when the
host's crun is not the distribution's `/usr/bin/crun`. It attaches to
`ashrigg` in `/usr/bin`, `/usr/local/bin` and `/opt/ashrigg/bin`;
installing it needs root:

```sh skip=needs-root
curl -fsSLO "https://github.com/ashrigg/ashrigg/releases/download/v1.0.0/ashrigg.apparmor"
sudo install -m 644 ashrigg.apparmor /etc/apparmor.d/ashrigg
sudo apparmor_parser -r /etc/apparmor.d/ashrigg
```

## Install what `lock` needs

`build` reads the project's lockfiles. A project without one gets it from
`ashrigg lock`, which runs the ecosystem's own tool on this machine:

| Project | Tool `lock` runs | Without it on `PATH` |
|---|---|---|
| Python with uv | uv | Ashrigg downloads its pinned uv, checked by SHA-256 |
| Python with Poetry or Pipenv | `poetry`, `pipenv` | `lock` stops and says where to get it |
| Node.js | npm; pnpm or Yarn as package.json's `packageManager` names, through corepack; Bun | as above |
| Go | `go` | as above |
| Rust | `cargo` | Ashrigg downloads stable's release and records it in `rust-toolchain.lock.json`: commit that file, or delete it to go back to the host's cargo |
| Java | the project's `mvnw` or `gradlew`; without one, Ashrigg's pinned Maven or Gradle, so two machines write the same lock; with a JDK | Ashrigg downloads the pinned Maven or Gradle, checked by hash; it runs with the host's JDK, or with Ashrigg's pinned JDK where the project's Java needs another |
| Ruby | Bundler | Ashrigg runs Bundler in its pinned Ruby image |
| PHP | Composer | as above |
| C# and F# | the .NET SDK | as above |

A Rust project with no `rust-toolchain.toml` builds with the host's cargo,
so the image depends on the host's Rust version: a `rust-toolchain.toml`
that names a release (`channel = "1.99.0"`) makes it the same everywhere.

## Check what your host can run

`ashrigg doctor` says what this host has and what each command still
needs. It changes nothing:

```sh
ashrigg doctor || true
```

```text
ashrigg … on linux/…, kernel …
…
ok      licence          …
```

The lines between depend on the host. On a Linux host with everything in
place, each reads `ok`:

```text
ashrigg 1.0.0 on linux/x86_64, kernel 6.8.0
ok      runtime          /usr/bin/crun (crun version 1.14.1)
ok      user namespaces  unprivileged user namespaces allowed
ok      subordinate IDs  65536 UIDs from 100000, 65536 GIDs from 100000, newuidmap/newgidmap present
ok      slirp4netns      /usr/bin/slirp4netns
ok      snapshots        CRIU 4.3 (/usr/sbin/criu)
ok      store            /home/u/.cache/ashrigg: 50.0 GiB free
ok      build dirs       /var/tmp/ashrigg-rust
ok      emulation        linux/arm64 images run through qemu (binfmt_misc)
ok      licence          none (every free command works without one)
```

The last line reports your licence, if any; every free command works
without one. Each line marked `MISSING` says what to do, and `doctor` then
exits with code 1 (hence the `|| true` above).

`ashrigg version` prints the version, the release's build date, the
platform and the Docker API version that `ashrigg system service`
answers; `ashrigg --version` prints only the first:

```sh
ashrigg version
```

```text
Ashrigg:
 Version:      1.0.0
 Built:        …
 OS/Arch:      linux/amd64
 API version:  1.44 (`ashrigg system service`)
```

## Install on Windows

1. Download `ashrigg-windows-x86_64.exe` and `SHA256SUMS`.
2. In PowerShell, run `Get-FileHash` on the binary and compare the result
   with its line in `SHA256SUMS`.

Or install it with winget or Scoop, which check the download's SHA-256
for you:

```sh skip=release-download
winget install Ashrigg.Ashrigg
```

```sh skip=release-download
scoop bucket add ashrigg https://github.com/ashrigg/scoop-bucket
scoop install ashrigg/ashrigg
```

Ashrigg's Windows binary is not yet code-signed. On a Windows 11 PC with
Smart App Control turned on, Windows can refuse to start it ("An
Application Control policy has blocked this file"): Smart App Control
lets an unsigned program run only when Microsoft's service already
knows it, and it has no setting that allows one file. On such a PC,
Ashrigg runs only with Smart App Control turned off (Windows Security,
App & browser control).

`build` and `push` run natively, except for C and C++, PHP, Ruby gems
with native extensions, and Rust for the gnu target (see the Rust page
for when a build targets it, and for its digest): those build in WSL 2, so the
image is the one Linux builds. `run`, snapshots and `compose` go through WSL 2 too, in
a distribution that Ashrigg sets up on first use. WSL 2 itself must be
installed: if it is missing, `run` and `ashrigg doctor` say so, and
`wsl --install --no-distribution` from an administrator prompt, then a
restart, installs it. Without it, C and C++ compile natively with zig
(the image's digest differs from Linux's), PHP and Ruby's native
extensions are refused, and Rust's gnu target doesn't link (Windows has
no C compiler for Linux).

## Install on macOS

Download with the terminal, check the binary and install it:

```sh skip=release-download
version=v1.0.0
base=https://github.com/ashrigg/ashrigg/releases/download/$version
curl -fsSLO "$base/ashrigg-macos-arm64"
curl -fsSLO "$base/SHA256SUMS"
grep ' ashrigg-macos-arm64$' SHA256SUMS | shasum -a 256 -c
sudo mkdir -p /usr/local/bin
sudo install -m 755 ashrigg-macos-arm64 /usr/local/bin/ashrigg
sudo ln -s ashrigg /usr/local/bin/ashr
```

On an Intel Mac, use `ashrigg-macos-x86_64`. `shasum` prints
`ashrigg-macos-arm64: OK` when the file matches.

Or install it with Homebrew, which picks the binary for your Mac and
checks its SHA-256:

```sh skip=release-download
brew install ashrigg/tap/ashrigg
```

Homebrew 6 and later refuse a cask from a tap you have not trusted. If
`brew` says `Refusing to load cask ashrigg/tap/ashrigg from untrusted
tap`, run `brew trust ashrigg/tap` and install again.

Homebrew marks what it downloads as quarantined, so until the binaries
are notarized, remove the mark as below, from
`$(brew --prefix)/Caskroom/ashrigg/`.

Ashrigg's macOS binaries are not yet notarized by Apple. A file
downloaded with `curl` or `gh` runs as it is. A file downloaded in a web
browser carries macOS's quarantine mark, and Gatekeeper refuses to open
it. Check it against `SHA256SUMS` first, then remove the mark:

```sh skip=release-download
xattr -d com.apple.quarantine ashrigg-macos-arm64
```

`build` and `push` run natively. `run`, `compose` and `--snapshot` use a
small Linux VM that Ashrigg manages, turned on with `ASHRIGG_VM=on`
(without it, `run` stops and says to set it):

```sh skip=macOS only
export ASHRIGG_VM=on
```

With `ASHRIGG_VM=on`, C and C++, PHP, and Ruby gems with native
extensions also build in that VM, so the image is the one Linux builds;
otherwise C and C++ compile with zig (another digest) and PHP and Ruby's
native extensions are refused.

## Work behind a proxy or a mirror

Ashrigg, and the uv, npm and cargo that `lock` runs, read `HTTPS_PROXY`,
`HTTP_PROXY` and `NO_PROXY`. Maven and Gradle don't, and `lock` says so
when they fail to reach a host with a proxy set. Give them the proxy in
their own settings:

| Tool | Where the proxy goes |
|---|---|
| Maven | `<proxies>` in `~/.m2/settings.xml` |
| Gradle | `systemProp.https.proxyHost` and `systemProp.https.proxyPort` (and the `http` pair) in `~/.gradle/gradle.properties` |

Behind a company mirror, Ashrigg reads each tool's own mirror setting
(`registries.conf` or Docker's `registry-mirrors` for images,
`UV_DEFAULT_INDEX`, `.npmrc`, `GOPROXY`, Maven's `settings.xml` and the
like), and checks everything that comes back against the lock's hashes
and the pinned digests. Its own pinned downloads (Debian and Ubuntu
packages, zig, slirp4netns) go through `ASHRIGG_DOWNLOAD_MIRRORS`, a
space-separated list of `ORIGINAL=MIRROR` URL prefixes. Mirrors must be
HTTPS; one with a certificate from your own CA needs that CA in
`SSL_CERT_FILE`. [Build behind a company mirror or proxy](mirrors.md) lists
every setting.

Next: [Build an existing project](first-build.md).
