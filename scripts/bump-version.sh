#!/usr/bin/env bash
# Maintain the repository version in the VERSION file.
#
# Usage: scripts/bump-version.sh [patch|minor|major]
#   patch  0.1.2 -> 0.1.3
#   minor  0.1.2 -> 0.2.0
#   major  0.1.2 -> 1.0.0
#
# A missing VERSION file reads as 0.0.0, so the first minor bump
# produces the 0.1.0 initial release.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
file="${root}/VERSION"
current="0.0.0"
if [[ -f "${file}" ]]; then
	current="$(tr -d '[:space:]' <"${file}")"
fi

if [[ ! "${current}" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
	echo "VERSION contains '${current}', expected MAJOR.MINOR.PATCH" >&2
	exit 1
fi
major="${BASH_REMATCH[1]}"
minor="${BASH_REMATCH[2]}"
patch="${BASH_REMATCH[3]}"

case "${1:-}" in
patch) patch=$((patch + 1)) ;;
minor)
	minor=$((minor + 1))
	patch=0
	;;
major)
	major=$((major + 1))
	minor=0
	patch=0
	;;
*)
	echo "usage: scripts/bump-version.sh [patch|minor|major]" >&2
	exit 2
	;;
esac

next="${major}.${minor}.${patch}"
printf '%s\n' "${next}" >"${file}"
echo "${current} -> ${next}"
