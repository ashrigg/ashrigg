# User guide

One page per task, in the order you are likely to need them. Every `sh`
block is meant to run as written.

Blocks that name `examples/python-hello` or `examples/c-hello` run from a
copy of the `ashrigg/ashrigg` repository, which holds those two examples,
and blocks that use `$GUIDE_TMP` write there, so set it to a scratch
directory first:

```sh skip=release-download
git clone https://github.com/ashrigg/ashrigg && cd ashrigg
export GUIDE_TMP=$(mktemp -d)
```

```sh skip=needs-an-installed-ashrigg
ashrigg doctor
```

| Task | Page |
| :--- | :--- |
| Install, build and run a first image | [Get started](getting-started.md) |
| Install Ashrigg | [Install](install.md) |
| Build an existing project, with a Dockerfile (`init`) or from its lockfiles alone | [Build an existing project](first-build.md) |
| Move a Docker and Compose project over, end to end | [Move a Docker project to Ashrigg](move-from-docker.md) |
| Run it: `run`, `-d` and `--snapshot` | [Run an image](run.md) |
| Start a service faster from a snapshot, here, on other hosts and in pods | [Start services faster with snapshots](snapshots.md) |
| Push to a registry: `login`, credentials, platforms, SBOMs | [Push an image to a registry](push.md) |
| Build behind a company mirror or proxy | [Build behind a company mirror or proxy](mirrors.md) |
| Build in CI: the Action, GitLab and other systems | [Build and push in CI](ci.md) |
| Jenkins, Azure Pipelines, CircleCI, Bitbucket Pipelines or Buildkite | [Build and push on other CI systems](ci-systems.md) |
| Deploy to Kubernetes | [Deploy to Kubernetes](kubernetes.md) |
| Deploy to Cloud Run, ECS on Fargate or Container Apps | [Deploy beyond Kubernetes](deploy.md) |
| Run a Compose project: what `compose` reads, and what it warns about or refuses | [Run a Compose project](compose.md) |
| Use Ashrigg inside a dev container, and build its image | [Use Ashrigg with dev containers](devcontainers.md) |
| List what is in an image, and check it for vulnerabilities | [List and check what is in an image](sbom-and-audit.md) |
| Fix a problem, from the message Ashrigg prints | [Fix a problem](troubleshooting.md) |
| Fix a problem with Ashrigg Cluster: the build Job, activation, capture and restore pods | [Troubleshoot Ashrigg Cluster](cluster-troubleshooting.md) |
| Find the Ashrigg command for a Docker command | [Docker commands in Ashrigg](from-docker.md) |
| Decide when Docker is still the better tool | [Decide when to keep Docker](when-to-keep-docker.md) |
| Set every `ashrigg.yaml` key, for when detection needs help | [Configure a build with ashrigg.yaml](configuration.md) |
| Which lockfile versions Ashrigg reads, and which lock files to commit | [Lockfiles Ashrigg reads and writes](lockfiles.md) |

## Build each language

From the source to a running image, with or without a Dockerfile: what
Ashrigg reads, the versions it picks, the start command, and the errors
each language's projects meet most.

| Language | Page |
| :--- | :--- |
| Python | [Python](languages/python.md) |
| Node.js, TypeScript and Bun | [Node.js](languages/nodejs.md) |
| Java and Kotlin | [Java and Kotlin](languages/java.md) |
| Go | [Go](languages/go.md) |
| Rust | [Rust](languages/rust.md) |
| C# and F# | [C# and F#](languages/dotnet.md) |
| Ruby | [Ruby](languages/ruby.md) |
| PHP | [PHP](languages/php.md) |
| C and C++ | [C and C++](languages/c-cpp.md) |
| Static sites and single-page apps | [Static sites](languages/static-sites.md) |

## Serve the Docker API without Docker

Testcontainers and other Docker API clients can run without Docker, on
Linux, Windows and macOS.

| Task | Page |
| :--- | :--- |
| Start the service and point a first client at it | [Serve the Docker API without Docker](api-service.md) |
| Run Testcontainers tests with no Docker installed | [Run Testcontainers tests without Docker](testcontainers.md) |
| Use it on Windows and macOS | [Use the Docker API service on Windows and macOS](api-service-windows-macos.md) |
| Decide who can use it, and lock it down | [Secure the Docker API service](api-service-security.md) |
| See which clients work | [Clients that work with the Docker API service](api-service-clients.md) |
| See which requests it serves | [What the Docker API service serves](api-service-endpoints.md) |
| Build and commit images through it | [Build and commit images through the Docker API service](api-service-build.md) |
| Know how it differs from Docker | [How the Docker API service differs from Docker](api-service-differences.md) |

## Look things up

| To | Read |
| :--- | :--- |
| Look up a command: every option, its output and its errors | [Command reference](reference/README.md) |
| Find what a word means | [Glossary](glossary.md) |
| Point an AI assistant at the guide: every page, one line each | [llms.txt](llms.txt) |
