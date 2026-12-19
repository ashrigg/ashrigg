# `ashrigg license`: show, install or remove your licence

Only Ashrigg's paid commands read a licence: `notices`, `check --policy`,
`bundle`, `attest`, `sbom attach`, `recheck`, `cluster`,
`push --k8s-snapshot`, `db export` and `db import`, and `audit`'s licence
and base policies. Every other command works without one. The licence is
checked offline.

```sh
ashrigg license
```

```text
no licence (…/ashrigg/license.json does not exist, ASHRIGG_LICENSE is not set): every free command works without one
```

`ashrigg license` alone is `ashrigg license status`. It always exits 0,
whatever the licence's state.

## Show the licence

```sh
ashrigg license status --json
```

```text
{
  "path": "…/ashrigg/license.json",
  "state": "none"
}
```

With a licence, `status` prints who it is for, what it grants and until
when:

```sh skip=needs a licence
ashrigg license status
```

```text
licence /home/me/.config/ashrigg/license.json (Ashrigg (notices, policy, export, recheck, sign, sweep, db-transfer, cluster; 1 cluster))
  licensee: Example Ltd
  id: L-1
  issued: 2026-11-01
  expires: 2027-10-31
  grants: notices, policy, export, recheck, sign, sweep, db-transfer, cluster
```

A `not granted:` line lists the paid features the licence lacks, and a
`warning:` line comes near or after its expiry. In JSON, `state` is
`none`, `valid` or `invalid`; a valid one adds `license` (its fields) and
`features`, an invalid one `reason`.

| Option | What it does |
| :--- | :--- |
| `--json` | As JSON, for scripts |

The licence is read from `ASHRIGG_LICENSE` when it is set (the licence
file's path, or its content for a CI secret, as it is or in base64 for
a masked variable such as GitLab's), else from
`ashrigg/license.json` in your configuration directory
(`$XDG_CONFIG_HOME`, else `~/.config`; `%APPDATA%` on Windows).

## Install a licence

```sh skip=needs a licence file
ashrigg license install license.json
```

```text
installed /home/me/.config/ashrigg/license.json
licence /home/me/.config/ashrigg/license.json (Ashrigg (…))
…
```

`install` checks the file first, and installs nothing if it isn't a valid
licence:

```sh check=exit:1
echo '{}' > "$GUIDE_TMP/not-a-licence.json"
ashrigg license install "$GUIDE_TMP/not-a-licence.json" 2>&1
```

```text
Error: …/not-a-licence.json is not a licence this Ashrigg takes: The license is not a license file (JSON with payload, key and signature): missing field `payload` at line 1 column 2; nothing was installed
```

The installed file is readable by you only. With
`ASHRIGG_LICENSE` set, `install` warns that the variable is read first.

## When a licence expires

Paid commands warn from 30 days before a licence's expiry date (7 for a
trial). After it, a paid licence keeps working for 14 days' grace, with a warning
on each paid command:

```text
warning: The license L-1 expired on 2026-12-01; paid features stop after 2026-12-15: renew it
```

A trial has no grace. After the grace, paid commands refuse, and say what
to do:

```text
Error: `notices` is a paid feature of Ashrigg (`notices`), and the licence /home/me/.config/ashrigg/license.json has expired: a renewed licence goes in with `ashrigg license install FILE` (support@ashrigg.com if you have none); the rest of Ashrigg needs none

Caused by:
    The license L-1 expired on 2026-12-01; paid features stopped after 2026-12-15 (14 days' grace)
```

Every free command carries on as before. Ashrigg Cluster on a cluster of
up to 5 nodes carries on under its free allowance, with a warning.

## Remove the licence

```sh skip=removes your licence
ashrigg license remove
```

```text
removed /home/me/.config/ashrigg/license.json
```

With no licence installed, it prints `no licence at …` and exits 0. It
doesn't touch `ASHRIGG_LICENSE`.

## Activate a Cluster licence

```sh skip=needs a Kubernetes cluster and a Cluster licence
ashrigg license activate
```

`activate` takes one of the clusters an Ashrigg Cluster licence covers for
the cluster `kubectl` reaches. The first use of `ashrigg cluster` past its
free allowance does this itself. `release` gives the slot back, for use on
another cluster after the licence service's cooldown.

For a site with no connection to the licence service, write a request,
take it to a machine with one, and install the answer:

```sh skip=needs a Kubernetes cluster and a Cluster licence
ashrigg license activate --request activation-request.json
ashrigg license activate --response activation-token.json
```

`license activate`:

| Option | What it does |
| :--- | :--- |
| `--request <FILE>` | Write the activation request to FILE instead, for a site with no connection to the licence service |
| `--response <FILE>` | Install the token FILE the licence service answered a request with |

`license release`:

| Option | What it does |
| :--- | :--- |
| `--request <FILE>` | Write the release request to FILE instead, for a site with no connection to the licence service |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `` `db export` is a paid feature of Ashrigg (`db-transfer`, …): install a licence with `ashrigg license install FILE`, or set ASHRIGG_LICENSE (the file, or its content); the rest of Ashrigg needs none `` | No licence is installed: install one, or set `ASHRIGG_LICENSE`. |
| `` `db export` is a paid feature of Ashrigg (`db-transfer`), and the licence … does not grant it `` | The licence lacks that feature: `ashrigg license` lists what it grants. |
| `` … is a paid feature of Ashrigg (`…`), and the licence … could not be used `` | The licence is not valid here (another product's, or changed): `ashrigg license` says why. |
| `… is not a licence this Ashrigg takes: …; nothing was installed` | The file isn't a licence, or not one for Ashrigg: check you have the file you were sent. |
| `cannot read the licence FILE` | No such file: check the path. |
| `` ASHRIGG_LICENSE is neither a licence (JSON, starting with `{`) nor a file's path: … `` | Give the variable the licence file's content (as it is, or in base64), or its path. |
| `no place for the licence: set ASHRIGG_LICENSE (HOME or APPDATA is not set)` | Set `HOME` (`APPDATA` on Windows), or use `ASHRIGG_LICENSE`. |

Related: [`ashrigg cluster`](cluster.md), [`ashrigg db`](db.md),
[SBOMs and audits](../sbom-and-audit.md).
