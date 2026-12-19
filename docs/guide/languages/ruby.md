# Ruby

This page takes a Ruby project, Rails or Rack, from its source to a
running image: building it with or without a Dockerfile, the lock Ashrigg
reads, the Ruby version, native extensions and system packages, build
steps, the start command, running it, and the errors Ruby projects meet
most.

```sh check=project:ruby-sinatra
ashrigg build
```

```text
[build] entrypoint: app.rb, chosen because it is the first of app.rb and main.rb at the root, with no Procfile or config.ru (set entrypoint in ashrigg.yaml to choose another)
[gem-build] nio4r-2.7.5 compiled in …s (RubyGems in the full Ruby image, no network)
[gem-build] puma-6.6.1 compiled in …s (RubyGems in the full Ruby image, no network)
[phases] base=…ms gems=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 18 total; dependency layers: 11 (11 newly written); application layer new; downloaded … bytes
[build] Ruby image sha256:… -> .ashrigg/oci-layout in …ms (no Bundler; gems verified by checksum, native extensions compiled in a container of the full Ruby image)
```

The image is Ruby's official slim image, pinned by digest, with one layer
per locked gem and one for your code. No `bundle install` runs: each gem
is downloaded once, checked against the SHA-256 in `Gemfile.lock`, and
installed by Ashrigg where Bundler would put it. Gems with native
extensions (puma, nio4r, bcrypt) compile in a container of the full Ruby
image, with no network.

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`. Here
the example writes a typical Dockerfile first, so it runs as it is:

```sh check=project:ruby-sinatra
cat > Dockerfile <<'EOF'
FROM ruby:3.4-slim
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle install
COPY . .
EXPOSE 8080
CMD ["bundle", "exec", "ruby", "app.rb"]
EOF
ashrigg init
cat ashrigg.yaml
```

```text
…
[init] wrote …ashrigg.yaml
app: …
runtime: ruby:3.4
entrypoint: app.rb
port: 8080
…
```

What `init` does with a Ruby Dockerfile's lines, Rails' generated one
included:

| In the Dockerfile | In `ashrigg.yaml` |
|---|---|
| `FROM ruby:3.4-slim` | `runtime: ruby:3.4` |
| `bundle install`, `bundle config` | nothing: the build installs what the lock lists |
| `rails assets:precompile`, `bootsnap precompile` | `ruby.build`, as written and in order |
| `apt-get install` in a build stage | nothing: extensions compile in the full Ruby image, which has compilers and common `-dev` libraries |
| `apt-get install` in the image's stage | `packages:` |
| `bundle exec` before the command | dropped |
| Rails' `bin/docker-entrypoint` | dropped, with a note: prepare the database yourself |
| Thruster (`./bin/thrust`) | dropped: the image runs `bin/rails server`, and the port stays 8080 |
| `BUNDLE_PATH`, `BUNDLE_DEPLOYMENT` | not carried over: Ashrigg installs the gems in the base's own gem directory |

[Build an existing project](../first-build.md) covers the rest of what
`init` maps.

## Build a project without a Dockerfile

A directory with a `Gemfile.lock` builds with no `ashrigg.yaml`. Ashrigg
picks the start command and says why:

```sh check=project:ruby-rails
ashrigg build
```

```text
…
[build] entrypoint: bin/rails, chosen because bin/rails and config/application.rb make a Rails app, started with `bin/rails server` as Rails' own Dockerfile does (set entrypoint in ashrigg.yaml to choose another)
…
[build] Ruby image sha256:… -> … in …ms (no Bundler; gems verified by checksum…)
```

It chooses the first of these that the project has:

| The project has | The image starts |
|---|---|
| A `Procfile` whose `web:` line runs a `.rb` file or a gem's executable | that command, without `bundle exec` |
| `bin/rails` and `config/application.rb` | `bin/rails server -b 0.0.0.0 -p $PORT`, with `RAILS_ENV=production` |
| `config.ru` | `rackup --host 0.0.0.0 --port $PORT` |
| `app.rb`, then `main.rb` | that file |

A file of the project runs as `ruby -rbundler/setup /app/FILE`, and a
gem's executable the same way, which is what `bundle exec` does without
its second process. The image's name is the directory's, and the port is
8080.

## Know what Ashrigg reads

| In `Gemfile.lock` | What Ashrigg does with it |
|---|---|
| `GEM` | each gem downloaded from its `remote:` and checked against its `CHECKSUMS` entry |
| `CHECKSUMS` | required: a lock without it is refused |
| `PLATFORMS` | the variant of each gem for the image: `x86_64-linux-gnu`, then `x86_64-linux`, then `ruby` (the `aarch64` ones for arm64) |
| `GIT` | each repository fetched at its revision and checked against `Gemfile.hashes.json` |
| `PATH` | the gem comes with the project, from `/app` |
| `RUBY VERSION` | the Ruby version, when `.ruby-version` names none |

Every gem of the lock is installed, the development and test groups
included: the groups are in the `Gemfile`, which is Ruby code Ashrigg
doesn't run.

Gems come from the lock's `remote:`, or from the mirror Bundler's own
settings name (`mirror.all`, `mirror.<remote>`, in `.bundle/config`,
`BUNDLE_*` variables or `~/.bundle/config`), with the credentials
Bundler would send. The lock's SHA-256 decides what is accepted. [Build
behind a company mirror or proxy](../mirrors.md#point-each-language-at-its-mirror)
shows the settings. The project's `.bundle/` is left out of the image.

## Write or refresh the lock

```sh check=project:ruby-sinatra
ashrigg lock
```

```text
[lock] bundle lock --add-checksums --add-platform x86_64-linux aarch64-linux (writes Gemfile.lock)
[lock] in the pinned ruby:4.0 image (docker.io/library/ruby@sha256:…), PATH has no bundle: confined, with the host's network, in a copy of the project
Fetching gem metadata from https://rubygems.org/…
Writing lockfile to /app/Gemfile.lock
[lock] with Bundler … (Gemfile.lock's BUNDLED WITH 4.0.20)
[lock] wrote Gemfile.lock
```

`ashrigg lock` adds the checksums and the two Linux platforms, and keeps
the lock's versions. It needs Bundler 2.6 or later. With no `bundle` on
`PATH`, it runs Bundler in the pinned full Ruby image of the project's
Ruby, in a copy of the project, and copies back only `Gemfile.lock`.

A lock that names only a gem's generic `ruby` variant compiles it from
source, where Bundler 2.6 and later would install the platform's own;
`lock` warns about such gems, and `bundle lock --normalize-platforms`
adds the variants. Git gems get their hashes in `Gemfile.hashes.json`.
Commit every file `lock` writes.

## Choose the Ruby version

The pinned versions are 4.0, 3.4 and 3.3. The first of these decides:

1. `runtime: ruby:3.4` in `ashrigg.yaml`;
2. `.ruby-version` (`3.4.1` or `ruby-3.4.1`), by its major.minor;
3. the lock's `RUBY VERSION`;
4. for a project in a directory of its repository, the nearest
   `.ruby-version` above it in the Git work tree, when it names a pinned
   version;
5. else 4.0, the default.

The image has the pinned base's patch release. A `.ruby-version` patch
the base doesn't have builds on the base's Ruby, with a note. A Gemfile
that asks for one patch exactly (`ruby "3.4.9"`, or
`ruby file: ".ruby-version"`) gets it: `ashrigg lock` pins the official
`ruby:3.4.9-slim` and `ruby:3.4.9` images by digest in
`ruby-base.lock.json`, with a warning, and builds use them. Commit that
file. Those images get no updates from Ashrigg; the project keeps its
patch until it changes its own pin.

## Compile native extensions

A `ruby`-platform gem that compiles at install runs its `extconf.rb`
and the compiler, as `bundle install` does in a Dockerfile's build
stage. Ashrigg runs RubyGems for it in a container of the full Ruby
image of the same Ruby, with no network, up to four at a time:

```text
[gem-build] puma-6.6.1 compiled in …s (RubyGems in the full Ruby image, no network)
```

Each compiled gem is kept, so later builds don't compile it again. Every
compiled library must load on the slim base; the build checks it.

An extension that needs a C library's headers the full image lacks gets
its Debian `-dev` package under `build-packages:`. The library it loads
at run time goes under `packages:`, unless the slim base has it:

```yaml
build-packages: [libpq-dev]
packages: [libpq5]
```

Build packages are used for the compile only and never reach the image.
Extensions compile on Linux only; `--platform` for the other
architecture compiles under qemu-user, about two minutes per gem. With a
`base:` of your own, set `ruby.build_image` to the full Ruby image of
the same Ruby, by digest, so extensions have a place to compile. A path
gem's extension is not compiled, as `bundle install` doesn't compile it
either.

## Add system packages

A gem that loads a system library needs it in the image. List the
Debian package under `packages:`, run `ashrigg lock`, and commit
`system-packages.lock.json`:

```yaml
packages: [libvips42t64]
```

A library a gem opens through FFI when it loads (ruby-vips' libvips,
ethon's libcurl, rbnacl's libsodium, or your own `ffi_lib` calls under
`app/`, `lib/` and `config/`) isn't seen by the compile. The build warns
when the image lacks one and names the package.

## Run a build step

Rails' asset precompilation, or another command a Dockerfile's `RUN`
ran before the image was done, goes under `ruby.build`:

```sh check=project:ruby-rails
cat ashrigg.yaml
```

```text
# Rails' own Dockerfile precompiles bootsnap's cache and the assets in its
# build stage; so does this (`ashrigg init` writes its steps as they are,
# `-j 1` included, which Rails sets against a QEMU bug: needed only when
# building the other platform, which runs under qemu-user).
ruby:
  build: bundle exec bootsnap precompile --gemfile app/ lib/ && SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile
```

The command runs with `sh -c` in a container of the full Ruby image, in a
copy of the project, with the image's gems and environment, `HOME=/tmp`
and no network. What it writes goes into the image, except `tmp/` and
`log/` (bootsnap's cache in `tmp/cache/bootsnap` stays). The project
itself is not written. The copy leaves out what `.dockerignore` names,
as Docker's build context does.

- With `execjs` in the lock, the command gets Node.js on `PATH`, as a
  Dockerfile installs it for the assets step; the image doesn't.
- An unchanged project reuses the last result instead of running the
  command again.
- `ruby.build_network` is not supported: the step has no network.

A JavaScript frontend (jsbundling, cssbundling, vite_ruby) builds first
with `frontend:`, and `ruby.build` sees its output:

```yaml
frontend:
  build: build
  output: [app/assets/builds]
```

## Set the start command

```yaml
runtime: ruby:4.0
entrypoint: puma
args: [-C, config/puma.rb]
port: 8080
```

| Key | What it takes |
|---|---|
| `entrypoint` | a `.rb` file of the project, or a gem's executable (`puma`, `rackup`, `sidekiq`) |
| `args` | its arguments, a list; they become the image's `Cmd` |
| `port` | the port the service listens on, 8080 without it |
| `env` | variables, such as `RAILS_ENV` or `WEB_CONCURRENCY` |

The image sets `BUNDLE_GEMFILE` and `BUNDLE_FROZEN`, so a `bundle exec`
inside it finds the gems. A file whose `#!` line names another
interpreter runs as itself. `ashrigg run IMAGE ARGS` replaces `args`: for
a Rails image, `ashrigg run . db:prepare` runs `bin/rails db:prepare`
with the server's environment.

## Run it

```sh check=project:ruby-sinatra,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. In
the background:

```sh check=project:ruby-sinatra
ashrigg run -d --name hello-rb -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-rb
```

```text
hello-rb
Hello from Ashrigg (Ruby, Sinatra 4.2.1)
hello-rb
```

A Rails app in production needs its secret, from your credentials or
`SECRET_KEY_BASE`:

```sh check=project:ruby-rails
ashrigg run -d --name hello-rails -e SECRET_KEY_BASE=0123456789abcdef0123456789abcdef -p 8080:8080 .
curl -fsS --retry 60 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-rails
```

```text
hello-rails
Hello from Ashrigg (Ruby, Rails 8.1.4)
hello-rails
```

Under `--read-only`, Rails needs a writable `tmp/`: add
`--tmpfs /app/tmp`. [Run an image](../run.md) covers `-d`, volumes,
limits and the rest. An image built with Docker, such as the one Rails'
own Dockerfile makes, runs under `ashrigg run` by its reference too.

## Start faster with `--snapshot`

```sh check=project:ruby-sinatra,service
ashrigg run --snapshot -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the service and saves a
snapshot once it is idle and listening. Later runs restore it instead of
starting Ruby and loading your application again; a Rails app that takes
seconds to boot answers its first request in a fraction of one. Puma's
cluster workers are covered, and so are images built with Docker.

Each restored copy gets fresh random state: `rand`, `Random.rand` and
OpenSSL's generator are reseeded before it serves. `SecureRandom` and
`Tempfile` names read the kernel and stay unique. Three things are the
same in every copy: Ruby's string hash seed, `Random` objects your code
created, and any secret the service made before the snapshot.

Code that must run in each copy (reconnecting to a database) registers a
callback:

```ruby
AshriggSnapshot.after_restore { ActiveRecord::Base.connection_pool.disconnect! } if defined?(AshriggSnapshot)
```

`AshriggSnapshot.before_checkpoint` runs before the snapshot is saved.
Outside Ashrigg, `AshriggSnapshot` isn't defined and the line does
nothing.

The snapshot waits until the service holds no connection but its
listening sockets, so a connection pool that connects at boot keeps it
from being saved. A service that traps `SIGXCPU` itself keeps no
snapshot, and the run warns. [Snapshots](../snapshots.md) says what the
snapshot needs and how to move it to another host.

## Fix common errors

### No lock

```text
… has a Gemfile and no Gemfile.lock; create one with `ashrigg lock` (`bundle lock --add-checksums --add-platform x86_64-linux aarch64-linux`) and keep it with the project: a Ruby image is built from the lock's gems
```

**Fix:** run `ashrigg lock` and commit `Gemfile.lock`.

### A lock without checksums

```text
Gemfile.lock has no checksum for …: run `ashrigg lock` or `bundle lock --add-checksums` (Bundler 2.6 or later) and commit the lockfile
```

**Fix:** run `ashrigg lock`, which adds them, and commit the lock.

### A Ruby version with no base

```text
.ruby-version 3.2.4 is not a pinned Ruby version (4.0, 3.4, 3.3); set runtime and base in ashrigg.yaml
```

**Fix:** move to a pinned version, or set `runtime:` and a `base:` of
that Ruby by digest (with `ruby.build_image` for extensions).

### A Ruby patch the base lacks

```text
The project asks for Ruby 3.4.9 (…), but the pinned base has Ruby …, which Bundler refuses at start. Either change … to …, or build on Ruby 3.4.9: set in ashrigg.yaml
  base: …
  ruby:
    build_image: …
```

**Fix:** run `ashrigg lock`, which pins that patch's images in
`ruby-base.lock.json`, or paste the two lines it prints.

### An extension needs a header

```text
Installing … in … failed (exit 1):
…
If the extension needs a C library's headers (the checks above), list its Debian -dev package under build-packages: in ashrigg.yaml (for example libpam0g-dev) and run `ashrigg lock`; the library it loads goes under packages:
```

**Fix:** add the `-dev` package under `build-packages:` and the library
under `packages:`, then `ashrigg lock`.

### A gem's build downloads

```text
The gem's build tries to download, and gem builds have no network. If the gem publishes a build for this platform (libv8-node's x86_64-linux), lock that one, as Bundler 2.6 and later install it: `bundle lock --normalize-platforms`, then `ashrigg lock`
```

**Fix:** run `bundle lock --normalize-platforms`, then `ashrigg lock`.

### A library opened through FFI

```text
[ruby] warning: the lock has ruby-vips, which opens libvips.so.42 through FFI when it loads, and the image has none: add its package to packages: in ashrigg.yaml and run `ashrigg lock` (…)
```

**Fix:** add the package it names under `packages:`, then lock.

### No start command found

```text
No entrypoint found (Procfile web process, config.ru, app.rb or main.rb); set entrypoint in ashrigg.yaml
```

**Fix:** set `entrypoint:` (and `args:`) in `ashrigg.yaml`.

[Fix a problem](../troubleshooting.md#ruby) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
