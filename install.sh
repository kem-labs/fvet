#!/bin/sh
# Installs fvet, the analyzer for Dart and Flutter code, from its releases on
# GitHub (https://github.com/kem-labs/fvet/releases).
#
#   curl -fsSL https://raw.githubusercontent.com/kem-labs/fvet/main/install.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/kem-labs/fvet/main/install.sh | sh -s -- --version 1.0.0 --dir /usr/local/bin
#
# Options (or the environment variables after them):
#   --version VERSION   FVET_VERSION       the version to install (default: the latest release)
#   --dir DIR           FVET_INSTALL_DIR   the folder to put fvet in (default: ~/.local/bin)
#
# Finds the system (macOS or Linux) and the architecture (amd64, arm64),
# downloads the release's checksums.txt and archive, checks the archive's
# SHA-256, and installs the fvet executable. The latest release is found
# through GitHub's releases/latest/download link, which redirects to the
# newest release's file (no GitHub API call, so no API rate limit). Needs
# curl (or wget), tar and sha256sum (or shasum).
#
# fvet is free to use under its licence (LICENSE, printed by `fvet licenses`).
set -eu

releases=${FVET_RELEASES_URL:-https://github.com/kem-labs/fvet/releases}
version=${FVET_VERSION:-}
dir=${FVET_INSTALL_DIR:-$HOME/.local/bin}

fail() {
	echo "fvet install: $*" >&2
	exit 1
}

while [ $# -gt 0 ]; do
	case $1 in
	--version) [ $# -ge 2 ] || fail "--version needs a value"; version=$2; shift 2 ;;
	--version=*) version=${1#*=}; shift ;;
	--dir) [ $# -ge 2 ] || fail "--dir needs a value"; dir=$2; shift 2 ;;
	--dir=*) dir=${1#*=}; shift ;;
	-h | --help)
		echo "usage: install.sh [--version VERSION] [--dir DIR]   (default: the latest release, ~/.local/bin)"
		exit 0
		;;
	*) fail "unknown option $1 (try --help)" ;;
	esac
done
version=${version#v}
case $version in
*[!0-9A-Za-z.-]*) fail "$version is not an fvet version" ;;
esac

case $(uname -s) in
Darwin) os=darwin ;;
Linux) os=linux ;;
*) fail "fvet is built for macOS and Linux, not $(uname -s)" ;;
esac
case $(uname -m) in
x86_64 | amd64) arch=amd64 ;;
arm64 | aarch64) arch=arm64 ;;
*) fail "fvet is built for amd64 and arm64, not $(uname -m)" ;;
esac
# A shell under Rosetta 2 reports x86_64 on an Apple silicon Mac.
if [ "$os/$arch" = darwin/amd64 ] && [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = 1 ]; then
	arch=arm64
fi

# fetch URL FILE: download URL to FILE.
fetch() {
	if command -v curl >/dev/null 2>&1; then
		curl -fsSL --retry 3 -o "$2" "$1"
	elif command -v wget >/dev/null 2>&1; then
		wget -q -O "$2" "$1"
	else
		fail "neither curl nor wget is installed"
	fi
}

tmp=$(mktemp -d 2>/dev/null || mktemp -d -t fvet)
trap 'rm -rf "$tmp"' EXIT INT TERM

# The release's checksums.txt, which lists its archives by name and so
# gives the latest release's version too; the archive then comes from that
# version's download folder (not from latest, which a newer release could
# move in the meantime).
suffix="_${os}_${arch}.tar.gz"
if [ -n "$version" ]; then
	sums="$releases/download/v$version/checksums.txt"
	fetch "$sums" "$tmp/checksums.txt" || fail "cannot download $sums (is $version an fvet release?)"
else
	sums="$releases/latest/download/checksums.txt"
	fetch "$sums" "$tmp/checksums.txt" || fail "cannot find the latest release ($sums)"
	version=$(awk -v s="$suffix" '{ n = $2; sub(/^\*/, "", n) }
		index(n, "fvet_") == 1 && length(n) > length(s) + 5 && substr(n, length(n) - length(s) + 1) == s {
			print substr(n, 6, length(n) - 5 - length(s)); exit
		}' "$tmp/checksums.txt")
	case $version in
	[0-9]*.[0-9]*.[0-9]*) ;;
	*) fail "cannot read the latest release's version from $sums" ;;
	esac
fi

archive="fvet_${version}${suffix}"
base="$releases/download/v$version"
echo "Downloading fvet $version for $os/$arch"
fetch "$base/$archive" "$tmp/$archive" || fail "cannot download $base/$archive"

want=$(awk -v n="$archive" '$2 == n || $2 == "*" n { print $1; exit }' "$tmp/checksums.txt")
[ -n "$want" ] || fail "checksums.txt does not list $archive"
if command -v sha256sum >/dev/null 2>&1; then
	got=$(sha256sum "$tmp/$archive" | awk '{ print $1 }')
elif command -v shasum >/dev/null 2>&1; then
	got=$(shasum -a 256 "$tmp/$archive" | awk '{ print $1 }')
else
	fail "neither sha256sum nor shasum is installed to check the download"
fi
[ "$got" = "$want" ] || fail "$archive has SHA-256 $got, but checksums.txt says $want"

mkdir -p "$tmp/x"
tar -xzf "$tmp/$archive" -C "$tmp/x" || fail "cannot unpack $archive"
[ -f "$tmp/x/fvet" ] || fail "$archive holds no fvet"

mkdir -p "$dir" || fail "cannot create $dir"
cp "$tmp/x/fvet" "$dir/fvet.tmp" || fail "cannot write to $dir (choose another folder with --dir)"
chmod 0755 "$dir/fvet.tmp"
mv -f "$dir/fvet.tmp" "$dir/fvet"
"$dir/fvet" --version >/dev/null || fail "the installed $dir/fvet does not run"
echo "Installed fvet $version in $dir/fvet"

case ":$PATH:" in
*":$dir:"*) ;;
*) echo "Add $dir to your PATH to run fvet, for example: export PATH=\"$dir:\$PATH\"" ;;
esac
