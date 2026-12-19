# Start services faster with snapshots

This page takes a service from its first `ashrigg run --snapshot` to
restores on other hosts and in Kubernetes.

```sh check=service
ashrigg run --snapshot -p 8080:8080 examples/python-hello
```

The first run starts the service and, once it is idle and listening (after
the warm-up requests, where there are any), saves a snapshot of it. Later
runs restore that snapshot instead of starting the runtime. Each restored
copy gets fresh random state and the run's own settings. The whole snapshot
is loaded when it is restored.

## Check that this host can take snapshots

```sh
ashrigg doctor
```

```text
…
ok      snapshots        CRIU … (…)
…
```

Snapshots need, on a Linux host (amd64 or arm64):

| What | Version |
|---|---|
| CRIU | 3.18 or later; 4.2 or later on Linux 6.16 and later |
| The OCI runtime | crun (Ashrigg fetches a pinned crun where the host has none); runc is refused |

Without a CRIU that works, `run --snapshot` warns before the service
starts and runs it as without `--snapshot`:

```text
[run] warning: no process snapshot can be captured here: …; starting normally
```

A program that ends before it listens on a port (a command, not a
service) runs as it would without `--snapshot`, and nothing is saved:

```text
[run] note: no process snapshot captured: the program exited before it was idle with a listening TCP socket (--snapshot saves a service once it is)
```

## See what a restore saves

`--verbose` prints how long a restore took:

```sh check=service
ashrigg run --snapshot --verbose -p 8080:8080 examples/python-hello
```

```text
…
[run] process snapshot 178deea40f20 restored 599.51ms after start
…
```

Restores pay most where a service starts slowly: a JVM framework, a Rails
or Django app with many imports, a large Node.js service. A service that
already starts in a few milliseconds, such as most Go and Rust servers,
gains little.

## Warm the service up before the snapshot

A service that does work on its first request (compiling templates, filling
caches, JIT-compiling a route) can do it before the snapshot, so every
restore skips it. `--snapshot-warmup` requests a path once the service is
ready (repeat it for more paths):

```sh check=service
ashrigg run --snapshot --snapshot-warmup / -p 8080:8080 examples/python-hello
```

Java and Node.js services request `/` by default (any HTTP answer counts).
`--snapshot-warmup none` turns that off.

## Keep a setting out of the snapshot

A snapshot is taken for one image and one set of run settings: published
ports, volumes' destinations and the environment. A run that changes any of
them takes a new snapshot. To let restores differ in one variable, name it
with `--snapshot-env`:

```sh check=service
ashrigg run --snapshot --snapshot-env INSTANCE=a -p 8080:8080 examples/python-hello
```

The restored service sees the restoring run's value. What it computed from
the variable before the snapshot keeps the captured value.

## Know what a snapshot holds

A snapshot holds the service's memory and open files at the moment it was
taken, so:

- **Secrets the service read are in it.** Snapshots stay in your store
  (`~/.cache/ashrigg`) unless you push them. Push one only to a
  repository whose readers may read the service's memory.
- **Restored copies share what the service made before the snapshot**: its
  memory layout, Python's hash seed, and any key or token it generated
  then. Random generators are fresh in Python and Node.js services; see your
  language's page for what else it covers.
- **Connections the service opened while it warmed up are closed** in a
  restore. A connection pool opens new ones.

## Manage the snapshots

```sh
ashrigg snapshot ls
```

```text
KEY                 SIZE  LAST USED  RESEED  CRIU     WARM-UP
…      …Mi     …s ago  true    …      …
…
```

A snapshot belongs to one image and one set of run settings (the
environment, volumes, warm-up requests and the like): a run with other
settings takes its own, so one project can have several.

`ashrigg snapshot rm KEY` removes one, and `ashrigg snapshot rm --all`
every one; the next `--snapshot` run takes a new one. Old snapshots are
also removed by `ashrigg snapshot gc` and `ashrigg gc`, and after every
capture: those unused for 30 days, and the least recently used beyond
2 GiB. See [`ashrigg snapshot`](reference/snapshot.md).

## Restore a snapshot on another host

Push the image, then the snapshot beside it, and restore it elsewhere by
digest:

```sh skip=pushes-to-a-registry
ashrigg push registry.example.com/team/app:1 .
ashrigg run --snapshot --snapshot-push --snapshot-repo registry.example.com/team/app-snapshots -p 8080:8080 registry.example.com/team/app:1
```

The run prints the digest to restore:

```text
[snapshot] pushing b71772bd13d1 to registry.example.com/team/app-snapshots; warning: a snapshot holds the service's memory as it was at the capture, including any secret it held then (environment values, keys it made at start): anyone who can pull the repository it goes to can read them, so one pushed beside a public image is public too; --snapshot-repo pushes it to a private repository of its own
[snapshot] pushed registry.example.com/team/app-snapshots@sha256:83606a224142291d3abb22d366badc45361314e027e76149a5c54bd23b207be9: other hosts restore it with --snapshot-from registry.example.com/team/app-snapshots@sha256:83606a224142291d3abb22d366badc45361314e027e76149a5c54bd23b207be9
```

On the other host:

```sh skip=pushes-to-a-registry
ashrigg run --snapshot --snapshot-from registry.example.com/team/app-snapshots@sha256:... -p 8080:8080 registry.example.com/team/app:1
```

It restores only where everything matches: the image by digest, the run's
settings, the user a non-root `--user` run starts as, the architecture,
the same Ashrigg release, a CRIU at least as new as the capturing host's,
and a CPU with every feature the capturing one had. A pulled snapshot is
also checked at every restore: for a service that isn't root, every file
it holds must be one its user could open here, and any snapshot holding
what a capture never writes (cgroup or namespace records) is refused. Where
anything doesn't match, the run takes its own snapshot instead of failing
([A pulled snapshot isn't restored](troubleshooting.md#a-pulled-snapshot-isnt-restored)).

## Restore snapshots in Kubernetes pods

`push --k8s-snapshot` takes the snapshot in your cluster and writes a
Deployment whose pods restore it. See
[Restore process snapshots in pods](kubernetes.md#restore-process-snapshots-in-pods).

## What doesn't take a snapshot

| Service | What happens |
|---|---|
| A .NET app on Microsoft's runtime (JIT) | it starts without a snapshot, with a warning saying why; a NativeAOT build snapshots |
| A service that holds a file in `/dev` open | no snapshot, with a warning naming the files |
| A run with `--health-cmd` or `-a` | these options don't go with `--snapshot` |

In every case the service still runs. A snapshot that can't be restored
(cut short, or failing within 5 seconds) is discarded, and the service
starts normally and is captured again.

Next: [Run an image](run.md).
