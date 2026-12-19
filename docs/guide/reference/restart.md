# `ashrigg restart`: stop and start containers again

`restart` stops each container that runs (as `ashrigg stop` does), then
runs it again with the command line it was started with, as `docker
restart` does. A container that has ended is just started. Its files and
its log carry on.

```sh
ashrigg run -d --name web alpine:3.21 sh -c 'echo started >> /runs; wc -l < /runs; sleep 300'
ashrigg restart -t 2 web
sleep 1
ashrigg logs web
```

```text
web
web
1
2
```

The second run finds `/runs` as the first left it: a container keeps
what it wrote until `ashrigg rm`.

A container runs the image it was made from, as Docker's does: a tag
moved since (`pull`, `tag`, `load`) doesn't change what `restart`
starts, and `--pull` applied at its first start only. `ashrigg rm` it
and `run` it again for the new image. A container made from a project
directory (`run -d .`) builds the project again at each start, so an
edited project starts from its new image; `restart` says so.

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | Container names or IDs |

## Choose how it stops

| Option | What it does |
| :--- | :--- |
| `-t, --time <TIME>` | Seconds to wait after SIGTERM before SIGKILL, as Docker's (default: the container's `run --stop-timeout`, else 10) [alias: --timeout] |
| `-s, --signal <SIGNAL>` | The signal to stop with, as `stop -s` (default: the container's `--stop-signal` or the image's STOPSIGNAL, else TERM) |

The order is as for [`stop`](stop.md): `-s`, else `run --stop-signal`,
else the image's `STOPSIGNAL`, else SIGTERM, and `-t`, else
`run --stop-timeout`, else 10 seconds.

A container run in the foreground with `--name` restarts in the
background. One stopped by hand (`stop`, `kill`) with a `--restart`
policy has the policy again after `restart`.

## Clean up

```sh
ashrigg rm -f web
```

```text
web
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``No container web (`ashrigg ps -a` lists them)`` | No container has that name or ID. The other names given are still restarted, and the exit status is 1. |

When the container can't start again, `restart` prints why, as `run -d`
does, and exits with a non-zero status.

Related: [Run it in the background](../run.md#run-it-in-the-background),
[Restart a container when it ends](../run.md#restart-a-container-when-it-ends),
[`ashrigg start`](start.md), [`ashrigg stop`](stop.md).
