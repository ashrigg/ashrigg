# Build behind a company mirror or proxy

This page is for a machine that can't reach the public internet directly
and has to go through a company mirror (Artifactory, Nexus, a pull-through
registry) or a proxy. It covers `ashrigg lock`, `build`, `pull`, `run` and
`push`.

Ashrigg has no mirror setting of its own for packages or images. It reads
the files and variables each language's tools and Docker or Podman
already read. Everything that comes back is checked against the lock's
hashes and the pinned image digests, so a mirror can only serve the files
the lock names.

```sh skip=needs-a-company-mirror
export UV_DEFAULT_INDEX=https://art.example.com/artifactory/api/pypi/pypi-virtual/simple
export ASHRIGG_DOWNLOAD_MIRRORS="https://deb.debian.org/debian/=https://art.example.com/artifactory/debian/"
export HTTPS_PROXY=http://proxy.example.com:3128 NO_PROXY=art.example.com
ashrigg lock
ashrigg build
```

That is a Python project: its packages come from the company's PyPI
mirror, the image's Debian packages from its Debian mirror, and the rest
through the proxy. The sections below give each setting.

| What is downloaded | Where the mirror is set |
| :--- | :--- |
| A language's packages (`lock`, `build`) | That language's own tool settings: [Point each language at its mirror](#point-each-language-at-its-mirror) |
| Debian, Ubuntu and Wolfi packages, zig, slirp4netns, crun and other files Ashrigg pins itself | `ASHRIGG_DOWNLOAD_MIRRORS`: [Route Ashrigg's own downloads](#route-ashriggs-own-downloads) |
| Base images and pulled images (`build`, `pull`, `run`) | `registries.conf`, or Docker's `daemon.json`: [Pull images through a registry mirror](#pull-images-through-a-registry-mirror) |
| Anything, through a proxy | `HTTPS_PROXY`, except Maven and Gradle: [Go through a proxy](#go-through-a-proxy) |

A machine with no network at all is a separate topic, not covered here.

## Point each language at its mirror

Set the mirror where the language's own tool looks for it. `ashrigg lock`
runs those tools with your settings, and `ashrigg build` reads the same
settings to download what the lock names.

```sh skip=needs-a-company-mirror
cat >> ~/.npmrc <<'EOF'
registry=https://art.example.com/artifactory/api/npm/npm-virtual/
//art.example.com/artifactory/api/npm/npm-virtual/:_authToken=${NPM_TOKEN}
EOF
ashrigg lock
ashrigg build
```

| Language | Where the mirror goes | Its credentials |
| :--- | :--- | :--- |
| Python (uv, Poetry, pip, Pipenv) | The first set of `UV_DEFAULT_INDEX`, `UV_INDEX_URL`, `PIP_INDEX_URL`; else uv's `uv.toml` (`UV_CONFIG_FILE`, else `~/.config/uv/uv.toml`, else `/etc/uv/uv.toml`: the `[[index]]` with `default = true`, or `index-url`); else pip's `pip.conf` (`PIP_CONFIG_FILE`, else `~/.config/pip/pip.conf`, `~/.pip/pip.conf`, `/etc/xdg/pip/pip.conf`, `/etc/pip.conf`: `index-url`) | In the URL, else `.netrc` for the index's host |
| Node.js (npm, pnpm, Yarn) | `registry=` in your `.npmrc` (`NPM_CONFIG_USERCONFIG`, else `~/.npmrc`); Yarn's `.yarnrc` and `.yarnrc.yml` registries too | `//<host>/<path>/:_authToken=` in the same file |
| Java, Kotlin, Scala (Maven) | A `<mirror>` with `<mirrorOf>*</mirrorOf>` in `~/.m2/settings.xml` (or the file `ASHRIGG_MAVEN_SETTINGS` names) | Its `<server>` with the mirror's `<id>`; `${env.NAME}` reads a variable |
| Gradle | An init script in `~/.gradle/init.d/` (or `GRADLE_USER_HOME`) whose `repositories` names the mirror, and whose `pluginManagement.repositories` names the plugin mirror | `credentials(PasswordCredentials)`, with `<name>Username` and `<name>Password` in `~/.gradle/gradle.properties` |
| Go | `GOPROXY` (also read from `go env -w`'s file); `GONOSUMDB` or `GOPRIVATE` for internal module paths | `.netrc` for the proxy's host |
| Rust (cargo) | `CARGO_HOME/config.toml`: `[registries.<name>] index = "sparse+<URL>"` and `[source.crates-io] replace-with = "<name>"`, with `[registry] global-credential-providers = ["cargo:token"]` | `CARGO_HOME/credentials.toml`: `[registries.<name>] token = "Bearer <token>"` |
| Ruby (Bundler) | `bundle config set mirror.https://rubygems.org <URL>` (or `mirror.all`) | `bundle config set <host> <user>:<token>` |
| PHP (Composer) | The lock's own dist URLs: lock through the mirror, with `packagist.org` disabled in `repositories` | `auth.json` (Composer's home, then the project's, kept out of the image) or `COMPOSER_AUTH` |
| C#, F# (NuGet) | `~/.nuget/NuGet/NuGet.Config` `<packageSources>`: `<clear />`, then the mirror's v3 `index.json` | `<packageSourceCredentials>`; `%NAME%` reads a variable |
| C, C++ (vcpkg) | The registry: git's `url.<mirror>.insteadOf`; port sources and tools: `X_VCPKG_ASSET_SOURCES`; the vcpkg tool: `ASHRIGG_DOWNLOAD_MIRRORS` | git's credential helpers; the asset source's own; `.netrc` for the tool |

`.netrc` is `NETRC`, else `~/.netrc` (on Windows also
`%USERPROFILE%\_netrc`). Its `machine` is a host name, used on any port
of that host (a mirror at `https://nexus.example:8443/`, say), as curl
and Go read it.

A mirror is the machine's setting, not the project's: a `uv.toml` or
`pip.conf` inside the project is not read for the index. Credentials go
only to hosts named in your own settings; a host that only the project
names gets the request without them, and the build says so (see
[Credentials not sent to a host](troubleshooting.md#credentials-not-sent-to-a-host)).

Toolchains follow their own tools' settings too: Rust's comes from
`RUSTUP_DIST_SERVER`, as rustup's does, and a locked Go toolchain from
`GOPROXY`. Its checksum record comes from the first `GOPROXY` proxy that
serves `sumdb/sum.golang.org`, else from
`GOSUMDB="sum.golang.org https://<mirror>"`. Maven's own distribution,
for a project without a wrapper, comes through your `settings.xml`
mirror.

## Route Ashrigg's own downloads

Some files no package manager's setting covers: Debian and Ubuntu
packages (`packages:`, `build-packages:`, `package-sources:`), Wolfi's
APKs, the zig compiler, slirp4netns and crun when the host has none, uv
for `ashrigg lock` when the host has none, Gradle's distribution,
Composer's phar, and the vulnerability databases `ashrigg audit` reads.
`ASHRIGG_DOWNLOAD_MIRRORS` sends them through a mirror.

```sh skip=needs-a-company-mirror
export ASHRIGG_DOWNLOAD_MIRRORS="https://deb.debian.org/debian/=https://art.example.com/artifactory/debian/ https://ziglang.org/=https://art.example.com/artifactory/zig/ https://github.com/=https://art.example.com/artifactory/github/"
ashrigg build
```

The variable holds space-separated `ORIGINAL=MIRROR` URL prefixes. A
download whose URL starts with `ORIGINAL` goes to `MIRROR` with the rest
of the URL after it; here
`https://ziglang.org/download/0.17.0/zig-x86_64-linux-0.17.0.tar.xz` is
fetched from
`https://art.example.com/artifactory/zig/download/0.17.0/zig-x86_64-linux-0.17.0.tar.xz`.

| Rule | What it means |
| :--- | :--- |
| Both sides end in `/` | A prefix matches whole path segments only |
| The longest matching prefix wins | `https://deb.debian.org/debian-security/` can go elsewhere than `https://deb.debian.org/debian/` |
| The mirror replaces the original | The public host is not tried after a mirror fails |
| The mirror is `https://` | Plain `http://` only for `localhost`, `127.0.0.1` or `[::1]` |
| No credentials in the URL | They go in APT's `auth.conf` or `.netrc`: [Give the mirrors your credentials](#give-the-mirrors-your-credentials) |

Each file is still checked against its pin (the lock's SHA-256, a Debian
archive's signed `InRelease`, zig's signature), so the mirror can't change
what is built.

| Original | What comes from it |
| :--- | :--- |
| `https://deb.debian.org/debian/`, `https://deb.debian.org/debian-security/` | Debian packages |
| `https://snapshot.debian.org/` | Debian packages at the date a lock records |
| `https://archive.ubuntu.com/ubuntu/`, `https://ports.ubuntu.com/ubuntu-ports/` | Ubuntu packages (arm64's from the ports) |
| `https://packages.wolfi.dev/os/` | Wolfi's APKs |
| `https://ziglang.org/` | The zig compiler (C, C++ and cgo builds) |
| `https://github.com/` | slirp4netns, crun, uv, the vcpkg tool |
| `https://services.gradle.org/` | Gradle, for a project without a wrapper |
| `https://getcomposer.org/download/` | Composer's phar |

When such a download fails and no rule covers it, the message names the
rule to add:

```text
Download failed: https://ziglang.org/download/0.13.0/zig-linux-x86_64-0.13.0.tar.xz (behind a mirror, set ASHRIGG_DOWNLOAD_MIRRORS="https://ziglang.org/=https://<mirror>/")
```

When a rule covers it, the message says the mirror was tried instead:
`(through the mirror ASHRIGG_DOWNLOAD_MIRRORS gives for https://ziglang.org/)`.

## Pull images through a registry mirror

Base images (in `build`) and the images `pull` and `run` fetch go through
the mirrors in your container configuration, as Docker and Podman send
them. Two files are read, the same ones those tools read.

Docker's `daemon.json` `registry-mirrors` covers Docker Hub only. Here
`art.invalid` stands for your mirror; a `.invalid` name never resolves,
so the pull shows what happens when a mirror can't be reached:

```sh
mkdir -p "$GUIDE_TMP/config/docker"
cat > "$GUIDE_TMP/config/docker/daemon.json" <<'EOF'
{"registry-mirrors": ["https://art.invalid/artifactory/api/docker/dockerhub"]}
EOF
XDG_CONFIG_HOME="$GUIDE_TMP/config" ashrigg pull alpine:3.21 2>&1
```

```text
[pull] warning: art.invalid/artifactory/api/docker/dockerhub/library/alpine (registry-mirrors "https://art.invalid/artifactory/api/docker/dockerhub" in …/config/docker/daemon.json): … dns error: …; pulling from registry-1.docker.io/library/alpine (Docker Hub, after the registry-mirrors in …/config/docker/daemon.json)
[pull] docker.io/library/alpine:3.21 -> sha256:… (…)
```

The mirror is tried first, then Docker Hub. Ashrigg reads the first
`daemon.json` of `$XDG_CONFIG_HOME/docker/` (rootless Docker's, by
default `~/.config/docker/`), `~/.docker/` (Docker Desktop's) and
`/etc/docker/`. A mirror URL may have a path, as Artifactory's does.

`registries.conf`, as Podman reads it, covers any registry. With
`location` set to the mirror, the image's own registry is never tried:

```sh check=exit:1
cat > "$GUIDE_TMP/registries.conf" <<'EOF'
[[registry]]
prefix = "docker.io"
location = "art.invalid/dockerhub"
EOF
CONTAINERS_REGISTRIES_CONF="$GUIDE_TMP/registries.conf" ashrigg pull alpine:3.21 2>&1
```

```text
Error: Cannot resolve art.invalid/dockerhub/library/alpine:3.21: art.invalid could not be reached: …; it was asked there through location "art.invalid/dockerhub" in …/registries.conf, [[registry]] prefix "docker.io"
No host could be reached (no network, DNS or a proxy): offline, a build or `run IMAGE` needs what it downloads in its store already (build or `ashrigg pull` once with the network, or carry in a store or an `ashrigg save` tar); behind a proxy, HTTPS_PROXY
```

`docker.io/library/alpine` became `art.invalid/dockerhub/library/alpine`.
With `[[registry.mirror]]` tables under a `[[registry]]` instead, the
mirrors are tried in order, then the registry:

```sh skip=needs-a-company-mirror
mkdir -p ~/.config/containers
cat > ~/.config/containers/registries.conf <<'EOF'
[[registry]]
prefix = "docker.io"
location = "docker.io"

[[registry.mirror]]
location = "art.example.com/dockerhub"

[[registry]]
prefix = "gcr.io"
location = "art.example.com/gcr"
EOF
```

| Setting | What it does |
| :--- | :--- |
| `prefix` | The image names the table covers (`docker.io`, `mcr.microsoft.com/dotnet`, `*.example.com`); the longest matching prefix decides |
| `location` | Where those images are pulled from, the prefix replaced (`host[:port][/namespace]`) |
| `[[registry.mirror]]` `location` | A mirror, tried before `location` |
| `pull-from-mirror` | On a mirror: `digest-only` skips it for tags, `tag-only` uses it for tags only |
| `blocked = true` | Refuses every image the table covers |
| `insecure = true` | Plain HTTP or an unchecked certificate for this host: [Reach a registry without HTTPS or with your own CA](#reach-a-registry-without-https-or-with-your-own-ca) |

`registries.conf` is `CONTAINERS_REGISTRIES_CONF` alone when it is set;
otherwise `~/.config/containers/registries.conf` or, without it,
`/etc/containers/registries.conf`, then the `registries.conf.d/*.conf`
files beside them. Where both files name a mirror for an image,
`registries.conf` wins.

A tag (`pull alpine:3.21`, a `FROM` by tag) is asked of the mirrors
first, then of the registry. A mirror that fails is passed over with a
warning, as above. The image keeps its public name and digest whichever
host served it, and every manifest and layer is checked against that
digest.

With no mirror set for Docker Hub, an official image is tried at
`mirror.gcr.io` (Google's public copy of Docker Hub) when Docker Hub
fails, with a warning naming the host. Setting a mirror turns that off,
and so does `ASHRIGG_DOCKER_HUB_FALLBACK=off`.

`ashrigg push` sends the image to the registry its name gives; mirrors
are only for pulls ([Push an image](push.md)).

## Reach a registry without HTTPS or with your own CA

A mirror or registry whose certificate comes from the company's own CA
needs that CA, in PEM, in `SSL_CERT_FILE`. The certificate is then still
checked:

```sh skip=needs-a-company-mirror
export SSL_CERT_FILE=/etc/pki/company-ca.pem
```

A registry without HTTPS, or one whose certificate you accept unchecked,
is listed where Docker and Podman list it: `insecure-registries` in
`daemon.json` (`host:port`, or a CIDR range such as `10.96.0.0/12`), or
`insecure = true` on its `[[registry]]` or `[[registry.mirror]]` table in
`registries.conf`. HTTPS is tried first, without checking the
certificate, then plain HTTP. Each command that reaches such a host warns
once:

```text
[tls] warning: registry.internal's TLS certificate failed its check and was accepted, because insecure-registries in /etc/docker/daemon.json lists registry.internal: this holds for every port and service of registry.internal, and anyone on the network path could read the credentials sent to it
```

`localhost` registries speak plain HTTP without a setting. One that serves
HTTPS needs the listing too; HTTPS is then tried first.

## Give the mirrors your credentials

Credentials go where each tool keeps them, as in the table above, and only
to the hosts you name in your own settings.

For image registries and registry mirrors, log in to the mirror's host:

```sh skip=needs-a-company-mirror
echo "$ART_TOKEN" | ashrigg login art.example.com -u me@example.com --password-stdin
```

`pull`, `run`, `build` and `push` read the credentials from
`REGISTRY_AUTH_FILE`, then `$XDG_RUNTIME_DIR/containers/auth.json`
(Podman's), then Docker's `config.json` (`DOCKER_CONFIG`, else
`~/.docker/`) and its credential helpers
([`ashrigg login`](reference/login.md)).

For `ASHRIGG_DOWNLOAD_MIRRORS`, Ashrigg reads APT's files first, then
`.netrc`:

```sh skip=needs-a-company-mirror
cat >> ~/.netrc <<'EOF'
machine art.example.com login me@example.com password ART_TOKEN_HERE
EOF
chmod 600 ~/.netrc
```

| File | Entry |
| :--- | :--- |
| `/etc/apt/auth.conf`, `/etc/apt/auth.conf.d/*.conf` | `machine <host>/<path> login <user> password <token>`; the longest matching path wins |
| `.netrc` (`NETRC`, else `~/.netrc`) | `machine <host> login <user> password <token>`; a `default` entry is ignored |

They are sent only to the mirrors, and only over HTTPS. A
`package-sources:` repository's own URL gets its `auth.conf` entry too, as
apt sends it.

## Go through a proxy

```sh skip=needs-a-proxy
export HTTPS_PROXY=http://proxy.example.com:3128
export NO_PROXY=localhost,127.0.0.1,art.example.com
ashrigg lock
```

Ashrigg's own downloads and registry requests read `HTTPS_PROXY`,
`HTTP_PROXY` and `NO_PROXY` (or their lowercase forms), and so do the uv,
npm and cargo that `lock` runs; build steps get the same variables.
Maven and Gradle don't read them. Give them the proxy in their own
settings:

| Tool | Where the proxy goes |
| :--- | :--- |
| Maven | `<proxies>` in `~/.m2/settings.xml` (or the file `ASHRIGG_MAVEN_SETTINGS` names) |
| Gradle | `systemProp.https.proxyHost` and `systemProp.https.proxyPort` (and the `http` pair) in `~/.gradle/gradle.properties` |

When Maven or Gradle fails to reach a host while a proxy variable is set,
`lock` says so:

```text
HTTPS_PROXY is set, but Maven does not read it: give the proxy in ~/.m2/settings.xml under <proxies> (or the file ASHRIGG_MAVEN_SETTINGS names), as https://maven.apache.org/guides/mini/guide-proxies.html shows, then run `ashrigg lock` again
```

## Read a failure

| Message | What to set |
| :--- | :--- |
| `Download failed: https://… (behind a mirror, set ASHRIGG_DOWNLOAD_MIRRORS="https://<host>/=https://<mirror>/")` | One of Ashrigg's own downloads: add the rule it names ([Route Ashrigg's own downloads](#route-ashriggs-own-downloads)). |
| `Download failed: https://… (through the mirror ASHRIGG_DOWNLOAD_MIRRORS gives for …)` | The mirror was tried and failed: check the URL it printed, the mirror's credentials in `.netrc` or `auth.conf`, and that the mirror proxies the original. |
| `Download failed: …: no connection to HOST within 30 s (…)` | A firewall drops the connection: route the host through a mirror or the proxy. |
| `A host could not be reached (no network, DNS or a proxy): …` | Set `HTTPS_PROXY`, or the mirror setting for what was being downloaded. |
| `[pull] warning: … (registry-mirrors "…" in …): …; pulling from …` | A registry mirror failed and the next was tried; the setting is named in brackets. |
| `Cannot resolve <host>/…:TAG` … `<host> could not be reached` | The image's registry, or the `location` registries.conf gives it, can't be reached. |
| `… is blocked by blocked = true in …` | registries.conf blocks that registry: set a `location` or mirror for it. |
| `Cannot reach … over HTTPS: …` | A company CA: `SSL_CERT_FILE`; or list the host as insecure. |
| `… sum.golang.org directly: no GOPROXY proxy serves sumdb/sum.golang.org; …` | Set `GOSUMDB="sum.golang.org https://<mirror>"`. |
| `HTTPS_PROXY is set, but Maven does not read it: …` | Maven's or Gradle's own proxy settings ([Go through a proxy](#go-through-a-proxy)). |
| `[credentials] warning: … not sent to <host>: …` | The host is named only by the project: add it to your own settings, or to `ASHRIGG_CREDENTIAL_HOSTS`. |

[Troubleshooting](troubleshooting.md#downloads) has more on each.

## What the lock records

Ashrigg's own records keep the public names. `ASHRIGG_DOWNLOAD_MIRRORS`
never appears in a lock or an image, and a base image keeps its public
name and digest whichever mirror served it. A lock made behind the
mirror builds the same image on a machine without it, and the other way
round.

A language's own lockfile is written by that language's tool, as it
always writes it. npm's `package-lock.json` and `uv.lock` hold each
package's download URL: locked through a mirror, they name the mirror's
URLs. Either lock through the public registry, or commit the mirror's
URLs; the lock's hashes decide what is accepted either way, and a build
still downloads through the mirror you have set rather than a public URL
in the lock.

Composer is the exception: it installs from the URLs its lock records, and
Ashrigg does the same. Lock through the mirror, and the committed
`composer.lock` names the mirror's URLs (no credentials).

Next: [Build and push in CI](ci.md), or [Troubleshooting](troubleshooting.md).
