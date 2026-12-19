#!/bin/sh
# Installs an Ashrigg release:
# downloads the binary for this machine with SHA256SUMS and the AppArmor
# profile, checks the checksum, and installs the binary. As root: to
# /usr/local/bin, and on a host that restricts unprivileged user namespaces
# (Ubuntu 23.10 and later) the profile to /etc/apparmor.d/ashrigg, loaded,
# so `run`, `--snapshot` and `compose` work. As a user: to ~/.local/bin, and
# when it is needed a copy of the profile for that exact path, with the two
# root commands that load it.
#
# Usage: install.sh [VERSION]       (default: the latest release, else the
#                                    newest pre-release while there is none)
#   ASHRIGG_INSTALL_REPO  owner/repo (default ashrigg/ashrigg)
#   PREFIX          install to PREFIX/bin instead
# A private repository's releases are read with `gh` (logged in); public
# ones with curl.
set -eu
repo=${ASHRIGG_INSTALL_REPO:-ashrigg/ashrigg}
version=${1:-}
case "$repo" in */*/*|/*|*/|*[!A-Za-z0-9._/-]*) echo "install.sh: ASHRIGG_INSTALL_REPO must be OWNER/REPO, not $repo" >&2; exit 2 ;; */*) ;; *) echo "install.sh: ASHRIGG_INSTALL_REPO must be OWNER/REPO, not $repo" >&2; exit 2 ;; esac
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) asset=ashrigg-linux-x86_64 ;;
  Linux-aarch64|Linux-arm64) asset=ashrigg-linux-arm64 ;;
  Darwin-x86_64) asset=ashrigg-macos-x86_64 ;;
  Darwin-arm64) asset=ashrigg-macos-arm64 ;;
  *) echo "install.sh: no Ashrigg release for $(uname -s) $(uname -m); on Windows download ashrigg-windows-x86_64.exe" >&2; exit 1 ;;
esac
if [ "$(id -u)" = 0 ]; then bin=${PREFIX:-/usr/local}/bin; else bin=${PREFIX:-$HOME/.local}/bin; fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

files="$asset SHA256SUMS"
[ "$(uname -s)" != Linux ] || files="$files ashrigg.apparmor"
if command -v gh > /dev/null 2>&1 && gh auth status > /dev/null 2>&1; then
  if [ -z "$version" ]; then
    # The latest release; else the newest full release, then any.
    version=$(gh release view -R "$repo" --json tagName -q .tagName 2> /dev/null \
      || gh release list -R "$repo" -L 1 --exclude-drafts --exclude-pre-releases --json tagName -q '.[0].tagName' 2> /dev/null || :)
    [ -n "$version" ] \
      || version=$(gh release list -R "$repo" -L 1 --exclude-drafts --json tagName -q '.[0].tagName')
  fi
  [ -n "$version" ] || { echo "install.sh: $repo has no release" >&2; exit 1; }
  set --
  for f in $files; do set -- "$@" -p "$f"; done
  gh release download "$version" -R "$repo" -D "$work" "$@" \
    || { echo "install.sh: cannot download $repo's release $version (gh's reason is above)" >&2; exit 1; }
else
  if [ -z "$version" ]; then
    # /releases/latest lands on the latest release's tag page; a repository
    # with only pre-releases (or none) lands on /releases, so ask the API.
    if url=$(curl --proto '=https' --tlsv1.2 -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$repo/releases/latest") \
      && case "$url" in */releases/tag/?*) true ;; *) false ;; esac; then
      version=${url##*/}
    else
      # Its own step: in a pipeline sh would report head's status, and an
      # unreachable or private repository would read as one with no release.
      list=$(curl --proto '=https' --tlsv1.2 -fsSL "https://api.github.com/repos/$repo/releases?per_page=1") \
        || { echo "install.sh: cannot reach $repo's releases (a private repository needs gh, logged in)" >&2; exit 1; }
      version=$(printf '%s\n' "$list" | sed -n 's/^ *"tag_name": *"\([^"]*\)".*/\1/p' | head -n 1)
      [ -n "$version" ] || { echo "install.sh: $repo has no release" >&2; exit 1; }
    fi
  fi
  for f in $files; do
    curl --proto '=https' --tlsv1.2 -fsSL -o "$work/$f" "https://github.com/$repo/releases/download/$version/$f" \
      || { case "$version" in v*) hint="a private repository needs gh, logged in" ;; *) hint="release tags start with v, as v1.0.0" ;; esac
           echo "install.sh: cannot download $f of $repo $version ($hint)" >&2; exit 1; }
  done
fi
# sha256sum, else macOS's shasum (only where there is no sha256sum: a
# mismatch is not retried).
check_sums() {
  if command -v sha256sum > /dev/null 2>&1; then sha256sum -c want; else shasum -a 256 -c want; fi
}
# gh downloads the patterns that match and says nothing of the rest (a
# release from before the rename has no ashrigg-* files).
for f in $files; do
  [ -f "$work/$f" ] || { echo "install.sh: $repo's release $version has no $f; give a version that has (install.sh VERSION)" >&2; exit 1; }
done
grep -q " $asset\$" "$work/SHA256SUMS" || { echo "install.sh: the SHA256SUMS of $repo $version lists no $asset" >&2; exit 1; }
(cd "$work" && grep " $asset\$" SHA256SUMS > want && check_sums > /dev/null 2>&1) \
  || { echo "install.sh: $asset does not match SHA256SUMS" >&2; exit 1; }
if [ -f "$work/ashrigg.apparmor" ]; then
  (cd "$work" && grep " ashrigg.apparmor\$" SHA256SUMS > want && check_sums > /dev/null 2>&1) \
    || { echo "install.sh: ashrigg.apparmor does not match SHA256SUMS" >&2; exit 1; }
fi
mkdir -p "$bin"
install -m 755 "$work/$asset" "$bin/ashrigg"
installed=$("$bin/ashrigg" --version) || { echo "install.sh: $bin/ashrigg does not run on this machine" >&2; exit 1; }
echo "installed $installed to $bin/ashrigg"
# The short name, a link; never over another program's.
if [ ! -e "$bin/ashr" ] && [ ! -L "$bin/ashr" ] || [ "$(readlink "$bin/ashr")" = ashrigg ]; then
  ln -sfn ashrigg "$bin/ashr"
else
  echo "note: $bin/ashr is another program's; the short name ashr was not installed"
fi
case ":$PATH:" in *":$bin:"*) ;; *) echo "note: $bin is not on PATH" ;; esac

restricted=$(cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns 2> /dev/null || echo 0)
[ "$restricted" = 1 ] || exit 0
# The release's profile attaches to the root-owned directories only
# (/usr/bin, /usr/local/bin, /opt/ashrigg/bin): one that attached to
# every user's ~/.local/bin would let any user put any program there and
# create user namespaces. Anywhere else, a copy attached to this
# binary's exact path, named for this user's ID, for root to load.
path=$(cd "$bin" && pwd -P)/ashrigg
case "$path" in
  /usr/bin/ashrigg|/usr/local/bin/ashrigg|/opt/ashrigg/bin/ashrigg)
    profile=ashrigg
    file="$work/ashrigg.apparmor" ;;
  *[!A-Za-z0-9._/-]*)
    echo "This host restricts unprivileged user namespaces: builds and pushes work, but"
    echo "ashrigg run, --snapshot and compose need an AppArmor profile, and $path has"
    echo "characters a profile's path would need quoted: install to /usr/local/bin as root instead."
    exit 0 ;;
  *)
    profile=ashrigg-uid-$(id -u)
    file="$work/$profile.apparmor"
    sed "s|^profile ashrigg [^ ]* flags=|profile $profile $path flags=|" "$work/ashrigg.apparmor" > "$file"
    grep -q "^profile $profile $path flags=" "$file" || { echo "install.sh: cannot write an AppArmor profile for $path" >&2; exit 1; } ;;
esac
if [ "$(id -u)" = 0 ]; then
  install -m 644 "$file" "/etc/apparmor.d/$profile"
  apparmor_parser -r "/etc/apparmor.d/$profile"
  echo "loaded the AppArmor profile /etc/apparmor.d/$profile (user namespaces for $path)"
else
  dir=$(cd "$bin/.." && pwd)
  # Through a new file of ours, moved into place: in a shared (sticky)
  # directory a file another user made first at that name is not
  # overwritten (it would be theirs, for root to load), and the move fails.
  tmp=$(mktemp "$dir/.$profile.XXXXXX") && cp "$file" "$tmp" && chmod 644 "$tmp" && mv -f "$tmp" "$dir/$profile.apparmor" \
    || { rm -f "$tmp"; echo "install.sh: cannot write $dir/$profile.apparmor" >&2; exit 1; }
  echo "This host restricts unprivileged user namespaces: builds and pushes work, but"
  echo "ashrigg run, --snapshot and compose need an AppArmor profile for $path, which needs root:"
  echo "  sudo install -m 644 $dir/$profile.apparmor /etc/apparmor.d/$profile"
  echo "  sudo apparmor_parser -r /etc/apparmor.d/$profile"
fi
