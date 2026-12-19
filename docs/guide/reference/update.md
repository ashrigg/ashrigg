# `ashrigg update`: change a container's limits

`update` changes a container's memory, CPU and process limits and its
restart policy, as `docker update` does. No daemon or service needs to run.

```sh
ashrigg run -d --name web --memory 64m alpine:3.21 sleep 300
ashrigg update --memory 128m --pids-limit 100 web
ashrigg inspect -f '{{.HostConfig.Memory}} {{.HostConfig.PidsLimit}}' web
```

```text
…
web
web
134217728 100
```

`run -d` and `update` print the container's name. `web` started with a
limit, so it has a cgroup of its own, and the new limits apply to it at
once.

## When the new limits apply

```sh
ashrigg run -d --name worker alpine:3.21 sleep 300
ashrigg update --memory 256m worker
```

```text
worker
worker
```

`worker` started with no limit (no `--memory`, `--cpus` or `--cpu-shares`),
so it runs without a cgroup of its own. `update` records the limits and
warns on stderr:

```text
warning: worker runs without a cgroup of its own (it was started with no limit such as --memory, --cpus or --cpu-shares): the new limits apply from its next start
```

They apply when it is started again (`ashrigg restart worker`). A stopped
container's apply from its next start too.

| Argument | What it does |
| :--- | :--- |
| `<NAMES>...` | The containers' names or IDs |

| Option | What it does |
| :--- | :--- |
| `-m, --memory <BYTES>` | Memory limit (6m at least) |
| `--memory-swap <BYTES>` | Memory plus swap (-1: unlimited swap) |
| `--memory-reservation <BYTES>` | Memory soft limit (cgroup v2's memory.low) |
| `--cpus <CPUS>` | Number of CPUs (1.5) |
| `-c, --cpu-shares <CPU_SHARES>` | CPU weight relative to others (1024) |
| `--cpu-period <CPU_PERIOD>` | CFS period in microseconds |
| `--cpu-quota <CPU_QUOTA>` | CFS quota in microseconds (-1: none) |
| `--cpu-rt-period <CPU_RT_PERIOD>` | Refused, as Docker refuses it on cgroup v2 |
| `--cpu-rt-runtime <CPU_RT_RUNTIME>` | Refused, as Docker refuses it on cgroup v2 |
| `--cpuset-cpus <CPUSET_CPUS>` | CPUs to run on (0-3, 0,1) |
| `--cpuset-mems <CPUSET_MEMS>` | Memory nodes to use (0-3, 0,1) |
| `--pids-limit <PIDS_LIMIT>` | Process limit (-1: none) |
| `--blkio-weight <BLKIO_WEIGHT>` | Block I/O weight, 10 to 1000 (0: none) |
| `--restart <RESTART>` | Restart policy: no, always, unless-stopped, on-failure[:N] |

Sizes take Docker's suffixes (`b`, `k`, `m`, `g`). Each name is updated in
turn; one that fails is named on stderr, the others are still updated, and
the command exits with 1.

## Change the restart policy

```sh
ashrigg update --restart on-failure:3 web
ashrigg inspect -f '{{.HostConfig.RestartPolicy.Name}} {{.HostConfig.RestartPolicy.MaximumRetryCount}}' web
```

```text
web
on-failure 3
```

```sh
ashrigg rm -f web worker
```

```text
web
worker
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``You must provide one or more flags when using this command (as `docker update`)`` | Give at least one limit or `--restart`. |
| `Minimum memory limit allowed is 6MB` | Give `--memory 6m` or more. |
| `--memory-swap 67108864: Minimum memoryswap limit should be larger than memory limit (--memory 134217728 bytes)` | `--memory-swap` counts memory and swap together: give at least as much as `--memory`, or `-1`. |
| `invalid restart policy 'sometimes': no, always, unless-stopped or on-failure[:N]` | Use one of those policies. |
| `--cpus abc: not a number (1.5)` | Give a number of CPUs, a fraction if you like. |
| `--cpu-rt-period: realtime CPU time is a cgroup v1 setting; cgroup v2 has none, and Docker refuses it there too` | Leave the flag out. |
| `No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them. |

Errors about one container start with `Error response from daemon:`, as
the `docker` CLI's do, though no daemon runs.

Related: [Limit memory and CPU](../run.md#limit-memory-and-cpu),
[restart policies](../run.md#restart-a-container-when-it-ends),
[`ashrigg stats`](stats.md).
