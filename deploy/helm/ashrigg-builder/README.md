# ashrigg-builder

The Helm chart for building images with Ashrigg inside a Kubernetes
cluster: a Job that clones a repository, builds it with `ashrigg build`
and pushes it, and a DaemonSet that installs the node profiles the
build's sandbox uses. With `cluster.enabled`, the Job runs Ashrigg
Cluster's licensed build, which can also capture the image in the cluster
for snapshot restore pods. The chart is tested on kind, AKS and GKE,
and its build settings on EKS too.

## Quick start

From the chart's directory, with Docker (or Podman), `kubectl` and
`helm` on a machine that can push to your registry. `REGISTRY` is that
registry (`registry.example.com/team`), `VERSION` the Ashrigg release
(`v1.0.0`), and the cluster runs Kubernetes 1.35 or later.

**1. The builder image.** Ashrigg publishes none: build it from
`builder/Dockerfile` and push it to your registry. It holds Ashrigg (its
release binary, checked against the release's `SHA256SUMS`), git,
kubectl and CRIU, on Ubuntu 26.04; Canonical and Debian distribute the
packages, and every download is checked by digest or SHA-256.

```
docker build -t REGISTRY/ashrigg-builder:VERSION --build-arg ASHRIGG_VERSION=VERSION builder
docker push REGISTRY/ashrigg-builder:VERSION
```

Your projects' own tools go in an image built `FROM` that one (Node.js
for `node.build`, say). With a binary of your own instead of a
release's, put it in a directory as `ashrigg` and add
`--build-context ashrigg=DIR`.

**2. The node profiles,** once per cluster (skip it where the platform
team installs them). On nodes without AppArmor (kind, some managed
clusters), add `--set nodeProfiles.appArmor=false` here and in step 4.

```
helm install ashrigg-profiles . --namespace kube-system
```

**3. A namespace for the builds,** with the registry's push credential
and, for Ashrigg Cluster, the licence:

```
kubectl create namespace builds
kubectl label namespace builds pod-security.kubernetes.io/enforce=baseline
kubectl -n builds create secret docker-registry registry-push \
  --docker-server=REGISTRY_HOST --docker-username=USER --docker-password=PASSWORD
kubectl -n builds create secret generic ashrigg-license --from-file=license=LICENCE_FILE
```

**4. A build.** This installs one Job that clones the repository, builds
it and pushes `REGISTRY/app:1`:

```
helm install app . --namespace builds \
  --set nodeProfiles.install=false \
  --set image.repository=REGISTRY/ashrigg-builder --set image.tag=VERSION \
  --set registryAuth.secretName=registry-push \
  --set job.enabled=true --set job.repository=https://github.com/you/app \
  --set job.reference=REGISTRY/app:1 \
  --set cluster.enabled=true --set cluster.licenseSecret=ashrigg-license
kubectl -n builds logs -f job/app-build
helm test app --namespace builds --logs
```

If the nodes can't pull the builder image on their own (a private
registry the cluster's identity doesn't reach), add `--set
'imagePullSecrets[0].name=registry-push'`: the push Secret serves when its
credential can pull. With `cluster.snapshot.enabled`, the capture pod
needs one too, in the capture namespace: `cluster.snapshot.pullSecret`.

A project in a directory of its repository (a monorepo's service) adds
`--set job.directory=services/api`, relative to the repository's top
(`ashrigg-cluster build --directory`); files above it in the repository
stay reachable as for a build there. `job.revision` checks out a commit,
tag or branch.

Leave out the two `cluster.` settings for the free build (`ashrigg build`
and `push`, no licence). Without `cluster.licenseSecret`, Cluster runs
under its free allowance (a cluster of up to 5 nodes). For snapshots, add
`--set cluster.snapshot.enabled=true` and label their namespace once:

```
kubectl create namespace ashrigg-snapshots
kubectl label namespace ashrigg-snapshots pod-security.kubernetes.io/enforce=privileged
```

The Job's log names the CPU class its restore pods select
(`[k8s-snapshot] restore pods select ashrigg.com/cpu-class=CLASS …`):
label the nodes with the capture node's CPU as it says, then apply the
restore Deployment the Job left in the ConfigMap `app-restore` of
`builds`, in the snapshots' namespace (their keys' Secret is there):

```
kubectl label node NODE ashrigg.com/cpu-class=CLASS
kubectl -n builds get configmap app-restore -o jsonpath='{.data.manifest\.yaml}' \
  | kubectl apply -n ashrigg-snapshots -f -
```

**Building again** (another commit or tag): a Job's pod is fixed once
made, so `helm upgrade` alone fails ("spec.template … field is
immutable"). Delete the finished Job, then upgrade:

```
kubectl -n builds delete job app-build
helm upgrade app . --namespace builds --reuse-values --set job.revision=v2 --set job.reference=REGISTRY/app:2
```

Each app is a release of its own (`helm install web …` beside `app`, in
the same namespace): the releases share the namespace's token Secret.
`helm uninstall app --namespace builds` removes the release; the token
and snapshot-key Secrets stay (see below).

## What it installs

- `nodeProfiles` (on by default): a DaemonSet in `kube-system` that
  writes the Localhost seccomp profile `profiles/ashrigg-build.json` on
  every node, and loads the AppArmor profile `ashrigg-build` where the
  node has AppArmor. Both are experiments, not vetted policies. The AppArmor profile is loaded
  with the node's own `apparmor_parser` (through the node's root, mounted
  at `/host`), into its `/etc/apparmor.d`. That work is an init container
  (`nodeProfiles.image`, Ubuntu 24.04 by digest), run again whenever the
  pod starts on a node; what stays running is an unprivileged pause
  container (`nodeProfiles.pauseImage`, by digest) with no capabilities
  and nothing of the node mounted. The init container needs hostPath, and
  privileged for AppArmor; turn it off where a platform team installs the
  profiles (for example with the Security Profiles Operator).
- `job` (off by default): one example build Job with the pod settings
  for `podSecurity` (`baseline` or `restricted`), cloning a repository
  and pushing an image.

The chart doesn't label the namespace. Label it once:
`kubectl label namespace NS pod-security.kubernetes.io/enforce=baseline`.
`baseline` with user namespaces needs Kubernetes 1.35 or later for
`procMount: Unmasked`.

Known limits: a kubelet refuses a pod naming an AppArmor
profile on a node without AppArmor (kind 1.37.0 does; set
`nodeProfiles.appArmor=false` there); SELinux nodes need
`nodeProfiles.seLinuxType=container_engine_t` for bytecode; the builder
image is built by its user (Quick start), not published.

**Ashrigg Cluster** (a paid licence): with `cluster.enabled` the
Job runs `ashrigg-cluster build` instead of the free script, with
`cluster.licenseSecret` naming a Secret that holds the licence file (key
`license`). Without a licence it runs under the free allowance (a cluster
of up to 5 nodes; past 5 it warns and carries on), so `cluster.enabled`
adds a ServiceAccount and a ClusterRole that may get namespace
`kube-system` and list nodes (the cluster's ID and node count), and the
builder image needs `kubectl`. It settles the licence before it clones anything, then builds and
pushes as the free Job does (the same image), and ends with one JSON line
(the image's digest). With `cluster.snapshot.enabled` it also captures the
image in the cluster (`--k8s-snapshot`) through a ServiceAccount whose
Roles allow pods and `pods/exec` in `cluster.snapshot.namespace` (Pod
Security `privileged`) and get and patch on the restore ConfigMap
(`RELEASE-restore`, or `cluster.snapshot.configMap`) in the Job's
namespace, where the restore Deployment is written. The snapshots' images are sealed; their
keys go in the Secret `RELEASE-snapshot-keys` of the capture namespace,
which the chart makes (kept on `helm uninstall`, as restore pods of the
snapshots made so far open theirs with it): the Role may get and update
that one Secret, not create Secrets. Restore pods run in that namespace.
A ValidatingAdmissionPolicy
(`cluster.snapshot.admissionPolicy`, on by default; Kubernetes 1.30 or
later, and the install needs the right to create cluster-scoped
policies) admits from that ServiceAccount only the capture pod's shape:
its own user namespace, no host namespaces or hostPath, no token,
emptyDir and image volumes, no Secret or ConfigMap in its environment,
CRIU's capabilities only, and lets it exec into and delete only
capture pods (`ashrigg-capture-*`), not restore pods. Turned off, the
Role can start any pod in that `privileged` namespace, root on a node
included, and exec into the restore pods there. `helm template` needs `--api-versions
admissionregistration.k8s.io/v1/ValidatingAdmissionPolicy` to render
it. The builder image then needs `kubectl` and
CRIU (the pod kit is made from its CRIU).
A Cluster Job also sets `ASHRIGG_REQUIRE_SANDBOX=1`: a build step the
pod can't confine (no user namespace: `hostUsers: false` needs
Kubernetes 1.33 or later) is refused rather than run beside the
ServiceAccount's token. `cluster.allowUnconfinedSteps: true` turns that
off, so such steps run unconfined with a warning, as in the free Job.

**Checking an install:** `helm test RELEASE --logs` (with
`cluster.enabled`) starts a pod made as the build Job's (its
ServiceAccount, security settings, environment and Secrets) that runs
`ashrigg-cluster check`, one line each:

```
ok       the sandbox: build steps are confined (a user, mount and PID namespace, a /proc of their own)
ok       the licence: L-1234 for Example, covering 3 clusters, until 2027-12-31
ok       the cluster: 62426414-eae9-4863-bd4b-831a588f6928 (1 node), within the free allowance: nothing is activated
ok       the token Secret's Role: may get secret/ashrigg-cluster-token, patch secret/ashrigg-cluster-token
ok       the capture Role: may create pods, delete pods, create pods/exec
ok       the registry: registry.example.com answered for team/app with the pod's credential (push rights show at the push)
ashrigg cluster check: ok
```

A failed line names the setting to change (`cluster.licenseSecret`,
`registryAuth.secretName`, `hostUsers: false` or
`cluster.allowUnconfinedSteps`, the chart's Roles), and the test fails.
Nothing is built, pushed or activated.
Without `cluster.enabled` nothing in the chart is licensed.
