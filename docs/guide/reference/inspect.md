# `ashrigg inspect`: a container's or an image's details as JSON

`ashrigg inspect` prints a container's state and configuration, or an
image's configuration and digests, as JSON in the shape of
`docker inspect`. `-f` picks out single fields.

```sh
ashrigg pull alpine:3.21
ashrigg inspect -f '{{.Os}}/{{.Architecture}} {{json .Config.Cmd}} {{index .RepoTags 0}}' alpine:3.21
```

```text
[pull] docker.io/library/alpine:3.21 -> sha256:… (…)
linux/… ["/bin/sh"] alpine:3.21
```

| Argument | What it does |
| :--- | :--- |
| `<IMAGES>...` | Containers (a name or ID) or images (a name, an ID or an OCI layout); a container first, as Docker's |

| Option | What it does |
| :--- | :--- |
| `-f, --format <FORMAT>` | Go template text instead: {{.Id}}, {{json .Config}}, {{index .RepoDigests 0}}, {{.State.Running}} |
| `--type <KIND>` | Only this kind: container or image [possible values: container, image] |
| `-s, --size` | A container's sizes too, as `docker inspect -s`: SizeRw (its own files) and SizeRootFs (its image's and those); an image's Size is always there |

`-f` takes `{{.Field}}`, `{{json .Field}}`, `{{index .Field KEY}}` and
`{{range .Field}}…{{end}}`; other template actions (`if`) are refused. A field the document
lacks prints `<no value>`.
An image `ashrigg build` made has no `Created`
(`{{.Created}}` prints `<no value>`): it records no build time, so the
same project builds the same image ID.

## An image

```sh
ashrigg inspect alpine:3.21
```

```text
[
  {
    "Architecture": "…",
    "Author": "",
    "Comment": "…",
    "Config": {
      "Cmd": [
        "/bin/sh"
      ],
      "Env": [
        "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
      ],
      "WorkingDir": "/"
    },
    "Created": "…",
    "Digest": "sha256:…",
    "Id": "sha256:…",
    "Os": "linux",
    "RepoDigests": [
      "alpine@sha256:…"
    ],
    "RepoTags": [
      "alpine:3.21"
    ],
    "RootFS": {
      "Layers": [
        "sha256:…"
      ],
      "Type": "layers"
    },
    "Size": …
  }
]
```

`Id` is the image ID `ashrigg images` shows the start of (the config's
digest), `Digest` the manifest's, and `Size` the layers' compressed size
in bytes.

## A container

```sh
ashrigg run -d --name web alpine:3.21 sleep 300
ashrigg inspect -f '{{.Name}} {{.State.Status}} {{.State.Running}} {{.Config.Image}}' web
ashrigg inspect -s -f '{{.SizeRw}} {{.SizeRootFs}}' web
```

```text
web
/web running true alpine:3.21
… …
```

A container's document has Docker's sections: `State` (`Status`,
`Running`, `Pid`, `ExitCode`, `StartedAt`), `Config`, `HostConfig`,
`Mounts` and `NetworkSettings`. With `-s`, `SizeRw` is the bytes the
container wrote and `SizeRootFs` those plus its image's.

A container and an image can share a name; `inspect` takes the container
first, as Docker's does. `--type image` (or `--type container`) asks for
one kind only:

```sh
ashrigg inspect --type image -f '{{.Id}}' alpine:3.21
ashrigg rm -f web
ashrigg rmi alpine:3.21
```

```text
sha256:…
web
Untagged: alpine:3.21
Deleted: sha256:…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No such object: nosuch (an image `ashrigg images` lists, a container `ashrigg ps -a` lists, or an OCI layout directory; `ashrigg pull` fetches an image)`` | Nothing has that name: check `ashrigg images` and `ashrigg ps -a`. |
| ``No such image: web (…)`` | `--type image` named a container; drop `--type` or give an image. |
| `No such container: alpine:3.21` | `--type container` named an image. |
| `--format takes {{.Field}}, {{json .Field}}, {{index .Field KEY}} and {{range .Field}}…{{end}}, not {{if .Config}}` | Write the template with those four forms only, or use `jq` on the JSON. |

Related: [`ashrigg images`](images.md), [`ashrigg run`](../run.md),
[`ashrigg network`](network.md) (`network inspect`), [`ashrigg volume`](volume.md)
(`volume inspect`).
