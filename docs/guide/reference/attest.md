# `ashrigg attest`: sign a statement about a file

`ashrigg attest` signs a document, such as an SBOM, as a statement about
a file: an in-toto statement in a Sigstore bundle, the form `cosign
attest-blob --bundle` writes. Nothing is sent anywhere: there is no
transparency log. It is paid: it needs a licence that grants `sign`
([`ashrigg license`](license.md)).

```sh check=exit:1
ashrigg pull -q alpine:3.21
mkdir -p /tmp/attest-demo
ashrigg save -o /tmp/attest-demo/app.tar alpine:3.21
ashrigg sbom alpine:3.21 -o /tmp/attest-demo/app.spdx.json
ashrigg attest --key cosign.key --type spdxjson --predicate /tmp/attest-demo/app.spdx.json /tmp/attest-demo/app.tar 2>&1
```

```text
docker.io/library/alpine:3.21
[save] docker.io/library/alpine:3.21 -> /tmp/attest-demo/app.tar
Error: `attest` is a paid feature of Ashrigg (`sign`, …): install a licence with `ashrigg license install FILE`, or set ASHRIGG_LICENSE (the file, or its content); the rest of Ashrigg needs none
```

Without a licence, `attest` stops before it reads the key. With one, and
a key pair from `cosign generate-key-pair`:

```sh skip=needs a licence that grants sign, and a cosign key pair
cd /tmp/attest-demo
COSIGN_PASSWORD=demo cosign generate-key-pair
ASHRIGG_INSPECT_KEY_PASSWORD=demo ashrigg attest --key cosign.key --type spdxjson --predicate app.spdx.json app.tar -o app.sigstore.json
```

`attest` prints nothing when it succeeds: the bundle is in
`app.sigstore.json` (without `-o`, on standard output).

## Check a signed statement

`ashrigg verify` checks the bundle with the public key, and that it is
about the file you name:

```sh skip=needs the bundle and key pair made above
ashrigg verify --key cosign.pub --bundle app.sigstore.json app.tar
```

```text
[verify] app.sigstore.json: a statement of https://spdx.dev/Document about app.tar, signed with the key: verified
```

cosign checks it too, with no transparency log:

```sh skip=needs the bundle and key pair made above, and cosign
cosign verify-blob-attestation --key cosign.pub --insecure-ignore-tlog --bundle app.sigstore.json --type spdxjson app.tar
```

```text
…
Verified OK
```

To attach signed statements to an image in its registry, see
[`ashrigg sbom attach`](sbom.md).

## Options

| Argument | What it does |
| :--- | :--- |
| `<SUBJECT>` | The file the statement is about |

| Option | What it does |
| :--- | :--- |
| `--key <KEY>` | The private key file (Ashrigg Inspect's or cosign's, which `cosign generate-key-pair` makes; its password in `ASHRIGG_INSPECT_KEY_PASSWORD`), or a key in Azure Key Vault: `azurekms://VAULT/KEY[/VERSION]` |
| `--type <TYPE>` | The predicate's type, by cosign's names: `spdxjson` (SPDX JSON), `cyclonedx` (CycloneDX JSON), `vuln` (a vulnerability report, cosign's `vuln/v1`), `openvex` (OpenVEX) |
| `--predicate <FILE>` | The document (JSON): an SBOM, a vulnerability report or an OpenVEX document |
| `-o, --output <FILE>` | Write the bundle here (default: standard output) |

```sh
ashrigg rmi alpine:3.21
rm -rf /tmp/attest-demo
```

```text
…
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `` `attest` is a paid feature of Ashrigg (`sign`, …) `` | No licence, or one without `sign`: install one with `ashrigg license install FILE`, or set `ASHRIGG_LICENSE`. |
| `Set ASHRIGG_INSPECT_KEY_PASSWORD to the password of the key … (it may be empty)` | The key is encrypted: set the variable to its password. |
| `Cannot use the key …` then `Wrong password (or the key file is damaged)` | `ASHRIGG_INSPECT_KEY_PASSWORD` isn't the key's password. |
| ``Cannot use the key …`` then ``Not an encrypted private key file (… as `cosign generate-key-pair` writes)`` | `--key` names something else, such as the public key: name the private key. |
| `… does not verify: The statement is not about sha256:… (the fingerprint of what you gave)` | `verify`: the file changed since it was signed, or it's another file. |
| `… does not verify: No signature in the bundle verifies with the key` | `verify`: the bundle was signed with another key. |

Related: [`ashrigg sbom`](sbom.md), [`ashrigg verify`](../sbom-and-audit.md),
[Use the paid commands](../sbom-and-audit.md#use-the-paid-commands).
