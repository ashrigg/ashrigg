# `ashrigg recheck`: check stored SBOMs again for new vulnerabilities

`ashrigg recheck` audits a directory of SBOMs again, against what has been
disclosed since the last run: new findings, findings gone, a level that
changed, and findings newly known to be exploited. Run it on a schedule
to learn about new vulnerabilities in images you shipped long ago. It is
paid: it needs a licence that grants `recheck`
([`ashrigg license`](license.md)).

```sh check=exit:1
ashrigg pull -q alpine:3.21
mkdir -p /tmp/recheck-demo
ashrigg sbom alpine:3.21 -o /tmp/recheck-demo/alpine.spdx.json
ashrigg recheck /tmp/recheck-demo 2>&1
```

```text
docker.io/library/alpine:3.21
Error: `recheck` is a paid feature of Ashrigg (`recheck`, …): install a licence with `ashrigg license install FILE`, or set ASHRIGG_LICENSE (the file, or its content); the rest of Ashrigg needs none
```

Without a licence, `recheck` stops before it reads the store. With one,
the first run reports every finding as new:

```sh skip=needs a licence that grants recheck
ashrigg recheck /tmp/recheck-demo
```

```text
alpine.spdx.json (first check): 2 findings
  new: Alpine:v3.21 busybox 1.37.0-r14 ALPINE-CVE-2026-140044 [High]: …; fixed in 1.37.0-r15
  new: Alpine:v3.21 zlib 1.3.2-r1 ALPINE-CVE-2026-4738 [Critical]: …; fixed in 1.4-r0
[recheck] Alpine secdb (v3.21) as of …
[recheck] OSV Alpine:v3.21 as of …
[recheck] CISA KEV as of …
[recheck] FIRST EPSS as of …
[recheck] endoflife.date as of …
[recheck] 1 SBOM: 2 new findings, 0 level changes, 0 newly known exploited, 0 gone
[recheck] Prepared with Ashrigg for Example Ltd (license L-1)
```

It writes what it found to `ashrigg-inspect-recheck.state.json` in the
store, one finding per line. Keep that file in Git beside the SBOMs: the
next run compares with it, and reports only what changed.

```sh skip=needs a licence that grants recheck
ashrigg recheck /tmp/recheck-demo
```

```text
alpine.spdx.json: 2 findings
…
[recheck] 1 SBOM: 0 new findings, 0 level changes, 0 newly known exploited, 0 gone
[recheck] Prepared with Ashrigg for Example Ltd (license L-1)
```

## Keep the SBOMs to recheck

The store is any directory of SPDX or CycloneDX JSON files; directories
whose names start with `.` are skipped. Write one SBOM per release you
ship, with `ashrigg sbom -o` (see [`ashrigg sbom`](sbom.md)), or name an
image whose SBOMs were pushed beside it:

```sh skip=pulls the SBOMs attached to a pushed image
ashrigg recheck sboms/ --image ghcr.io/my-org/my-app:v1
```

`--image` fetches the SBOMs attached to that image now, and checks them
with the store's.

## Fail a scheduled CI job

```sh skip=needs a licence that grants recheck
ashrigg recheck sboms/ --fail-on high --also markdown=summary.md
```

With `--fail-on high`, `recheck` exits 1 on a new finding at high or above,
on a finding whose level rose to it, and on any finding newly known to be
exploited. `--also markdown=summary.md` writes a summary for the job's
page from the same run:

```text
## Re-check of `sboms`

Prepared with Ashrigg for Example Ltd (license L-1).

| Product | SBOM | Findings | New | Level | Exploited | Gone |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: |
| `alpine` | `alpine.spdx.json` | 2 | 0 | 0 | 0 | 0 |
```

Commit the state file the job writes, or the next run reports the same
findings as new again. `--dry-run` compares and prints without writing it.

## Options

| Argument | What it does |
| :--- | :--- |
| `<STORE>` | The store: a directory of SBOM files (directories starting with `.` are skipped) |

| Option | What it does |
| :--- | :--- |
| `--state <FILE>` | The state file (default: ashrigg-inspect-recheck.state.json in the store) |
| `--image <REFERENCE>` | Also the SBOMs attached to this image as referrers, fetched now (repeatable) |
| `--policy <FILE>` | Also check each SBOM against this policy, as `check` does (paid too, `policy`), and exit 1 on a violation the last run did not have |
| `--format <FORMAT>` | Plain text; JSON; Markdown, for a CI job's summary [default: text] [possible values: text, json, markdown] |
| `--also <FORMAT=FILE>` | Also write the outcome in another format, from the same run (FORMAT=FILE, repeatable: --also markdown=summary.md) |
| `--notify <FILE>` | Send what changed where this notifications file says (YAML: a webhook, Slack, Teams, Jira, email and others); not with --offline |
| `--fail-on <LEVEL>` | Exit 1 on a new finding, or one whose level rose, at this level or above, and on any finding newly known exploited [possible values: unknown, low, medium, high, critical, malicious] |
| `--dry-run` | Compare and print, but do not write the state |
| `--offline` | Use the downloaded vulnerability copies as they are (see `audit --offline`) |
| `--max-age-hours <HOURS>` | Refresh a vulnerability copy last checked longer ago than this [default: 24] |

```sh
ashrigg rmi alpine:3.21
rm -rf /tmp/recheck-demo
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `` `recheck` is a paid feature of Ashrigg (`recheck`, …) `` | No licence, or one without `recheck`: install one with `ashrigg license install FILE`, or set `ASHRIGG_LICENSE`. |
| `… is not a directory: the store is a directory of SBOM files` | Name the directory that holds the SBOMs. |
| ``… holds no SBOM: recheck audits the SBOM files of a store again, as `ashrigg sbom -o` writes them`` | The directory has no SPDX or CycloneDX JSON file: write them with `ashrigg sbom -o`. |

Related: [`ashrigg audit`](audit.md), [`ashrigg db`](db.md),
[Use the paid commands](../sbom-and-audit.md#use-the-paid-commands).
