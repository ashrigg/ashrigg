# `ashrigg events`: what happened to containers

`events` lists containers' events: each one created, started, ended
(`die`) and removed (`destroy`), with Docker's lines and filters. No daemon
or service needs to run: the events come from the containers' own files.

```sh
ashrigg run -d --name job alpine:3.21 sh -c 'sleep 1; exit 3'
ashrigg events --since 1m --until "$(( $(date +%s) + 3 ))" --filter container=job
```

```text
job
…Z container create … (image=alpine:3.21, name=job)
…Z container start … (image=alpine:3.21, name=job)
…Z container die … (exitCode=3, image=alpine:3.21, name=job)
```

`--since 1m` replays the last minute; then `events` follows new events as
they come (it looks every 200 ms) until the `--until` time, here three
seconds from now in Unix seconds. Without `--until` it follows until
Ctrl-C. Each line is the time, the type, the action, the container's ID,
and its attributes.

| Option | What it does |
| :--- | :--- |
| `--since <SINCE>` | Replay from this time: a duration back (10m), RFC 3339 or Unix seconds |
| `--until <UNTIL>` | Stop at this time (default: follow until Ctrl-C) |
| `-f, --filter <KEY=VALUE>` | KEY=VALUE, as Docker's: type, event, container, image, label (repeatable) |
| `--format <FORMAT>` | Go template text instead, as Docker's: `{{json .}}`, `{{.Action}}` |

## Replay what already happened

```sh
ashrigg rm job
ashrigg events --since 10m --until 0s --filter event=die --filter event=destroy --format '{{.Action}} {{.Actor.Attributes.name}}'
```

```text
job
die job
destroy job
```

`--until 0s` (no time back from now) ends the command once the replay is
done. A removed container's events are kept in the store, so they replay
after it has gone. What the files can prove is replayed: each container's
creation, its last start and its last exit; a container started several
times replays only its latest run.

An event must pass every filter key given; for a key given more than once,
any of its values will do, except `label`, where every one must match.
`container=` takes a name or the start of an ID, `image=` an image's name
with or without its tag, `label=KEY` or `label=KEY=VALUE` a container's
label.

`--format` takes Docker's fields: `.Type`, `.Action`, `.Actor.ID`,
`.Actor.Attributes.name` (and `image`, `exitCode`, the labels), `.time`
and `.timeNano`; `{{json .}}` prints each event as one line of JSON.

## How events differ from Docker's

`ashrigg events` reports containers only. The API service's own pulls,
volumes and networks give image, volume and network events to its clients
(`docker events` through [the service](../api-service.md)), not to this
command.

A container's events are `create`, `start`, `die`, `destroy` and, for a
container with a health check, `health_status: healthy` or
`health_status: unhealthy` when its state changes (`--filter
event=health_status` matches both, as Docker's). `kill`, `stop`,
`restart`, `pause`, `unpause` and `exec_create`, `exec_start` and
`exec_die` come only through the API service, for the requests it
handled; `ashrigg stop` or `ashrigg pause` give none of them here.

Renaming a container shows, while `events` follows, as the old name's
`die` and `destroy` and the new name's `create` and `start`, not as
Docker's `rename`.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `"tomorrow" is not a time: give a duration back from now (10m, 1h30m), RFC 3339 (2026-11-18T03:00:00Z) or Unix seconds` | Write `--since` and `--until` in one of those forms. |
| `bad format of filter (expected name=value): job` | Write each filter as KEY=VALUE: `--filter container=job`. |
| `invalid filter 'colour'` | Use one of the keys above: type, event, container, image, label. |

Related: [`ashrigg ps`](ps.md), [`ashrigg logs`](logs.md),
[`ashrigg run`](../run.md).
