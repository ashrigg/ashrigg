# `ashrigg version`: which Ashrigg this is

`ashrigg version` prints Ashrigg's version, the platform it runs on and
the Docker API version its API service answers, as `docker version` shows
its client.

```sh
ashrigg version
```

```text
Ashrigg:
 Version:      …
…
 OS/Arch:      linux/…
 API version:  … (`ashrigg system service`)
```

`ashrigg --version` prints one line, for scripts:

```sh
ashrigg --version
```

```text
ashrigg …
```

A release build also prints ` Built:` and its build date, on the line
after the version. There is no `Server:` section, as there is no daemon: the API
version is what `ashrigg system service` answers when a Docker client
talks to it.

## Check for a newer release

```text
$ ashrigg version --check
A newer release is out: 1.1.0 (2027-01-15). See https://ashrigg.com/download
```

`--check` makes one request, for `https://ashrigg.com/releases/ashrigg.json`,
and prints whether a newer release is out and any security advisory
that affects your version. Otherwise it prints `This is the latest
release`. `ASHRIGG_RELEASES_URL` names a mirror of that file. No other
command ever asks: Ashrigg contacts nothing about updates on its own.

A release build more than 90 days old prints one line on stderr with
each command, offline, pointing to `https://ashrigg.com/download`.
`--no-age-warning` or `ASHRIGG_NO_AGE_WARNING=1` turns it off.

Related: [Install](../install.md), [`ashrigg doctor`](doctor.md), which
checks what the host has for each command.
