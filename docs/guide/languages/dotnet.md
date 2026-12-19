# C# and F#

This page takes a .NET project, in C# or F#, from its source to a running
image: building it with or without a Dockerfile, the locks Ashrigg reads,
the .NET version, solutions and project references, NativeAOT, the start
command, running it, and the errors .NET projects meet most.

```sh check=project:csharp-hello
ashrigg build
```

```text
[build] entrypoint: csharp-hello.dll, chosen because it is the assembly csharp-hello.csproj publishes (set entrypoint in ashrigg.yaml to choose another)
…
[dotnet-build] build key miss … (output recorded)
[phases] packages=…ms publish=…ms base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 19 total; dependency layers: 11 (11 newly written); application layer new; downloaded … bytes
[build] C# image sha256:… -> .ashrigg/oci-layout in …ms (no NuGet network access during the build; packages verified by contentHash, no container execution)
```

The image is Microsoft's ASP.NET Core runtime image, pinned by digest,
with one layer per locked NuGet package and one for the rest of
`dotnet publish`'s output. Ashrigg fetches each package the lock lists
and checks it against the lock's `contentHash`; your .NET SDK then
restores from those checked packages offline and publishes. The
publish is framework-dependent, and the image runs
`dotnet /app/NAME.dll`. Where a `NuGet.Config` names feeds (the .NET SDK
writes one with nuget.org on its first restore), the build first lists
them in the order it asks them:

```text
[dotnet-build] NuGet feeds, in order: https://api.nuget.org/v3/index.json (package source nuget.org of …/.nuget/NuGet/NuGet.Config)
```

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`. The
example keeps its Dockerfile under `bench/`, so `--file` names it:

```sh check=project:csharp-hello
ashrigg init --file bench/Dockerfile
cat ashrigg.yaml
```

```text
…
[init] wrote …ashrigg.yaml
app: …
runtime: dotnet:10
entrypoint: csharp-hello.dll
port: 8080
…
```

What `init` does with a .NET Dockerfile's lines:

| In the Dockerfile | In `ashrigg.yaml` |
|---|---|
| `FROM mcr.microsoft.com/dotnet/aspnet:10.0` | `runtime: dotnet:10` |
| `dotnet restore`, `dotnet publish` in a build stage | nothing: the build restores and publishes from the lock |
| `/p:NAME=VALUE` on those lines | `dotnet: { properties: [NAME=VALUE] }`, except the properties Ashrigg sets itself |
| `ENTRYPOINT ["dotnet", "App.dll"]` | `entrypoint: App.dll` |
| `EXPOSE 8080` | `port: 8080` |

[Build an existing project](../first-build.md) covers the rest of what
`init` maps.

## Build a project without a Dockerfile

A directory with one `.csproj` or `.fsproj` and its lock builds with no
`ashrigg.yaml`. Ashrigg names the assembly it starts and says why:

```sh check=project:fsharp-hello
ashrigg build
```

```text
[build] entrypoint: fsharp-hello.dll, chosen because it is the assembly fsharp-hello.fsproj publishes (set entrypoint in ashrigg.yaml to choose another)
…
[dotnet-build] build key miss … (output recorded)
[phases] packages=…ms publish=…ms base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 10 total; dependency layers: 2 (1 newly written); application layer new; downloaded … bytes
[build] F# image sha256:… -> .ashrigg/oci-layout in …ms (no NuGet network access during the build; packages verified by contentHash, no container execution)
```

The entrypoint is `<AssemblyName>.dll`, else the project file's name. The
image's name is the project file's name in lower case. The port is 8080,
unless `appsettings.json`'s `Urls` or a Kestrel endpoint, or a literal
port in the code (`UseUrls("http://*:5000")`), names one.

A directory with no project file and one solution (`.sln` or `.slnx`)
builds the solution's one application project: the Web or Worker SDK, or
`<OutputType>Exe</OutputType>`. Test projects, Aspire hosts and .NET
Framework projects are left out:

```sh check=project:csharp-projects
ashrigg build
```

```text
[build] entrypoint: App.dll, chosen because it is the assembly App.csproj publishes (set entrypoint in ashrigg.yaml to choose another)
[dotnet-build] solution's application project: ./App/App.csproj
[dotnet-build] build key miss … (output recorded)
[phases] packages=…ms publish=…ms base=…ms dependency-layers=…ms app-layer=…ms export=…ms
[layers] 9 total; dependency layers: 1 (0 newly written); application layer new; downloaded … bytes
[build] C# image sha256:… -> .ashrigg/oci-layout in …ms (no NuGet network access during the build; packages verified by contentHash, no container execution)
```

Several application projects stop the build, naming them; build the one
you want from its directory. Visual Basic projects are refused.

## Know which locks Ashrigg reads

| File | Written by `ashrigg lock` with | What it holds |
|---|---|---|
| `packages.lock.json` | `dotnet restore --use-lock-file` | each package with its version and `contentHash`, per project |
| `dotnet-packs.lock.json` | the same restore | targeting, runtime and NativeAOT packs the restore downloads, which `packages.lock.json` doesn't list |
| `msbuild-sdks.lock.json` | the same restore | MSBuild project SDKs from NuGet (`<Sdk Name="…" />`) |
| `tool-facts.lock.json` | MSBuild, asked offline | a framework, assembly name or reference set through an MSBuild property |
| `libman.lock.json` | Ashrigg, from `libman.json` | each client library file's URL and SHA-256 |

Commit every file `lock` writes. Set
`<RestorePackagesWithLockFile>true</RestorePackagesWithLockFile>` in the
project, so your own restores keep the lock too. The SDK picks the packs'
versions, so run `ashrigg lock` again after an SDK upgrade.

```sh check=project:csharp-hello
ashrigg lock
```

```text
[lock] dotnet restore --use-lock-file (writes packages.lock.json in each project)
[lock] with dotnet …: the project doesn't pin it, so another version may write different bytes for the same resolution; global.json's sdk.version pins it
  Determining projects to restore...
  Restored …/csharp-hello.csproj (in …).
[lock] wrote packages.lock.json in each project
```

Packages come from the feeds your `NuGet.Config` files name (the
project's directory and those above it, then
`~/.nuget/NuGet/NuGet.Config`), with their credentials, or from
`ASHRIGG_NUGET_URL`. Only the `contentHash` decides what is accepted. A
`NuGet.Config` in the project is left out of the image. [Build behind a
company mirror or proxy](../mirrors.md#point-each-language-at-its-mirror)
shows the settings.

## Choose the .NET version

The pinned versions are 10 (the default) and 11. The runtime is
`dotnet:<major>` from the project's `<TargetFramework>` (`net10.0`), or
from the nearest `Directory.Build.props` above it. .NET doesn't run an
application on another major version, so the framework must be a pinned
one:

| The project targets | The image |
|---|---|
| `net10.0` or `net11.0` | that version's ASP.NET Core base |
| several (`<TargetFrameworks>net8.0;net10.0</TargetFrameworks>`) | the newest with a pinned base, built alone |
| only an older version (`net8.0`) | refused: change the framework, or set `runtime` and `base` in `ashrigg.yaml` |

Your SDK compiles, so `dotnet` on `PATH` must build that framework: the
.NET 10 SDK for `net10.0`, the .NET 11 SDK for `net11.0`.

## Build several projects

`<ProjectReference>` paths are followed, in the project file and in the
`Directory.Build.props` and `.targets` above it, and each referenced
project is copied and built with the project. Settings files in a parent
directory (`Directory.Build.props`, `Directory.Packages.props`,
`global.json`, `.editorconfig`) and the files they import come too, and
the build names them:

```text
[dotnet-build] settings from a parent directory: …/Directory.Build.props
```

Every project, import and linked file must be inside the Git work tree
that holds the project; keep a multi-project solution in one repository.
A framework, assembly name or reference set through an MSBuild property
in an import is read from MSBuild's answer, which `ashrigg lock` records.

## Build F#

F# projects (`.fsproj`) go through the same lock, restore and publish.
The F# SDK brings its own FSharp.Core, which differs by SDK version and
architecture. For a lock that builds on every machine, set both in the
project before locking:

```xml
<PropertyGroup>
  <DisableImplicitLibraryPacksFolder>true</DisableImplicitLibraryPacksFolder>
  <DisableImplicitFSharpCoreReference>true</DisableImplicitFSharpCoreReference>
</PropertyGroup>
<ItemGroup>
  <PackageReference Include="FSharp.Core" Version="10.1.403" />
</ItemGroup>
```

The first makes the lock name nuget.org's FSharp.Core; the second keeps
its version fixed when the SDK changes. Both F# examples set them.

## Pass MSBuild properties

```yaml
dotnet:
  properties: [CSharpier_Bypass=true]
```

Each entry reaches the restore and the publish as `-p:NAME=VALUE`, and
`ashrigg lock` passes it too. Properties Ashrigg sets itself
(`Configuration`, `RuntimeIdentifier`, `SelfContained` and others) are
refused.

A project that publishes self-contained, trimmed or as a single file is
published framework-dependent instead, on the pinned base, and the build
says so. To ship the runtime with the program, use NativeAOT.

MSBuild runs the project's targets and those its packages bring, confined:
no network, and files read-only outside the build's copy. A package
target that downloads a file fails, and the message names the package and
its targets file.

## Publish with NativeAOT

A project, or a `Directory.Build.props` above it, that sets
`<PublishAot>true</PublishAot>` is published as a native program:

```xml
<PropertyGroup>
  <PublishAot>true</PublishAot>
  <InvariantGlobalization>true</InvariantGlobalization>
</PropertyGroup>
```

Run `ashrigg lock`, which pins the NativeAOT packs in
`dotnet-packs.lock.json`. The ILCompiler compiles and links with your
clang (else gcc), and the program lands on `distroless/cc-debian13`, the
glibc base, at `/app/NAME`; its debug symbols are left out.

| Need | What to do |
|---|---|
| Globalization | set `InvariantGlobalization`, or add ICU: `packages: [libicu76]`, then `ashrigg lock` |
| Another base | `base:` in `ashrigg.yaml` |
| A Windows or macOS host, or another architecture | publish yourself and build from the output, below |

NativeAOT compiles for the machine it runs on, so Ashrigg publishes it on
Linux, for the host's architecture. Elsewhere, publish the binary
yourself and package it as a compiled program:

```sh skip=needs a NativeAOT project
dotnet publish src/App -r linux-x64 -o dist
ashrigg build image/ --artifact dist
```

with `image/ashrigg.yaml`:

```yaml
app: my-app
runtime: cc:glibc
entrypoint: App
port: 8080
env:
  ASPNETCORE_HTTP_PORTS: "8080"
```

## Add system packages

A package whose native library loads a system library (`libfontconfig1`,
`ffmpeg`) needs it in the image. List it under
`packages:`, run `ashrigg lock`, and commit `system-packages.lock.json`:

```yaml
packages: [libfontconfig1]
```

`lock` resolves the packages against the base's own release. They are
installed in one layer above the base.

## Set the start command

```yaml
app: csharp-hello
runtime: dotnet:10
entrypoint: csharp-hello.dll
port: 8080
```

| Key | What it takes |
|---|---|
| `entrypoint` | the assembly, `NAME.dll` (the program's name with NativeAOT) |
| `args` | its arguments; they become the image's `Cmd` |
| `port` | the port it listens on, 8080 without it; it sets `ASPNETCORE_HTTP_PORTS` |
| `env` | variables; `ASPNETCORE_URLS` or `ASPNETCORE_HTTP_PORTS` here replace the port's setting |

The image runs from `/app` with the base's environment.
`ashrigg run IMAGE ARGS` replaces `args`.

## Run it

```sh check=project:csharp-hello,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. In
the background:

```sh check=project:csharp-hello
ashrigg run -d --name hello-cs -p 8080:8080 .
curl -fsS --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-cs
```

```text
hello-cs
Hello from Ashrigg (C#, .NET 10.0.15): forty-two
hello-cs
```

[Run an image](../run.md) covers `-d`, volumes, limits and the rest.

## Start with `--snapshot`

```sh check=project:csharp-hello,service
ashrigg run --snapshot -p 8080:8080 .
```

A .NET image that JIT-compiles, as every image on Microsoft's runtime
does, can't be snapshotted: the service starts as without `--snapshot`,
with a warning:

```text
[run] warning: running without a snapshot: --snapshot does not support .NET images: … A NativeAOT program has no JIT: set `<PublishAot>true</PublishAot>` and Ashrigg publishes one (…); that image snapshots
```

A NativeAOT image snapshots. The first `ashrigg run --snapshot` starts
the service and saves a snapshot once it is idle and listening; later runs
restore it instead of starting the program. ASP.NET Core looks idle only
without its diagnostics channel and its configuration file watcher, so
pass both variables:

```sh skip=needs a NativeAOT project
ashrigg run --snapshot -p 8080:8080 \
  -e DOTNET_EnableDiagnostics=0 -e DOTNET_hostBuilder__reloadConfigOnChange=false .
```

A NativeAOT program already starts fast, so the gain is small. .NET has
no reseeding in restored copies: `Random.Shared`, the `Random` objects
made at start and string hashing are the same in every copy.
`RandomNumberGenerator`, `Guid.NewGuid()` and a `new Random()` made later
read the kernel and stay unique; use them for anything secret.

On Kubernetes, a project can let a JIT app be captured in pods alone:
[Snapshot a .NET app](../kubernetes.md#snapshot-a-net-app).

## Fix common errors

### Packages with no lock

```text
….csproj references packages but there is no packages.lock.json; create one with `ashrigg lock` (`dotnet restore --use-lock-file`)
```

**Fix:** run `ashrigg lock` and commit `packages.lock.json` (one per
project).

### A .NET version with no base

```text
….csproj targets .NET 8; Ashrigg pins a base for .NET 10, 11 (set runtime and base in ashrigg.yaml)
```

**Fix:** target `net10.0` or `net11.0`, or set `runtime:` and a `base:`
of that version by digest.

### No .NET SDK

```text
.NET builds (C# and F#) need the .NET SDK: put dotnet on PATH
```

**Fix:** install the .NET SDK for the project's framework.

### Packs the lock doesn't list

```text
The restore wants .NET runtime packs (…), which packages.lock.json does not list: a project sets RuntimeIdentifier(s), NativeAOT, a self-contained or ReadyToRun publish, or an apphost for another platform. Run `ashrigg lock`: it pins the packs the restore downloads in … (run it again when the SDK changes, since the SDK picks their versions). …
```

**Fix:** run `ashrigg lock` and commit `dotnet-packs.lock.json`; run it
again after an SDK upgrade. A project on an older framework than the SDK
gets the same message for targeting packs.

### A framework set through a property

```text
….csproj sets TargetFramework through an MSBuild expression ($(NetVersion)), which Ashrigg does not evaluate; run `ashrigg lock`, which asks MSBuild for it
```

**Fix:** run `ashrigg lock` and commit `tool-facts.lock.json`. The build
warns when one of the files that answer came from changes; lock again
then.

### FSharp.Core changed with the SDK

```text
packages.lock.json has FSharp.Core …, but this .NET SDK's implicit reference asks for … (NU1004): the SDK picks FSharp.Core's version, so a lock made with another SDK no longer matches. Name it in the project, so the lock holds with any SDK: …
```

**Fix:** name FSharp.Core in the project, as in [Build F#](#build-f).

### NativeAOT without ICU

```text
….csproj sets PublishAot without <InvariantGlobalization>true</InvariantGlobalization>: the program loads ICU when it starts, and the glibc base it runs on has none. Set InvariantGlobalization (the webapiaot template does), or add ICU to ashrigg.yaml's packages: (`packages: [libicu76]`) and run `ashrigg lock` (…)
```

**Fix:** set `InvariantGlobalization`, or add `libicu76` under
`packages:` and lock.

### Several project files

```text
… has several project files (.csproj, .fsproj); Ashrigg builds one project per directory
```

**Fix:** build each project from its own directory, or from a solution.

[Fix a problem](../troubleshooting.md#net) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
