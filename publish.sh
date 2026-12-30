#!/usr/bin/env bash
# Runs "afterglow release publish" with the Action's inputs. Each line of
# INPUT_FILES is a glob, optionally followed by @platform[/arch]; a line
# that matches no file fails the step. The release's ID, version and state
# go to GITHUB_OUTPUT.
set -euo pipefail
shopt -s nullglob
# ** needs bash 4. A self-hosted Mac may still run bash 3.2, which is fine
# unless a pattern uses **.
globstar=1
shopt -s globstar 2>/dev/null || globstar=0

fail() {
	# One line: a second could be read as another command by the runner.
	printf '::error::%s\n' "$(printf '%s' "$*" | tr '\r\n' '  ')" >&2
	exit 1
}

# An input left empty doesn't hide a variable the job sets.
[ -n "${INPUT_API_URL:-}" ] && export AFTERGLOW_API_URL="$INPUT_API_URL"
[ -n "${INPUT_SPARKLE_KEY:-}" ] && export AFTERGLOW_SPARKLE_KEY="$INPUT_SPARKLE_KEY"
[ -n "${AFTERGLOW_API_KEY:-}" ] || fail "api-key is empty. A secret isn't available to a workflow run from a fork, or for Dependabot"
[ -n "${INPUT_PRODUCT:-}" ] || fail "product is required"

args=(release publish --json --product "$INPUT_PRODUCT")
[ -n "${INPUT_VERSION:-}" ] && args+=(--version "$INPUT_VERSION")
[ -n "${INPUT_CHANNEL:-}" ] && args+=(--channel "$INPUT_CHANNEL")
[ -n "${INPUT_NOTES_FILE:-}" ] && args+=(--notes-file "$INPUT_NOTES_FILE")
[ -n "${INPUT_DATE:-}" ] && args+=(--date "$INPUT_DATE")

# flag NAME VALUE: adds --NAME when VALUE is true.
flag() {
	case "$2" in
	true) args+=("--$1") ;;
	false | "") ;;
	*) fail "$1 must be true or false, got $2" ;;
	esac
}
flag draft "${INPUT_DRAFT:-}"
flag keep-others "${INPUT_KEEP_OTHERS:-}"
flag existing-draft "${INPUT_EXISTING_DRAFT:-}"
flag public "${INPUT_PUBLIC:-}"
[ "${INPUT_PUBLIC:-}" = false ] && args+=(--public=false)
args+=(--)

count=0
while IFS= read -r line || [ -n "$line" ]; do
	pattern=$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
	[ -z "$pattern" ] && continue
	# A Windows path, as ${{ runner.temp }} gives it: a glob would read each \
	# as an escape.
	[ "${RUNNER_OS:-}" = Windows ] && pattern=${pattern//\\//}
	# The target is what follows the last @, when it has a target's shape; the
	# CLI says so when it isn't a valid one.
	target=""
	if [[ $pattern =~ @[A-Za-z]+(/[A-Za-z0-9]+)?$ ]]; then
		target=${BASH_REMATCH[0]}
		pattern=${pattern%"$target"}
	fi
	if [ "$globstar" = 0 ] && [[ $pattern == *'**'* ]]; then
		fail "$pattern uses **, which needs bash 4 or later; this runner has bash $BASH_VERSION"
	fi
	# Expand the pattern as a glob only. With IFS empty, spaces in the pattern are kept.
	saved_ifs=$IFS
	IFS=''
	# shellcheck disable=SC2206
	matches=($pattern)
	IFS=$saved_ifs
	[ ${#matches[@]} -gt 0 ] || fail "$pattern matches no file"
	for f in "${matches[@]}"; do
		args+=("$f$target")
		count=$((count + 1))
	done
done <<<"${INPUT_FILES:-}"
if [ "$count" -eq 0 ] && [ "${INPUT_EXISTING_DRAFT:-}" != true ]; then
	fail "files lists no installers"
fi

# The result is one line of JSON on stdout; the progress goes to stderr. An
# ID, a version or a state holds no quote or backslash, so sed can read them.
# The installers come last, and have states of their own.
code=0
result=$(afterglow "${args[@]}") || code=$?
head=${result%%,\"installers\":*}
field() { printf '%s\n' "$head" | sed -n "s/.*[{,]\"$1\":\"\([A-Za-z0-9._-]*\)\".*/\1/p"; }
[ "$code" -eq 0 ] || exit "$code"
if [ -n "${GITHUB_OUTPUT:-}" ]; then
	printf 'release-id=%s\nversion=%s\nstate=%s\n' "$(field release_id)" "$(field version)" "$(field state)" >>"$GITHUB_OUTPUT"
fi
echo "$(field version): $(field state) in $(field mode) mode ($(field release_id))"
