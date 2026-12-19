# `ashrigg info`: the store, its containers and the host

`info` prints what `docker info` prints about a daemon: how many
containers and images there are, where they are kept, and the host they
run on. No daemon or service needs to run; the numbers come from the store.

```sh
ashrigg info
```

```text
Client:
 Version:    …
 Context:    default

Server:
 Containers: …
  Running: …
  Paused: …
  Stopped: …
 Images: …
 Server Version: 25.0.0 (Ashrigg …, no daemon)
 Storage Driver: ashrigg
  Store: …
…
 Docker Root Dir: …
 Debug Mode: false
 Experimental: false
 Live Restore Enabled: false
```

The lines are `docker info`'s, in its order. `Server Version` is the
Docker Engine version whose API Ashrigg answers, then Ashrigg's own.
`Store` and `Docker Root Dir` are the [store](../glossary.md#store)'s
directory: `~/.cache/ashrigg`, or `ASHRIGG_CACHE` when set. The middle
lines name the cgroup version and driver, the runtime (`crun`), the
security options (`seccomp`, `rootless`), the kernel, the operating system,
the CPUs and the memory. Swarm is always `inactive`.

## Print one field

```sh
ashrigg info -f '{{.Driver}} {{.OSType}} {{.ServerVersion}}'
```

```text
ashrigg linux 25.0.0
```

| Option | What it does |
| :--- | :--- |
| `-f, --format <FORMAT>` | Go template text instead, as Docker's: `{{.ServerVersion}}`, `{{json .}}` |

The fields are those of the Docker API's `/info`: `.Containers`,
`.ContainersRunning`, `.Images`, `.Driver`, `.DockerRootDir`, `.NCPU`,
`.MemTotal`, `.KernelVersion`, `.OperatingSystem` and the rest;
`{{json .}}` prints them all as one line of JSON.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `--format takes {{.Field}}, {{json .Field}}, {{index .Field KEY}} and {{range .Field}}…{{end}}, not …` | Write the template with those four forms only, or use `jq` on `{{json .}}`. |

Related: [`ashrigg system df`](system.md), [`ashrigg version`](version.md),
[`ashrigg gc`](gc.md) to trim the store.
