# Troubleshoot Ashrigg Cluster

This page quotes every refusal of `cluster build`, `cluster check`, the
licence's activation, `push --k8s-snapshot`'s capture and restore pods,
with its cause and fix. `…` stands for what the message fills in.

Before anything else, check the install, then collect what a support
ticket needs:

```sh skip=needs-a-cluster
helm test RELEASE --logs
ashrigg cluster diagnose -n NAMESPACE
```

## The build Job and `cluster build`

> --manifest-configmap … is not a ConfigMap name: lower-case letters, digits, '-' and '.', starting and ending with a letter or digit, at most 253

The chart's `cluster.snapshot.configMap` (or the flag) is not a
Kubernetes object name. Use one that is, or leave it empty for
`RELEASE-restore`.

> … is not a directory: name the project's directory, or give --git to clone one

`cluster build` was given neither `--git` nor an existing directory. In
the chart, `job.repository` must be set.

> --git … is not a repository URL

> --revision … is not a revision

An empty value or one starting with `-` (which git would read as an
option). Check `job.repository` and `job.revision`.

> --directory … is not a directory of the repository: name it relative to the repository's top, without `..` (services/api)

> --directory …: the repository has no such directory

> --directory … resolves to …, outside the repository: a link in the repository leads out of it

The chart's `job.directory` names the project inside the cloned
repository: a path from the repository's top (`services/api`), with no
`..` and no leading `/`, that exists at `job.revision` and is a directory
of the repository, not a link out of it.

> … exists and is not empty: --git clones into a new directory

The Job's work directory already holds files; the chart's Job starts with
an empty one, so this comes from running `cluster build` by hand. Name a
new directory.

> --k8s-manifest … is inside the project (…): Ashrigg writes it by path, so name a path outside the project's directory

Write the manifest outside the cloned project (the chart uses
`/work/restore.yaml`).

> … did not answer within … s

> … exited but kept its output open past … s

A kubectl call took longer than allowed (20 s for the cluster's facts,
120 s for the capture's). The API server is slow or unreachable from the
pod, or a credential plugin hangs. `kubectl get nodes` from the same pod
(or `helm test`) shows which.

> kube-system's UID … is not a UID

> kubectl listed no nodes

kubectl answered, but not with what a cluster has: a proxy or a
kubeconfig that points somewhere else. Check the pod's in-cluster
configuration (the chart's ServiceAccount) or `KUBECONFIG`.

## The sandbox (`helm test`'s first line)

`FAILED   the sandbox: … ASHRIGG_REQUIRE_SANDBOX is set …`: the pod has no
user namespace of its own, so build steps can't be confined, and the
chart's Cluster Job refuses them rather than run them beside its token.
Give the pod its own user namespace (`hostUsers: false` is honoured from
Kubernetes 1.33; the chart sets it), or accept the risk with
`cluster.allowUnconfinedSteps: true`.

## The licence and activation

> … is not a regular file: not a licence file

> … is larger than … bytes: not a licence file

`ASHRIGG_LICENSE` (the chart: the Secret `cluster.licenseSecret`, key
`cluster.licenseKey`) names something that is not a licence file. Put
the licence file itself in the Secret:
`kubectl create secret generic ashrigg-license --from-file=license=FILE`.

> ASHRIGG_LICENSE is neither a licence (JSON, starting with `{`) nor a file's path: give the licence file's contents (as they are, or in base64), or its path (the value is not shown, as it may hold the licence)

The variable holds something else (a truncated value, or base64 of
something other than the licence). Give the file's path, or its
contents, unchanged or in base64.

> is not a licence this Ashrigg takes: …; nothing was installed

`ashrigg license install` checked the file and refused it; the reason
follows (not signed by a known key, expired, another product's). Ask for
a corrected licence.

> this cluster's token (…) was not renewed: the licence service could not be reached (above)

`ashrigg license activate` on an activated cluster renews its token;
the service could not be reached. The token runs to its date; try again
when the service is reachable.

> ASHRIGG_LICENSE_SERVICE … is not https:// (plain http only to this machine)

`cluster.licenseService` must be an `https://` URL; leave it empty for
Ashrigg's own.

> … answered more than … bytes

The licence service (or something in its place, a proxy's error page)
answered more than an activation's answer can be. Check
`cluster.licenseService` and any proxy between the cluster and it.

> the licence service does not hold this cluster (…) for the licence …

> the licence service does not hold this cluster (…); it runs until …

The service has no record of this cluster under this licence (released,
or the licence was replaced). Activate it again: `ashrigg license
activate` with the cluster's kubectl context.

> (the licence service refused this cluster's activation)

The service's own reason comes first: most often the licence's cluster
count is used up ("The license … covers N clusters, and Ashrigg
Cluster has run on N: …"). Release a cluster you no longer use
(`ashrigg license release` there), or write to us for more clusters.

> could not activate this cluster (…) for the licence …: the licence service could not be reached (…). A cluster is activated once before it runs past the free allowance; let it reach the service, or …

A cluster past the free allowance (more than 5 nodes) activates once,
and the service could not be reached from the pod. Let it reach the
service (egress to `cluster.licenseService`'s host), or activate offline:
`ashrigg license activate --request FILE`, send the file, then
`ashrigg license activate --response FILE`.

> (the licence service refused to renew it; it runs until …)

> the licence service could not be reached (…); it runs until …, and a later run tries again

A token in its last week is renewed in the background; this renewal
failed. Nothing stops until the date given. If the refusal says the
licence expired, renew the licence.

> (the licence service refused the release)

> the licence service answered a release with 404: nothing was released

> nothing was released. For a site with no connection, `ashrigg license release --request FILE`

`ashrigg license release` did not free the slot: the service refused
(its reason first), had no such cluster, or could not be reached. Offline:
the request file, as named.

## The capture (`push --k8s-snapshot`, `cluster.snapshot.enabled`)

> Snapshots on Kubernetes are linux/amd64 only

Build for `linux/amd64` (arm64 nodes aren't captured yet).

> push --k8s-snapshot needs an image Ashrigg built (its entrypoint is …, not Ashrigg's init)

The image was not built by Ashrigg (or its entrypoint was changed).
Snapshots need Ashrigg's init; build the project with Ashrigg.

> The image's user … is not UID:GID (set `user:` in ashrigg.yaml)

A named user can't be resolved in a pod before it starts. Set `user:`
as numbers, for example `user: "1000:1000"`.

> push --k8s-snapshot can't name an app ashrigg-capture-…: names starting with ashrigg-capture- are the capture pods', which the cluster Job may exec into and delete; push it to a repository named otherwise

The app's name comes from the image's repository, and names starting
with `ashrigg-capture-` belong to the capture pods. Push to a
repository with another name.

> The capture pod … did not start: …

The capture namespace refused or couldn't schedule the pod: its Pod
Security level must be `privileged` (`kubectl label namespace
ashrigg-snapshots pod-security.kubernetes.io/enforce=privileged`), the
chart's admission policy must admit it, and a node must match
`--k8s-node-selector`. The rest of the message is Kubernetes' reason.

> The Secret … that keeps the sealed snapshots' keys is not in … (the chart makes it with cluster.snapshot.enabled: install it again)

The capture worked, but the chart's Secret `RELEASE-snapshot-keys` is
not in the capture namespace (deleted by hand, or the chart installed
before it made one). The Job may update that Secret, not create it.
`helm upgrade` the release with `cluster.snapshot.enabled` makes it
again; `helm test RELEASE --logs` names the Secret's rights on the line
"the snapshot keys' Secret".

> … is not the capture's own directory (the app made it?)

The capture's images directory (`/work/images`) already existed and
another user owned it: the app made it in the capture pod before the
capture did. Ashrigg writes the images there itself; don't make that
directory from the app or its start script.

> the capture has no seccomp filter

The capture pod's kit returned no seccomp filter for the restored app,
which every capture has: the kit in the capture pod is not the one this
`ashrigg` made, or its answer was cut. Push again; if it repeats, run
`ashrigg cluster diagnose` and send the file with a ticket.

> the image has no entrypoint or command

Set `cmd:` (or the language's entrypoint) in ashrigg.yaml.

> The capture failed: the app exited (exit code …) before it was captured: it must start and keep serving in the capture pod, whose root is writable and whose /tmp is a 64 MiB memory emptyDir, as the generated pods' is

The app stopped at start in the capture pod; its last log lines follow
the message. A setting it needs (`env:` in ashrigg.yaml), a service it
reaches, or room it wants on disk is missing there. Jellyfin, for one,
wants 2 GiB free in its data directory: point that at a directory of its
own (`JELLYFIN_DATA_DIR=/var/lib/jellyfin/data`), not `/tmp`.

> the service never became idle with a listening TCP socket (last seen: …)

The app never listened on a TCP port, or kept working without settling.
Check that it starts in a plain run (`ashrigg run`), and that it
listens on the port the image declares.
If the last thing seen "waits for file changes (inotify)", the app
watches files (ASP.NET Core's configuration reload, its static files or
views, a log configuration watcher): a snapshot can't keep those
watches, so turn the watching off or make it poll. For .NET,
`DOTNET_USE_POLLING_FILE_WATCHER=true` makes its file providers
poll; `dotnet: {k8s_snapshot: true}`
sets it in the capture and restore pods only. An app whose own
watcher ignores that setting can't be captured.
If it "waits in syscall … (.NET's debugger pipe, …)", the .NET runtime
waits for a debugger on its diagnostics pipe; that is the first thing a
.NET app without `dotnet: {k8s_snapshot: true}` meets: the setting turns the diagnostics off in the capture and
restore pods.

> warm-up request GET … did not succeed

The warm-up path answered an error. Name one that answers 200
(`--k8s-snapshot-warmup PATH`), or `none`.

> the service did not get ready for its snapshot within … (its snapshot hook's threads: …)

The service's snapshot hook (Java's agent, Node's, Python's) could not
get the app's threads ready in time, most often because one was blocked
in native code. Try again; if it persists, send `cluster diagnose`'s
file.

> the app's stdio is neither pipes nor /dev/null (…)

The app reopened its standard input or output onto a file or terminal,
which a restore pod can't recreate. Log to stdout as started.

> process … maps memfd:… shared while it is held open; a rootless CRIU restore would give the mappings and the descriptor separate memory

The app maps a memory file twice, and a restore would split the two
views, so it would crash after restoring. .NET's JIT does this
(`memfd:doublemapper`, its W^X scheme): a .NET image is not captured
unless the project opts in with `dotnet: {k8s_snapshot: true}` in
`ashrigg.yaml`, which runs the capture pod and restore pods (only) with
W^X off, the diagnostics socket off and polling file watchers, a
security trade-off (see [Snapshot a .NET app](kubernetes.md#snapshot-a-net-app)).
A NativeAOT build has no JIT and is captured without it.

> the service made or changed files in … after it started, … bytes, more than a snapshot carries (… bytes); the largest: …. Keep such data on a volume (a PersistentVolumeClaim), outside the image's directories

The app wrote more at start than a snapshot carries (256 MiB). Put that
data on a volume.

> the service made … at start, in the root directory, which a restore pod cannot carry: make it in a directory of its own

Files written directly in `/` can't be given an emptyDir. Have the app
write them in a directory (and `--k8s-writable` it if it is an image
directory).

> the service changed files in … while it was captured

The app was writing while it was dumped. Capture again; an app that
writes all the time can't be captured consistently.

> a thread of the service drew random bytes (glibc's getrandom, or BoringSSL's or AWS-LC's generator) while it was captured, so restores could share them

Restored pods would share random state drawn during the dump. Capture
again; if it repeats, the app draws random bytes continuously and is not
a candidate for snapshots.

> CRIU dump failed (…): …

CRIU could not dump the app; its own error follows. Send
`cluster diagnose`'s file with the capture pod's log.

> ashrigg library unresolved: …

> no clock tick rate

The pod kit's own programs could not start in the capture pod (a
missing library, no `/proc`). Use the builder image the chart names; a
custom one needs the kit's libraries.

> The capture reported CPU class …, not 16 hex digits: refusing to name a tag with it

> The snapshot tag … is longer than a registry accepts (128)

> The snapshot tag … is not a valid tag

> … is not a blob file

> … is neither a file nor a directory

> The capture's output starts with … (…), not meta.json

> The capture's meta.json holds … bytes, more than …

> The capture's output holds … (…), beside meta.json and images' files and directories

> The capture's images hold more than the … bytes its meta.json states

> The capture's output holds …, outside its directory

> The capture names a carried directory … that a snapshot cannot carry

> The capture states …, which is not printable

> The capture records a setting … that is not a variable's name and hash

> The capture holds …, which a capture never writes and CRIU would restore as the container's root

The capture pod's output is checked before anything is pushed; these
mean it was not what Ashrigg's capture writes (a changed builder image
or kit, or something else in the pod). Nothing was pushed. Capture again
with the chart's images; if it repeats, send `cluster diagnose`'s file.

> The snapshot was captured with another pod kit

The kit in the cluster changed while it captured (an upgrade during the
run). Capture again.

## Restore pods

A restore pod never fails because of its snapshot: it starts the app
normally and its log says why, first `ashrigg-init: … starting the
program instead of the snapshot`, then, when CRIU itself failed,
`ashrigg-init: why: CRIU: …` with CRIU's first error and where its
whole log is, and a hint where the cause is known. The reasons:

> unknown snapshot format … (this Ashrigg reads …)

The snapshot was made by another Ashrigg release. Capture it again
with the release that builds the image.

> invalid clocks in the snapshot

> invalid carried directory … in the snapshot

> invalid PIDs in the snapshot

> invalid stdio in the snapshot

> invalid image marker in the snapshot

> a snapshot with a settings record or sealed images, and no image marker

The snapshot's metadata is not what a capture writes; the pod starts
normally. Capture again.

`… the pod's image is not the one this snapshot was captured from`: the
Deployment's image changed (a new build) while its snapshot is the old
one's. Capture the new image (`cluster build` with
`cluster.snapshot.enabled` does it each build).

`[snapshot] the snapshot's record of the capture's settings cannot be
read (… is more than … bytes)`: the record among the snapshot's images
(`ashrigg-settings.json`, at most 16 MiB) is not what a capture writes;
the pod starts normally. Capture again.

`[snapshot] the pod's settings differ from the capture's (NAMES):
push --k8s-snapshot again`: the pod's environment is not the capture
pod's (a rotated Secret, an edited ConfigMap, a variable added to the
Deployment or removed). The restored process would keep the old values,
so the pod starts normally. Capture again with the same
`--k8s-env-from`; a variable that differs per pod by design (the
downward API's) belongs in a downwardAPI volume's file.

`[snapshot] the snapshot's images could not be opened (…)`: the
restore pod could not open the sealed images. "its key is
not in the pod": the Secret `ashrigg-snapshot-<name>` (with Ashrigg
Cluster, the chart's `RELEASE-snapshot-keys`) is not in the
pod's namespace (restore pods run in the capture's `--k8s-namespace`,
or copy the Secret), or it no longer holds this snapshot's key (it keeps
the newest 8): capture again. "do not open with this key": the Secret's
entry was changed by hand.

`ashrigg-init: why: CRIU: … files-reg.c …` with the hint "a file the
app held open at capture is missing or changed in this pod": keep files
the app writes at start on a volume, or `push --k8s-writable DIR` for an
image directory.

`… cannot recreate the snapshot's tmpfs files`: a restarted pod found
its emptyDirs filled by its earlier attempt; the first attempt's CRIU log
is `restore.log.previous` beside `restore.log`. It also appears when the
snapshot's files belong in a directory the Deployment doesn't mount as
one of its own emptyDirs (a volume mounted there, or one mounted below
it). Ashrigg writes only into those emptyDirs, so generate the manifest
again with `ashrigg push … --k8s-manifest FILE` (and `--k8s-snapshot`) and keep other volumes out of those directories.

A restored app that answers errors for a while after its restore (its
database pool replacing the connections the capture closed): set
`health:` to a path that reaches the database, and for Prisma close the
client after a restore (see [Know what a snapshot holds](kubernetes.md#know-what-a-snapshot-holds)).
