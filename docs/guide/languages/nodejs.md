# Node.js

This page takes a Node.js project from its source to a running image:
building it with or without a Dockerfile, the lockfiles Ashrigg reads, the
Node.js version, install scripts and build steps, the start command,
running it, and the errors Node.js projects meet most.

```sh check=project:node-express
ashrigg build
```

```text
[phases] base=…ms tarballs=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 41 total; dependency layers: 34 (34 newly written); application layer new; downloaded … bytes
[build] Node.js image sha256:… -> .ashrigg/oci-layout in …ms (no npm, no install scripts, no container execution)
```

The image is Node.js' official slim image, pinned by digest, with the
lock's packages in layers of their own and one layer for your code. It
has no npm, no devDependencies, and `NODE_ENV=production`. Each package
is downloaded once and checked against the lock's integrity hash; no
package manager and no install script runs.

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`. Here
the example writes a typical Dockerfile first, so it runs as it is:

```sh check=project:node-yarn
cat > Dockerfile <<'EOF'
FROM node:22-slim
WORKDIR /app
COPY package.json yarn.lock ./
RUN yarn install --frozen-lockfile --production
COPY . .
EXPOSE 8080
CMD ["node", "server.js"]
EOF
ashrigg init
cat ashrigg.yaml
```

```text
…
[init] wrote …ashrigg.yaml
app: node-yarn
runtime: node:22
entrypoint: server.js
port: 8080
…
```

`init` takes the Node.js version from `FROM`, the start command from
`CMD` and the port from `EXPOSE`. The install line is left to the build,
which installs what the lock lists itself. A `RUN npm run build` (or
`yarn build`, `pnpm run build`) becomes `node.build`, below. `init`
reports what it did with every line; [Build an existing
project](../first-build.md) covers what it maps.

## Build a project without a Dockerfile

A project with a lockfile builds with no `ashrigg.yaml`. Ashrigg reads the
start command from `package.json` and says why:

```sh check=project:node-pnpm
ashrigg build
```

```text
[build] entrypoint: server.js, chosen because package.json's start script "node server.js" runs it (set entrypoint in ashrigg.yaml to choose another)
[phases] base=…ms tarballs=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 51 total; dependency layers: 44 (44 newly written); application layer new; downloaded … bytes
[build] Node.js image sha256:… -> .ashrigg/oci-layout in …ms (no npm, no install scripts, no container execution)
```

The image starts what `npm start` runs, the first of:

| `package.json` has | The image starts |
|---|---|
| a `start` script `node FILE [ARGS]` | that file; Node.js options before it (`--max-old-space-size=512`) go to `NODE_OPTIONS` |
| a `start` script that runs a package's program (`next start`) | that program, from `node_modules/.bin`, with `node` |
| a `start` script `npm run NAME` | the script it names, read the same way |
| no `start` script, and `server.js` at the root | `server.js` |
| no `start` script | `main`, else `index.js`, with a warning that it may be a library |

Any other start script (shell syntax, a watcher such as `nodemon`) stops
the build and asks for `entrypoint` in `ashrigg.yaml`. The image's name is
`package.json`'s `name` without its scope. The port is 8080, given to the
service as `PORT`; a file that listens on a literal port and never reads
`PORT` (`app.listen(3000)`) gets that port, and the build says so.

## Know which lockfiles Ashrigg reads

| Lockfile | What Ashrigg installs |
|---|---|
| `package-lock.json` or `npm-shrinkwrap.json`, lockfileVersion 2 or 3 | the production tree, as `npm ci --omit=dev` |
| `pnpm-lock.yaml`, lockfile version 9 | the production packages in pnpm's own layout, as `pnpm install --prod` |
| `yarn.lock` from Yarn 1 | the production packages, laid out as Yarn hoists them |
| `yarn.lock` from Yarn 2 and later | the same, with `package.hashes.json` from `ashrigg lock` (Yarn's own checksums don't cover the registry's files) |
| `bun.lock` (Bun 1.2 and later) | the production tree, in Bun's hoisted layout |

With several locks, the one `packageManager` in `package.json` names
wins, else npm's, pnpm's, Yarn's, then Bun's. Packages for other
platforms are skipped, as npm skips them on Linux x64.

npm, pnpm and Yarn workspaces work: members are links in the image, as
the package manager makes them. To build one member and what it reaches,
build the root with:

```yaml
node:
  workspace: packages/api
```

Private registries come from your `~/.npmrc` and the project's, as npm
reads them, with `${VAR}` for tokens. A project `.npmrc` goes into the
image unless `.ashriggignore` (or `.dockerignore`) lists it, so keep tokens
in variables.

A Yarn project in a folder of its repository also takes the `.yarnrc.yml`
(Yarn 2+) or `.npmrc` and `.yarnrc` (Yarn 1) of the folders above it, up
to the top of its Git work tree, as Yarn does.

## Write or refresh the lock

`ashrigg lock` writes the lock with the project's own package manager:

```sh check=project:node-express
ashrigg lock
```

```text
[lock] npm install --package-lock-only --ignore-scripts --no-audit --no-fund (writes package-lock.json)
[lock] with npm …: the project doesn't pin it, so another version may write different bytes for the same resolution; package.json's packageManager pins it

up to date in …s
[lock] wrote package-lock.json
```

| Project | What `lock` runs |
|---|---|
| npm | your `npm`, with `--package-lock-only --ignore-scripts` |
| `packageManager: pnpm@…` or `yarn@…` | that version, through corepack when it isn't installed |
| `packageManager: bun@…`, or a `bun.lock` | Bun; with none on `PATH`, the Bun release Ashrigg pins, checked against its hash |

`lock` also fills in what the build needs and the lock lacks: a SHA-512
for entries with only a SHA-1 (as GitLab's registry gives), the hashes of
a Yarn 2+ lock's packages, and a hash of each git dependency's tree. Those
last two go into `package.hashes.json`: commit it with the lock.

## Choose the Node.js version

The pinned versions are 22, 24 and 26. The first of these decides:

1. `runtime: node:24` in `ashrigg.yaml`;
2. the major version in `.node-version`, else `.nvmrc`; for a project
   in a folder of its repository with neither, the nearest one above it
   in the Git work tree, as nvm takes it, when it names a pinned version
   that `engines.node` allows;
3. 22, the default, when `engines.node` in `package.json` allows it;
4. else the newest pinned version `engines.node` allows.

```sh check=project:node-pnpm
echo 24 > .nvmrc
ashrigg build
```

```text
[build] entrypoint: server.js, chosen because package.json's start script "node server.js" runs it (set entrypoint in ashrigg.yaml to choose another)
[phases] base=…ms tarballs=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 51 total; dependency layers: 44 (0 newly written); application layer new; downloaded … bytes
[build] Node.js image sha256:… -> .ashrigg/oci-layout in …ms (no npm, no install scripts, no container execution)
```

Build steps and native addons run on your machine's `node`. The build
warns when its major version differs from the image's, or when
`engines.node` excludes it.

## Handle install scripts and native addons

No package's install script runs. A package that declares one is
refused, with three exceptions:

- **A native addon** (a package with a `binding.gyp`) is compiled as
  `npm ci` would, with node-gyp against the image's Node.js headers, on
  your machine's `python3`, `make` and C++ compiler, confined and
  offline. The result is checked against the image's libraries. This
  needs a Linux host, and builds for its own architecture only.
- **`node.ignore_scripts`** installs packages without their scripts, as
  `npm ci --ignore-scripts`. `true` skips every script; a list skips only
  the named packages'.
- **`node.prebuilt`** pins the binary a script would download
  (`prebuild-install`, `node-pre-gyp`), checked by SHA-256:

```yaml
node:
  ignore_scripts: [aws-sdk]
  prebuilt:
    - package: better-sqlite3
      url: https://github.com/WiseLibs/better-sqlite3/releases/download/v12.11.1/better-sqlite3-v12.11.1-node-v127-linux-x64.tar.gz
      sha256: 94ce113ea2d9347fcd1cf8e46445cc271d1dbd02d05a64aa460442222f023b11
```

Your project's own `postinstall` or `prepare` script doesn't run either;
the build warns, naming it. What it made for the app can come from
`node.build`. `patch-package` patches are applied by Ashrigg itself.

## Run a build step

TypeScript, a bundler or a framework's build goes under `node.build`,
which names a `package.json` script:

```sh check=project:node-typescript
cat ashrigg.yaml
ashrigg build
```

```text
node:
  build: build
[build] entrypoint: dist/server.js, chosen because package.json's start script "node dist/server.js" runs it (set entrypoint in ashrigg.yaml to choose another)
…
[node-build] ran build with node v… (5 packages, dev included)
[node-build] build key miss … (outputs recorded)
[phases] base=…ms tarballs=…ms dependency-layers=…ms node-build=…ms app-layer=…ms export=…ms
[layers] 8 total; dependency layers: 1 (1 newly written); application layer new; downloaded … bytes
[build] Node.js image sha256:… -> .ashrigg/oci-layout in …ms (no npm, no install scripts, no container execution)
```

The script runs on your machine's `node`, in a copy of the project whose
`node_modules` holds the whole lock, devDependencies included. It runs
without the network, sees the copy at `/app`, an empty home directory and
a fixed environment. What it writes goes into the image, and
`.ashriggignore` can leave the sources out (this example drops `src/`).
An unchanged project reuses the last result instead of running the script.
Where your `node` is another major version than the image's (Node.js 22
here), or one `engines.node` excludes, the build warns before the script
runs: install the version it names for the same output.

| Key under `node:` | What it does |
|---|---|
| `build` | a script name (with its arguments), or a list of steps: scripts, `node_modules/.bin` commands, `node FILE`, `sh -c '…'` |
| `build_env` | host variables the script gets: `NAME`, `PREFIX_*` (`VITE_*`), `NAME=default` |
| `build_network: true` | gives the script the network, with a warning |
| `output` | only these paths of the copy go into the image, as a runner stage's `COPY --from` |
| `production_dependencies: false` | leaves the dependency layers out, for an output that brings its own (Next.js' standalone) |

Inside the script, `npm run`, `pnpm`, `yarn` and `npx` work for running
scripts and installed programs; installing anything (`npm install`,
`pnpm dlx`) stops the build, naming the command.

A Next.js app that starts with `next start` gets its `build` script as
`node.build` without any setting. `next/font/google` fonts are fetched by
`ashrigg lock` into `next-fonts.lock.json`, so the build needs no
network. Next.js' standalone output takes the lines below, which
`ashrigg init` writes from Next.js' own Dockerfile (its `with-docker`
example):

```yaml
entrypoint: server.js
env:
  HOSTNAME: 0.0.0.0
node:
  build: build
  output:
    - { from: public, to: public }
    - { from: .next/standalone, to: . }
    - { from: .next/static, to: .next/static }
  production_dependencies: false
```

## Set the start command

```yaml
runtime: node:22
entrypoint: node_modules/.bin/next
args: [start]
port: 8080
```

| Key | What it takes |
|---|---|
| `entrypoint` | a file of the project, run with `node`, or a package's program in `node_modules/.bin` |
| `args` | its arguments; they become the image's `Cmd` |
| `port` | the port the service listens on, 8080 without it; the image sets `PORT` to it |
| `env` | variables of the image |
| `node.node_env: unset` | leaves `NODE_ENV` unset instead of `production` |
| `node.keep_dev` | devDependencies to keep in the image, for a start command that runs one (`prisma`, `tsx`) |

A shell script whose `#!` line names another interpreter runs as itself.
`ashrigg run IMAGE ARGS` replaces `args`, and `--entrypoint` replaces the
program.

## Add system packages

A package that loads a system library (Prisma's engines need
`libssl.so.3`) needs it in the image. List its Debian package under
`packages:`, run `ashrigg lock`, and commit `system-packages.lock.json`:

```yaml
packages: [libssl3]
```

## Run it

```sh check=project:node-express,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. In
the background:

```sh check=project:node-express
ashrigg run -d --name hello-node -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-node
```

```text
hello-node
Hello from Ashrigg (Node.js)
hello-node
```

[Run an image](../run.md) covers `-d`, volumes, limits and the rest.

## Start faster with `--snapshot`

```sh check=project:node-express,service
ashrigg run --snapshot -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the service and saves a
snapshot once it is idle and listening. Before saving, it requests `/`
once, so the code that answers it is already compiled in every copy;
`--snapshot-warmup PATH` names other paths, and `none` skips it. Later
runs restore the snapshot instead of starting Node.js and loading your
modules again.

Each restored copy gets fresh random state: `Math.random`, the
`crypto.randomUUID` and `randomInt` caches and OpenSSL's generator are
reseeded before it serves. A Prisma 5 or 6 client reconnects at its next
query. Secrets the service made before the snapshot are the same in
every copy.

Code that must run in each copy registers a callback:

```js
const snapshot = globalThis[Symbol.for('ashrigg.snapshot')];
snapshot?.afterRestore(() => pool.reconnect());
```

[Snapshots] (../snapshots.md) says what
the snapshot needs and how to move it to another host.

## Fix common errors

### Dependencies with no lock

```text
package.json declares dependencies but there is no package-lock.json; create one with `ashrigg lock` (`npm install --package-lock-only`)
```

**Fix:** run `ashrigg lock` and commit the lock. With `packageManager`
set to pnpm or Yarn, the message names that lock and command instead.

### An old npm lock

```text
package-lock.json lockfileVersion 1 is not supported; regenerate it with npm >= 7 (lockfileVersion 2 or 3)
```

**Fix:** `npm install --package-lock-only` with npm 7 or later, or
`ashrigg lock`.

### Bun's binary lock

```text
bun.lockb is Bun's binary lock (before Bun 1.2), which Ashrigg does not read: write the text lock bun.lock with `bun install --save-text-lockfile --frozen-lockfile --lockfile-only` (Bun 1.1.39 or later), or upgrade Bun to 1.2 or later and run `bun install`, then commit bun.lock
```

### A package with an install script

```text
1 package(s) declare install scripts, which Ashrigg never runs: node_modules/…. Native addons (a binding.gyp) are compiled, and these are none; if those scripts are not needed, list the packages under node.ignore_scripts in ashrigg.yaml (`ignore_scripts: [name]`; native addons among the others are still compiled, where `true` skips every script), or pin what a script downloads with node.prebuilt…
```

**Fix:** if the package works without its script, set
`node.ignore_scripts` (or list only that package). If the script
downloads a binary, pin it with `node.prebuilt`. For
`@prisma/client`, the message says to run `prisma generate` in
`node.build`.

### A start script Ashrigg can't read

```text
The start script "yarn build && node app.js" is neither `node <file> [ARGS]`, `bun <file> [ARGS]` nor a package's bin (`next start`); set entrypoint (a file) and args in ashrigg.yaml
```

**Fix:** set `entrypoint:` (and `args:`) in `ashrigg.yaml`. A start script
in watch mode (`--watch`, `nodemon`, `tsx`) stops the build the same way:
name the built file instead.

### The service imports a devDependency

```text
[run] hint: the service imports tsyringe, which package.json lists in devDependencies, and the image has none (as `npm ci --omit=dev`): move it to dependencies, or keep it with `node: { keep_dev: [tsyringe] }` in ashrigg.yaml
```

**Fix:** move the package to `dependencies`, or keep it with
`node.keep_dev`.

[Fix a problem](../troubleshooting.md#nodejs) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
