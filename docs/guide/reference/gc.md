# `ashrigg gc`: remove unused cached data

The store (`ASHRIGG_CACHE`) keeps what builds, pulls and runs fetched or
unpacked, so the next one is fast. `ashrigg gc` removes what has gone
unused for a while. Everything it removes is fetched or rebuilt again when
something needs it.

```sh
ashrigg pull alpine:3.21
ashrigg gc --dry-run
```

```text
[pull] docker.io/library/alpine:3.21 -> sha256:… (…)
dry run: nothing is removed; the counts are what gc would remove
removed 0 snapshot(s), freed 0.0 MiB, kept 0
removed 0 derived tree(s) (bytecode, overlay merges), kept …, … still mounted
removed 0 unpacked layer(s), kept …, … still mounted; removed 0 unused composition(s)
removed 0 blob(s) (0.0 MiB), kept …; removed 0 unused key(s) and 0 pulled layout(s), sysroot(s) or JDK(s)
…
```

`--dry-run` only counts. Nothing here is older than 30 days, so nothing
would go.

| Option | What it does |
| :--- | :--- |
| `--max-age-days <MAX_AGE_DAYS>` | What went unused this many days is removed [default: 30] |
| `--max-total-mib <MAX_TOTAL_MIB>` | Process snapshots (`run --snapshot`) past this many MiB are removed too, least recently used first [default: 2048] |
| `--max-store-mib <MAX_STORE_MIB>` | Bound on the store directory (ASHRIGG_CACHE) in MiB |
| `--dry-run` | Only report what would be removed |

## What it removes

Anything unused for `--max-age-days`:

- process snapshots (`run --snapshot`), also beyond `--max-total-mib`;
- derived trees (Python bytecode, overlay merges) and unpacked layers no
  recent run used;
- blobs and package records no recent build or pull reached, and pulled
  layouts;
- Ashrigg's build directories below `/var/tmp/ashrigg-*` (cargo targets,
  unpacked crates, Go, zig, Rust and C toolchains, lock tools; earlier
  versions' below `/tmp/ashrigg-*` too), the state
  of compose projects that are gone, and the directories of runs that
  were killed before they cleaned up.

While a pull, build or run is going,
whatever was written or used in the last 30 minutes stays, even with
`--max-age-days 0`, and so does anything mounted.

## Free space now

```sh
ashrigg rmi alpine:3.21
ashrigg gc --dry-run --max-age-days 0
```

```text
Untagged: alpine:3.21
Deleted: sha256:…
dry run: nothing is removed; the counts are what gc would remove
…
```

`--max-age-days 0` removes every cached layer and blob nothing names, as
`rmi` suggests. Drop `--dry-run` to remove them.

## Keep the store under a size

```sh
ashrigg gc --dry-run --max-store-mib 1
```

```text
dry run: nothing is removed; the counts are what gc would remove
…
store … MiB, above --max-store-mib 1: removed what was unused for 1 day(s), 0.0 MiB
…
store … MiB, still above --max-store-mib 1: the rest was used within the last day or is in use
```

With `--max-store-mib`, after the age pass `gc` removes what was used
longest ago, a step at a time (unused for 15 days, 7, 3, 2, then 1), until
the store fits. Still above, it removes process snapshots, then derived
trees and unpacked layers used within the day, least recently used first,
but never what is in use or was used in the last 30 minutes. It ends with
`store … MiB, within --max-store-mib N` or, as here, `still above`: a
store whose data was all used today stays above a bound of 1 MiB. When
it stays above and containers' writable layers hold part of it, it says
how much: `ashrigg rm` removes a container with its layer.

A build or push runs this in the background when the store is larger than
`ASHRIGG_STORE_MAX_MIB` MiB (default 20480; `0` turns it off).

## Errors

`gc` has none of its own: an option's value that isn't a number is
refused before it starts. `ashrigg doctor` shows the store's free space.

Related: [`ashrigg rmi`](rmi.md), [`ashrigg doctor`](doctor.md),
[`ashrigg snapshot`](snapshot.md), [Configuration](../configuration.md).
