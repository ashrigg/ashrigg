# PHP

This page takes a PHP project from its source to a running image:
building it with or without a Dockerfile, what Ashrigg reads, the PHP
version, extensions and system packages, the server and how to change it,
the directories Laravel and Symfony write to, running it, and the errors
PHP projects meet most.

```sh check=project:php-slim
ashrigg build
```

```text
[build] entrypoint: public/index.php, chosen because it is the first front controller of public/index.php, web/index.php and index.php (set entrypoint in ashrigg.yaml to choose another)
[composer] install ran in …s (Composer 2.11.1 in the base, no network; the packages were in place)
[composer] build key miss … (layer recorded)
[php] base: trimmed, 47 packages left out (autoconf, binutils, binutils-common, binutils-x86-64-linux-gnu, …), with PHP's source and headers, php-cgi and phpdbg; `php: { full_base: true }` keeps the official base
[phases] base=…ms frankenphp=…ms dists=…ms dependency-layers=…ms app-layer=…ms composer=…ms trimmed-base=…ms export=…ms
[layers] 15 total; dependency layers: 12 (12 newly written); application layer new; downloaded … bytes
[build] PHP image sha256:… -> .ashrigg/oci-layout in …ms (no Composer in the image; dists verified by SHA-256, the autoloader written by Composer offline)
```

The image is FrankenPHP on Debian 13, built from the official PHP image
and pinned by digest, with one layer per locked Composer package and one
for your code. Each package is downloaded once, checked against the hash
`ashrigg lock` recorded, and unpacked into `vendor/` by Ashrigg. Composer
then writes the autoloader and runs the project's scripts, offline, in a
container of the base. Composer itself is not in the image.

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`. Here
the example writes a typical Dockerfile first:

```sh check=project:php-slim
cat > Dockerfile <<'EOF'
FROM php:8.4-cli
RUN docker-php-ext-install bcmath
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
WORKDIR /app
COPY . .
RUN composer install --no-dev --optimize-autoloader
EXPOSE 8080
CMD ["php", "-S", "0.0.0.0:8080", "-t", "public"]
EOF
ashrigg init
cat ashrigg.yaml
```

```text
…
[init] wrote …ashrigg.yaml
app: …
runtime: php:8.4
entrypoint: public/index.php
port: 8080
php:
  extensions:
    - bcmath
…
```

`init` reads Dockerfiles on the official `php` images (`-apache`, `-fpm`,
`-cli`), FrankenPHP's and Composer's. What it does with their lines:

| The Dockerfile has | `ashrigg.yaml` gets |
|---|---|
| `FROM php:8.4-apache` | `runtime: php:8.4`; a version Ashrigg doesn't pin is refused, naming the nearest |
| `docker-php-ext-install`, `docker-php-ext-configure`, `pecl install redis-6.2.0`, `install-php-extensions` | `php.extensions`, in order; those the base already has (mbstring, opcache, pdo_sqlite) are left out with a note |
| `apt-get install` | `packages:`; for extensions `install-php-extensions` knows, the `-dev` packages go under `build-packages:`; headers for extensions the base already has (`libonig-dev`, `libxml2-dev`) are left out |
| `composer install` | nothing: the build installs what `composer.lock` locks; `--classmap-authoritative` adds a `composer dump-autoload` to `php.build` |
| `php artisan …`, `bin/console …` | `php.build`, except `config:cache`, `route:cache` and `:clear` commands; `optimize` becomes `view:cache && event:cache` |
| `mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"` | `env: { PHPRC: … }` (see [Set PHP's settings](#set-phps-settings)) |
| php-fpm, Apache, FrankenPHP, `php -S` or `php artisan serve` | FrankenPHP serving the project's `index.php` |
| A Node.js stage whose build the final stage copies | `frontend:` |

Apache's and nginx's configuration, `a2enmod` and php-fpm pools are not
carried over, each with a note: the image serves with FrankenPHP. php-fpm's
`EXPOSE 9000` is FastCGI, not the image's HTTP port. `composer require` or
`composer update` during the build is refused. The bases are Debian, so
on Alpine images (`php:8.4-fpm-alpine`) the `apk add` lines for the
extensions (`$PHPIZE_DEPS`, `icu-dev`, `libzip-dev`, their libraries) are
left out, and the extensions get their Debian packages instead. Any other
Alpine package is refused: name its Debian package under `packages:`.

Commit `ashrigg.yaml`, then build.

## Build a project without a Dockerfile

A directory with a `composer.json` is a PHP project, also when it has a
`package.json` (a Laravel app's Vite setup) or a `Makefile`. It builds
with no `ashrigg.yaml`:

```sh check=project:php-slim
ashrigg build
```

```text
[build] entrypoint: public/index.php, chosen because it is the first front controller of public/index.php, web/index.php and index.php (set entrypoint in ashrigg.yaml to choose another)
[composer] build key hit … (install skipped, its layer reused)
[php] base: trimmed, 47 packages left out (autoconf, binutils, binutils-common, binutils-x86-64-linux-gnu, …), with PHP's source and headers, php-cgi and phpdbg; `php: { full_base: true }` keeps the official base
[phases] base=…ms frankenphp=…ms dists=…ms dependency-layers=…ms app-layer=…ms composer=…ms trimmed-base=…ms export=…ms
[layers] 15 total; dependency layers: 12 (0 newly written); application layer unchanged; downloaded … bytes
[build] PHP image sha256:… -> .ashrigg/oci-layout in …ms (no Composer in the image; dists verified by SHA-256, the autoloader written by Composer offline)
```

The image serves the first of `public/index.php` (Laravel, Symfony,
Slim), `web/index.php` (Symfony 2 and 3) and `index.php`. Without any of
them, the build stops and names an `index.php` one directory down
(`htdocs/index.php`) for `entrypoint:`; it doesn't take one on a guess.
The image's name is the directory's, and the port 8080.

A PHP app without Composer (no `composer.json`) builds when
`ashrigg.yaml` says `runtime: php` (or `php:8.4`): its files are the
application, with no packages.

## Know what Ashrigg reads

| File | What Ashrigg does with it |
|---|---|
| `composer.json` | the PHP version (`config.platform.php`, `require.php`), the extensions the project requires, `config.vendor-dir` |
| `composer.lock` | the packages: `packages`, not `packages-dev`, as `composer install --no-dev` installs them |
| `composer.hashes.json` | each package's SHA-256 and a hash of its unpacked files, written by `ashrigg lock` |

`composer.lock` rarely holds a hash a build can check: most dists are
GitHub archives with an empty `shasum`. So `ashrigg lock` downloads each
dist once and records its hashes in `composer.hashes.json`. Commit it with
`composer.lock`:

```sh check=project:php-slim
ashrigg lock
```

```text
[lock] composer.hashes.json: 0 dist(s) hashed now, the others kept
```

A later `lock` keeps the entries it has and hashes only new packages.
Without a `composer.lock`, `lock` first runs your
`composer update --no-install --no-scripts --no-plugins`. Without Composer
on your machine, make the lock with Docker's `composer:2` image:
`docker run --rm -v "$PWD":/app -w /app composer:2 update --no-install --no-scripts`.

Each dist comes from its URL in the lock, or the lock's dist mirrors, in
Composer's order. Credentials come from Composer's own places: `auth.json`
in Composer's home, then the project's `auth.json`, then `COMPOSER_AUTH`
(`http-basic`, `bearer`, `github-oauth`, `gitlab-token`, `gitlab-oauth`,
`custom-headers`). Each goes to its own host only, over HTTPS, and the
project's `auth.json` stays out of the image.

A package locked with only a git source on GitHub (a fork locked by
commit) is fetched as GitHub's archive of that commit. Another source-only
package (another git host, a branch with no commit), or a `path` or
`artifact` repository, is refused with what to do.

## Choose the PHP version

The pinned versions are 8.3, 8.4 and 8.5, each FrankenPHP 1.13 on
Debian 13. The first of these decides:

1. `runtime: php:8.3` in `ashrigg.yaml`;
2. `config.platform.php` in `composer.json`, the PHP the lock was
   resolved for;
3. 8.4, the default, when `require.php` allows it;
4. else the newest pinned version `require.php` allows, read as Composer
   reads constraints (`^8.2`, `>=8.1 <8.5`, `8.4.*`, `||`).

```yaml
runtime: php:8.5
```

A lock resolved for a PHP Ashrigg doesn't pin (`config.platform.php`
8.2) builds when `runtime:` names a pinned one. FrankenPHP needs PHP 8.2
or later, so a PHP 7 app can't be served; keep building it with Docker
([When to keep Docker](../when-to-keep-docker.md)).

## Add extensions and system packages

The base has the official image's extensions (ctype, curl, dom, fileinfo,
mbstring, openssl, PDO with pdo_sqlite, sodium, OPcache and the rest that
`php -m` lists there). Others go under `php.extensions`, with the C
library's headers under `build-packages:` and the library itself under
`packages:`:

```yaml
php:
  extensions:
    - intl            # PHP's own, by name
    - bcmath
    - redis-6.2.0     # PECL, name-version
    - gd: --with-freetype --with-jpeg   # options for docker-php-ext-configure
build-packages: [libicu-dev, libfreetype-dev, libjpeg62-turbo-dev]
packages: [libicu76, libfreetype6, libjpeg62-turbo]
```

Run `ashrigg lock` after changing them: it records each PECL tarball's
SHA-256 in `composer.hashes.json` and resolves the packages into
`system-packages.lock.json`. Commit both. The extensions compile offline,
with the official images' own `docker-php-ext-install`, into a layer of
their own below Composer's install, so Composer's platform check finds
them.

The build reads the `ext-*` that `composer.lock`'s packages and your
`composer.json` require:

| The base lacks | What the build does |
|---|---|
| bcmath, calendar, exif, gettext, mysqli, pcntl, pdo_mysql, shmop, sockets, sysvmsg, sysvsem, sysvshm | compiles it, as if `php.extensions` listed it, and says so |
| another (intl, gd, pdo_pgsql, a PECL one) | warns, naming it; Composer's check then fails the build |

The build also warns when the project's own code uses an extension the
base lacks and nothing requires (`new \Redis(`, `bcadd(`,
`new PDO('pgsql:`), naming the file and line.

imap, oci8, pdo_oci and pspell left PHP's source in 8.4: name them as PECL
releases from `php:8.4` on (`pspell-1.0.1`).

### Keep the build tools in the image

The image's base is FrankenPHP's without what only compiling needs (gcc,
PHP's source and headers, `phpize`, the `docker-php-ext-*` scripts).
Extensions still compile on the full base. A team that installs
extensions inside a running container keeps the official base with
`php: { full_base: true }` ([Keep PHP's full base](../first-build.md#keep-phps-full-base)).

## Set the server or a script

`ashrigg.yaml` names what the image runs:

```yaml
runtime: php:8.4
entrypoint: public/index.php
port: 8080
```

| `entrypoint` is | The image runs |
|---|---|
| an `index.php` (`public/index.php`) | FrankenPHP's `php-server` on `port`, with that file's directory as the document root: static files served as they are, every other path to `index.php` |
| another `.php` file (`worker.php`) | `php /app/worker.php` with `args:`, for a queue worker or a script |

| Key | What it takes |
|---|---|
| `entrypoint` | a `.php` file of the project |
| `args` | the script's arguments; not used with a served `index.php` |
| `port` | the port FrankenPHP listens on, 8080 without it |
| `env` | variables of the image, such as `APP_ENV: prod` |
| `app-root`, `php.root` | an app that must sit below a document root under its own name: `php.root` is the document root, `app-root:` a directory below it |

The project is in `/app`, also the working directory; a `vendor/` from
your own `composer install` is left out. A `port:` below 1024 keeps
FrankenPHP's file capability, so the image won't start where every
capability is dropped (Kubernetes' `restricted` level); use 1024 or above.

To run another command once, such as a migration, replace the program for
one run. The image has a shell and PHP:

```sh check=project:php-slim
ashrigg build -t hello-php:1 .
ashrigg run --rm --entrypoint php hello-php:1 -r 'echo PHP_VERSION, "\n";'
```

```text
[build] entrypoint: public/index.php, chosen because it is the first front controller of public/index.php, web/index.php and index.php (set entrypoint in ashrigg.yaml to choose another)
[composer] build key hit … (install skipped, its layer reused)
[php] base: trimmed, 47 packages left out (autoconf, binutils, binutils-common, binutils-x86-64-linux-gnu, …), with PHP's source and headers, php-cgi and phpdbg; `php: { full_base: true }` keeps the official base
[phases] base=…ms frankenphp=…ms dists=…ms dependency-layers=…ms app-layer=…ms composer=…ms trimmed-base=…ms export=…ms
[layers] 15 total; dependency layers: 12 (0 newly written); application layer unchanged; downloaded … bytes
[build] PHP image sha256:… -> .ashrigg/oci-layout in …ms (no Composer in the image; dists verified by SHA-256, the autoloader written by Composer offline)
[build] named docker.io/library/hello-php:1 -> sha256:…
8.4.27
```

## Run a build step

A command that prepares the application, such as Laravel's view cache,
goes under `php.build`:

```yaml
php:
  build: php artisan view:cache && php artisan event:cache
```

It runs after Composer's install, with `sh -c` in `/app`, in a container
of the image as built so far, with the image's environment and no
network. What it writes becomes a layer of its own, and an unchanged
project reuses it instead of running the command again. `composer` is on
its `PATH` (the pinned Composer, offline), for
`composer dump-autoload --no-dev --classmap-authoritative` or Symfony's
`composer dump-env prod`; it isn't in the image. `php.build_network` is
not supported.

Leave out Laravel's `config:cache`: it would bake the build's environment,
not the deployment's, into the image. `route:cache` names unnamed routes
with random characters, so the image would differ on every build.

## Build the frontend

A JavaScript build from the project's own lock, such as Laravel's
`vite build` into `public/build`, goes under `frontend:`. It runs first,
on your Node.js, confined and offline, and its output joins the
application:

```yaml
frontend:
  build: build            # the package.json script
  output: [public/build]  # what it writes
```

Without `frontend:`, a project whose `package.json` has a `build`,
`production` or similar script gets a warning, since the pages would
load assets that aren't there; committed assets
(`public/build/manifest.json`) mean no warning. A frontend that reads
what Composer's install or `php.build` writes sets
`frontend: { after_build: true }`. A build that must download (Laravel's
skeleton fetches its font from fonts.bunny.net) needs
`frontend: { build_network: true }`, and those downloads are not verified.

## Set PHP's settings

The bases ship `php.ini-production` but load no `php.ini`, as the
official images do: PHP runs on its built-in defaults (`display_errors`
on, `memory_limit` 128M). Name the file PHP reads, and a directory of
your own `.ini` files, with variables:

```yaml
env:
  PHPRC: /usr/local/etc/php/php.ini-production
  PHP_INI_SCAN_DIR: ":/app/docker/php"
```

The leading `:` in `PHP_INI_SCAN_DIR` keeps the base's `conf.d` (the
extensions' files) and adds the project's `docker/php`. FrankenPHP and
the command line both read them.

## Let Laravel and Symfony write their directories

`ashrigg run` gives the image a writable root by default. Under
`--read-only`, and in the manifests `ashrigg push --k8s-manifest` writes,
Ashrigg makes a known framework's own directories writable over the
image's files, keeps the rest read-only, and says so:

| Framework, found by | Writable |
|---|---|
| Laravel: `artisan` and `storage/` | `storage/`, `bootstrap/cache/` |
| Symfony: `bin/console` and `config/bundles.php` | `var/` (a tmpfs if the image has none) |
| CodeIgniter: `spark` and `writable/` | `writable/` |
| Matomo, Grav, AbanteCart | the directories each writes to |

A `--tmpfs` or `-v` at one of those directories replaces it. In
Kubernetes they become `emptyDir` volumes that an init container fills
with the image's files ([Deploy to Kubernetes](../kubernetes.md)).

### Laravel

The `examples/php-laravel` project is Laravel's skeleton with:

```yaml
frontend:
  build: build
  output: [public/build]
  build_network: true
php:
  build: php artisan view:cache && php artisan event:cache
env:
  LOG_CHANNEL: stderr
  SESSION_DRIVER: cookie
  CACHE_STORE: array
```

`APP_KEY` is the deployment's: give it at run time. Make one with
`php artisan key:generate --show`:

```sh check=project:php-laravel
ashrigg run -d --read-only --name hello-laravel -p 8080:8080 \
  -e APP_KEY=base64:AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8= . 2>&1
curl -fsS -o /dev/null -w '%{http_code}\n' --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-laravel
```

```text
…
[run] note: a Laravel application: storage/ and bootstrap/cache/ writable, over the image's files (as --writable, for those only); the rest of the root is read-only
…
200
hello-laravel
```

Laravel logs to `storage/logs/laravel.log` inside the container, so the
build notes `LOG_CHANNEL: stderr` until `env:` sets it; with it,
`ashrigg logs` shows Laravel's errors. Composer's scripts must run
(`package:discover`), so don't build with `--no-scripts`. Files that
`bootstrap/cache/.gitignore` ignores (the `packages.php` of a development
install) stay out of the image; the image's own `package:discover` writes
them again.

### Symfony

The `examples/php-symfony` project is Symfony's skeleton with
`env: { APP_ENV: prod }`. Composer's install runs symfony/runtime's plugin and Flex's `auto-scripts` (`cache:clear`) in that
environment, so the prod cache is in the image. A project without those
scripts sets `php: { build: bin/console cache:warmup }`.

Symfony 8.1 and later take the container's build time from the build, so
the image is the same on every build; before 8.1, set the
`kernel.container_build_time` parameter for that.

## Run it

`ashrigg run` builds the project if needed and starts it:

```sh check=project:php-slim,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. In
the background:

```sh check=project:php-slim
ashrigg run -d --name hello-php -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-php
```

```text
hello-php
Hello from Ashrigg on PHP 8.4
hello-php
```

FrankenPHP logs one error line at start under `--read-only`: it can't
clean its storage under `/data`. It is harmless; a writable `/data` (a
volume, or `--writable`) silences it. [Run an image](../run.md) covers
`-d`, volumes, limits and the rest.

## Start with `--snapshot`

```sh check=project:php-symfony,service
ashrigg run --snapshot --snapshot-warmup / -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the service and saves a
snapshot once it is idle and listening; later runs restore it instead of
starting FrankenPHP. FrankenPHP starts fast and boots the application on
every request, so a snapshot pays only with `--snapshot-warmup /`: the
snapshot then holds OPcache's compile of the first request. That roughly
halves a Laravel app's first answer, and does little for smaller apps.

PHP has no reseeding in restored copies. `random_bytes()` and
`random_int()` read the kernel on each call, so they differ in every
copy; `mt_rand()`, if the warm-up request seeded it, can repeat the same
sequence in every copy. Use `random_bytes()` or `random_int()` for
anything secret.

## Fix common errors

### No hashes for the lock

```text
… has no composer.hashes.json: run `ashrigg lock` and commit composer.hashes.json with composer.lock
```

**Fix:** run `ashrigg lock` and commit `composer.hashes.json`. After
`composer.lock` changes, a package with no entry says
"has no hash in composer.hashes.json" with the same fix.

### No lock

```text
… has no composer.lock; create one with `ashrigg lock` (it runs `composer update --no-install`, then records each dist's hash)
```

**Fix:** run `ashrigg lock`. Without Composer on your machine it stops
with:

```text
composer is not on PATH; install it (getcomposer.org/download, or the distribution's composer package), or run the command above where it is
```

Install Composer, or make the lock with Docker's `composer:2` image as
[above](#know-what-ashrigg-reads), then run `ashrigg lock`.

### An extension the base doesn't have

```text
Composer could not install from composer.lock in … (exit …; no network: its scripts and the plugins config.allow-plugins allows run as in `composer install`, offline):
…
A required PHP extension the base does not have: list it under php.extensions in ashrigg.yaml (PHP's own by name, as intl; a PECL one as redis-6.2.0), with its library's -dev package under build-packages: and the library under packages:, then run `ashrigg lock`
```

**Fix:** add the extension under `php.extensions`, its `-dev` package
under `build-packages:` and its library under `packages:`, then
`ashrigg lock`.

### Composer's scripts run out of memory

```text
…
A PHP process ran out of its memory_limit (128M, PHP's built-in default: the base loads no php.ini). For Composer and the scripts it runs (a framework's cache:clear), set `env: { COMPOSER_MEMORY_LIMIT: "-1" }` in ashrigg.yaml, as a Dockerfile's ENV line does; …
```

**Fix:** set `env: { COMPOSER_MEMORY_LIMIT: "-1" }`. For the server, set
`memory_limit` in a `php.ini` ([Set PHP's settings](#set-phps-settings)).

### No front controller

```text
No entrypoint found (public/index.php, web/index.php or index.php); htdocs/index.php is there (`entrypoint: htdocs/index.php` if it is the front controller); set entrypoint in ashrigg.yaml (a PHP script runs with `php`)
```

**Fix:** set `entrypoint:` to the file that serves the app.

### A PHP version Ashrigg doesn't pin

```text
composer.json requires PHP "^7.4", which no pinned version allows (8.5, 8.4, 8.3); set runtime and base in ashrigg.yaml
```

**Fix:** move the project to PHP 8.3 or later and set `runtime:`, or keep
building it with Docker. A `config.platform.php` that isn't pinned says
"is not a pinned PHP version" and names the `runtime:` to set.

### A Laravel page answers 500 and the logs are empty

```text
[php] note: Laravel logs to storage/logs/laravel.log in the container, so a request that fails with a 500 shows nothing in `ashrigg logs`: set `LOG_CHANNEL: stderr` under env: in ashrigg.yaml to see its errors there (…)
```

**Fix:** set `LOG_CHANNEL: stderr` under `env:`, build, and read
`ashrigg logs`. A missing `APP_KEY` is the usual cause.

### Assets the pages load are missing

```text
[php] warning: package.json has a `build` script, and ashrigg.yaml has no `frontend:`, so no build runs it: pages that load its assets will miss them. To build them: `frontend: { build: build, output: [<the directory it writes>] }` (…); if the assets are committed, ignore this
```

**Fix:** add `frontend:` with the script and the directory it writes
([Build the frontend](#build-the-frontend)).

[Fix a problem](../troubleshooting.md) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
