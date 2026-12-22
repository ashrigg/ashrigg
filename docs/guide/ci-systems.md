# Build and push on other CI systems

This page has a complete configuration for Jenkins, Azure Pipelines,
CircleCI, Bitbucket Pipelines and Buildkite. GitHub Actions and GitLab CI
are on [Build and push in CI](ci.md).

Each configuration does the same four things:

1. Downloads the Ashrigg binary and checks it against the release's
   `SHA256SUMS` before it runs.
2. Keeps Ashrigg's store between builds: in the system's cache, or on the
   agent's disk where the agent stays between jobs.
3. Logs in to the registry by writing a `config.json` of its own, from the
   system's secret store, in `DOCKER_CONFIG`.
4. Builds and pushes with one `ashrigg push IMAGE DIR`.

Change three values in each: `ASHRIGG_VERSION`, `ASHRIGG_DOWNLOAD` (the
address you download releases from, or your mirror of it) and
`REGISTRY`.

| System | Tested |
|---|---|
| Jenkins | yes: Jenkins 2.580.2, a Linux agent, a cold and a warm build |
| Azure Pipelines | yes: a Microsoft-hosted `ubuntu-24.04` agent, a cold and a warm run |
| CircleCI | no: the file passes CircleCI's schema |
| Bitbucket Pipelines | yes: a self-hosted Linux Shell runner, a cold and a warm run |
| Buildkite | yes: a self-hosted agent on a Linux VM, a cold and a warm build |

"No" means nobody has run that configuration yet. Passing the schema
checks the file's shape, not that a run works.

## What the agent needs

- **A Linux agent**: a VM or a machine, not a step inside an unprivileged
  container. Ashrigg's confined build steps (Python bytecode, Ruby
  extensions, `node.build`) use user namespaces, which such containers
  usually refuse.
- **No Docker, no privileged container and no root** for `build` and
  `push`.
- **On Ubuntu 23.10 and later, Ashrigg's AppArmor profile**, which allows
  its user namespaces. The hosted-agent configurations below load it with
  the agent's passwordless `sudo`. Without it, confined steps fail and say
  so. See [Install Ashrigg](install.md).

To keep the store on agents that start empty, use the system's cache (as
below) or the shared layer cache in your registry
(`ASHRIGG_LAYER_CACHE`, [Build and push in CI](ci.md#use-another-ci-system)).

## Jenkins

Save as `Jenkinsfile`. It needs a Linux agent labelled `ashrigg` that runs
jobs as an ordinary user, `curl` and `sha256sum`, and a "Username with
password" credential `registry-credentials` for `REGISTRY`. The store
stays on the agent between builds, so no cache plugin is needed.

```groovy
pipeline {
    agent { label 'ashrigg' }
    environment {
        ASHRIGG_VERSION = 'v1.0.1'
        ASHRIGG_DOWNLOAD = 'https://github.com/ashrigg/ashrigg/releases/download'
        REGISTRY = 'registry.example.com'
        IMAGE = "${REGISTRY}/team/app:${env.GIT_COMMIT}"
        // Ashrigg's store is ~/.cache/ashrigg (or ASHRIGG_CACHE): kept
        // between builds on this agent.
    }
    stages {
        stage('Install Ashrigg') {
            steps {
                sh '''
                    set -eu
                    bin="$HOME/.local/ashrigg/$ASHRIGG_VERSION"
                    if [ ! -x "$bin/ashrigg" ]; then
                        tmp=$(mktemp -d)
                        curl -fsSL -o "$tmp/ashrigg-linux-x86_64" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/ashrigg-linux-x86_64"
                        curl -fsSL -o "$tmp/SHA256SUMS" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/SHA256SUMS"
                        (cd "$tmp" && sha256sum -c --ignore-missing SHA256SUMS)
                        mkdir -p "$bin"
                        install -m 755 "$tmp/ashrigg-linux-x86_64" "$bin/ashrigg"
                        rm -r "$tmp"
                    fi
                    "$bin/ashrigg" --version
                '''
            }
        }
        stage('Build and push') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'registry-credentials', usernameVariable: 'REGISTRY_USER', passwordVariable: 'REGISTRY_PASSWORD')]) {
                    sh '''
                        # No trace (Jenkins runs sh with -x): the auth line below would print
                        # the base64 credential, which Jenkins masks only in part.
                        set +x -eu
                        # A private auth file for this build only; Ashrigg reads Docker's config.json.
                        export DOCKER_CONFIG="$(mktemp -d)"
                        trap 'rm -r "$DOCKER_CONFIG"' EXIT
                        auth=$(printf '%s:%s' "$REGISTRY_USER" "$REGISTRY_PASSWORD" | base64 | tr -d '\\n')
                        printf '{"auths":{"%s":{"auth":"%s"}}}\\n' "$REGISTRY" "$auth" > "$DOCKER_CONFIG/config.json"
                        "$HOME/.local/ashrigg/$ASHRIGG_VERSION/ashrigg" push "$IMAGE" .
                    '''
                }
            }
        }
    }
}
```

The push step turns off Jenkins' command trace (`set +x`): the line that
writes the credential would otherwise print it, and Jenkins masks it only
in part.

## Azure Pipelines

Save as `azure-pipelines.yml`. It needs the secret variables
`REGISTRY_USER` and `REGISTRY_PASSWORD` (a variable group or the
pipeline's settings) for `REGISTRY`. It runs on a Microsoft-hosted Ubuntu
agent, and `Cache@2` keeps the store between runs.

```yaml
trigger:
  - main

pool:
  vmImage: ubuntu-24.04

variables:
  ASHRIGG_VERSION: v1.0.1
  ASHRIGG_DOWNLOAD: https://github.com/ashrigg/ashrigg/releases/download
  REGISTRY: myregistry.azurecr.io
  IMAGE: $(REGISTRY)/team/app:$(Build.SourceVersion)
  ASHRIGG_CACHE: $(Pipeline.Workspace)/.ashrigg-cache

steps:
  - task: Cache@2
    displayName: Ashrigg's store
    inputs:
      # The lockfiles in the key: a dependency change restores the last store.
      key: 'ashrigg | "$(Agent.OS)" | "$(ASHRIGG_VERSION)" | **/*.lock, **/package-lock.json, **/go.sum, **/Cargo.lock, !**/node_modules/**'
      restoreKeys: |
        ashrigg | "$(Agent.OS)" | "$(ASHRIGG_VERSION)"
        ashrigg | "$(Agent.OS)"
      path: $(ASHRIGG_CACHE)

  - bash: |
      set -euo pipefail
      tmp=$(mktemp -d)
      curl -fsSL -o "$tmp/ashrigg-linux-x86_64" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/ashrigg-linux-x86_64"
      curl -fsSL -o "$tmp/SHA256SUMS" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/SHA256SUMS"
      curl -fsSL -o "$tmp/ashrigg.apparmor" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/ashrigg.apparmor"
      (cd "$tmp" && sha256sum -c --ignore-missing SHA256SUMS)
      sudo install -m 755 "$tmp/ashrigg-linux-x86_64" /usr/local/bin/ashrigg
      # Ubuntu 24.04 restricts user namespaces; the profile attaches to /usr/local/bin/ashrigg.
      sudo install -m 644 "$tmp/ashrigg.apparmor" /etc/apparmor.d/ashrigg
      sudo apparmor_parser -r /etc/apparmor.d/ashrigg
      ashrigg --version
    displayName: Install Ashrigg

  - bash: |
      set -euo pipefail
      export DOCKER_CONFIG="$(mktemp -d)"
      auth=$(printf '%s:%s' "$REGISTRY_USER" "$REGISTRY_PASSWORD" | base64 | tr -d '\n')
      printf '{"auths":{"%s":{"auth":"%s"}}}\n' "$REGISTRY" "$auth" > "$DOCKER_CONFIG/config.json"
      ashrigg push "$IMAGE" .
      rm -r "$DOCKER_CONFIG"
    displayName: Build and push
    env:
      # Secret variables reach a script only when mapped.
      REGISTRY_USER: $(REGISTRY_USER)
      REGISTRY_PASSWORD: $(REGISTRY_PASSWORD)
```

## CircleCI

Save as `.circleci/config.yml`. It needs `REGISTRY_USER` and
`REGISTRY_PASSWORD` in a context or the project's environment variables.
It uses the machine executor, a VM: the Docker executor runs steps in a
container, where user namespaces may be refused.

```yaml
version: 2.1

jobs:
  build-and-push:
    machine:
      image: ubuntu-2404:current
    environment:
      ASHRIGG_VERSION: v1.0.1
      ASHRIGG_DOWNLOAD: https://github.com/ashrigg/ashrigg/releases/download
      REGISTRY: registry.example.com
      ASHRIGG_CACHE: /home/circleci/.cache/ashrigg
    steps:
      - checkout
      - restore_cache:
          keys:
            # The lockfiles in the key: a dependency change restores the last store.
            - ashrigg-v1-{{ arch }}-{{ checksum "uv.lock" }}
            - ashrigg-v1-{{ arch }}-
      - run:
          name: Install Ashrigg
          command: |
            set -euo pipefail
            tmp=$(mktemp -d)
            curl -fsSL -o "$tmp/ashrigg-linux-x86_64" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/ashrigg-linux-x86_64"
            curl -fsSL -o "$tmp/SHA256SUMS" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/SHA256SUMS"
            curl -fsSL -o "$tmp/ashrigg.apparmor" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/ashrigg.apparmor"
            (cd "$tmp" && sha256sum -c --ignore-missing SHA256SUMS)
            sudo install -m 755 "$tmp/ashrigg-linux-x86_64" /usr/local/bin/ashrigg
            # Ubuntu 24.04 restricts user namespaces; the profile attaches to /usr/local/bin/ashrigg.
            sudo install -m 644 "$tmp/ashrigg.apparmor" /etc/apparmor.d/ashrigg
            sudo apparmor_parser -r /etc/apparmor.d/ashrigg
            ashrigg --version
      - run:
          name: Build and push
          command: |
            set -euo pipefail
            export DOCKER_CONFIG="$(mktemp -d)"
            auth=$(printf '%s:%s' "$REGISTRY_USER" "$REGISTRY_PASSWORD" | base64 | tr -d '\n')
            printf '{"auths":{"%s":{"auth":"%s"}}}\n' "$REGISTRY" "$auth" > "$DOCKER_CONFIG/config.json"
            ashrigg push "$REGISTRY/team/app:$CIRCLE_SHA1" .
            rm -r "$DOCKER_CONFIG"
      - save_cache:
          key: ashrigg-v1-{{ arch }}-{{ checksum "uv.lock" }}
          paths:
            - /home/circleci/.cache/ashrigg

workflows:
  build:
    jobs:
      - build-and-push
```

The cache key holds `uv.lock`'s checksum: use your project's lockfile, so a
dependency change starts from the last store rather than an empty one.

## Bitbucket Pipelines

Save as `bitbucket-pipelines.yml`. It needs the secured repository
variables `REGISTRY_USER` and `REGISTRY_PASSWORD`. Bitbucket's cloud steps
run inside a container, where user namespaces are likely refused, so this
uses a self-hosted Linux Shell runner. A build with no confined step may
work on the cloud steps too; nobody has tried it.

Run the runner as a user of its own. On a Shell runner `~` is that user's
home, so the `ashrigg` cache saves and restores whatever store that user
already has, other projects' images and containers included.

```yaml
definitions:
  caches:
    ashrigg: ~/.cache/ashrigg

pipelines:
  default:
    - step:
        name: Build and push
        runs-on:
          - self.hosted
          - linux.shell
        caches:
          - ashrigg
        script:
          - export ASHRIGG_VERSION=v1.0.1
          - export ASHRIGG_DOWNLOAD=https://github.com/ashrigg/ashrigg/releases/download
          - export REGISTRY=registry.example.com
          - |
            set -eu
            tmp=$(mktemp -d)
            curl -fsSL -o "$tmp/ashrigg-linux-x86_64" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/ashrigg-linux-x86_64"
            curl -fsSL -o "$tmp/SHA256SUMS" "$ASHRIGG_DOWNLOAD/$ASHRIGG_VERSION/SHA256SUMS"
            (cd "$tmp" && sha256sum -c --ignore-missing SHA256SUMS)
            install -m 755 "$tmp/ashrigg-linux-x86_64" "$tmp/ashrigg"
            export DOCKER_CONFIG="$(mktemp -d)"
            auth=$(printf '%s:%s' "$REGISTRY_USER" "$REGISTRY_PASSWORD" | base64 | tr -d '\n')
            printf '{"auths":{"%s":{"auth":"%s"}}}\n' "$REGISTRY" "$auth" > "$DOCKER_CONFIG/config.json"
            "$tmp/ashrigg" push "$REGISTRY/team/app:$BITBUCKET_COMMIT" .
            rm -r "$DOCKER_CONFIG" "$tmp"
```

## Buildkite

Save as `.buildkite/pipeline.yml`. It needs an agent on a Linux VM or
machine, running as an ordinary user, with `REGISTRY_USER` and
`REGISTRY_PASSWORD` from the agent's secrets (an environment hook or a
secrets plugin). The store stays on the agent between builds, so no cache
plugin is needed. `$$` is how Buildkite writes a `$` for the shell.

```yaml
env:
  ASHRIGG_VERSION: v1.0.1
  ASHRIGG_DOWNLOAD: https://github.com/ashrigg/ashrigg/releases/download
  REGISTRY: registry.example.com

steps:
  - label: ":package: Build and push"
    command: |
      set -euo pipefail
      # Ashrigg's store is ~/.cache/ashrigg (or ASHRIGG_CACHE), kept on the agent.
      bin="$$HOME/.local/ashrigg/$$ASHRIGG_VERSION"
      if [ ! -x "$$bin/ashrigg" ]; then
        tmp=$$(mktemp -d)
        curl -fsSL -o "$$tmp/ashrigg-linux-x86_64" "$$ASHRIGG_DOWNLOAD/$$ASHRIGG_VERSION/ashrigg-linux-x86_64"
        curl -fsSL -o "$$tmp/SHA256SUMS" "$$ASHRIGG_DOWNLOAD/$$ASHRIGG_VERSION/SHA256SUMS"
        (cd "$$tmp" && sha256sum -c --ignore-missing SHA256SUMS)
        mkdir -p "$$bin"
        install -m 755 "$$tmp/ashrigg-linux-x86_64" "$$bin/ashrigg"
        rm -r "$$tmp"
      fi
      export DOCKER_CONFIG="$$(mktemp -d)"
      trap 'rm -r "$$DOCKER_CONFIG"' EXIT
      auth=$$(printf '%s:%s' "$$REGISTRY_USER" "$$REGISTRY_PASSWORD" | base64 | tr -d '\n')
      printf '{"auths":{"%s":{"auth":"%s"}}}\n' "$$REGISTRY" "$$auth" > "$$DOCKER_CONFIG/config.json"
      "$$bin/ashrigg" push "$$REGISTRY/team/app:$$BUILDKITE_COMMIT" .
```

Next: [Deploy to Kubernetes](kubernetes.md).
