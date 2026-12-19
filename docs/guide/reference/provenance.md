# `ashrigg provenance`: what an image was built from

`ashrigg provenance` prints the build provenance of an image Ashrigg
built: an in-toto statement (SLSA Provenance v1) that names the image by
digest, and the build's inputs by hash: the base by digest, the project
tree, the lockfiles, the Git commit and the `ashrigg` binary.

```sh
cp -r examples/python-hello "$GUIDE_TMP/app"
cd "$GUIDE_TMP" && ashrigg build app -o app-layout > /dev/null
ashrigg provenance app-layout --project app
```

```text
{
  "_type": "https://in-toto.io/Statement/v1",
  "predicate": {
    "buildDefinition": {
…
      "resolvedDependencies": [
        {
          "digest": {
            "sha256": "…"
          },
          "name": "base",
          "uri": "pkg:oci/python@sha256%3A…?repository_url=docker.io/library/python"
        },
…
          "name": "requirements.txt"
        }
      ]
    },
    "runDetails": {
      "builder": {
        "id": "ashrigg/1.0.0"
      }
    }
  },
  "predicateType": "https://slsa.dev/provenance/v1",
  "subject": [
    {
      "digest": {
        "sha256": "…"
      },
      "name": "ashrigg-app:latest"
    }
  ]
}
```

`resolvedDependencies` lists each input: the base image by digest, the
project's files (`project`), `ashrigg.yaml` and each lockfile by their
SHA-256, and the Git commit where the project is in a repository. The
`subject` is the image. `--name` sets its name, which is otherwise the
layout's tag.

The statement isn't signed. `ashrigg push --provenance` attaches it to
the pushed image, and [`verify`](verify.md) checks an image against it.
To sign a statement, see [`attest`](attest.md).

## Write it to a file

```sh
cd "$GUIDE_TMP" && ashrigg provenance app-layout --project app -o provenance.json
```

## Options

| Argument | What it does |
| :--- | :--- |
| `[LAYOUT]` | The image's OCI layout [default: .ashrigg/oci-layout] |

| Option | What it does |
| :--- | :--- |
| `--project <PROJECT>` | The project the layout was built from [default: .] |
| `--name <NAME>` | The subject's name (default: the layout's tag) |
| `-o, --output <OUTPUT>` | Write the statement here instead of stdout |
| `--platform <PLATFORM>` | Of a multi-platform layout, this platform's image (default: the host's) |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `DIR is not an OCI layout (it has no oci-layout file) …` | Name the directory `ashrigg build -o DIR` wrote. Without `-o`, the build wrote `.ashrigg/oci-layout` in the directory it ran in. |

Related: [SBOM and audit](../sbom-and-audit.md), [`verify`](verify.md),
[`push`](push.md).
