# `ashrigg snapshot`: the process snapshots `run --snapshot` keeps

`ashrigg run --snapshot` captures a service once it's ready and restores
later runs from that capture (see [Start faster from a process
snapshot](../snapshots.md)). `snapshot`
lists and removes these captures, and moves them between hosts through a
registry.

```sh
ashrigg snapshot ls
```

```text
KEY                 SIZE  LAST USED  RESEED  CRIU     WARM-UP
```

This store has no snapshot yet, so only the header shows. Each capture
is one row:

| Column | What it is |
| :--- | :--- |
| KEY | The start of the snapshot's key, which `snapshot rm` and `snapshot push` take |
| SIZE | The capture's size, in MiB |
| LAST USED | When a run last restored it, or it was captured |
| RESEED | `true` when every process of the service was stopped at the point where it reseeds its random generators, so each restore reseeds before serving |
| CRIU | The CRIU version that made the capture |
| WARM-UP | The paths requested before the capture (`run --snapshot-warmup`) |

A row whose files can't be read shows `-` and `(unreadable; removed by
gc)`. Snapshots fetched with `snapshot pull` follow, one line each:
`pulled REF (SIZE MiB, CRIU VERSION): captured from IMAGE`.

## Remove snapshots

```sh
ashrigg snapshot rm --all
```

`snapshot rm KEY...` removes the snapshots whose keys start with each
KEY, printing `removed KEY` for each. A KEY must match exactly one
snapshot. The next run of the same image and settings captures a new
one. `--all` also removes the pulled ones.

| Argument | What it does |
| :--- | :--- |
| `[KEYS]...` | Key prefixes (as `snapshot ls` prints them) |

| Option | What it does |
| :--- | :--- |
| `--all` | Remove every snapshot |

## Remove old and unused snapshots

```sh
ashrigg snapshot gc --dry-run
```

```text
removed 0 snapshot(s), freed 0.0 MiB, kept 0
removed 0 derived tree(s) (bytecode, overlay merges), kept 0, 0 still mounted
```

`snapshot gc` removes the snapshots it can't read, those no run used for
`--max-age-days`, and then the least recently used until the rest fit in
`--max-total-mib`. It also removes derived trees (precompiled bytecode
and merged overlays) unused for `--max-age-days`, except those still
mounted. While a pull, build or run is going, whatever was used in the
last 30 minutes stays, even with `--max-age-days 0`, as with `ashrigg gc`.
The same collection runs after each capture. With `--dry-run`
it reports what it would remove, in the same words, and removes nothing.

| Option | What it does |
| :--- | :--- |
| `--max-age-days <MAX_AGE_DAYS>` | Remove snapshots and derived trees unused for this many days [default: 30] |
| `--max-total-mib <MAX_TOTAL_MIB>` | Then remove the least recently used until the snapshots fit in this many MiB [default: 2048] |
| `--dry-run` | Only report what would be removed |

## Share a snapshot through a registry

A snapshot made on one host can be restored on another (a CI runner, the
machines you deploy to). Push it beside the image it was captured from,
which must already be in the registry under that tag:

```sh skip=needs a snapshot captured with run --snapshot (crun and CRIU)
ashrigg snapshot push 3f9a1c2b ghcr.io/my-org/app:1.4
```

It prints a warning first, then the snapshot's pinned reference,
`REGISTRY/REPOSITORY@sha256:…`. The warning says what to keep in mind:
a snapshot holds the service's memory, secrets included, so anyone who
can pull the repository can read them. `--snapshot-repo` sends it to a
private repository of its own instead.

| Argument | What it does |
| :--- | :--- |
| `<KEY>` | Key prefix (as `snapshot ls` prints it) |
| `<IMAGE>` | The image it was captured from, as pushed (registry/repository:tag) |

| Option | What it does |
| :--- | :--- |
| `--snapshot-repo <REGISTRY/REPOSITORY>` | Push to this repository (registry/repository) instead of the image's, for tighter access than the image's, such as a private repository beside a public image |

On the other host, fetch it by the reference `push` printed:

```sh skip=needs a pushed snapshot
ashrigg snapshot pull ghcr.io/my-org/app@sha256:…
```

It prints `pulled REF: captured from IMAGE with CRIU VERSION on Linux
KERNEL`, and a warning when this host can't restore it. Runs of the same
image with the same settings then restore it. Without a `snapshot pull`,
`run --snapshot --snapshot-from REF@DIGEST` restores it when none is
stored here.

| Argument | What it does |
| :--- | :--- |
| `<SNAPSHOT>` | registry/repository@sha256:..., as `snapshot push` prints it |

What must match for a restore, and what happens when it doesn't, is in
[Restore a snapshot on another
host](../run.md#restore-a-snapshot-on-another-host).

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `"3f9a" matches 0 snapshot(s); give a longer prefix` | No snapshot's key starts with it: `ashrigg snapshot ls` lists them. With `matches 2` or more, give more of the key. |
| `Malformed sha256 digest: …` | `snapshot pull` takes the reference with the whole digest, as `snapshot push` printed it. |
| `this host can't restore it: …` (a warning of `snapshot pull`) | The capture needs what this host lacks, such as a newer CRIU; runs here capture their own instead. |

Related: [`ashrigg run`](../run.md) (`--snapshot`), [`gc`](gc.md),
[`push`](push.md).
