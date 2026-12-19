# `ashrigg audit`: check packages for known vulnerabilities

`ashrigg audit` checks the packages of an image or a project against
downloaded copies of public vulnerability databases. It reads the same
packages `ashrigg sbom` lists, and no package name leaves the machine.

```sh
cp -r examples/python-hello /tmp/audit-demo
ashrigg audit /tmp/audit-demo
```

```text
…
PyPI jinja2 3.1.4: GHSA-gmj6-6f8f-6699 (CVE-2024-56201, …) [Medium MODERATE] Jinja has a sandbox breakout through malicious filenames; fixed in 3.1.5
…
[audit] PyPI as of …
…
[audit] upgrade jinja2 3.1.4 to …: fixes …
…
[audit] … finding(s)
```

Each finding is a line: the ecosystem, the package and its version, the
advisory's id and its aliases, the level and the severity the advisory
states, its summary, and the version that fixes it. The `[audit]` lines
then say how recent each database copy is and which upgrade fixes which
advisories, and count the findings.

The first audit downloads the copies it needs, one per ecosystem (here
OSV's PyPI advisories), and three lists read beside them: end-of-life
dates (endoflife.date), exploit likelihood (FIRST EPSS) and known
exploited vulnerabilities (CISA KEV). Later audits refresh a copy once it
was last checked more than a day ago. [`ashrigg db`](db.md) lists and
refreshes them.

By default `audit` only reports, and exits 0 whatever it finds.

## Audit an image

```sh
ashrigg pull alpine:3.21 > /dev/null
ashrigg audit alpine:3.21
```

```text
…
[audit] Alpine secdb (v3.21) as of …
…
[audit] past its end of life since …: Alpine Linux 3.21 (…)
[audit] … finding(s)
```

An image name `ashrigg images` lists, or an OCI layout, works in place of
a project. A distribution's packages are matched by their source packages
against the distribution's own advisories (Debian, Ubuntu, Alpine), and a
release past its end of life gets a line of its own.

An image Ashrigg built holds both the project's packages and its base's:

```sh skip=needs-a-built-image
ashrigg audit
```

Run in the project's directory after `ashrigg build`, it reads
`.ashrigg/oci-layout`, and marks the base's findings `(base)`.

| Argument | What it does |
| :--- | :--- |
| `[LAYOUT]` | An OCI layout, an image `ashrigg images` lists, or a project directory (its lockfiles' packages, no image needed) [default: .ashrigg/oci-layout] |

| Option | What it does |
| :--- | :--- |
| `--platform <PLATFORM>` | Of a multi-platform layout, this platform's image (default: the host's) |
| `--offline` | Use the downloaded copies as they are |
| `--max-age-hours <HOURS>` | Refresh a copy last checked longer ago than this [default: 24] |

Not covered yet: a runtime the base installs outside its package manager,
and ranges in a version order Ashrigg doesn't implement, which the report
lists as `undecided`.

## Fail a CI job on a finding

```sh check=exit:1
ashrigg audit /tmp/audit-demo --fail-on high --ignore-unfixed 2>&1 | tail -1
```

```text
Error: The audit failed: … finding(s) with a fix at High or above, or of unknown severity
```

It prints the whole report first, then exits 1, as the example pins older
packages with fixed High advisories.

| Option | What it does |
| :--- | :--- |
| `--fail-on <LEVEL>` | Exit non-zero on a finding at this level or above (or of unknown level); by default the audit only reports [possible values: unknown, low, medium, high, critical, malicious] |
| `--ignore-unfixed` | With --fail-on: fail only on findings that name a fixed version (the others are still printed) |

## Print the report as JSON

```sh
ashrigg audit /tmp/audit-demo --format json --offline > /tmp/audit-demo.json
head -4 /tmp/audit-demo.json
```

```text
{
  "findings": [
    {
      "ecosystem": "PyPI",
```

Besides `findings`, the JSON has `upgrades`, `databases` (each copy's
date), and what could not be checked: `undecided`, `not_covered`, and
`private` (packages from a private registry, not matched against the
public ecosystem's advisories). `--offline` here uses the copies the first
audit downloaded.

| Option | What it does |
| :--- | :--- |
| `--json` | Print the report as JSON |
| `--format <FORMAT>` | The report's form, as Trivy's and Grype's `--format`: `json` is --json, `text` (or `table`) the default [possible values: text, json] |

## Check licences and pinned bases

These checks are paid: they need a licence that grants `policy`
([`ashrigg license`](license.md)). Without one, the audit stops before it
starts:

```sh check=exit:1
ashrigg audit alpine:3.21 --deny-license GPL-3.0-only 2>&1
```

```text
Error: `audit`'s policy check (`--allow-license`, `--deny-license`, `--require-pinned-base`) is a paid feature of Ashrigg (`policy`, …): install a licence with `ashrigg license install FILE`, or set ASHRIGG_LICENSE (the file, or its content); the rest of Ashrigg needs none
```

With a licence:

```sh skip=needs a licence that grants policy
ashrigg audit alpine:3.21 --deny-license GPL-2.0-only
```

```text
…
[licenses] denied: busybox 1.37.0-r14: GPL-2.0-only (uses GPL-2.0-only)
…
[licenses] 15 package(s) declare a licence: 7 denied, 0 not allowed; 0 declare none (not checked)
Error: The licence policy failed: 7 package(s) denied, 0 not allowed
```

The licences are the ones the packages declare, as the SBOM lists them.

| Option | What it does |
| :--- | :--- |
| `--allow-license <ID>` | Fail on a package whose declared licence (the SBOM's) cannot be met with only these ids; comma-separated or repeated, a trailing `*` matches any rest (`BSD-*`). Packages that declare none are listed, not failed |
| `--deny-license <ID>` | Fail on a package whose declared licence cannot be met without one of these ids (`MIT OR GPL-3.0-only` passes `--deny-license GPL-3.0-only`; `MIT AND GPL-3.0-only` does not) |
| `--require-pinned-base` | Of a project directory: fail when a Dockerfile at its root starts a stage from an image not pinned by digest (`FROM node:22`); they are listed either way. An image Ashrigg built always has its base by digest |

An audit of a project lists each unpinned base for free, as
`[audit] base image not pinned by digest: Dockerfile:1 python:3.12-slim`;
`--require-pinned-base` makes it fail on one.

## Clean up

```sh
ashrigg rmi alpine:3.21
rm -rf /tmp/audit-demo /tmp/audit-demo.json
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `The audit failed: … finding(s) … at High or above, or of unknown severity` | `--fail-on` found what it was asked to fail on: upgrade the packages the `[audit] upgrade` lines name, and lock again. |
| `No image here: .ashrigg/oci-layout is not in …` | No argument, and no image built in the current directory: build first, or name a layout, an image or a project (`ashrigg audit .`). |
| `… is neither an OCI layout (it has no oci-layout file) nor a project with a lockfile Ashrigg Inspect knows` | The directory has no lockfile Ashrigg reads: lock the project first, or name its image. |
| `No copy of OSV's PyPI database (run without --offline once)` | `--offline` with no copy downloaded yet: run once with the network, or bring the copies with `ashrigg db import`. |
| `` `audit`'s policy check (`--allow-license`, `--deny-license`, `--require-pinned-base`) is a paid feature of Ashrigg (`policy`, …) `` | No licence, or one without `policy`: install one with `ashrigg license install FILE`, or set `ASHRIGG_LICENSE`. The plain audit stays free. |
| `The licence policy failed: … package(s) denied, … not allowed` | A package's declared licence fails `--allow-license` or `--deny-license`: the `[licenses]` lines name each. |
| `The audit failed: … base image(s) not pinned by digest (…)` | `--require-pinned-base` found a `FROM` without a digest: pin it (`FROM node:22@sha256:...`). |

Related: [List and check what is in an image](../sbom-and-audit.md),
[`ashrigg sbom`](sbom.md), [`ashrigg db`](db.md), [`ashrigg check`](check.md)
for a policy file with exceptions.
