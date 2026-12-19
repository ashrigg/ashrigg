# `ashrigg port`: where a container's ports are published

`port` lists the host addresses a container's ports are published on, or
the addresses of one port. No daemon or service needs to run.

```sh
ashrigg run -d --name web -p 8086:80 -p 8053:53/udp alpine:3.21 sleep 300
ashrigg port web
```

```text
…
web
53/udp -> 127.0.0.1:8053
80/tcp -> 127.0.0.1:8086
```

`run -d` prints the container's name; `port` prints one line per published
port, in port order. `-p` publishes on the host's 127.0.0.1 unless it names
an address (`-p 0.0.0.0:8086:80`), where Docker's publishes on every
address.

## Show one port

```sh
ashrigg port web 80
ashrigg port web 53/udp
```

```text
127.0.0.1:8086
127.0.0.1:8053
```

With a port, only its host addresses are printed, one a line (an IPv6
address in brackets).

| Argument | What it does |
| :--- | :--- |
| `<CONTAINER>` | The container's name or ID |
| `[PORT]` | PORT[/PROTO]: `tcp` (the default), `udp` or `sctp` |

A container with no published ports prints nothing.

```sh
ashrigg rm -f web
```

```text
web
```

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `No public port '8080/tcp' published for web` | The container doesn't publish that port (or not with that protocol): `ashrigg port web` lists what it does. A container that has stopped publishes none. |
| `Invalid port "90000/tcp": a port number, with /tcp, /udp or /sctp` | Give a port number (up to 65535), with an optional protocol. |
| `No such container: nosuch` | No container has that name or ID: `ashrigg ps -a` lists them. |

Related: [`ashrigg run`](../run.md) (`-p`, `-P`), [`ashrigg ps`](ps.md),
whose PORTS column shows the same.
