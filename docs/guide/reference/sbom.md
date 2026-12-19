# `ashrigg sbom`: list what is in an image or a project

`ashrigg sbom` prints an SBOM (software bill of materials: the list of
every package) as JSON, in SPDX 2.3, CycloneDX 1.6 or SPDX 3.0.1. It reads
an image in the store, a built OCI layout, or a project directory's
lockfiles, with no image needed.

```sh
cp -r examples/python-hello /tmp/sbom-demo
ashrigg sbom /tmp/sbom-demo -o /tmp/sbom-demo.spdx.json
grep '"referenceLocator"' /tmp/sbom-demo.spdx.json
```

```text
          "referenceLocator": "pkg:pypi/blinker@1.8.2",
          "referenceLocator": "pkg:pypi/click@8.1.7",
          "referenceLocator": "pkg:pypi/colorama@0.4.6",
          "referenceLocator": "pkg:pypi/flask@3.0.3",
          "referenceLocator": "pkg:pypi/itsdangerous@2.2.0",
          "referenceLocator": "pkg:pypi/jinja2@3.1.4",
          "referenceLocator": "pkg:pypi/markupsafe@2.1.5",
          "referenceLocator": "pkg:pypi/werkzeug@3.0.4",
```

The SBOM of a project lists the packages its lockfiles pin, each with its
package URL (`pkg:pypi/flask@3.0.3`), and says on stderr where they came
from: `[sbom] no image: the packages requirements.txt locks in
/tmp/sbom-demo (no base image or runtime)`. Without `-o`, the document goes
to stdout.

## Write an image's SBOM

```sh
ashrigg pull alpine:3.21
ashrigg sbom alpine:3.21 --format cyclonedx | grep '"purl": "pkg:apk/alpine/busybox@'
```

```text
[pull] docker.io/library/alpine:3.21 -> sha256:… (…)
      "purl": "pkg:apk/alpine/busybox@…",
```

An image name `ashrigg images` lists works in place of a layout: the SBOM
names the image by its digest (`pkg:oci/alpine@sha256%3A…`) and lists the
distribution's packages (apk or dpkg) installed in it.

An image Ashrigg built from a project says more, as each layer records
what it holds:

```sh skip=needs-a-built-image
ashrigg sbom -o sbom.spdx.json
```

Run in the project's directory after `ashrigg build`, it reads
`.ashrigg/oci-layout` and lists the locked packages its layers hold, a Go
executable's modules, the base image by digest with its packages, and the
runtime the image's environment names.

| Argument | What it does |
| :--- | :--- |
| `[LAYOUT]` | An OCI layout, an image `ashrigg images` lists, or a project directory (its lockfiles' packages, no image needed) [default: .ashrigg/oci-layout] |

| Option | What it does |
| :--- | :--- |
| `-o, --output <OUTPUT>` | Write the document here instead of stdout |
| `--platform <PLATFORM>` | Of a multi-platform layout, this platform's image (default: the host's) |
| `--format <FORMAT>` | SPDX 2.3 JSON, CycloneDX 1.6 JSON or SPDX 3.0.1 JSON-LD listing the same packages [default: spdx] [possible values: spdx, cyclonedx, spdx3] |

`--format` also takes `spdx-json` and `cyclonedx-json`, the names other
tools give the same formats. The document's creation time is fixed at
`1980-01-01T00:00:00Z`, so the same input gives the same document.

## Attach signed statements to a pushed image

`sbom attach` attaches Sigstore bundles (an SBOM, a vulnerability report
or a VEX document, as `ashrigg attest` signs them) to an image in its
registry, each as a referrer of the manifest it is about, as cosign
attaches them. It is paid: it needs a licence that grants `sign`
([`ashrigg license`](license.md)). Without one, it stops before it reads
anything:

```sh check=exit:1
ashrigg sbom attach ghcr.io/my-org/app:v1 sbom.spdx.json.sigstore.json 2>&1
```

```text
Error: `sbom attach` is a paid feature of Ashrigg (`sign`, …): install a licence with `ashrigg license install FILE`, or set ASHRIGG_LICENSE (the file, or its content); the rest of Ashrigg needs none
```

With a licence, and a login to the registry:

```sh skip=needs a licence that grants sign, a pushed image and signed bundles
ashrigg sbom attach ghcr.io/my-org/app:v1 sbom.spdx.json.sigstore.json vex.json.sigstore.json
```

| Argument | What it does |
| :--- | :--- |
| `<IMAGE>` | The image (a tag is resolved to its digest now) |
| `<BUNDLES>...` | The Sigstore bundles to attach, one or more |

`ashrigg push --sbom` attaches an unsigned SBOM as it pushes
([Push](../push.md)).

## Clean up

```sh
ashrigg rmi alpine:3.21
rm -rf /tmp/sbom-demo /tmp/sbom-demo.spdx.json
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `No OCI layout or image named .ashrigg/oci-layout: build the image first, …` | No argument, and no image built in the current directory: name a layout, an image, or a project (`ashrigg sbom .`). |
| `… is neither an OCI layout (it has no oci-layout file) nor a project with a lockfile Ashrigg Inspect knows` | The directory has no lockfile Ashrigg reads (`requirements.txt`, `package-lock.json` and the like): lock the project first (`ashrigg lock`), or name its image. |
| `` `sbom attach` is a paid feature of Ashrigg (`sign`, …) `` | No licence, or one without `sign`: install one with `ashrigg license install FILE`, or set `ASHRIGG_LICENSE`. |

Related: [List and check what is in an image](../sbom-and-audit.md),
[`ashrigg audit`](audit.md), which checks the same packages for known
vulnerabilities, [`ashrigg notices`](notices.md).
