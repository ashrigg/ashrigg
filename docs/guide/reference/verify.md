# `ashrigg verify`: check an image against its provenance or a signature

`ashrigg verify` checks a pushed image against the provenance that
`push --provenance` attached to it: a statement must name each platform's
image. With `--project`, the project's files and lockfiles must hash as
recorded; with `--rebuild`, the project must build to the same digests.

```sh check=registry
cp -r examples/python-hello "$GUIDE_TMP/app"
cd "$GUIDE_TMP"
ashrigg push ghcr.io/my-org/app:1 app --provenance > /dev/null
ashrigg verify ghcr.io/my-org/app:1 --project app
```

```text
[verify] linux/amd64 sha256:…: statement by ashrigg/1.0.0
[verify] app: the project tree and its 2 lockfiles hash as recorded
[verify] …/app:1: verified
```

`push REF PROJECT --provenance` builds the project, pushes it and attaches
the statement [`provenance`](provenance.md) prints. The statements aren't
signed, so without `--rebuild` this checks that the image and its record
agree, not who made them.

## Rebuild and compare

```sh check=registry
cd "$GUIDE_TMP" && ashrigg verify ghcr.io/my-org/app:1 --project app --rebuild
```

```text
…
[verify] linux/amd64: rebuilt to the same digest
[verify] …/app:1: verified
```

## Check a signed file or statement

With `--key`, or a keyless identity, `verify` checks a Sigstore bundle
instead, as `cosign verify-blob` and `cosign verify-attestation` do: its
signature, and that it's about the file named, the `--digest` given, or
the image whose attached bundles `--image` reads.

```sh skip=needs a signed file and its key
ashrigg verify --key key.pub --bundle notices.txt.sigstore.json notices.txt
ashrigg verify --image ghcr.io/my-org/app:1 --type spdxjson --certificate-identity you@example.com --certificate-oidc-issuer https://accounts.google.com
```

Both checks, with a key and keyless, are free. [`attest`](attest.md) makes
the signed statements.

## Options

| Argument | What it does |
| :--- | :--- |
| `[REFERENCE]` | The image, such as `ghcr.io/org/app:v1` or `…@sha256:…`; with `--key` or a keyless identity, the file the signed statement is about |

| Option | What it does |
| :--- | :--- |
| `--project <PROJECT>` | The project to compare with the recorded inputs |
| `--rebuild` | Also rebuild the project and compare the digests |
| `--key <KEY>` | The public key file (PEM), or a key in Azure Key Vault (`azurekms://VAULT/KEY[/VERSION]`) |
| `--certificate-identity <IDENTITY>` | Keyless: the identity that must have signed (the certificate's email or URI) |
| `--certificate-identity-regexp <REGEX>` | Keyless: a regular expression the identity must match |
| `--certificate-oidc-issuer <URL>` | Keyless: the OIDC issuer of that identity, such as `https://token.actions.githubusercontent.com` |
| `--trusted-root <FILE>` | Keyless: Sigstore's `trusted_root.json`, checked offline |
| `--tuf-url <URL>` | Keyless: a TUF repository whose `trusted_root.json` is the trusted root |
| `--tuf-root <FILE>` | The TUF repository's `root.json` that trust starts from |
| `--bundle <FILE>` | The bundle (not with `--image`, which reads the attached ones) |
| `--type <TYPE>` | The predicate type the statement must have: `spdxjson`, `cyclonedx`, `vuln` or `openvex` |
| `--digest <DIGEST>` | What the statement is about, by its digest (`sha256:HEX`), instead of a file |
| `--image <REFERENCE>` | The bundles attached to this image in its registry, each checked against the manifest it's attached to |
| `--timestamp-certificate-chain <FILE>` | Also check the bundle's RFC 3161 timestamp against this authority's certificates (PEM) |
| `--key-retired <DATE>` | The key was retired on this date: the bundle's timestamp must be earlier |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `REF does not verify: … no provenance statement names it` | The image was pushed without `--provenance` (a plain `push`, or `rebase`). Push it again with `ashrigg push REF PROJECT --provenance`. |
| `REF does not verify: the project tree differs (recorded …, here …)` | A file of the project was changed, added or removed since the build. Check out the commit the image was built from. |
| `REF is not in the registry` | No image has that name: check the reference, and log in where the registry needs it ([`login`](login.md)). |
| `verify checks a pushed image against its provenance, named by its reference …; PATH is a local path` | `verify` reads a registry. `ashrigg check --layout PATH` checks a built layout's blobs. |
| `--provenance records the build's inputs, so it needs the project directory …` | From `push`: give the project, `ashrigg push REF PROJECT --provenance`. |

Related: [SBOM and audit](../sbom-and-audit.md),
[`provenance`](provenance.md), [`push`](push.md).
