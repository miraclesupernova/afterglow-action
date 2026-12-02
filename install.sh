#!/usr/bin/env bash
# Installs the afterglow CLI on a GitHub Actions runner. It downloads the
# archive for the runner's OS and architecture, checks its SHA-256, unpacks
# it and adds the CLI to the PATH.
#
# The expected checksums come from checksums/<version>.txt in this Action
# when it pins that version, so they are fixed by the Action's own commit
# and a changed release can't pass. For any other version they come from
# the release's SHA256SUMS, which only proves the download wasn't corrupted.
#
# AFTERGLOW_CLI_VERSION   the version to install, such as 0.1.0
# AFTERGLOW_CLI_BASE_URL  where the releases are, by default the CLI's
#                         GitHub releases: <base>/v<version>/<archive>
set -euo pipefail

version=${AFTERGLOW_CLI_VERSION:?the CLI version is required}
base=${AFTERGLOW_CLI_BASE_URL:-https://github.com/miraclesupernova/afterglow-cli/releases/download}
here=$(cd "$(dirname "$0")" && pwd)
if ! [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
	echo "::error::cli-version must be a version like 0.1.0, got $version" >&2
	exit 1
fi

case "${RUNNER_OS:-}" in
Linux) os=linux ;;
macOS) os=darwin ;;
Windows) os=windows ;;
*)
	echo "::error::unsupported runner OS ${RUNNER_OS:-unknown}" >&2
	exit 1
	;;
esac
case "${RUNNER_ARCH:-}" in
X64) arch=amd64 ;;
ARM64) arch=arm64 ;;
*)
	echo "::error::unsupported runner architecture ${RUNNER_ARCH:-unknown}" >&2
	exit 1
	;;
esac

ext=tar.gz
exe=afterglow
if [ "$os" = windows ]; then
	ext=zip
	exe=afterglow.exe
fi
archive="afterglow_${version}_${os}_${arch}.${ext}"
dir="${RUNNER_TEMP:?}/afterglow-cli-$version"
mkdir -p "$dir"

proto='=https'
[[ $base == file://* ]] && proto='=file'
fetch() { curl -fsSL --retry 3 --proto "$proto" --proto-redir '=https' -o "$2" "$1"; }
fetch "$base/v$version/$archive" "$dir/$archive"

sums="$here/checksums/$version.txt"
if [ ! -f "$sums" ]; then
	echo "::warning::this Action doesn't pin CLI $version, so the download is checked against its release's own SHA256SUMS" >&2
	sums="$dir/SHA256SUMS"
	fetch "$base/v$version/SHA256SUMS" "$sums"
fi
want=$(awk -v f="$archive" '$2 == f || $2 == "*" f { print $1 }' "$sums" | sort -u)
if command -v sha256sum >/dev/null; then
	got=$(sha256sum "$dir/$archive" | awk '{ print $1 }')
else
	got=$(shasum -a 256 "$dir/$archive" | awk '{ print $1 }')
fi
if [ -z "$want" ] || [ "$want" != "$got" ]; then
	echo "::error::$archive doesn't match its expected SHA-256, so it was not installed" >&2
	exit 1
fi

if [ "$ext" = zip ]; then
	unzip -oq "$dir/$archive" -d "$dir"
else
	tar -xzf "$dir/$archive" -C "$dir"
fi
"$dir/$exe" version
echo "$dir" >>"${GITHUB_PATH:?}"
