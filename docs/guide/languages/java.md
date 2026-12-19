# Java and Kotlin

This page takes a Java or Kotlin project, built with Maven or Gradle, from
its source to a running image: building it with or without a Dockerfile,
the locks Ashrigg reads, the Java version, the start command, running it,
and the errors JVM projects meet most.

```sh check=project:java-spring
ashrigg build
```

```text
[java] fetching the pinned JDK temurin-25.0.5.1+2-x64 (once, into the cache)
[java] build key miss … (compiled, layer recorded)
[phases] base=…ms jars=…ms dependency-layers=…ms javac+app-layer=…ms export=…ms
[layers] 47 total; dependency layers: 39 (39 newly written); application layer new; downloaded … bytes
[build] Java image sha256:… -> .ashrigg/oci-layout in …ms (no Maven, no Gradle, no dependency code, no container execution)
```

The image is the Eclipse Temurin JRE, pinned by digest, with each locked
jar in a layer of its own (at `/app/libs/`) and your classes in one
reproducible application jar. Maven and Gradle don't run at build time:
Ashrigg fetches each jar the lock lists, checks its SHA-256 or SHA-512,
and compiles your sources with `javac` (and `kotlinc`) itself.

## Build a project that has a Dockerfile

`ashrigg init` reads the Dockerfile once and writes `ashrigg.yaml`:

```sh check=project:java-dockerfile
ashrigg init
cat ashrigg.yaml
```

```text
[init] runtime java:25 from FROM maven:3.9-eclipse-temurin-25 (line 1)
[init] command "java -jar app.jar" kept as the project's entrypoint dev.ashrigg.spring.App
[init] port 8080 from EXPOSE
[init] the Dockerfile's other lines:
…
[init] wrote ./ashrigg.yaml
app: java-spring
runtime: java:25
entrypoint: dev.ashrigg.spring.App
port: 8080
```

What `init` does with a JVM Dockerfile's lines:

| In the Dockerfile | In `ashrigg.yaml` |
|---|---|
| `FROM eclipse-temurin:21-jre` (or the JDK image) | `runtime: java:21` |
| a build stage's `mvn package` or `gradle build` | nothing: the build compiles from the sources and the lock |
| `java -jar app.jar` on a jar it copies from the project | `java: { jar: … }`, which must be inside the project's Git work tree |
| `java -jar` on a jar a build stage makes | the main class found in the sources, with a note to run `ashrigg lock` |
| `JAVA_OPTS` or other JVM options | `java: { options: [...] }`; a variable the shell would expand at start is refused |
| `FROM jetty` with `start.jar --add-modules=…` | `java: { jetty: { modules: [...] } }` |
| a WAR deployed into Tomcat, TomEE, WildFly or Liberty | refused: a build with no `ashrigg.yaml` runs the WAR in Jetty instead |

[Build an existing project](../first-build.md) covers the rest of what
`init` maps.

## Build a project without a Dockerfile

A project with `pom.xml` or `build.gradle(.kts)` and its lock builds with
no `ashrigg.yaml`. Ashrigg finds the main class and says why:

```sh check=project:kotlin-ktor
ashrigg build
```

```text
[build] entrypoint: io.ktor.server.netty.EngineMain, chosen because the build file names it (start-class, mainClass or the application plugin's) (set entrypoint in ashrigg.yaml to choose another)
[java] build key miss … (compiled, layer recorded)
[phases] base=…ms jars=…ms dependency-layers=…ms javac+app-layer=…ms export=…ms
[layers] 63 total; dependency layers: 55 (53 newly written); application layer new; downloaded … bytes
[build] Java image sha256:… -> .ashrigg/oci-layout in …ms (no Maven, no Gradle, no dependency code, no container execution)
```

The main class is the first of:

1. the build file's: Maven's `start-class` or `mainClass`, Gradle's
   `application { mainClass }`;
2. the one class under `src/main/java` with `static void main(String`, or
   the one Kotlin file under `src/main/kotlin` with a top-level
   `fun main(` (`AppKt` for `App.kt`);
3. Jetty's start class, for a project whose build makes a WAR (below).

Several candidates stop the build and ask for `entrypoint`. The image's
name is `rootProject.name` in `settings.gradle(.kts)`, else the POM's
`artifactId`, else the directory's. The port is 8080.

Maven modules and Gradle projects of a multi-project build that the
built project depends on are compiled from their sources, each into its
own jar. Build from the module's directory (`ashrigg build service`).

## Know which locks Ashrigg reads

| Build | Lock | Written by `ashrigg lock` with |
|---|---|---|
| Maven | `lockfile.json` | the maven-lockfile plugin |
| Maven with `annotationProcessorPaths` | `processors.lockfile.json` beside it | the same, from the effective POM |
| Gradle | `gradle.lockfile` and `gradle/verification-metadata.xml` | Gradle's dependency locking and verification, through an init script; your build files stay as they are |

Only the runtime class path goes into the image. Maven's `provided` and
Gradle's `compileOnly` jars are on javac's class path but not in the
image. With `spring-boot-maven-plugin`, `spring-boot-devtools` and
`spring-boot-docker-compose` are left out, as its repackage leaves them
out.

Jars come from the repositories the lock names. A Maven project's
`~/.m2/settings.xml` mirrors and `<server>` credentials apply (with
`${env.NAME}` values); a Gradle repository's `credentials` are read as
Gradle reads them. Gradle builds don't read Maven's settings.

## Write or refresh the lock

```sh check=project:java-spring
ashrigg lock
```

```text
[lock] mvn -B -q -DincludeEnvironment=false -DchecksumMode=local io.github.chains-project:maven-lockfile:5.18.8:generate (writes lockfile.json)
…
[lock] with Maven … (pinned; a project's mvnw would pin its own)
[lock] 0 checksum(s) checked against the repositories, 452 kept from the previous lock, in …s
[lock] wrote lockfile.json
```

`ashrigg lock` runs the project's wrapper (`mvnw`, `gradlew`) when it has
one, else Maven 3.9.16 or Gradle 9.8.2, which Ashrigg pins and downloads
once, checked against their hashes. So two machines write the same lock.
It runs them with your JDK; when the build asks for another Java version
(a Gradle toolchain, or a failure on your JDK), it uses the JDK Ashrigg
pins for that version.

Commit every file `lock` writes, including `tool-facts.lock.json` where it
writes one. A build that needs another Maven or Gradle version gets it
from a wrapper: add one.

## Choose the Java version

The pinned versions are 8, 11, 17, 21, 25 and 27. The first of these
decides:

1. `runtime: java:21` in `ashrigg.yaml`;
2. the release the build file names (`maven.compiler.release`,
   `<release>`, `java.version`, a Gradle toolchain's `languageVersion`,
   `sourceCompatibility`, then Kotlin's `jvmTarget` or `jvmToolchain`),
   or, for a Maven module that names none, its nearest parent POM on disk
   that does (as `ashrigg lock` reads it); for a Gradle module that names
   none, its root build file's, else the newest one a convention plugin it
   applies names (a `.gradle` or `.gradle.kts` script in `buildSrc` or an
   included build such as `build-logic`; a plugin written as a class is
   not read, so set `runtime:`). It is taken up to the oldest pinned
   version at or above it (22 runs on 25);
3. else 25, the default.

```sh check=project:java21-hello
cat ashrigg.yaml
ashrigg run -d --name hello-java21 -p 8080:8080 .
curl -fsS --retry 60 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-java21
```

```text
app: java21-hello
runtime: java:21
entrypoint: dev.ashrigg.hello.App
port: 8080
hello-java21
Hello from Ashrigg (Java 21)
hello-java21
```

Sources compile with the Temurin JDK pinned for that version, which
Ashrigg downloads once into its store, with `javac --release N`. To
compile with your own JDK instead:

```yaml
java:
  jdk: host
```

On Windows and macOS no JDK is pinned: sources compile with your own JDK
(`javac` on `PATH`, or `JAVA_HOME`), so install one first.

## Build Kotlin

Kotlin sources (`src/main/kotlin`, and `.kt` files in `src/main/java`)
compile first, with the Kotlin compiler the lock pins, then the Java
sources against them:

```sh check=project:kotlin-gradle
cat ashrigg.yaml
ashrigg build
```

```text
app: kotlin-gradle
runtime: java:25
entrypoint: dev.ashrigg.kotlin.AppKt
port: 8080
[java] build key miss … (compiled, layer recorded)
[phases] base=…ms jars=…ms dependency-layers=…ms javac+app-layer=…ms export=…ms
[layers] 12 total; dependency layers: 4 (3 newly written); application layer new; downloaded … bytes
[build] Java image sha256:… -> .ashrigg/oci-layout in …ms (no Maven, no Gradle, no dependency code, no container execution)
```

| Kotlin feature | Supported |
|---|---|
| Gradle's `kotlin("jvm")`, Maven's `kotlin-maven-plugin` | yes; the compiler comes from the lock |
| compiler plugins `spring`, `jpa`, `allopen`, `noarg`, `serialization`, `lombok` | yes, with the options the build file gives them |
| `freeCompilerArgs` and `optIn` as string literals | yes |
| KSP (`com.google.devtools.ksp`) | yes, KSP2, from the lock |
| Kotlin Multiplatform with one JVM target | yes |
| kapt | no: use KSP, or build the classes yourself (below) |

Annotation processors (Lombok, MapStruct, Micronaut's) run in javac
when the lock has them: Gradle's `annotationProcessor` configuration, or
Maven's `annotationProcessorPaths`. They run confined, without the
network.

## Bring a jar you built

To keep your own Maven or Gradle build, point `java.jar` at its output.
Nothing is checked against a lock: the jar is your build's, trusted like
your sources.

```yaml
java:
  jar: target/*.jar
```

| `java.jar` | What runs |
|---|---|
| a Spring Boot jar (`mvn package`, `gradle bootJar`) | its `Start-Class`, each `BOOT-INF/lib` jar in a layer of its own |
| `target/quarkus-app` | Quarkus' fast-jar, as its own `Dockerfile.jvm` runs it |
| `build/install/NAME` (`gradle installDist`) | the start script's class, without the script |
| another executable jar | its `Main-Class`, with the jars its `Class-Path` names |
| a WAR | Jetty, as below |

One `*` in the file name matches one file, so a version bump needs no
edit. Scala projects use `java.classes` with the classes their own build
compiled (`build/classes/scala/main`, `target/classes`).

A project whose build makes a WAR runs in Jetty 12.1 on Java 17, 21 or 25,
deployed as the context `/`, with no setting. The build prints the Jetty
modules it chose from the servlet API; `java.jetty.modules` replaces
them.

## Set the start command

```yaml
runtime: java:25
entrypoint: dev.ashrigg.spring.App
args: [--spring.profiles.active=prod]
port: 8080
java:
  options: [-XX:MaxRAMPercentage=75.0, -XX:TieredStopAtLevel=1]
```

| Key | What it takes |
|---|---|
| `entrypoint` | the main class |
| `args` | its arguments; they become the image's `Cmd` |
| `port` | the port it listens on, 8080 without it |
| `java.options` | the JVM's options, replacing the default `-XX:MaxRAMPercentage=75.0` |

The image runs `java` with the options, the class path and the main
class, with no shell. `ashrigg run IMAGE ARGS` replaces `args`.

The JVM sees its container's memory and CPU limits under
`/sys/fs/cgroup`, so `--memory 1g` sizes the heap.

## Add system packages

A jar whose native library loads a system library needs it in the image.
List the package under `packages:` (Java's base is Ubuntu, so these are
Ubuntu's packages), run `ashrigg lock`, and commit
`system-packages.lock.json`:

```yaml
packages: [libjemalloc2]
```

The build warns when a dependency jar's native library needs a library
the image lacks.

## Run it

```sh check=project:java-hello,service
ashrigg run -p 8080:8080 .
```

`-p 8080:8080` publishes the service's port 8080 on `127.0.0.1:8080`. In
the background:

```sh check=project:java-hello
ashrigg run -d --name hello-java -p 8080:8080 .
curl -fsS --retry 60 --retry-delay 1 --retry-all-errors http://127.0.0.1:8080/
ashrigg rm -f hello-java
```

```text
hello-java
Hello from Ashrigg (Java 25)
hello-java
```

`ashrigg run` also trains a JVM AOT cache for the image in the
background, at idle priority (on JDK 25 and later; class-data sharing on
JDK 13 to 24), so later runs of the same image and settings start faster.
`--jvm-aot false` turns it off. Docker and Kubernetes start the image
without it. [Run an image](../run.md) covers `-d`, volumes, limits and
the rest.

## Start faster with `--snapshot`

```sh check=project:java-hello,service
ashrigg run --snapshot -p 8080:8080 .
```

The first `ashrigg run --snapshot` starts the service and saves a
snapshot once it is idle and listening. Before saving, it requests `/`
once, so that code is already compiled in every copy;
`--snapshot-warmup PATH` names other paths, and `none` skips it. Later
runs restore the snapshot instead of starting the JVM and your
application again.

Each restored copy gets fresh random state: `Math.random()`,
`ThreadLocalRandom`, `SplittableRandom` and every `SecureRandom` are
reseeded before it serves. A `java.util.Random` your code creates with
its own seed is left alone, and secrets the service made before the
snapshot are the same in every copy.

Libraries that use the CRaC API (`org.crac`), such as Spring Framework
6.1 and later and HikariCP, close and reopen their connections around the
snapshot on the stock Temurin JRE, with no change.

[Snapshots] (../snapshots.md) says what
the snapshot needs and how to move it to another host.

## Fix common errors

### Dependencies with no lock

```text
pom.xml declares dependencies but there is no lockfile.json; create one with `ashrigg lock` (`mvn io.github.chains-project:maven-lockfile:generate`)
```

**Fix:** run `ashrigg lock` and commit the lock. For Gradle the message
names `gradle.lockfile`, which `ashrigg lock` writes with
`gradle/verification-metadata.xml`.

### Several main classes

```text
Several main classes (com.example.App, com.example.Tool); set entrypoint in ashrigg.yaml
```

**Fix:** set `entrypoint:` to the class that starts the application, or
name it in the build file (`mainClass`, `start-class`).

### No JDK for that Java version

```text
No JDK is pinned for Java 26 (pinned: …); set `java: { jdk: host }` in ashrigg.yaml to compile with the host's JDK
```

**Fix:** set `runtime:` to a pinned version, or compile with your own JDK
(`java: { jdk: host }`).

### kapt

```text
The Kotlin compiler plugin kapt is not supported (use KSP, which Ashrigg runs from the lock, or java.classes)
```

Maven's build says `…: kapt is not supported yet; build the classes
yourself and use java.classes`.

**Fix:** move the processor to KSP, or build the classes with Gradle and
set `java.classes`.

### A native library the image lacks

```text
[java] warning: …'s … needs libjemalloc.so.2, which … lacks; if the app loads it, it stops with UnsatisfiedLinkError: add the libraries' Debian packages to packages: … and run `ashrigg lock` …
```

**Fix:** add the package it names under `packages:`, then `ashrigg lock`.
Java's bases are Ubuntu's, so these are Ubuntu packages, whatever the
warning calls them.

### Maven ignores your proxy

```text
HTTPS_PROXY is set, but Maven does not read it: give the proxy in ~/.m2/settings.xml under <proxies> …
```

**Fix:** give Maven `<proxies>` in `~/.m2/settings.xml`, or Gradle
`systemProp.https.proxyHost` and `systemProp.https.proxyPort` in
`~/.gradle/gradle.properties`, then lock again.

[Fix a problem](../troubleshooting.md#java-and-kotlin) lists more messages.

Next: [Run an image](../run.md), or [Push an image to a registry](../push.md).
