#!/usr/bin/env bash
# Validate CHANGELOG.md against the repository release rules.
#
# Checks: the file exists, starts with "# Changelog", its newest entry
# matches VERSION, that entry carries why/model/tags metadata, and every
# category heading inside it is a Keep a Changelog category.
#
# Usage: scripts/validate-changelog.sh
# Exit 0 when the changelog is valid, 1 with all problems listed.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
changelog="${root}/CHANGELOG.md"
version_file="${root}/VERSION"
failures=0

report() {
	echo "FAIL: $*" >&2
	failures=$((failures + 1))
}

if [[ ! -f "${changelog}" ]]; then
	report "${changelog} is missing"
	exit 1
fi

if [[ "$(head -n 1 "${changelog}")" != "# Changelog" ]]; then
	report "first line must be '# Changelog'"
fi

if [[ ! -f "${version_file}" ]]; then
	report "${version_file} is missing"
	exit 1
fi
version="$(tr -d '[:space:]' <"${version_file}")"

newest="$(grep -m 1 -E '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "${changelog}" || true)"
if [[ -z "${newest}" ]]; then
	report "no version heading '## [x.y.z] - YYYY-MM-DD' found"
	exit 1
fi

header_re='^## \[([0-9]+\.[0-9]+\.[0-9]+)\] - ([0-9]{4}-[0-9]{2}-[0-9]{2})$'
if [[ ! "${newest}" =~ ${header_re} ]]; then
	report "newest heading '${newest}' must be '## [x.y.z] - YYYY-MM-DD'"
elif [[ "${BASH_REMATCH[1]}" != "${version}" ]]; then
	report "newest entry [${BASH_REMATCH[1]}] does not match VERSION (${version})"
fi

# Body of the newest entry: everything after it, up to the next version.
body="$(awk '
	/^## \[[0-9]+\.[0-9]+\.[0-9]+\]/ { found++; if (found == 2) exit; next }
	found == 1 { print }
' "${changelog}")"

for key in why model tags; do
	if ! grep -qE "^- \*\*${key}:\*\* \S" <<<"${body}"; then
		report "newest entry has no '- **${key}:**' metadata bullet"
	fi
done

while IFS= read -r heading; do
	[[ -z "${heading}" ]] && continue
	name="${heading#\#\#\# }"
	case "${name}" in
	Added | Changed | Deprecated | Removed | Fixed | Security) ;;
	*) report "unknown category heading '${name}' in newest entry" ;;
	esac
done <<<"$(grep -E '^### ' <<<"${body}")"

if [[ ${failures} -eq 0 ]]; then
	echo "CHANGELOG.md ok (${version})"
fi
exit "${failures}"
