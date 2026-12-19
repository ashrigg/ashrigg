# `ashrigg cluster`: build and capture inside a Kubernetes cluster

Ashrigg Cluster builds a project in a Kubernetes pod, pushes the image,
and can capture it there as a process snapshot. The `ashrigg-builder` Helm
chart runs it as a Job; this page is the commands that Job, its
`helm test` and you run.

```sh skip=needs a Kubernetes cluster
ashrigg cluster build --git https://github.com/you/app --revision v1 registry.example.com/team/app:v1
```

```text
…
{"configMap":null,"cpuClass":null,"image":"…","manifest":null,"snapshot":null}
```

It clones the repository, builds the project and pushes it, as
`ashrigg push` does. The last line is JSON, for the step after it to read:
the pushed image, and with the options below the snapshot, the CPU class
its restore pods need, the manifest's path and the ConfigMap's name.

Ashrigg Cluster is paid, but a cluster of up to 5 nodes needs no licence.
Past 5 nodes without a Cluster licence, it says so with a warning and
carries on. `kubectl` must be able to get the `kube-system` namespace and
list the nodes to count them; when it can't, Ashrigg warns and carries
on too. A plain `ashrigg build` in a pod needs no licence. The builder
image runs the command as `ashrigg-cluster build …`, which is the same as
`ashrigg cluster build …`.

It doesn't run on GKE Autopilot, which doesn't start the user-namespaced
pods it uses; there, a plain `ashrigg build` runs unconfined
([GKE Autopilot](../kubernetes.md#gke-autopilot)).

## Build and push a project

```sh skip=needs a Kubernetes cluster
ashrigg cluster build --git https://github.com/you/monorepo --directory services/api \
  --k8s-manifest /tmp/api.yaml --manifest-configmap api-restore \
  registry.example.com/team/api:v1
```

Without `--git`, it builds the directory given (by default `app` in the
working directory). With `--git`, it clones into that directory, which
must be new or empty; `--revision` and `--directory` need `--git`.
`--k8s-manifest` must name a path outside the project's directory.

| Argument | What it does |
| :--- | :--- |
| `<REFERENCE>` | Target, e.g. registry.example.com/team/app:v1 |
| `[PATH]` | The project's directory, or where --git clones it (default: `app` in the working directory) |

| Option | What it does |
| :--- | :--- |
| `--git <URL>` | Clone this repository first (https or ssh; git is run with the pod's own settings) |
| `--revision <REV>` | The revision to check out after --git (a commit, tag or branch) |
| `--directory <DIR>` | The project's directory inside the repository --git clones (a service in a monorepo: `services/api`); files above it in the repository stay reachable as the build allows |
| `--platform <PLATFORM>` | Platforms to build, comma-separated (as for build) |
| `--k8s-manifest <FILE>` | Write a Kubernetes Deployment and Service for the pushed digest here (as `push --k8s-manifest`) |
| `--manifest-configmap <NAME>` | Also put --k8s-manifest's file in this ConfigMap, in the pod's own namespace, created or replaced (needs a ServiceAccount that may) |

## Capture the image in the cluster

```sh skip=needs a Kubernetes cluster
ashrigg cluster build --k8s-manifest /tmp/app.yaml --k8s-snapshot \
  --k8s-snapshot-warmup /health registry.example.com/team/app:v1 app
```

`--k8s-snapshot` starts the pushed image in a pod of the cluster,
captures it, pushes the snapshot, and writes the restore
Deployment to `--k8s-manifest`'s file, as
[`push --k8s-snapshot`](../kubernetes.md#restore-process-snapshots-in-pods)
does. It needs `--k8s-manifest`:

```sh check=exit:2
ashrigg cluster build registry.example.com/team/app:v1 --k8s-snapshot 2>&1
```

```text
error: the following required arguments were not provided:
  --k8s-manifest <FILE>

Usage: ashrigg cluster build --k8s-manifest <FILE> --k8s-snapshot <REFERENCE> [PATH]

For more information, try '--help'.
```

The capture's options below need `--k8s-snapshot`.

| Option | What it does |
| :--- | :--- |
| `--k8s-snapshot` | Capture the image in a pod of this cluster and push the process snapshot (as `push --k8s-snapshot`); needs --k8s-manifest |
| `--k8s-namespace <K8S_NAMESPACE>` | The capture pod's namespace; its Pod Security level must be `privileged` [default: ashrigg-snapshots] |
| `--k8s-snapshot-warmup <PATH>` | Requests sent to the captured service before the dump |
| `--k8s-node-selector <KEY=VALUE>` | A node label the capture pod requires (repeatable) |
| `--k8s-pull-secret <NAME>` | An image pull secret in the namespace for the capture pod |
| `--k8s-key-secret <NAME>` | The Secret of the capture namespace that keeps the sealed snapshots' keys (the chart's `RELEASE-snapshot-keys`, which the Job may update but not create; default `ashrigg-snapshot-NAME`) |

## Check an install

```sh skip=needs a Kubernetes cluster
ashrigg cluster check --push registry.example.com/team/app:v1
```

```text
ok       the sandbox: build steps are confined (a user, mount and PID namespace, a /proc of their own)
ok       the licence: none: Ashrigg Cluster's free allowance (a cluster of up to 5 nodes)
ok       the cluster: … (1 node), within the free allowance: nothing is activated
ok       the registry: …
ashrigg cluster check: ok
```

`cluster check` runs in a pod made as the chart's Job (the chart's
`helm test` runs it there) and builds nothing. Each line is `ok`,
`WARNING` or `FAILED`, and a failed line names the setting to change; it
exits 1 when any line failed. With `--k8s-namespace`, it also checks the
rights the capture needs there, and with `--k8s-key-secret` those on the
snapshot keys' Secret.

| Option | What it does |
| :--- | :--- |
| `--push <REF>` | The image the Job pushes: its registry is reached with the pod's credential |
| `--k8s-namespace <NAMESPACE>` | The capture namespace (the chart's cluster.snapshot.namespace): its pods and pods/exec rights are checked |
| `--k8s-key-secret <NAME>` | The Secret there that keeps the sealed snapshots' keys: its get and update rights are checked |

## Collect facts for a support ticket

```sh skip=needs a Kubernetes cluster
ashrigg cluster diagnose -n builds -o diagnose.tar.gz
```

```text
wrote diagnose.tar.gz:
  ashrigg.txt (… lines)
  cluster.txt (… lines)
  builds/namespace.txt (… lines)
  builds/app-build-….log (… lines)
  ashrigg-snapshots/namespace.txt (… lines)
No Secret's data is in it, and values that look like credentials were replaced by [removed]; read it before you send it.
```

It runs on your machine, with your `kubectl` and its current context, and
writes one archive: Ashrigg's version and licence state, the cluster's and
its nodes' facts, and for each namespace its Pod Security labels, its
pods, Jobs and Deployments, its warning events, the names and types of its
Secrets, and the logs of Ashrigg's pods. `ashrigg-snapshots` is always
covered. Read it before you send it.

| Option | What it does |
| :--- | :--- |
| `-n, --namespace <NAMESPACE>` | A namespace to cover (repeatable; default: kubectl's current one), besides ashrigg-snapshots, the capture and restore pods' |
| `-o, --out <FILE>` | Where to write it (default: ashrigg-diagnose-UNIXTIME.tar.gz in the working directory; it must not exist) |

## Errors

| Message | Cause and fix |
| :--- | :--- |
| `[cluster] warning: cannot count this cluster's nodes (…)` | `kubectl` is missing, or may not get the `kube-system` namespace and list the nodes: give the pod's ServiceAccount those rights (the chart's ClusterRole does). The build carries on. |
| `[cluster] warning: this cluster (…) has … nodes, past the 5 that Ashrigg Cluster's free allowance covers: …` | Install a Cluster licence (`ashrigg license install FILE`, or `ASHRIGG_LICENSE`; in the chart, `cluster.licenseSecret`). The build carries on. |
| `app is not a directory: name the project's directory, or give --git to clone one` | Give the project's directory, or `--git`. |
| `app exists and is not empty: --git clones into a new directory` | Give `--git` a new or empty `PATH`. |
| `--directory …: the repository has no such directory` | Name the directory from the repository's top (`services/api`), without `..`. |
| `--k8s-manifest … is inside the project (…): …` | Write the manifest outside the project's directory (`/tmp/app.yaml`). |
| `--manifest-configmap "…" is not a ConfigMap name: …` | Lower-case letters, digits, `-` and `.`, starting and ending with a letter or digit. |
| `git clone could not start: the builder image needs git` | Install git in the builder image. |
| `Cannot create … (it must not exist yet)` | `diagnose -o` names a file that exists: give another name, or remove it. |

Related: [Deploy to Kubernetes](../kubernetes.md#build-in-the-cluster-with-ashrigg-cluster)
(the chart and its settings), [`ashrigg push`](push.md),
[`ashrigg license`](license.md).
