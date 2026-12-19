# `ashrigg context`: Docker's contexts, for scripts that ask

Ashrigg runs containers itself, with no engine to point at, so it has one
context, `default`. `context ls`, `show`, `inspect` and `use default`
answer as Docker's do, so scripts that check the context keep working.

```sh
ashrigg context ls
```

```text
NAME        DESCRIPTION                  DOCKER ENDPOINT   ERROR
default *   Ashrigg itself (no engine)                     
```

The `*` marks the current context, as in Docker.

| Option | What it does |
| :--- | :--- |
| `-q, --quiet` | Only the names |
| `--format <FORMAT>` | Go template text instead, as Docker's: `{{.Name}}`, or `json` |

```sh
ashrigg context ls --format json
```

```text
{"Current":true,"Description":"Ashrigg itself (no engine)","DockerEndpoint":"","Error":"","Name":"default"}
```

## Show the current context

```sh
ashrigg context show
```

```text
default
```

## Show a context's details

```sh
ashrigg context inspect default
```

```text
[
  {
    "Endpoints": {},
    "Metadata": {},
    "Name": "default",
    "Storage": {
      "MetadataPath": "<IN MEMORY>",
      "TLSPath": "<IN MEMORY>"
    },
    "TLSMaterial": {}
  }
]
```

Without a name it shows `default`. It takes no options.

## Use a context

```sh
ashrigg context use default
```

```text
default
```

It prints `default`, and `Current context is now "default"` on standard
error. Any other name is refused.

`context create`, `update`, `rm`, `import` and `export` don't exist: there
is no other engine to make a context for.

## Errors

| Message | Cause and fix |
| :--- | :--- |
| ``context "other" does not exist: Ashrigg's only context is `default` (it runs containers itself, with no engine to point at)`` | `use` and `inspect` take only `default`. To reach a remote Docker engine, use Docker's own CLI there. |
| `error: unrecognized subcommand 'create'` | Contexts can't be made; see above. |

Related: [When to keep Docker](../when-to-keep-docker.md),
[The API service](../api-service.md).
