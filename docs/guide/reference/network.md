# `ashrigg network`: networks containers share

Containers on the same user-defined network reach each other by name, as
on Docker's bridge networks. No daemon or service needs to run.

```sh
ashrigg network create app-net
ashrigg run -d --name web --network app-net alpine:3.21 sleep 300
ashrigg run --rm --network app-net alpine:3.21 ping -c 1 web
```

```text
…
web
…
--- web ping statistics ---
1 packets transmitted, 1 packets received, 0% packet loss
…
```

`network create` prints the new network's ID, `run -d` the container's
name, and the second container finds `web` by its name.

## Create a network

```sh
ashrigg network create --subnet 10.89.5.0/24 --internal backend
```

```text
…
```

It prints the network's 64-digit ID. Without `--subnet`, each network
gets the next free `10.89.N.0/24`.

| Option | What it does |
| :--- | :--- |
| `-d, --driver <DRIVER>` | Only bridge (Docker's default) |
| `--internal` | No outbound access, members only |
| `--ipv6` | IPv6 between members (no outbound IPv6) |
| `--label <LABEL>` | KEY=VALUE |
| `-o, --opt <OPT>` | The driver's options, KEY=VALUE |
| `--subnet <SUBNET>` | The network's subnet (one IPv4, one IPv6) |
| `--gateway <GATEWAY>` | Its gateway, in the subnet |
| `--ip-range <IP_RANGE>` | The part of the subnet containers are given addresses from |
| `--aux-address <AUX_ADDRESS>` | Addresses kept out of the range, NAME=IP |
| `--ipam-driver <IPAM_DRIVER>` | Only `default` |
| `--attachable` | Swarm's; taken, every network is attachable |
| `--scope <SCOPE>` | Only `local` |

The `bridge` driver is the only one: another is refused with
`The network driver "overlay" is not supported by Ashrigg (bridge is)`.

## List networks

```sh
ashrigg network ls
```

```text
NETWORK ID     NAME      DRIVER    SCOPE
…
```

`bridge`, `host` and `none` are always there, as in Docker.

| Option | What it does |
| :--- | :--- |
| `-f, --filter <FILTER>` | Docker's filters: name=, id=, driver=, label=, type=custom\|builtin, dangling= |
| `--format <FORMAT>` | `table TEMPLATE`, `json` or a Go template for each network |
| `--no-trunc` | Whole IDs |
| `-q, --quiet` | Only the IDs |

## Show a network's details

```sh
ashrigg network inspect -f '{{.Name}} {{.Driver}} {{.Internal}}' backend
```

```text
backend bridge true
```

Without `-f`, it prints Docker's JSON: `IPAM.Config` holds the subnet and
gateway, `Containers` the members.

| Option | What it does |
| :--- | :--- |
| `-f, --format <FORMAT>` | A Go template for each network |
| `-v, --verbose` | Swarm's; taken |

`-f` takes `{{.Field}}`, `{{json .Field}}`, `{{index .Field KEY}}` and
`{{range .Field}}…{{end}}`; other template actions (`if`) are refused.

## Connect a container that is already running

```sh
ashrigg network connect --alias api backend web
ashrigg run --rm --network backend alpine:3.21 ping -c 1 api
```

```text
…
1 packets transmitted, 1 packets received, 0% packet loss
…
```

`connect` works on a running or a stopped container; the container gets
an address on the network and every alias you give it.

| Option | What it does |
| :--- | :--- |
| `--alias <ALIAS>` | Another name it is reached by there |
| `--ip <IP>` | Its IPv4 address there (a network with --subnet) |
| `--ip6 <IP6>` | Its IPv6 address there |
| `--link <LINK>` | NAME[:ALIAS], another container's name as this one sees it |
| `--link-local-ip <LINK_LOCAL_IP>` | Not applied (no link-local addresses); warned |
| `--driver-opt <DRIVER_OPT>` | Not applied; warned |

## Disconnect a container

```sh
ashrigg network disconnect backend web
```

| Option | What it does |
| :--- | :--- |
| `-f, --force` | Taken, as Docker's |

## Remove networks

```sh
ashrigg rm -f web
ashrigg network rm app-net backend
```

```text
web
app-net
backend
```

`network rm` prints each network it removed. `network prune -f` removes
every user-defined network no running container is on.

| Option | What it does |
| :--- | :--- |
| `-f, --force` | No error for a network that does not exist |

`network prune`:

| Option | What it does |
| :--- | :--- |
| `--filter <FILTER>` | label=KEY[=VALUE] or label!=… |
| `-f, --force` | Without asking first |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `network app-net has active endpoints (web)` | A running container is on it: stop or remove the container first (`ashrigg rm -f web`), or `network disconnect` it. |
| `network nosuch not found` | No network has that name or ID: `ashrigg network ls` lists them. `rm -f` skips it silently. |
| `bridge is a pre-defined network and cannot be removed` | `bridge`, `host` and `none` always exist. |
| `--format takes {{.Field}}, {{json .Field}}, {{index .Field KEY}} and {{range .Field}}…{{end}}, not …` | Write the template with those four forms only, or use `jq` on the JSON. |

Related: [`ashrigg run`](../run.md) (`--network`), [Compose](../compose.md),
which makes a network per project.
