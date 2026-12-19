# `ashrigg check`: check an image or a project against a policy

`ashrigg check` checks an image or a project against a policy file, for
CI: rules on vulnerabilities, licences, packages and the image, with
exceptions that each carry a reason, who accepted it and an expiry. A
failed check exits 1. It is paid: it needs a licence that grants `policy`
([`ashrigg license`](license.md)). `check --layout`, which checks an OCI
layout's files, is free.

```sh check=exit:1
cp -r examples/python-hello /tmp/check-demo
cat > /tmp/check-demo/ashrigg.policy.yaml <<'EOF'
version: 1

vulnerabilities:
  fail_on: high
  only_with_fix: true

licenses:
  deny: [AGPL-3.0-only, GPL-3.0-only]
  unknown: pass

components:
  deny:
    - component: pkg:pypi/jinja2@3.1.4
      reason: has sandbox escapes; use 3.1.6

exceptions:
  - id: EX-1
    rule: vulnerability
    vulnerability: CVE-2024-49767
    component: werkzeug
    reason: the app takes no file uploads
    accepted_by: Security team
    expires: 2027-06-30
EOF
ashrigg check /tmp/check-demo 2>&1
```

```text
Error: `check` is a paid feature of Ashrigg (`policy`, …): install a licence with `ashrigg license install FILE`, or set ASHRIGG_LICENSE (the file, or its content); the rest of Ashrigg needs none. The free check of an OCI layout's descriptors, blobs and layer hashes is `ashrigg check --layout /tmp/check-demo`
```

Without a licence, `check` stops before it reads the policy. With one:

```sh skip=needs a licence that grants policy
ashrigg check /tmp/check-demo
```

```text
Policy check: /tmp/check-demo against /tmp/check-demo/ashrigg.policy.yaml
Prepared with Ashrigg for Example Ltd (license L-1)

FAIL vulnerability: PyPI jinja2 3.1.4 PYSEC-2026-1472: high, at or above fail_on: high: Jinja has a sandbox breakout through malicious filenames; fixed in 3.1.5
FAIL vulnerability: PyPI jinja2 3.1.4 PYSEC-2026-1475: high, at or above fail_on: high: Jinja has a sandbox breakout through indirect reference to format method; fixed in 3.1.5
FAIL component: jinja2 3.1.4 (pkg:pypi/jinja2@3.1.4): denied by `pkg:pypi/jinja2@3.1.4`: has sandbox escapes; use 3.1.6
EXCEPTED (EX-1) vulnerability: PyPI werkzeug 3.0.4 PYSEC-2026-3417: high, at or above fail_on: high: Werkzeug possible resource exhaustion when parsing file data in forms; fixed in 3.0.6
Exception EX-1: accepted by Security team until 2027-06-30, covered 1: the app takes no file uploads
Failed: 3 violations, 1 excepted, 0 warnings
Error: The policy check failed: 3 violation(s)
```

Each rule that fired is a `FAIL` line; a violation an exception lets
through is `EXCEPTED`, and each exception says how many it covered.
`WARN` lines (a finding with no fix under `only_with_fix`, say) don't fail
the check, and what could not be checked is listed under `Not checked`.

| Argument | What it does |
| :--- | :--- |
| `[PATH]` | The OCI layout, or a project directory (default: .ashrigg/oci-layout, or with no image there the current directory) |

## Write a policy

The policy is `ashrigg.policy.yaml` in the project's directory (Ashrigg
Inspect's `ashrigg-inspect.policy.yaml` is read too, so one file serves
both), or the file `--policy` names. It must be a file of the project:
one linked from outside it is refused. Its sections:

| Section | What it checks |
| :--- | :--- |
| `vulnerabilities` | Findings of the audit (as [`ashrigg audit`](audit.md)): `fail_on` a level, `only_with_fix`, `known_exploited` (CISA KEV), `epss_threshold`, `malicious` (on by default), `end_of_life` |
| `licenses` | The packages' declared licences: `allow`, `deny` (SPDX ids), `deny_categories`, `scopes`, and `unknown` (`fail`, the default, `warn` or `pass`) for a package that declares none |
| `components` | `deny`: packages by package URL, `name@version` or name, each with a reason; `registries`: where packages may come from |
| `image` | Of an image: `base_pinned`, `allowed_bases`, `non_root`, `healthcheck`, `no_secrets` and the like |
| `sbom` | The elements the SBOM must have (`minimum_elements`) |
| `misconfigurations` | Of a project directory: its Dockerfiles, Kubernetes manifests, Compose files and other configuration, from `fail_on` a level |
| `exceptions` | Each an `id`, the `rule` it covers, what it covers, a `reason`, `accepted_by` and `expires` (`YYYY-MM-DD`, the last day it applies) |

Only the sections present are checked; the `vulnerabilities` section
needs the database copies `audit` downloads. An exception past its expiry
fails the check, whether or not it covers anything. A file with an
unknown key, a licence that is not an SPDX id or an exception without a
reason is refused, rather than checked without the rule.

```sh skip=needs a licence that grants policy
ashrigg check /tmp/check-demo --explain --offline
```

```text
Policy check: /tmp/check-demo against /tmp/check-demo/ashrigg.policy.yaml
Prepared with Ashrigg for Example Ltd (license L-1)

Rules:
  vulnerabilities: fail_on: high (a finding at high or above, or of unknown severity, fails; only_with_fix: only if it names a fixed version, else a warning); known_exploited: false; malicious: true; end_of_life: false; … findings from the audit
  licenses: allow: any; deny: AGPL-3.0-only, GPL-3.0-only; scopes: runtime, optional, unspecified (8 of 8 components); unknown: pass
  components: deny: 1 entry; registries: any; against 8 components
  image: not in the policy
  sbom: not in the policy
  misconfigurations: not in the policy
  exceptions: 1 (0 expired as of …); vex: 0 documents in the policy
…
```

`--explain` prints the rules as read, with their defaults filled in, and
what each was applied to, before the result.

| Option | What it does |
| :--- | :--- |
| `--policy <FILE>` | The policy file (default: ashrigg.policy.yaml, else ashrigg-inspect.policy.yaml, in the project's directory: PATH when it's a project, else the current one) |
| `--vex <FILE>` | A VEX document (OpenVEX, CycloneDX or CSAF JSON): its "not affected" statements suppress findings (repeatable). A statement whose product is an image by digest (`pkg:oci/app@sha256:…`) applies to that image only |
| `--explain` | Print the rules as read (defaults filled in) and what each was applied to |
| `--platform <PLATFORM>` | Of a multi-platform layout, this platform's image (default: the host's) |
| `--offline` | Use the downloaded vulnerability copies as they are (see `audit --offline`) |
| `--max-age-hours <HOURS>` | Refresh a vulnerability copy last checked longer ago than this [default: 24] |

## Report for CI

```sh skip=needs a licence that grants policy
ashrigg check --format markdown -o summary.md --also sarif=check.sarif --also junit=check.xml
```

One run writes the result in several forms: here Markdown for the CI
job's summary, SARIF for a code-scanning view and JUnit XML for a test
report, each to its file. The exit status is the check's.

```sh skip=needs a licence that grants policy
ashrigg check --warn-only
```

```text
…
warning: the policy check failed (3 violation(s)); --warn-only, so it exits 0
```

`--warn-only` reports a failed check and exits 0, to roll a new policy out
before it blocks anything.

| Option | What it does |
| :--- | :--- |
| `--format <FORMAT>` | `text` (the default); `json`; `markdown`, for a CI job's summary; `sarif`, SARIF 2.1.0 for code-scanning views (excepted violations as suppressions, warnings at `warning`); `junit`, JUnit XML for CI test reports (each violation a failed test case) |
| `-o, --output <FILE>` | Write the result here instead of stdout |
| `--also <FORMAT=FILE>` | Also write the result in another format, from the same run (FORMAT=FILE, repeatable: --also sarif=check.sarif) |
| `--warn-only` | Report a failed check but exit 0, to roll a policy out |

## Check an OCI layout's files

`check --layout` is free. It reads an OCI layout and checks that its
descriptors point at blobs that are there, and that each blob's digest
and size, the layers' included, match:

```sh
ashrigg pull alpine:3.21 > /dev/null
ashrigg save -o /tmp/check-demo.tar alpine:3.21
mkdir /tmp/check-demo-layout
tar -xf /tmp/check-demo.tar -C /tmp/check-demo-layout
ashrigg check --layout /tmp/check-demo-layout
```

```text
[save] docker.io/library/alpine:3.21 -> /tmp/check-demo.tar
[check] Verified 1 layer(s), config and manifest blob integrity for linux/…. This is not a full OCI conformance certification.
```

`ashrigg save` writes a tar that is also an OCI layout, so unpacked it is
one. In a project's directory after `ashrigg build`, `ashrigg check
--layout` alone checks `.ashrigg/oci-layout`:

```sh skip=needs-a-built-image
ashrigg check --layout
```

| Option | What it does |
| :--- | :--- |
| `--layout` | Check the OCI layout's descriptors, blobs and layer hashes instead of a policy |

## Clean up

```sh
ashrigg rmi alpine:3.21
rm -rf /tmp/check-demo /tmp/check-demo.tar /tmp/check-demo-layout
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `` `check` is a paid feature of Ashrigg (`policy`, …) `` | No licence, or one without `policy`: install one with `ashrigg license install FILE`, or set `ASHRIGG_LICENSE`. `check --layout` needs none. |
| `The policy check failed: … violation(s)` | The `FAIL` lines above it say which rules fired: fix them, or add an exception with its reason and expiry. |
| `No policy: neither ashrigg.policy.yaml nor ashrigg-inspect.policy.yaml is in …; name one with --policy` | Write the policy in the project's directory, or name it with `--policy`. |
| `… is not a policy file` | The YAML has a key the format doesn't know, or misses one (an exception's `reason`): the next line says which, at which line. |
| ``The policy … lists `GPL`, which is not an SPDX license id`` | Write licences as SPDX ids (`GPL-3.0-only`, `GPL-3.0-or-later`). |
| `FAIL exception: EX-1: expired on …` | The exception is past its `expires` date: renew it with a new date, or remove it. |
| `No OCI layout or project at …: build the image first, or name a project directory` | The path doesn't exist. Unlike `sbom` and `audit`, `check` takes no image name from `ashrigg images`: name its layout. |
| `Blob digest or size mismatch: sha256:…` | `--layout`: a blob was changed or cut short after it was written: build or save the image again. |
| `No OCI layout at …` | `--layout` names a path that doesn't exist. |

Related: [`ashrigg audit`](audit.md), [Use the paid commands](../sbom-and-audit.md#use-the-paid-commands),
[CI](../ci.md).
