# `ashrigg login`: store a registry's credentials

`login` checks a username and password (or token) against a registry,
then stores them where `pull`, `push` and `run` read them, Docker's
`config.json`. A machine without Docker can push this way.

```sh check=registry
echo "$GITHUB_TOKEN" | ashrigg login ghcr.io -u my-user --password-stdin
```

```text
credentials for … stored in …/config.json (base64, not encrypted; a credential helper keeps them encrypted: `credsStore` in that file)
Login Succeeded
```

With no SERVER, `login` is for Docker Hub. Most registries take a token
as the password (GHCR a personal access token, or `GITHUB_TOKEN` in a
GitHub Actions job).

| Argument | What it does |
| :--- | :--- |
| `[SERVER]` | The registry host (default: Docker Hub) |

| Option | What it does |
| :--- | :--- |
| `-u, --username <USERNAME>` | The username |
| `-p, --password <PASSWORD>` | The password or token (it shows in the process list: prefer --password-stdin) |
| `--password-stdin` | Read the password or token from stdin |

In a terminal, `login` asks for what you leave out: the username, then
the password without echoing it. Elsewhere (a script, CI) give `-u` and
`--password-stdin`.

## Where the credentials go

`login` writes the first of these that is set:

- `REGISTRY_AUTH_FILE`, a file (Podman's variable);
- `$DOCKER_CONFIG/config.json`;
- `~/.docker/config.json`.

In that file (readable by you only) the credentials are base64-encoded,
not encrypted. When the file names a credential helper (`credsStore`, or
`credHelpers` for this registry), `login` hands them to
`docker-credential-NAME` instead and prints `credentials for ghcr.io
stored with docker-credential-NAME (named in FILE)`.

Pulls and pushes also read `$XDG_RUNTIME_DIR/containers/auth.json`
(Podman's) before Docker's file. When that file already has credentials
for the registry, `login` warns that pulls and pushes will use those
instead.

## Log out

```sh check=registry
ashrigg logout ghcr.io
```

```text
Removed the credentials for … from …/config.json
```

See [`ashrigg logout`](logout.md).

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `Login to ghcr.io failed (the password is a GitHub personal access token …)` / `Token service ghcr.io refused authenticated access (403 Forbidden)` | The registry rejected the username or token: check both, and that the token has the scopes the registry needs. Docker Hub, GHCR and GitLab name the token they take. Nothing is stored. |
| `Give the username with --username (-u)` | No terminal to ask in: pass `-u`. |
| `Cannot ask for the password: stdin is not a terminal; use --password-stdin` | Pipe the password: `echo "$TOKEN" \| ashrigg login -u USER --password-stdin SERVER`. |
| `--password and --password-stdin are exclusive` | Give one of them. |
| `The password is empty` | The variable piped to `--password-stdin` was empty. |
| `warning: a password on the command line shows in the process list and the shell's history; use --password-stdin` | `-p` works, but others on the machine can read it: prefer `--password-stdin`. |

Related: [`ashrigg logout`](logout.md), [`ashrigg push`](push.md),
[`ashrigg pull`](pull.md), [CI](../ci.md).
