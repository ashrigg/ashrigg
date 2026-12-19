# `ashrigg notices`: an image's third-party notices

`ashrigg notices` prints, as text, each package an image's SBOM lists with
its declared licence and the licence, copying, notice and copyright files
it ships in the image: the notices you hand on with software you
distribute. It is paid: it needs a licence that grants `notices`
([`ashrigg license`](license.md)).

```sh check=exit:1
ashrigg pull alpine:3.21 > /dev/null
ashrigg notices alpine:3.21 2>&1
```

```text
Error: `notices` is a paid feature of Ashrigg (`notices`, …): install a licence with `ashrigg license install FILE`, or set ASHRIGG_LICENSE (the file, or its content); the rest of Ashrigg needs none
```

Without a licence it stops before it reads the image. With one:

```sh skip=needs a licence that grants notices
ashrigg notices alpine:3.21
```

```text
Prepared with Ashrigg for Example Ltd (license L-1)

Third-party notices for alpine:3.21
Image: sha256:2d8a11041a92082ba21e364dec73559ce44f1de69b60fa68315f6d3774e59117
Written by ashrigg-1.0.0 from the image's own files: each package its SBOM lists, its
declared licence, and the licence, copying, notice and copyright files it ships.
15 packages, 0 of them with such files.

========================================================================
alpine-baselayout 3.6.8-r1
pkg:apk/alpine/alpine-baselayout@3.6.8-r1?arch=x86_64&distro=alpine-3.21.10
Declared licence: GPL-2.0-only
No licence or notice file for it in the image.

========================================================================
…
```

Each package gets a section: its name and version, its package URL, its
declared licence, then the text of each licence or notice file found for
it in the image, or a line saying there is none.

## Write the notices of an image you built

`notices` reads the files in an image, so a project must be built first:

```sh skip=needs-a-built-image and a licence that grants notices
ashrigg notices -o THIRD-PARTY-NOTICES.txt
```

Run in the project's directory after `ashrigg build`, it reads
`.ashrigg/oci-layout`, the image that holds the project's packages and
the files they ship, and writes the notices to the file.

| Argument | What it does |
| :--- | :--- |
| `[LAYOUT]` | An OCI layout, or an image `ashrigg images` lists [default: .ashrigg/oci-layout] |

| Option | What it does |
| :--- | :--- |
| `-o, --output <OUTPUT>` | Write the notices here instead of stdout |
| `--platform <PLATFORM>` | Of a multi-platform layout, this platform's image (default: the host's) |

A project directory is refused: unlike `sbom` and `audit`, `notices`
needs the image's files.

```sh check=exit:1
cp -r examples/python-hello /tmp/notices-demo
ashrigg notices /tmp/notices-demo 2>&1
```

```text
Error: `notices` reads the licence files in an image, and /tmp/notices-demo is a project: build it, then `ashrigg notices <layout>`
```

## Clean up

```sh
ashrigg rmi alpine:3.21
rm -rf /tmp/notices-demo
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `` `notices` is a paid feature of Ashrigg (`notices`, …) `` | No licence, or one without `notices`: install one with `ashrigg license install FILE`, or set `ASHRIGG_LICENSE`. |
| `` `notices` reads the licence files in an image, and … is a project: build it, then `ashrigg notices <layout>` `` | Build the project (`ashrigg build`), then run `notices` on its layout or image. |
| ``No OCI layout or image named …: build the image first, or name one `ashrigg images` lists (`ashrigg pull` fetches one)`` | No image built in the current directory, or no image by that name: build, pull, or name a layout. |

`ashrigg bundle` (paid, `export`) writes the notices into a customer
bundle beside both SBOMs and the vulnerability report.

Related: [Use the paid commands](../sbom-and-audit.md#use-the-paid-commands),
[`ashrigg sbom`](sbom.md), [`ashrigg license`](license.md).
