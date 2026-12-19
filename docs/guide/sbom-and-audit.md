# List and check what is in an image

This page shows how to write an image's SBOM, audit its packages for known
vulnerabilities, and record what it was built from.

An SBOM (software bill of materials) is the list of every package in an
image. Ashrigg builds from the lockfiles, so it knows exactly which
packages are in each layer. The SBOM and the audit come from that list,
not from scanning the image afterwards.

## Write an SBOM

```sh
ashrigg build examples/python-hello --out-dir "$GUIDE_TMP/python-hello"
ashrigg sbom "$GUIDE_TMP/python-hello" -o "$GUIDE_TMP/sbom.spdx.json"
ashrigg sbom "$GUIDE_TMP/python-hello" --format cyclonedx -o "$GUIDE_TMP/sbom.cdx.json"
```

The first command builds the example into a directory; the next two write
its SBOM in each format.

| Option | What it does | Example |
| :--- | :--- | :--- |
| `-o FILE` | Writes the SBOM to a file | `-o sbom.spdx.json` |
| `--format cyclonedx` | Writes CycloneDX 1.6 JSON instead of the default, SPDX 2.3 JSON (`spdx-json` and `cyclonedx-json` are taken too) | `--format cyclonedx` |
| `--format spdx3` | Writes SPDX 3.0.1 JSON-LD | `--format spdx3` |
| `--platform` | Of a multi-platform image, this platform's (default: the host's) | `--platform linux/arm64` |

The SBOM lists:

- the locked packages;
- the base image, by digest, with its distribution packages;
- the runtime.

An image name from `ashrigg images` works in place of a layout, and so does
a project directory: the SBOM then lists its lockfiles' packages, with no
build needed. `audit` takes the same; `notices` takes an image name or a
layout, as it reads the licence files in an image.

### Where the list comes from

Each layer Ashrigg builds records what it holds in the image's `dev.ashrigg.*`
labels (`dev.ashrigg.npm.packages`, `dev.ashrigg.python.wheels` and the
like), and the SBOM, the audit and Ashrigg Inspect read them. They're
Ashrigg's own records of the build, so a project can't set them: a
`labels:` entry or a Dockerfile `LABEL` under `dev.ashrigg.` is ignored with
a warning, and a base image's `dev.ashrigg.*` labels aren't copied into an
image built on it.

## Attach the SBOM to a pushed image

`ashrigg push --sbom` attaches the SBOM to the pushed image
([Push](push.md)).

## Check packages for known vulnerabilities

`ashrigg audit` checks the same packages against OSV's vulnerability
data (OSV is an open database of advisories). It downloads a copy of the
database, so no package name leaves the machine:

```sh check=exit:1
ashrigg audit "$GUIDE_TMP/python-hello"
ashrigg audit "$GUIDE_TMP/python-hello" --fail-on high --ignore-unfixed
```

By default `audit` only reports. `--fail-on LEVEL` makes it a CI gate:
here the second command exits 1, as the example pins older packages with
fixed High advisories.

| Option | What it does | Example |
| :--- | :--- | :--- |
| `--fail-on LEVEL` | Exits 1 when a finding reaches that level | `--fail-on high` |
| `--ignore-unfixed` | With `--fail-on`, fails only on findings that have a fixed version | `--ignore-unfixed` |
| `--json`, `--format json` | Prints the report as JSON (`--format text` or `table` is the default) | `--format json` |
| `--offline` | Uses the downloaded database copies as they are | `--offline` |
| `--allow-license` | Checks the declared licenses against those allowed (paid: a license that grants `policy`) | `--allow-license MIT` |
| `--deny-license` | Checks the declared licenses against those denied (paid: a license that grants `policy`) | `--deny-license GPL-3.0-only` |
| `--require-pinned-base` | Checks that a Dockerfile's bases are pinned by digest (paid: a license that grants `policy`) | `--require-pinned-base` |

`ashrigg audit --help` lists what isn't covered yet. Control characters in
a package's name or version show as `\u{..}` in the report.

### Keep the vulnerability database

`ashrigg db status` lists the database copies `audit`, `check` and
`recheck` read, with each one's newest entry and when it was last checked;
`ashrigg db update` refreshes them now. To carry them to a machine with no
network, `db export` writes them into a signed bundle and `db import` there
reads it, only once its signature verifies; both are paid (`db-transfer`,
below).

```sh skip=downloads the vulnerability databases
ashrigg db status
ashrigg db update
```

## Record what an image was built from

`ashrigg push --provenance` records what the image was built from
(`ashrigg provenance` prints the same statement for a built layout):

- the base, by digest;
- the project tree and lockfiles, by hash;
- the commit;
- the `ashrigg` binary.

`ashrigg verify REF --project DIR` checks a pushed image against its
provenance, and with `--rebuild` builds the project again and checks it
gives the same digests. The statements are unsigned today. `verify` reads
a registry: a built layout is checked with the free `ashrigg check --layout
DIR` (its descriptors, blobs and layer hashes).

## Verify a signed file or statement

`ashrigg verify` checks a signed file or statement, as
`cosign verify-blob` does:

```sh skip=needs a signed file and its key
ashrigg verify --key key.pub --bundle notices.txt.sigstore.json notices.txt
```

| Option | What it does | Example |
| :--- | :--- | :--- |
| `--key FILE` | Checks the signature with a public key | `--key key.pub` |
| `--bundle FILE` | The Sigstore bundle that holds the signature | `--bundle notices.txt.sigstore.json` |
| `--certificate-identity`, `--certificate-oidc-issuer` | Checks a keyless signature instead of a key: the signer's identity and its issuer | `--certificate-identity you@example.com --certificate-oidc-issuer https://accounts.google.com` |
| `--image REF` | Checks the bundles attached to an image instead | `--image ghcr.io/my-org/app:1` |

Both checks, with a key and keyless, are free.

## Use the paid commands

These commands need a license that grants the feature named. Install it
with `ashrigg license install FILE` (`ashrigg licence` works too), or give
it to CI as `ASHRIGG_LICENSE`: the file's path, or its JSON content. Without
one, the command stops before it does anything and says which feature it
needs. Nothing else changes, and the commands above stay free.

| Command | What it does | Feature |
| :--- | :--- | :--- |
| `ashrigg notices` | The third-party notices, with each package's license and notice files | `notices` |
| `ashrigg check` | A policy check for CI: vulnerabilities, licenses, pinned bases, denied packages, exceptions that expire. The policy is the project's `ashrigg.policy.yaml` (or `ashrigg-inspect.policy.yaml`), which must be a file of the project, or any file with `--policy FILE` | `policy` |
| `ashrigg bundle` | The customer bundle: both SBOMs, the vulnerability report, a VEX document, the notices and a cover page, with a `SHA256SUMS` the customer checks with `sha256sum -c` | `export` |
| `ashrigg attest`, `ashrigg sbom attach` | Sign a statement (a Sigstore bundle cosign verifies), or attach one to an image in its registry | `sign` |
| `ashrigg recheck` | Check SBOMs you already shipped against what has been disclosed since | `recheck` |
| `ashrigg db export`, `ashrigg db import` | Carry the vulnerability databases to a machine with no network, in a signed bundle | `db-transfer` |

`ashrigg license` shows the installed license, what it grants and when
it ends. Without a `policy` license, `check`'s refusal also names the free
`ashrigg check --layout PATH`.

`attest --key` and `db export --sign` take a cosign key, which
`cosign generate-key-pair` makes. Its password goes in
`ASHRIGG_INSPECT_KEY_PASSWORD`; for a key with an empty password, set the
variable empty.

When the license can't be used, the message says why:

| Message | What to do |
|---|---|
| `ASHRIGG_LICENSE names the licence file …: point it at the licence, or unset it` | The path is wrong. |
| ``ASHRIGG_LICENSE is neither a licence (JSON, starting with `{`) nor a file's path …`` | Give the file's contents, as they are or in base64, or its path. |
| `` `X` is a paid feature … and the licence … could not be used `` | The file isn't a license, or its signature fails: the reason follows. |
