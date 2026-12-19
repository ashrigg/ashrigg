# Static sites and single-page apps

This page takes a site of files (a single-page app, generated HTML, a
WebAssembly front end) from its source to a running image: building it
with or without a Dockerfile, the JavaScript build or the directory it
serves, routes that have no file, WebAssembly sites built by trunk, the
server's settings, running it, and the errors static sites meet most.

```sh check=project:static-site
ashrigg build
```

```text
[frontend] ran build with node v… (0 packages, dev included)
[frontend] build key miss … (outputs recorded)
[static] site dist (frontend.build build) at /public, fallback index.html; server docker.io/joseluisq/static-web-server@sha256:…
[phases] frontend=…ms site=…ms base=…ms options=…ms export=…ms
[layers] 4 total; 1 for the options (packages:, files:, the init and the others); the site's layer new; downloaded … bytes
[build] Static site image sha256:… -> .ashrigg/oci-layout in …ms (no Node.js, no nginx; static-web-server serving /public, no container execution)
```

`runtime: static` serves a directory of files with a pinned file server,
as a Dockerfile's `FROM nginx` with
`COPY --from=build /app/dist /usr/share/nginx/html` does. The server is
static-web-server, one static binary on an empty base, pinned by digest.
The site is one layer at `/public`. The image has no shell, no Node.js and
none of the packages that built the site.

## Build a site from a JavaScript build

A single-page app (Vite, webpack, a framework's static export) is a
`package.json` script that writes a directory. Name the script and the
directory:

```yaml
app: my-site
runtime: static
frontend:
  build: build          # a package.json script, or a list run in order
  output: [dist]        # what it writes: the site
static:
  fallback: index.html  # optional: the page for paths with no file
```

`ashrigg.yaml` is needed: without `runtime: static`, a project with a
`package.json` is a Node.js app. The script runs on your Node.js with the
project's locked packages, confined and offline, in a copy of the
project, so nothing is written into it. A list of steps runs in order:
scripts, programs from `node_modules/.bin` (`vite build`), and
`sh -c '…'` steps. A script that runs `bun build` needs Bun on your
`PATH` too.

| Key under `frontend:` | What it takes |
|---|---|
| `build` | the script, or a list of steps |
| `output` | what it writes; with several, `static.root` names the site |
| `path` | the JavaScript project's directory, when it isn't the root (`web`) |
| `build_env` | variables the script reads (`VITE_*`), as `NAME` or `PREFIX_*` |
| `build_network` | gives the script the network, with a warning |

`static.root: .` beside an output serves the project's own files with
the output in place: an `index.html` at the root that loads what webpack
writes to `public/bundles`. `node_modules`, `ashrigg.yaml`, the
`*.lock.json` files, `Dockerfile` and `.dockerignore` stay out.

`ashrigg lock` locks the frontend's `package.json`, as for a Node.js
project. A `frontend.path` directory whose `package.json` has
dependencies and no lock gets npm's `package-lock.json`. Commit it.

## Serve a directory of files

A site that is already files (generated HTML you commit, a docs build
from another tool) needs no `frontend:`. Ashrigg serves `public`, or the
directory `static.root` names:

```sh
mkdir -p "$GUIDE_TMP/site/public" && cd "$GUIDE_TMP/site"
printf '<h1>Hello from a static site</h1>\n' > public/index.html
printf 'app: my-site\nruntime: static\n' > ashrigg.yaml
ashrigg build
```

```text
[static] site public at /public; server docker.io/joseluisq/static-web-server@sha256:…
[phases] site=…ms base=…ms options=…ms export=…ms
[layers] 4 total; 1 for the options (packages:, files:, the init and the others); the site's layer new; downloaded … bytes
[build] Static site image sha256:… -> .ashrigg/oci-layout in …ms (no Node.js, no nginx; static-web-server serving /public, no container execution)
```

| Key under `static:` | What it takes |
|---|---|
| `root` | the site's directory, relative to the project; `.` serves the project itself, without `ashrigg.yaml`, the `*.lock.json` files, `Dockerfile` and `.dockerignore` |
| `fallback` | a page of the site served with 200 for a path that has no file |
| `trunk` | a WebAssembly site built by trunk ([below](#build-a-webassembly-site-with-trunk)) |

`static.root` must stay inside the project; a link out of it is refused.

## Route every path to `index.html`

A client-side router serves `/settings/profile` from `index.html`. Name
that page in `static.fallback`, as nginx's `try_files $uri /index.html`
does:

```yaml
static:
  fallback: index.html
```

Without it, a path with no file answers 404. The page must be a file of
the site. A site with no `index.html` at its top gets a warning, since `/`
then answers 404.

## Build a WebAssembly site with trunk

A Rust crate compiled to WebAssembly by trunk (Yew, Leptos, a
wasm-bindgen app) builds with `static.trunk`:

```yaml
app: static-trunk
runtime: static
static:
  trunk:
    version: 0.21.14    # trunk's release; unset, `lock` pins the newest
    rust: "1.99"        # unset, rust-toolchain.toml's, else stable
    # path: apps/web    # the directory with Trunk.toml or index.html
    # build_env: ["CARGO_PROFILE_WASM_RELEASE_LTO=thin"]
```

`ashrigg lock` writes `trunk.lock.json`: trunk, the wasm-bindgen release
`Cargo.lock` names, binaryen's wasm-opt and the Rust release, each with
its SHA-256 for linux/amd64 and linux/arm64. Commit it with `Cargo.lock`.
The build then runs `trunk build --release --locked --offline`, confined
and without the network, with those programs and the locked crates:

```sh check=project:static-trunk
ashrigg build
```

```text
…
[static] site dist (trunk 0.21.14 in .) at /public; server docker.io/joseluisq/static-web-server@sha256:…
…
[build] Static site image sha256:… -> … in …ms (no Node.js, no nginx; static-web-server serving /public, no container execution)
```

Nothing needs to be installed: trunk, wasm-bindgen, wasm-opt and Rust
are downloaded once and kept. Cargo's `target/` is kept between builds,
so an edit recompiles only what changed, and an unchanged project takes
the last site without running trunk. The site is trunk's `dist`;
`static.root` and `frontend:` can't be set beside `static.trunk`. The
SBOM lists the crates compiled into the `.wasm`.

wasm-bindgen publishes no checksums, so its release files are pinned on
first use, with a warning: check them against the release.

## Build a project that has a Dockerfile

`ashrigg init` reads a final stage on a web server's image (`nginx`,
`nginx-unprivileged`, `httpd`, `caddy`, `openresty`, `static-web-server`)
that copies files into its document root. Here the example writes a
typical Dockerfile first:

```sh check=project:static-site
rm ashrigg.yaml
cat > Dockerfile <<'EOF'
FROM node:22 AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM nginx:1.27
COPY --from=build /app/dist /usr/share/nginx/html
EOF
ashrigg init
cat ashrigg.yaml
```

```text
…
[init] wrote …ashrigg.yaml
app: …
runtime: static
port: 80
frontend:
  build: "build"
  output: ["dist"]
…
```

| The Dockerfile has | `ashrigg.yaml` gets |
|---|---|
| A copy from a Node.js stage into the document root | `frontend:` (the stage's script and its output) |
| A copy of a directory of the build context | `static.root` |
| A copy from a stage that runs `trunk build` | `static.trunk`: `path` from the stage's `WORKDIR`, `version` from `ARG TRUNK_VERSION`, `rust` from `FROM rust:<version>` |
| A copied nginx configuration with `try_files … /index.html` | `static.fallback` |
| Named files of the build context copied into the site (licence texts) | `files:` at `/public/…` |
| `EXPOSE` | `port`; without one, the server image's default (80 for nginx) |

The rest of the server's configuration (rewrites, proxying to another
service, headers, `location` blocks) is not carried over; each is a note.
Set the matching `SERVER_*` variables ([below](#configure-the-server)), or
keep building that image with Docker. A final stage `init` can't read
(several copies into the root from stages) is refused, naming the line.

## Configure the server

The image sets `SERVER_ROOT=/public` and `SERVER_PORT` to `port:` (8080
without it). Any of static-web-server's other `SERVER_*` variables go
under `env:`:

```yaml
env:
  SERVER_COMPRESSION_STATIC: "true"     # serve a built .gz, .br or .zst beside a file
  SERVER_CACHE_CONTROL_HEADERS: "true"
  SERVER_LOG_LEVEL: info
```

| Key | What it takes |
|---|---|
| `port` | the port the server listens on, 8080 without it |
| `env` | `SERVER_*` settings; they also override `SERVER_ROOT` and `SERVER_PORT` |
| `args` | the server's command-line options |
| `files` | other files put in the image, such as `{ from: LICENSE, to: /public/LICENSE }` |

The image has no shell or C library, so `packages:` is rarely useful
here. It builds for linux/amd64 and linux/arm64.

## Run it

```sh check=project:static-site,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the server's port 8080 on `127.0.0.1:8080`. In
the background, a client-side route answers with `index.html`:

```sh check=project:static-site
ashrigg run -d --name hello-site -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/settings/profile | grep '<h1>'
ashrigg rm -f hello-site
```

```text
hello-site
    <h1>Hello from Ashrigg (static site)</h1>
hello-site
```

`ashrigg sbom` names the server and its version; the JavaScript packages
that built the site are not in the image, so neither `sbom` nor `audit`
lists them. [Run an image](../run.md) covers `-d`, volumes, limits and
the rest.

## Start with `--snapshot`

```sh check=project:static-site,service
ashrigg run --snapshot -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the server and saves a snapshot
once it is idle and listening; later runs restore it instead of starting
the server. static-web-server starts in milliseconds, so a snapshot gains
little here. The server keeps no secrets of its own, and nothing in it is
reseeded.

## Serve a Bun app instead

A Bun program that answers requests itself (Hono, Elysia, `Bun.serve`)
is not a static site: it builds on Bun's own image. A `package.json`
whose `start` script runs a file with Bun needs no `ashrigg.yaml`:

```sh check=project:bun-hono
ashrigg build
```

```text
[build] entrypoint: src/index.ts, chosen because package.json's start script "bun run src/index.ts" runs it (set entrypoint in ashrigg.yaml to choose another)
[phases] base=…ms tarballs=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 10 total; dependency layers: 1 (1 newly written); application layer new; downloaded … bytes
[build] Bun image sha256:… -> .ashrigg/oci-layout in …ms (no bun install, no install scripts, no container execution)
```

The base is Oven's `oven/bun` image, Bun 1.4, pinned by digest; Bun runs
TypeScript without a compile step. The packages come from any of the
Node.js locks or `bun.lock`, as [Node.js](nodejs.md) describes.
`runtime: bun` in `ashrigg.yaml` moves any Node.js project to Bun.

| Key under `bun:` | What it does |
|---|---|
| `image: distroless` | Oven's distroless image (no shell) instead of the Debian `slim` one |
| `compile: true` | the app as one executable from `bun build --compile`, on the distroless glibc base; or a list of options (`[--minify, --bytecode]`) |

A compiled app holds only the executable: a file it reads at run time
(`Bun.file("./public/index.html")`) rather than imports is not in it.
Packages with a native addon compiled at install are refused under Bun.
`ashrigg run --snapshot` works on Bun, and each restored copy gets fresh
`Math.random`, `crypto.randomUUID` and `getRandomValues` values.

## Fix common errors

### A folder of HTML isn't a project

```text
No project Ashrigg can build in .: no lockfile or build file it detects a language by (…) (a site of files, as its index.html: `runtime: static` and `static: {root: .}` serve it)
```

**Fix:** add an `ashrigg.yaml` with `runtime: static`, and with
`static: {root: .}` when the files are at the project's top rather than
in `public/`.

### No site to serve

```text
runtime: static serves a directory of files, and … has none at public: set static.root in ashrigg.yaml to it, or frontend: (build, output) to the package.json script that writes it
```

**Fix:** set `static.root` to the site's directory, or `frontend:` to
the script that builds it.

### Several outputs

```text
frontend.output names 2 paths; set static.root in ashrigg.yaml to the one that is the site (dist, docs)
```

**Fix:** set `static.root` to the output that is the site.

### The fallback page isn't in the site

```text
static.fallback index.html is not a file of the site (dist (frontend.build build))
```

**Fix:** name a page the site has, relative to its top.

### `/` answers 404

```text
[static] warning: the site (…) has no index.html at its top, so / answers 404; set static.root to the directory that has it
```

**Fix:** point `static.root` (or `frontend.output`) at the directory that
has `index.html`.

### No `package.json` for the build

```text
frontend.build runs package.json scripts, but … has no package.json; set frontend.path to the JavaScript project's directory
```

**Fix:** set `frontend.path` to the directory with `package.json`.

### trunk's version changed

```text
static.trunk.version is 0.21.15, and trunk.lock.json pins trunk 0.21.14: `ashrigg lock` pins 0.21.15 in its place
```

**Fix:** run `ashrigg lock` and commit `trunk.lock.json`. A changed
wasm-bindgen in `Cargo.lock`, wasm-opt in `Trunk.toml` or Rust release
says the same.

### `init` can't read the server's stage

```text
The image this Dockerfile builds is … (line …), a web server serving files, but …: write ashrigg.yaml by hand with runtime: static (…), or keep building this image with Docker
```

**Fix:** write `ashrigg.yaml` with `runtime: static` and `frontend:` or
`static.root`, as above.

[Fix a problem](../troubleshooting.md) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
