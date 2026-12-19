#!/bin/sh
# The Ashrigg Feature's install step:
# runs as root while the dev container's image is built. Downloads the Linux
# binary for this machine and SHA256SUMS, checks the binary against them
# (and against the `sha256` option when set), and installs it to
# /usr/local/bin, inside the image rather than the workspace, whose bind
# mount refuses `chmod +x` on Windows. With `criu`, also installs CRIU where
# apt has it. Not uidmap: in a dev container its setuid helpers can't map
# (Docker drops CAP_SYS_ADMIN), and Ashrigg runs an image's user with the
# caller's own IDs there instead.
#
# Options arrive as VERSION, URL, SHA256 and CRIU.
set -eu
version=${VERSION:-latest}
url=${URL:-}
want=${SHA256:-}
criu=${CRIU:-true}
repo=ashrigg/ashrigg

case "$(uname -m)" in
  x86_64) asset=ashrigg-linux-x86_64 ;;
  aarch64|arm64) asset=ashrigg-linux-arm64 ;;
  *) echo "ashrigg feature: no Ashrigg release for $(uname -m)" >&2; exit 1 ;;
esac
if [ -n "$url" ]; then
  base=${url%/}
elif [ "$version" = latest ]; then
  base=https://github.com/$repo/releases/latest/download
else
  case "$version" in *[!A-Za-z0-9._-]*) echo "ashrigg feature: version must be a release tag or latest, not $version" >&2; exit 2 ;; esac
  base=https://github.com/$repo/releases/download/$version
fi
case "$base" in
  https://*) ;;
  *) [ -n "$want" ] || { echo "ashrigg feature: $base is not https; set the sha256 option to check the binary" >&2; exit 2; } ;;
esac

apt_updated=
apt_install() {
  [ -n "$apt_updated" ] || { apt-get update -qq; apt_updated=1; }
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "$@" > /dev/null
}
if ! command -v curl > /dev/null 2>&1 && ! command -v wget > /dev/null 2>&1; then
  command -v apt-get > /dev/null 2>&1 || { echo "ashrigg feature: needs curl or wget" >&2; exit 1; }
  apt_install curl ca-certificates
fi
fetch() {
  if command -v curl > /dev/null 2>&1; then curl -fsSL -o "$2" "$1"; else wget -q -O "$2" "$1"; fi \
    || { echo "ashrigg feature: cannot download $1" >&2; exit 1; }
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fetch "$base/$asset" "$work/$asset"
fetch "$base/SHA256SUMS" "$work/SHA256SUMS"
listed=$(sed -n "s/^\([0-9a-f]\{64\}\)  $asset\$/\1/p" "$work/SHA256SUMS")
[ -n "$listed" ] || { echo "ashrigg feature: SHA256SUMS from $base lists no $asset" >&2; exit 1; }
got=$(sha256sum "$work/$asset" | cut -d' ' -f1)
[ "$got" = "$listed" ] || { echo "ashrigg feature: $asset from $base does not match SHA256SUMS (got $got, listed $listed)" >&2; exit 1; }
if [ -n "$want" ] && [ "$got" != "$want" ]; then
  echo "ashrigg feature: $asset from $base does not match the sha256 option (got $got)" >&2
  exit 1
fi
install -m 755 "$work/$asset" /usr/local/bin/ashrigg
installed=$(/usr/local/bin/ashrigg --version) || { echo "ashrigg feature: /usr/local/bin/ashrigg does not run here" >&2; exit 1; }
[ -e /usr/local/bin/ashr ] || [ -L /usr/local/bin/ashr ] || ln -s ashrigg /usr/local/bin/ashr
echo "ashrigg feature: installed $installed to /usr/local/bin/ashrigg"

[ "$criu" = true ] || exit 0
if ! command -v apt-get > /dev/null 2>&1; then
  echo "ashrigg feature: no apt-get here: install CRIU yourself for run --snapshot"
  exit 0
fi
[ -n "$apt_updated" ] || { apt-get update -qq; apt_updated=1; }
if [ -n "$(apt-cache policy criu 2> /dev/null | sed -n 's/^ *Candidate: *//p' | grep -v '(none)')" ]; then
  apt_install criu
  v=$(criu --version | sed -n 's/^Version: *//p')
  echo "ashrigg feature: installed CRIU $v"
  # Before 4.2 CRIU can't dump sockets on Linux 6.16 and later (SO_PASSCRED).
  k=$(uname -r)
  case "$v" in [0-3].*|4.[01]|4.[01].*)
    [ "${k%%.*}" -lt 6 ] || { [ "${k%%.*}" = 6 ] && [ "$(echo "$k" | cut -d. -f2)" -lt 16 ]; } \
      || echo "ashrigg feature: note: CRIU $v can't take snapshots on this host's Linux $k (4.2 can): run --snapshot will run without one" ;;
  esac
else
  echo "ashrigg feature: this distribution has no criu package: run --snapshot warns and runs without a snapshot"
fi
rm -rf /var/lib/apt/lists/*
