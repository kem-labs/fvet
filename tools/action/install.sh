#!/usr/bin/env bash
# install.sh: the install step of fvet's GitHub Action (action.yml).
#
# With FVET_GIVEN_PATH, uses that fvet. Otherwise downloads the archive that
# FVET_DOWNLOAD_URL names ({version}, {os}, {arch} replaced by FVET_VERSION,
# linux or darwin, amd64 or arm64), checks its SHA-256 against
# FVET_CHECKSUMS_URL's file when given, and installs the fvet executable it
# holds (a .tar.gz, .tgz or .zip archive, or the executable itself) in the
# runner's tool cache, where a later job on the same runner finds it. Puts
# fvet's folder on GITHUB_PATH and writes the output fvet-path.
#
# Runs outside GitHub too (for a local dry run): RUNNER_OS, RUNNER_ARCH,
# RUNNER_TOOL_CACHE, GITHUB_PATH and GITHUB_OUTPUT default to this machine's
# system, its architecture, ~/.fvet and nothing.
set -euo pipefail

fail() {
  echo "::error title=fvet::$1"
  exit 1
}

output() { echo "$1=$2" >>"${GITHUB_OUTPUT:-/dev/null}"; }

use() { # use EXECUTABLE: put it on the path and report it
  local dir
  dir=$(cd "$(dirname "$1")" && pwd)
  echo "$dir" >>"${GITHUB_PATH:-/dev/null}"
  output fvet-path "$dir/$(basename "$1")"
  "$dir/$(basename "$1")" --version
}

if [[ -n ${FVET_GIVEN_PATH:-} ]]; then
  [[ -f $FVET_GIVEN_PATH && -x $FVET_GIVEN_PATH ]] || fail "fvet-path $FVET_GIVEN_PATH is not an executable file"
  use "$FVET_GIVEN_PATH"
  exit 0
fi

case ${RUNNER_OS:-$(uname -s)} in
Linux) os=linux ;;
macOS | Darwin) os=darwin ;;
*) fail "fvet runs on Linux and macOS runners, not ${RUNNER_OS:-$(uname -s)}" ;;
esac
case ${RUNNER_ARCH:-$(uname -m)} in
X64 | x86_64 | amd64) arch=amd64 ;;
ARM64 | arm64 | aarch64) arch=arm64 ;;
*) fail "fvet is built for x64 and arm64 runners, not ${RUNNER_ARCH:-$(uname -m)}" ;;
esac

version=${FVET_VERSION:-}
[[ -n $version ]] || fail "set the action's version input (the fvet version to install), or fvet-path"
fill() { # fill TEMPLATE: the template with the placeholders replaced
  local s=$1
  s=${s//\{version\}/$version}
  s=${s//\{os\}/$os}
  s=${s//\{arch\}/$arch}
  printf '%s' "$s"
}
url=$(fill "${FVET_DOWNLOAD_URL:-}")
[[ -n $url ]] || fail "set the action's download-url input"

dest=${RUNNER_TOOL_CACHE:-$HOME/.fvet}/fvet/$version/$os-$arch
if [[ ! -x $dest/fvet ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  name=${url%%[?#]*}
  name=${name##*/}
  echo "Downloading $url"
  curl -fsSL --retry 3 -o "$tmp/$name" "$url" || fail "cannot download $url"
  if [[ -n ${FVET_CHECKSUMS_URL:-} ]]; then
    sums=$(fill "$FVET_CHECKSUMS_URL")
    curl -fsSL --retry 3 -o "$tmp/checksums" "$sums" || fail "cannot download $sums"
    want=$(awk -v n="$name" '$2 == n || $2 == "*" n { print $1; exit }' "$tmp/checksums")
    [[ -n $want ]] || fail "$sums does not list $name"
    if command -v sha256sum >/dev/null; then
      got=$(sha256sum "$tmp/$name" | awk '{ print $1 }')
    else
      got=$(shasum -a 256 "$tmp/$name" | awk '{ print $1 }')
    fi
    [[ $got == "$want" ]] || fail "$name has SHA-256 $got, $sums says $want"
  fi
  mkdir -p "$tmp/x"
  case $name in
  *.tar.gz | *.tgz) tar -xzf "$tmp/$name" -C "$tmp/x" ;;
  *.zip) unzip -q "$tmp/$name" -d "$tmp/x" ;;
  *) cp "$tmp/$name" "$tmp/x/fvet" ;;
  esac
  bin=$(find "$tmp/x" -type f -name fvet | head -n 1)
  [[ -n $bin ]] || fail "$name holds no fvet executable"
  mkdir -p "$dest"
  cp "$bin" "$dest/fvet.tmp"
  chmod 0755 "$dest/fvet.tmp"
  mv "$dest/fvet.tmp" "$dest/fvet"
fi
use "$dest/fvet"
