# The builder image the chart's Jobs run: Ashrigg, git, kubectl and CRIU on
# Ubuntu 26.04. Ashrigg publishes no builder image; build this one and push
# it to your own registry (README.md, "Quick start"):
#
#   docker build -t REGISTRY/ashrigg-builder:VERSION --build-arg ASHRIGG_VERSION=VERSION .
#
# Every download is pinned and checked: the base by digest, Ubuntu's
# packages by its signed archive, CRIU 4.2.1 (criu, libcompel1) from
# Debian's archive by SHA-256 (the guard-region fix Ubuntu 26.04's 4.2
# lacks; the same files as Ashrigg's WSL distribution and macOS VM),
# kubectl by SHA-256, and Ashrigg's binary against its release's
# SHA256SUMS. Canonical and Debian build and distribute the GPL packages;
# this file only names them.
#
# Your own Ashrigg binary instead of a release's (a build of your own, or
# a machine with no access to the release): put it in a directory as
# `ashrigg` and pass `--build-context ashrigg=DIR` (BuildKit or Podman).

ARG BASE=ubuntu:26.04@sha256:d66b366dac61b575bee2aef07e9c26e8070096fbe84a3d4d3eb0da069b5d76db

FROM $BASE AS release
ARG ASHRIGG_VERSION=""
# The repository whose releases install.sh reads.
ARG ASHRIGG_REPO=ashrigg/ashrigg
ARG TARGETARCH
RUN set -eu; \
    [ -n "$ASHRIGG_VERSION" ] || { echo "Name the Ashrigg release to install: --build-arg ASHRIGG_VERSION=v1.0.0 (or --build-context ashrigg=DIR for a binary of your own)" >&2; exit 1; }; \
    case "${TARGETARCH:-$(dpkg --print-architecture)}" in \
      amd64) asset=ashrigg-linux-x86_64 ;; \
      arm64) asset=ashrigg-linux-arm64 ;; \
      *) echo "No Ashrigg release for ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    apt-get update -qq && apt-get install -y -qq --no-install-recommends ca-certificates curl > /dev/null; \
    cd /tmp; \
    for f in "$asset" SHA256SUMS; do \
      curl --proto '=https' --tlsv1.2 -fsSL -o "$f" "https://github.com/$ASHRIGG_REPO/releases/download/$ASHRIGG_VERSION/$f"; \
    done; \
    grep " $asset\$" SHA256SUMS | sha256sum -c --quiet; \
    mkdir /out && install -m 755 "$asset" /out/ashrigg

# The binary alone: `--build-context ashrigg=DIR` replaces this stage.
FROM scratch AS ashrigg
COPY --from=release /out/ashrigg /ashrigg

FROM $BASE
ARG TARGETARCH
ARG KUBECTL_VERSION=v1.37.0
ARG KUBECTL_SHA256_AMD64=6129359f4e1f3848a5572ccb0b26cf28b8ca08cef38c95a765b2f64a2c961a2f
ARG KUBECTL_SHA256_ARM64=922df28df248cc00a9e025f947704f1d1482de64ece54cfe57e61f19eaf1eef3
ARG DEBIAN_SNAPSHOT=https://snapshot.debian.org/archive/debian/20261108T082754Z
ARG CRIU_SHA256_AMD64="4039578de7dd6480964754c1348416f0f0658fba3eadaa918bfe43e9a5fb9b04 c41087440d28973c9abc04dcd31674a28969e5dc0cefde5023a89aaf07ef357d"
ARG CRIU_SHA256_ARM64="ad7dd296f5f6686ab3fdee3f983c942b8fe54af2fb3658d0cc37cd7298e2bc8d 784661b2314e4b55070d80f5cbd4b3975694a6cb4d016a7834011c919a887279"
# git for the clone and git dependencies, Python with pip for sdists, make
# for build scripts that run it. Add your projects' other tools (Node.js
# for node.build) in an image FROM this one (README.md).
RUN set -eu; \
    arch=${TARGETARCH:-$(dpkg --print-architecture)}; \
    case "$arch" in \
      amd64) kubectl_sha256=$KUBECTL_SHA256_AMD64; criu_sha256=$CRIU_SHA256_AMD64 ;; \
      arm64) kubectl_sha256=$KUBECTL_SHA256_ARM64; criu_sha256=$CRIU_SHA256_ARM64 ;; \
      *) echo "No builder image for $arch" >&2; exit 1 ;; \
    esac; \
    apt-get update -qq && apt-get install -y -qq --no-install-recommends ca-certificates curl > /dev/null; \
    mkdir /tmp/debs && cd /tmp/debs; \
    set -- $criu_sha256; \
    for package in "criu $1" "libcompel1 $2"; do \
      set -- $package; \
      curl --proto '=https' --tlsv1.2 -fsSL -o "$1.deb" "$DEBIAN_SNAPSHOT/pool/main/c/criu/${1}_4.2.1-1_$arch.deb"; \
      echo "$2  $1.deb" | sha256sum -c --quiet; \
    done; \
    chmod 644 *.deb; \
    apt-get install -y -qq --no-install-recommends git python3 python3-pip make ./criu.deb ./libcompel1.deb > /dev/null; \
    curl --proto '=https' --tlsv1.2 -fsSL -o /usr/local/bin/kubectl "https://dl.k8s.io/release/$KUBECTL_VERSION/bin/linux/$arch/kubectl"; \
    echo "$kubectl_sha256  /usr/local/bin/kubectl" | sha256sum -c --quiet; \
    chmod 755 /usr/local/bin/kubectl; \
    apt-get purge -y -qq curl > /dev/null && apt-get autoremove -y -qq > /dev/null; \
    cd / && rm -rf /tmp/debs /var/lib/apt/lists/*; \
    criu --version | grep -q '^Version: 4\.2\.1$'
COPY --from=ashrigg /ashrigg /usr/local/bin/ashrigg
# The chart's Cluster Job runs `ashrigg-cluster`.
RUN ln -s ashrigg /usr/local/bin/ashrigg-cluster && ashrigg --version
# The chart's pods run as 1000 (Ubuntu's `ubuntu` user); HOME is the Job's.
USER 1000
