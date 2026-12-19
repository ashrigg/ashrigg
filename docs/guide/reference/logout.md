# `ashrigg logout`: remove a registry's credentials

`logout` removes the credentials [`ashrigg login`](login.md) stored for
a registry, from the same file `login` writes (or its credential helper).

```sh check=registry
echo "$GITHUB_TOKEN" | ashrigg login ghcr.io -u my-user --password-stdin >/dev/null
ashrigg logout ghcr.io
ashrigg logout ghcr.io
```

```text
Removed the credentials for … from …/config.json
Not logged in to … (nothing in …/config.json)
```

Logging out of a registry you are not logged in to is not an error: it
says so and exits 0. With no SERVER, `logout` is for Docker Hub.

| Argument | What it does |
| :--- | :--- |
| `[SERVER]` | The registry host (default: Docker Hub) |

The file is the first of `REGISTRY_AUTH_FILE`,
`$DOCKER_CONFIG/config.json` and `~/.docker/config.json`. When the file
names a credential helper for the registry, `logout` asks the helper to
erase its entry too.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `warning: FILE still has credentials for REGISTRY` | Another auth file read before this one (Podman's `$XDG_RUNTIME_DIR/containers/auth.json`) also holds credentials for it, and pulls and pushes still use them: remove its entry there (`podman logout REGISTRY`). |
| `Invalid registry auth file FILE` | The file is not valid JSON: fix or remove it. |

Related: [`ashrigg login`](login.md), [`ashrigg push`](push.md).
