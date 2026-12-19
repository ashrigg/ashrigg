# Deploy to Kubernetes

This page deploys an Ashrigg image to a Kubernetes cluster, and builds
images inside one.

Ashrigg's images are ordinary OCI images, so any cluster runs them.
`ashrigg push REGISTRY/NAME:TAG DIR --k8s-manifest k8s.yaml` also writes a
Deployment and a Service for what it pushed, ready for `kubectl apply`:

```sh check=project,registry,cluster
ashrigg push registry.example.com/team/app:1 . --k8s-manifest k8s.yaml
kubectl apply -f k8s.yaml
```

After the push's own lines, `push` names the file and the pinned image, with
a note on the read-only root:

```text
[k8s] k8s.yaml (Deployment and Service app, registry.example.com/team/app@sha256:7d6b924c13e0b6ae9abfe2056b9130bcad3965690fba6a0ee78ccea1fe7d89ba)
[k8s] note: the manifest's root filesystem is read-only (readOnlyRootFilesystem: true), as under `ashrigg run --read-only`, while `ashrigg run` gives a writable one by default: /tmp is an emptyDir volume; any other path the app writes needs an emptyDir too (`ashrigg run --read-only` shows the first that fails)
registry.example.com/team/app@sha256:7d6b924c13e0b6ae9abfe2056b9130bcad3965690fba6a0ee78ccea1fe7d89ba
```

## Deploy with a generated manifest

The Deployment and Service that `--k8s-manifest` writes include:

- the image **pinned to the digest just pushed**, so every pod runs the same
  image;
- a **readiness probe**, the check that tells Kubernetes the pod can take
  traffic: a TCP check of the image's port, or an HTTP check of the path
  `health:` names in `ashrigg.yaml`;
- a **hardened security context**: non-root where the image has a numeric
  `user:`, a read-only root, all capabilities dropped;
- a **graceful-shutdown hook**: a 5 s pause before the app is told to stop,
  for requests still on their way to the pod;
- **no Service links** (`enableServiceLinks: false`): the pods find
  Services by DNS, and Kubernetes' `<SERVICE>_PORT` variables can't
  collide with the app's own.

What the file leaves out is the cluster's: replicas, resources, a pull
secret, the app's own environment and volumes. Add them with a
kustomization on top of the generated file rather than editing it, so the
next push can rewrite it. A complete `kustomization.yaml` beside `k8s.yaml`,
for a Rails app named `ruby-rails`:

```yaml
resources: [k8s.yaml]
patches:
- patch: |
    apiVersion: apps/v1
    kind: Deployment
    metadata: {name: ruby-rails}
    spec:
      template:
        spec:
          imagePullSecrets: [{name: pull-secret}]
          containers:
          - name: ruby-rails
            env: [{name: SECRET_KEY_BASE, valueFrom: {secretKeyRef: {name: rails, key: secret-key-base}}}]
            volumeMounts: [{name: pids, mountPath: /app/tmp/pids}, {name: sockets, mountPath: /app/tmp/sockets}]
          volumes: [{name: pids, emptyDir: {}}, {name: sockets, emptyDir: {}}]
```

Apply it with `kubectl apply -k .` instead of `-f k8s.yaml`.

## Give the app writable directories

The generated pods have a read-only root and a writable `/tmp`. For a
directory the app writes beside its code, `--k8s-writable DIR` (repeatable)
makes it an emptyDir volume, filled with the image's files there by an init
container, which needs the image's `/bin/sh` and `cp`:

```sh check=project,registry
ashrigg push registry.example.com/team/app:1 . --k8s-manifest k8s.yaml --k8s-writable /app/data
```

- `/tmp` and directories below it need no volume of their own: `push`
  says so and leaves them out.
- A known framework's directories get the same seeded volumes without the
  flag: Laravel's `storage/` and `bootstrap/cache/`, Symfony's `var/`,
  CodeIgniter's `writable/`, and a few others. `push` names them.
- A `VOLUME` of the image needs a volume of its own (an emptyDir, or a
  PersistentVolumeClaim for data to keep); the note after the push names
  it.

An app that only writes at its first request (a SQLite file beside its
code, say) answers errors under the read-only root. Point it at `/tmp` or
a volume with its own setting.

## Pass the app's settings

`--k8s-env-from` gives the pods a Secret's or a ConfigMap's keys as
variables (`envFrom`), and `--k8s-secret-volume NAME:PATH` mounts a Secret
read-only at `PATH`. Both are repeatable, and `push` never reads the
objects:

```sh check=project,registry
ashrigg push registry.example.com/team/app:1 . --k8s-manifest k8s.yaml \
  --k8s-env-from secret/app-db --k8s-env-from configmap/app-settings \
  --k8s-secret-volume app-tls:/etc/app/tls
```

## Pull from a private registry

For a private registry, create the usual pull secret, a
`kubernetes.io/dockerconfigjson` secret the pods name in
`imagePullSecrets` (as in the kustomization above). Ashrigg plays no part
in the pull:

```sh skip=needs-a-cluster
kubectl create secret docker-registry pull-secret \
  --docker-server=REGISTRY --docker-username=USER --docker-password=TOKEN
```

## Speed up rollouts after a dependency change

Each locked package is its own layer, so a dependency change sends one
layer. After the change, though, each node unpacks again every layer above
the changed one. Images with many dependency layers can cap them with
`dependency-layers: N` in `ashrigg.yaml`:

```yaml
dependency-layers: 8
```

The cap trades fewer layers unpacked on each node against more bytes per
change, since a merged layer is rebuilt whole. `push --dependency-layers N`
does the same for one push:

```sh check=project,registry
ashrigg push registry.example.com/team/app:1 . --dependency-layers 8 --k8s-manifest k8s.yaml
```

`push --k8s-manifest` names the setting when an image has more than 16
dependency layers.

## Build images in a pod

`ashrigg build` and `push` run in an unprivileged pod: user 1000, every
capability dropped, no privilege escalation. Every pod setting below builds
and pushes, except Ruby projects with native gems and PHP projects under
the first one; they differ in whether the build's confined steps (such as
Python sdist builds and native gems) run confined, and whether a Python
image gets its bytecode:

| Pod settings | Admitted by | Confined steps | Python bytecode |
|---|---|---|---|
| `RuntimeDefault` seccomp, with or without `hostUsers: false` | `restricted` | run unconfined, with a warning; Ruby's native gems and PHP projects do not build | left out, with a notice |
| a `Localhost` seccomp profile that allows `unshare`, `hostUsers: false` | `restricted` | confined; native gems, `ruby.build` and `php.build` see the pod's processes (not their environment or files), with a warning; run the build as a non-root user here | left out, with a notice |
| that profile, `hostUsers: false`, `procMount: Unmasked` | `baseline` | confined | compiled |

Under `restricted`, a Python image has no bytecode: its digest differs from
a workstation's build, and it starts slower. For the same image as on a
workstation, build in a `baseline` namespace with the last row's settings.
Label that namespace once:

```sh skip=needs-a-cluster
kubectl label namespace NS pod-security.kubernetes.io/enforce=baseline
```

`ashrigg doctor` in the pod says which setting refuses the namespaces a
confined step needs.

### Older Kubernetes versions

The table holds from Kubernetes 1.35 on. Before that:

| Kubernetes | What changes | To get confined steps and bytecode |
|---|---|---|
| 1.33 and 1.34 | `baseline` refuses `procMount: Unmasked`, as `restricted` does | use a `privileged` namespace with the last row's settings |
| 1.32 and older | `hostUsers: false` is ignored: pods get no user namespace | not possible: builds push, with confined steps unconfined (a warning) and no Python bytecode (a notice) |

Running Ashrigg images is the same on every version.

### Nodes with AppArmor

Ubuntu 23.10 and later (AKS's Ubuntu nodes among them) don't let a pod
under containerd's default AppArmor profile create a user namespace. On
GKE's Container-Optimized OS, the default profile lets a pod create one
but not set it up. Either way, every row of the table runs its confined
steps unconfined and leaves the bytecode out, with warnings that name the
setting.

Load an AppArmor profile on the nodes that allows user namespaces and the
mounts a build makes in them, and name it in the pod. The builder chart
loads one, `ashrigg-build`, on every node (see
[Build in the cluster with Ashrigg Cluster](#build-in-the-cluster-with-ashrigg-cluster)).
`restricted` and `baseline` both admit it:

```yaml
securityContext:
  appArmorProfile: {type: Localhost, localhostProfile: ashrigg-build}
```

Nodes with no AppArmor need none.

### Nodes with SELinux

On nodes with SELinux enforcing (RKE2 on Rocky Linux or RHEL, OpenShift),
a pod's type, `container_t`, can create user namespaces but not mount the
`/proc` the bytecode step needs. Python images then go without bytecode
even under the last row's settings. Give the build pod
`container_engine_t`, which `baseline` and `restricted` both admit:

```yaml
securityContext:
  seLinuxOptions: {type: container_engine_t}
```

`ashrigg doctor` and the bytecode notice name this setting. The same
applies to `ashrigg build` inside a Podman or Docker container on an
SELinux host: `--security-opt label=type:container_engine_t`.

### Bottlerocket

Bottlerocket nodes set `user.max_user_namespaces` to 0, so no pod can
create a user namespace: confined steps run unconfined and Python images
go without bytecode, and a `hostUsers: false` pod doesn't start. To build
confined, raise it in the node group's settings:

```toml
[settings.kernel.sysctl]
"user.max_user_namespaces" = "65536"
```

With it, confined builds and bytecode work as on other nodes. Don't add
`seLinuxOptions: {type: container_engine_t}` there: Bottlerocket's
SELinux policy has no such type, and the pod never starts.

### GKE Autopilot

Autopilot runs builds only, unconfined. It admits `hostUsers: false`
pods but doesn't start them, and it takes no node profiles, so leave
`hostUsers` unset and use `RuntimeDefault` seccomp: the confined steps run
unconfined, with a warning, and Python images go without bytecode, as
under `restricted` above. Ashrigg Cluster (the builder chart and snapshot
restore pods) doesn't run on Autopilot; use a GKE Standard node pool.

## Restore process snapshots in pods

`push --k8s-snapshot` starts the image in a pod of the current `kubectl`
context, captures the running service once it listens, and pushes the
snapshot next to the image. The manifest's Deployment then restores the
service instead of starting it, and starts it normally when it can't. It
is experimental, and linux/amd64 only.

A snapshot pays off for a service with a slow start, and not for one that
starts in tens of milliseconds. On AKS, a Spring Boot pod answered after
1.5 s restored against 2.8 s started, while a small Python service was
slower restored. Measure yours before you keep it.

Capture and restore pods need capabilities that the `baseline` and
`restricted` profiles forbid, so they run in a dedicated `privileged`
namespace, `ashrigg-snapshots` by default (`--k8s-namespace`):

```sh skip=needs-a-cluster
kubectl create namespace ashrigg-snapshots
kubectl label namespace ashrigg-snapshots pod-security.kubernetes.io/enforce=privileged
ashrigg push registry.example.com/team/app:1 . --k8s-snapshot --k8s-manifest k8s.yaml
```

The pods hold those capabilities only in their own user namespace, and
the app runs with none, as in a plain pod. Restore pods run in that
namespace too.

A snapshot restores only on a CPU with the capture node's features, so
restore pods select the label `ashrigg.com/cpu-class`. `push` prints the
command for the capture node; label the nodes with the same CPU:

```text
[k8s-snapshot] restore pods select ashrigg.com/cpu-class=CLASS: label the nodes with this CPU (the capture's: kubectl label node NODE ashrigg.com/cpu-class=CLASS)
```

The capture is part of Ashrigg Cluster, a paid licence. Without one, it
works on a cluster of up to 5 nodes, and warns past 5. Restore pods need
no licence.

### Know what a snapshot holds

- **The image is marked.** An image pushed with `--k8s-snapshot` carries
  `ASHRIGG_IMAGE_MARKER` in its environment, so its digest differs from
  the same build pushed without it.
- **The app's settings are compared.** `--k8s-env-from` and
  `--k8s-secret-volume` give the capture pod the same settings as the
  restore pods. The snapshot records each variable by name and hash; a
  restore pod whose variables differ (a rotated Secret, say) starts
  normally. A value that differs in every pod (the downward API's pod
  name) belongs in a downwardAPI volume's file instead.
- **Files the app made at start are carried,** up to 256 MiB: a SQLite
  database or a log it holds open. Restore pods get an emptyDir at each of
  their directories, filled before the restore. A plain Deployment needs
  those directories writable too: `push` names them for `--k8s-writable`.
- **The snapshot is sealed.** It holds the app's memory, with every
  password it read. `push` encrypts it with a new key, kept in the Secret
  `ashrigg-snapshot-<name>` of the capture namespace with the 7 keys
  before it, so `push` needs the right to create and replace Secrets
  there. Whoever can read that Secret can open the snapshot.
- **Connections to a database are closed** at the capture, and the restored
  app opens new ones. A pool that is slow to replace them answers errors
  meanwhile; set `health:` in `ashrigg.yaml` to a path that reaches the
  database, so restore pods turn Ready only once it answers. `push` says
  so when `health:` is not set.

### Snapshot a .NET app

A .NET app that JIT-compiles is captured only when its `ashrigg.yaml`
accepts a trade-off:

```yaml
dotnet:
  k8s_snapshot: true
```

The capture and restore pods then run it with W^X off
(`DOTNET_EnableWriteXorExecute=0`), which makes a memory-corruption bug
easier to exploit, and with file watchers that poll. The plain Deployment
and `ashrigg run` keep W^X. A NativeAOT build needs no setting.

### Find why a pod started normally

A restore pod's log (`kubectl logs POD`) says why it started the app
normally, ending with `starting the program instead of the snapshot`.
When CRIU itself failed, the next line is CRIU's first error; its whole
log is `/.ashrigg/work/restore.log` in the pod. The common reasons:

| The log says | Fix |
|---|---|
| `the pod's image is not the one this snapshot was captured from` | push `--k8s-snapshot` again for the new image |
| `the pod's settings differ from the capture's (NAMES): push --k8s-snapshot again` | push again after changing a Secret or ConfigMap |
| `the snapshot's images could not be opened (…)` | the key's Secret is gone, or the snapshot is older than the 8 kept: push again |

A capture fails, naming the reason, when the app exits in the capture pod
(with its exit code and last lines), when it watches files for changes
(turn the watching off, or make it poll), or when its files made at start
pass 256 MiB. Each `kubectl` call of the capture fails after 120 s rather
than waiting forever.

## Build in the cluster with Ashrigg Cluster

The `ashrigg-builder` Helm chart, in `deploy/helm/ashrigg-builder` of
the `ashrigg/ashrigg` repository, runs `ashrigg build` and `push` as a
Job. With `cluster.enabled`, the Job runs `ashrigg cluster build`,
Ashrigg Cluster's licensed build, which can also capture the image in
the cluster. The chart's README has every step; in short:

1. **Build the builder image** from the chart's `builder/Dockerfile` and
   push it to your registry; none is published. Your projects' own tools
   (Python for `python.build`, the .NET SDK) go in an image built `FROM`
   it. A Job fetches Ashrigg's pinned crun on first need.
2. **Install the node profiles** once per cluster: a DaemonSet writes the
   seccomp profile and loads the AppArmor profile on every node.
3. **Make a namespace** for the builds, labelled `baseline`, with the
   registry's push credential and the licence in Secrets. Give the chart a
   namespace of its own: anyone who may create pods there holds its
   ServiceAccount's rights.
4. **Install a release** per app, then check it:

```sh skip=needs-a-cluster
helm install app . --namespace builds \
  --set nodeProfiles.install=false \
  --set image.repository=REGISTRY/ashrigg-builder --set image.tag=VERSION \
  --set registryAuth.secretName=registry-push \
  --set job.enabled=true --set job.repository=https://github.com/you/app \
  --set job.reference=REGISTRY/app:1 \
  --set cluster.enabled=true --set cluster.licenseSecret=ashrigg-license
helm test app --namespace builds --logs
```

`helm test` runs `ashrigg cluster check` in a pod made as the Job's, one
line per check, and builds nothing:

```text
ok       the sandbox: build steps are confined (a user, mount and PID namespace, a /proc of their own)
ok       the licence: L-1234 for Example, covering 3 clusters, until 2027-12-31
ok       the cluster: 62426414-eae9-4863-bd4b-831a588f6928 (1 node), within the free allowance: nothing is activated
ok       the token Secret's Role: may get secret/ashrigg-cluster-token, patch secret/ashrigg-cluster-token
ok       the registry: registry.example.com answered for team/app with the pod's credential (push rights show at the push)
ashrigg cluster check: ok
```

A failed line names the setting to change. For a support ticket,
`ashrigg cluster diagnose -n NAMESPACE` writes one file with the cluster's
facts, the pods' logs and the warning events, and no Secret's data.

The chart's main settings:

| Setting | What it does |
|---|---|
| `job.repository`, `job.revision` | the Git repository to clone, and the commit, tag or branch |
| `job.directory` | the project's directory in the repository, from its top (a monorepo's `services/api`) |
| `job.reference` | the image to push |
| `imagePullSecrets` | pull secrets for the builder image, when the nodes can't pull it on their own |
| `cluster.enabled` | run Ashrigg Cluster's build instead of the free one |
| `cluster.licenseSecret` | the Secret holding the licence file; empty: the free allowance |
| `cluster.licenseService` | the licence service's address (below) |
| `cluster.allowUnconfinedSteps` | `true` runs build steps the pod can't confine, with a warning; by default the Job refuses them, since they would run beside its ServiceAccount's token |
| `cluster.snapshot.enabled` | also capture the image in the cluster |
| `cluster.snapshot.namespace` | the capture and restore pods' namespace, `ashrigg-snapshots` by default |
| `cluster.snapshot.pullSecret` | a pull secret in that namespace for the capture pod |

With `cluster.snapshot.enabled`, the Job's log names the CPU class to
label, and the restore Deployment is in the ConfigMap `RELEASE-restore` of
the Job's namespace; apply it in the snapshots' namespace. The snapshots'
keys are kept in the chart's Secret `RELEASE-snapshot-keys` there. An
admission policy lets the chart's ServiceAccount start only the capture
pod's shape in that namespace, and exec into or delete only capture pods,
not restored apps.

**Build again** (another commit or tag): a Job can't be changed once made,
so delete it, then upgrade the release:

```sh skip=needs-a-cluster
kubectl -n builds delete job app-build
helm upgrade app . --namespace builds --reuse-values --set job.revision=v2 --set job.reference=REGISTRY/app:2
```

Each app is a release of its own in the same namespace; they share its
licence token. `helm uninstall` keeps the token and snapshot-key Secrets,
and a release installed again takes them over.

## Activate Ashrigg Cluster on a cluster

Without a licence, Ashrigg Cluster works on a cluster of up to 5 nodes,
and warns past 5 or when `kubectl` can't read the cluster's ID and nodes.
The chart gives its ServiceAccount the right to read them (get namespace
`kube-system`, list nodes), and the builder image needs `kubectl`.

A Cluster licence covers a number of clusters. On a cluster of more than
5 nodes, the first `cluster build` or `push --k8s-snapshot` activates the
licence there once, with the licence service, and keeps the token it
answers in the Secret `ashrigg-cluster-token`. The request holds the
licence's ID and signature, the cluster's ID (the `kube-system`
namespace's UID) and Ashrigg's version, nothing else. Nothing is sent for
free use, and nothing but activation, renewal and release is ever sent.

The licence service is `https://licenses.ashrigg.com`. The chart's
`cluster.licenseService` (`ASHRIGG_LICENSE_SERVICE` outside the chart)
names it; empty means the same address. A cluster that can't reach it
activates offline (below).

| Situation | What happens |
|---|---|
| Past the licence's cluster count | the service refuses, and so does the build: release a cluster first |
| The service can't be reached, never activated | refused, naming the offline activation |
| A token in its last week (tokens last 30 days) | renewed in the background; `ashrigg license activate` renews it at once |
| The token has expired and the service can't be reached | carries on with a warning for the licence's grace (14 days; none for a trial), then refuses |

A site with no connection activates through files: the token it gets runs
to the licence's expiry and is never renewed.

```sh skip=needs-a-cluster
ashrigg license activate --request request.json
# carry request.json to the licence service, and its answer back
ashrigg license activate --response response.json
```

`helm test` then reports `the cluster: … activated for the licence until
DATE`. `ashrigg license release` (or `--request FILE`) frees the cluster's
slot for another one, after the service's cooldown.

Next: [Deploy beyond Kubernetes](deploy.md).
