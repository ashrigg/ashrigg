# `ashrigg db`: the vulnerability databases

`audit`, `check` and `recheck` read downloaded copies of public
vulnerability databases, kept in the store (`ASHRIGG_CACHE`). `ashrigg db`
lists them and refreshes them, and carries them to a machine with no
network.

```sh check=project
ashrigg audit . > /dev/null
ashrigg db status
```

```text
endoflife.date  as of …  (checked …, EOL)
FIRST EPSS  as of …  (checked …, EPSS)
CISA KEV  as of …  (checked …, KEV)
OSV PyPI  as of …  (checked …, PyPI)
```

The audit of a Python project downloaded the copies it needs: OSV's PyPI
advisories, and three lists the audit reads beside them: end-of-life
dates (endoflife.date), exploit likelihood (FIRST EPSS) and known
exploited vulnerabilities (CISA KEV). Each line is a copy:
where its data comes from, its newest entry's time, when it was last
downloaded or found unchanged, and its directory name.

## List the copies

```sh
ashrigg db status --json
```

```text
{
  "schema": "ashrigg-inspect-db-status/1",
  "copies": [
    {
      "directory": "EOL",
      "source": "endoflife.date",
      "as_of": "…",
      "checked": "…"
    },
…
  ]
}
```

A copy whose source usually changes daily but hasn't changed for longer
than usual gets a `warning:` line (in JSON, `stale`), as recent advisories
may be missing; a copy of a distribution release past its end of life
gets an `end of life:` line (`end_of_life`). With no copies yet,
`db status` says so: an `ashrigg audit` downloads what an image or a
project needs.

| Option | What it does |
| :--- | :--- |
| `--json` | Print the list as JSON (schema ashrigg-inspect-db-status/1) |

## Refresh the copies

```sh
ashrigg db update KEV PyPI
```

```text
CISA KEV  as of …  (checked …, KEV)
OSV PyPI  as of …  (checked …, PyPI)
```

It prints the status of the copies it refreshed. Name a copy by its
directory (`KEV`) or its source (`CISA KEV`; `PyPI` for `OSV PyPI`), or
name none to refresh them all. `audit` refreshes a copy itself once it
was last checked more than a day ago (`--max-age-hours`), so `db update`
is for doing it now, before going offline.

| Argument | What it does |
| :--- | :--- |
| `[NAMES]...` | The copies to refresh (default: all) |

## Carry the copies to a machine with no network

`db export` writes every copy into one signed bundle (a gzipped tar that
lists each file's SHA-256), and `db import` on the other machine reads it.
Both are paid: they need a licence that grants `db-transfer`
([`ashrigg license`](license.md)).

```sh skip=needs a licence that grants db-transfer and a signing key
ashrigg db export --sign cosign.key vulndb.tar.gz
```

```text
[db] … files written to vulndb.tar.gz, signed
```

The key is Ashrigg Inspect's or cosign's (`cosign generate-key-pair` makes
one), with its password in `ASHRIGG_INSPECT_KEY_PASSWORD`, or a key in
Azure Key Vault. cosign checks the bundle too: take `manifest.json` and
`manifest.json.sigstore.json` out of the tar, then
`cosign verify-blob --key cosign.pub --insecure-ignore-tlog --bundle manifest.json.sigstore.json manifest.json`
(a key's signature is not logged anywhere, hence `--insecure-ignore-tlog`).

`--since` writes a smaller bundle, with only the files that are new or
changed since an earlier bundle; the machine that imports it must hold
that earlier bundle's copies.

```sh skip=needs a licence that grants db-transfer and a signed bundle
ashrigg db export --sign cosign.key --since vulndb.tar.gz vulndb-2.tar.gz
```

```text
[db] … files changed since vulndb.tar.gz written to vulndb-2.tar.gz, signed
```

| Argument | What it does |
| :--- | :--- |
| `<FILE>` | The bundle to write |

| Option | What it does |
| :--- | :--- |
| `--sign <KEY>` | Sign the bundle's manifest with this key (Ashrigg Inspect's or cosign's, which `cosign generate-key-pair` makes; its password in ASHRIGG_INSPECT_KEY_PASSWORD), or a key in Azure Key Vault: azurekms://VAULT/KEY[/VERSION] |
| `--since <BUNDLE>` | Carry only the files that are new or changed since this earlier bundle: `db import` of the result needs that bundle's copies on the machine, and checks them |

On the machine with no network:

```sh skip=needs a licence that grants db-transfer and a signed bundle
ashrigg db import --key cosign.pub vulndb.tar.gz
ashrigg audit --offline .
```

```text
[db] … files read from vulndb.tar.gz into …, signature verified
…
```

`db import` checks the signature and every file's SHA-256 first, and
imports nothing if one doesn't match. Each copy in the bundle then
replaces the machine's own. `audit --offline` uses the copies as they are,
without trying to refresh them.

| Argument | What it does |
| :--- | :--- |
| `<FILE>` | The bundle to read |

| Option | What it does |
| :--- | :--- |
| `--key <KEY>` | The public key the bundle must be signed with (a file, or azurekms://VAULT/KEY[/VERSION]) |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `No copy named "nosuch" (…)` | `db update` names a copy that isn't there: `ashrigg db status` lists them, and an `ashrigg audit` downloads the ones an image or project needs. |
| `` `db export` is a paid feature of Ashrigg (`db-transfer`, …) `` | No licence, or one without `db-transfer`: install one with `ashrigg license install FILE`, or set `ASHRIGG_LICENSE`. The same for `db import`. |
| `There are no copies in … to export (…)` | Run an `ashrigg audit` first, so there is something to carry. |
| `The bundle's signature does not verify: nothing was imported` | The bundle was signed with another key than `--key`'s, or changed after it was written: export it again, or give the matching public key. |
| `The bundle's manifest is not signed: …` | The file is not a bundle `db export --sign` wrote. |
| `The bundle's … does not match its SHA-256 in the manifest: the bundle is corrupt` | The bundle was damaged on the way: copy it again. |
| `The bundle builds on an earlier one (…), and this machine's … is missing: …` | A `--since` bundle needs the earlier bundle's copies: import the bundles it builds on first, or a whole one (`db export` without `--since`). |

Related: [List and check what is in an image](../sbom-and-audit.md)
(`audit`), [`ashrigg license`](license.md).
