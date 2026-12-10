#!/usr/bin/env bash
# Runs "afterglow release publish" with the Action's inputs. Each line of
# INPUT_FILES is a glob, optionally followed by @platform[/arch]; a line
# that matches no file fails the step.
set -euo pipefail
shopt -s nullglob
# ** needs bash 4. A self-hosted Mac may still run bash 3.2, which is fine
# unless a pattern uses **.
globstar=1
shopt -s globstar 2>/dev/null || globstar=0

args=(release publish --product "${INPUT_PRODUCT:?product is required}")
[ -n "${INPUT_VERSION:-}" ] && args+=(--version "$INPUT_VERSION")
[ -n "${INPUT_CHANNEL:-}" ] && args+=(--channel "$INPUT_CHANNEL")
[ -n "${INPUT_NOTES_FILE:-}" ] && args+=(--notes-file "$INPUT_NOTES_FILE")
[ -n "${INPUT_DATE:-}" ] && args+=(--date "$INPUT_DATE")
case "${INPUT_DRAFT:-false}" in
true) args+=(--draft) ;;
false | "") ;;
*)
	echo "::error::draft must be true or false, got ${INPUT_DRAFT}" >&2
	exit 1
	;;
esac
case "${INPUT_PUBLIC:-false}" in
true) args+=(--public) ;;
false | "") ;;
*)
	echo "::error::public must be true or false, got ${INPUT_PUBLIC}" >&2
	exit 1
	;;
esac
args+=(--)

count=0
while IFS= read -r line || [ -n "$line" ]; do
	pattern=$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
	[ -z "$pattern" ] && continue
	target=""
	last=${pattern##*/}
	if [[ $last == *@* ]]; then
		target="@${last##*@}"
		pattern=${pattern%@*}
	fi
	if [ "$globstar" = 0 ] && [[ $pattern == *'**'* ]]; then
		echo "::error::$pattern uses **, which needs bash 4 or later; this runner has bash $BASH_VERSION" >&2
		exit 1
	fi
	# Expand the pattern as a glob only. With IFS empty, spaces in the pattern are kept.
	saved_ifs=$IFS
	IFS=''
	# shellcheck disable=SC2206
	matches=($pattern)
	IFS=$saved_ifs
	if [ ${#matches[@]} -eq 0 ]; then
		echo "::error::$pattern matches no file" >&2
		exit 1
	fi
	for f in "${matches[@]}"; do
		args+=("$f$target")
		count=$((count + 1))
	done
done <<<"${INPUT_FILES:?files is required}"
if [ "$count" -eq 0 ]; then
	echo "::error::files lists no installers" >&2
	exit 1
fi

exec afterglow "${args[@]}"
