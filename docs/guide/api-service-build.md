# Build and commit images through the Docker API service

This page shows how the [Docker API service](api-service.md) answers `docker build` and `docker commit`, and the clients that build or commit through the API.

With the service running:

```sh check=background:$XDG_RUNTIME_DIR/ashrigg/docker.sock
ashrigg system service --time 0
```

a project with this `Dockerfile` builds with the `docker` CLI:

```sh
mkdir -p "$GUIDE_TMP/hi" && cd "$GUIDE_TMP/hi"
cat > Dockerfile <<'EOF'
FROM alpine
CMD ["echo", "hi"]
EOF
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
DOCKER_BUILDKIT=0 docker build -t hi . 2>&1
```

```text
DEPRECATED: The legacy builder is deprecated and will be removed in a future release.
…
Step 1/2 : FROM alpine
Step 2/2 : CMD ["echo", "hi"]
[build] runtime: base: the final stage (line 1) copies nothing from the project, so the image is its base, started with "echo hi" after the base's entrypoint, if it has one
…
[build] Base image sha256:… -> … in …ms (no language, no application layer, no container execution)
Successfully built …
Successfully tagged hi:latest
```

The stream starts with the Dockerfile's instructions, as the classic builder's lines, then the build's own.

What the image holds is below, under [What goes into the image](#what-goes-into-the-image).

## Build with the classic builder

BuildKit's sessions (`docker buildx build`, and `docker build` itself, which the docker CLI 29 runs through buildx by default) are not served. Set `DOCKER_BUILDKIT=0` for the CLI and for `docker compose build`.

Without it, where the docker CLI has its buildx plugin (Docker's own packages install it; Ubuntu's `docker.io` doesn't, and builds with the classic builder), buildx makes a builder of the `docker-container` driver, whose BuildKit container the service refuses with that advice:

```sh check=exit:1,buildx
cd "$GUIDE_TMP/hi"
export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/ashrigg/docker.sock
docker buildx build -t hi . 2>&1 | grep '^ERROR'
exit "${PIPESTATUS[0]}"
```

```text
ERROR: failed to build: Error response from daemon: buildx_buildkit_default is buildx's BuildKit container, and Ashrigg's API service serves no BuildKit: build with the classic builder (DOCKER_BUILDKIT=0 docker build, and for docker compose build too), which the service builds as ashrigg init translates the Dockerfile
```

## How a Dockerfile is built

`POST /build` (`docker build` with the legacy builder, and the clients that build through the API) builds the context as `ashrigg build -f` does. Where the context has no `ashrigg.yaml`, its Dockerfile is translated as `ashrigg init` translates it, in memory:

| Build option | What it becomes |
|---|---|
| `buildargs` | The ARG values. |
| `target` | The stage. |
| `labels` | Labels on the image's config (as `ashrigg build --label KEY=VALUE`). |
| `q` (`docker build -q`) | The stream is the image's ID alone. |

No `RUN` line runs. A Dockerfile `init` can't translate fails the build with `init`'s message.

A Dockerfile outside the context (`docker build -f ../Dockerfile dir`) is read as Docker reads it: the classic builder adds it to the context it sends.

## What goes into the image

A base image with a command of its own (`FROM alpine` and `CMD ["echo", "hi"]`) builds as that base with that command. It also gets the project files it copies from the build context (`COPY . .` under `WORKDIR /app`), run in `/app`.

- **Another `WORKDIR`:** the files are there too (`app-root:`, a link to `/app`, and the image's working directory). The program starts in `/app`, so `pwd` prints `/app` where Docker's prints the `WORKDIR`; paths through either name reach the same files.
- **A final stage that continues an earlier one** (`FROM base AS final`) has that stage's copies.
- **Project files** come by `COPY`, or an `ADD` of local files and directories, which copies as Docker's does. An `ADD` of a URL, a git source or a tar archive, or a `COPY --from`, there fails the build naming its line. In a language's image, an `ADD` of a local tar archive isn't unpacked, where Docker's is: the build's lines say it isn't carried over. Unpack it into the project, or name its files under `files:`.
- **A final `FROM scratch` stage that only sets config** (`LABEL`, `ENV`, `USER`, `CMD`, `ENTRYPOINT`, `EXPOSE`, `VOLUME`, `STOPSIGNAL`, `ONBUILD`, with `ARG`s) builds an image with no layer, as Docker's does. `ashrigg init` refuses it (nothing to run).
- **A pattern** (`COPY *.conf /etc/app/`) copies the context's files it matches, in name order, as Docker's does; `.dockerignore` applies. A pattern that matches a directory, a link or nothing is not carried over, and the build's lines say so.
- **`COPY --parents`** keeps each source's path below the destination, as BuildKit's does.
- **`COPY --exclude`** is not carried over: on a base that is no language's, that copy is left out; in a language's image, the project's files come as `.dockerignore` leaves them. The build's lines say so. Put the excluded paths in `.dockerignore`.
- **Owners and modes:** the files are root's with the project's modes (`--chown` and `--chmod` are not carried over), and the build's lines say so.
- **`STOPSIGNAL`:** the image has the Dockerfile's.
- **`HEALTHCHECK`:** the image has the Dockerfile's where it has the program the check runs (`/bin/sh` and the command's first program for the shell form). Where it doesn't, such as a `curl` the Dockerfile's own `RUN` installed, the build leaves the check out and says why.
- **A numeric `USER`** shows with its group in the image's `Config.User` (`USER 65534` as `65534:65534`). A name (`USER nobody`) shows as its numbers.
- **`ENV PATH=…`:** the image keeps its base's `PATH`. The build's lines say so. Put a program the image needs where the base's `PATH` finds it, or call it by its full path.
- **A variable the Dockerfile doesn't set:** in an `ENV` value, `$NAME`, `${NAME}` and `${NAME:+word}` stay as written, where Docker's builder reads the base image's value, or nothing (`ENV A=/y${PATH:+:$PATH}` keeps that text). Set the variable in the Dockerfile first, or give the full value.
- **`ONBUILD` in an earlier stage:** a stage that continues it doesn't run its triggers, as Docker's classic builder does. The build's lines say the `ONBUILD` line isn't carried over; write its instruction into the stage itself.
- **A `COPY` of a path the context lacks** fails the build with Docker's words (`ashrigg init` and `ashrigg build` only note it).

## Commit a container as an image

`POST /commit` (`docker commit`, Testcontainers for Node.js' `container.commit()`) adds a container's writable layer to its image as one more layer: the files it wrote, with their owners and modes, and what it deleted, as whiteouts.

```sh skip=needs a running API service
docker commit --change 'CMD ["sh"]' web web-snapshot
```

The image config is built in this order:

1. The container's config: its image's, with the create request's `Cmd`, `Env` and the rest.
2. The request's `Config`.
3. Its `changes` (`CMD`, `ENTRYPOINT`, `ENV`, `EXPOSE`, `LABEL`, `ONBUILD`, `USER`, `VOLUME`, `WORKDIR`, `STOPSIGNAL`); another instruction is refused by name.

A running container is paused while its files are read, as Docker's default. What the run itself puts in the layer (mount points, `/etc/hosts`) is left out, as Docker leaves out its init layer, and the same files give the same image ID.

### What a committed image carries

A committed image carries the label `dev.ashrigg.committed` naming the image its container ran. Its new layer comes from a container, not from a lock, so nothing in it is a verified input and the SBOM (the image's list of components) doesn't list what it adds.

Without `repo`, the image is named `ashrigg-committed/CONTAINER:latest`. Docker's has no name; the store keeps images by name.

Next: [how the service differs from Docker](api-service-differences.md).
