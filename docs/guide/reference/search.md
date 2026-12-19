# `ashrigg search`: find images on Docker Hub

`search` lists Docker Hub's repositories that match a term, with their
description, stars and whether they are official images, as
`docker search`.

```sh
ashrigg search --limit 3 alpine
```

```text
NAME           DESCRIPTION                                     STARS     OFFICIAL
alpine         A minimal Docker image based on Alpine Linux…   …
…
```

Descriptions are cut at 45 characters; `--no-trunc` shows them whole.
`[OK]` in OFFICIAL marks Docker's official images. Only Docker Hub is
searched, whatever registry you are logged in to.

| Argument | What it does |
| :--- | :--- |
| `<TERM>` | What to look for (Docker Hub only) |

| Option | What it does |
| :--- | :--- |
| `-f, --filter <FILTER>` | Only some: is-official=true\|false, is-automated=true\|false, stars=N (at least N stars) |
| `--format <FORMAT>` | Go template text instead, as Docker's: `{{.Name}}`, `table {{.Name}}\t{{.StarCount}}`, or `json` |
| `--limit <LIMIT>` | At most this many results (1 to 100) [default: 25] |
| `--no-trunc` | Whole descriptions, not cut short |

## Only official images, names only

```sh
ashrigg search -f is-official=true --limit 3 --format '{{.Name}}' alpine
```

```text
alpine
…
```

The template's fields are `Name`, `Description`, `StarCount`,
`IsOfficial` and `IsAutomated`; `--format json` prints each result as a
JSON line with those keys.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `limit must be between 1 and 100` | Give `--limit` from 1 to 100. |
| `invalid filter 'bogus'` | The filters are `is-official`, `is-automated` and `stars`. |
| `error sending request for url (https://index.docker.io/v1/search?…)` then `A host could not be reached (no network, DNS or a proxy)` | No network to Docker Hub; behind a proxy, set `HTTPS_PROXY`. |

Related: [`ashrigg pull`](pull.md), [`ashrigg images`](images.md).
