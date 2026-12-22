#!/usr/bin/env bash
# Verify that the directory tree in CODEBASE.md matches the working copy.
#
# Parses the annotated tree between the path-tree markers: each entry is
# checked for existence, and directory nesting from the tree characters
# builds the full relative path. An entry whose annotation contains
# "git-ignored" is optional, and so is everything below it, because that
# content only exists after 'ansible-galaxy install -r requirements.yml'.
#
# The check runs the other way too: a tracked file at the repository root
# that the tree does not list is reported, so new playbooks cannot appear
# without being documented.
#
# Usage: scripts/verify-codebase-sync.sh
# Exit 0 when CODEBASE.md is in sync, 1 listing every problem.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
doc="${root}/CODEBASE.md"

if [[ ! -f "${doc}" ]]; then
	echo "FAIL: ${doc} is missing" >&2
	exit 1
fi

problems=0
checked=0
declare -a paths=()
declare -a dirs_at=()
ignore_depth=-1

while IFS= read -r line; do
	# Skip the fenced block markers and separator-only lines.
	[[ "${line}" == '```'* ]] && continue
	rest="${line}"

	# One consumed prefix cell equals one tree level. Pattern removal is
	# used instead of offset slicing so the parser does not depend on the
	# locale treating the tree characters as single bytes.
	depth=0
	while true; do
		# Consume exactly one four-column cell per iteration: '│   ' when an
		# ancestor continues below, four spaces when it does not.
		if [[ "${rest}" == '│   '* ]]; then
			rest="${rest#'│   '}"
		elif [[ "${rest}" == '    '* ]]; then
			rest="${rest#'    '}"
		else
			break
		fi
		depth=$((depth + 1))
	done

	case "${rest}" in
	'├── '*) rest="${rest#'├── '}" ;;
	'└── '*) rest="${rest#'└── '}" ;;
	*)
		# Report malformed lines instead of skipping them, so a broken indent
		# cannot silently hide an entry.
		if [[ -z "${rest//[│ ]/}" ]]; then
			continue
		fi
		[[ "${rest}" == '.' ]] && continue
		echo "FAIL: unparsed line in the CODEBASE.md tree: [${line}]" >&2
		problems=$((problems + 1))
		continue
		;;
	esac

	name="${rest%% *}"
	annotation="${rest#*"${name}"}"
	[[ -n "${name}" ]] || continue

	prefix=""
	for ((level = 0; level < depth; level++)); do
		prefix+="${dirs_at[level]}/"
	done

	if [[ "${name}" == */ ]]; then
		full="${prefix}${name%/}"
		dirs_at[depth]="${name%/}"
	else
		full="${prefix}${name}"
	fi

	is_ignored=false
	[[ "${annotation}" == *git-ignored* ]] && is_ignored=true
	if "${is_ignored}"; then
		ignore_depth=${depth}
	elif ((ignore_depth >= 0 && depth <= ignore_depth)); then
		ignore_depth=-1
	fi
	optional="${is_ignored}"
	if ! "${optional}" && ((ignore_depth >= 0 && depth > ignore_depth)); then
		optional=true
	fi

	checked=$((checked + 1))
	paths+=("${full}")

	if [[ ! -e "${root}/${full}" ]]; then
		if "${optional}"; then
			echo "WARN: '${full}' missing; run 'ansible-galaxy install -r requirements.yml'"
		else
			echo "FAIL: CODEBASE.md lists '${full}', which does not exist" >&2
			problems=$((problems + 1))
		fi
	fi
done < <(
	awk '/<!-- path-tree:start -->/ { inside = 1; next }
	     /<!-- path-tree:end -->/   { exit }
	     inside' "${doc}"
)

if [[ ${checked} -eq 0 ]]; then
	echo "FAIL: no tree entries found between the path-tree markers" >&2
	exit 1
fi

# Reverse check: every tracked root-level file must appear in the tree.
if command -v git >/dev/null && git -C "${root}" rev-parse --git-dir >/dev/null 2>&1; then
	while IFS= read -r file; do
		[[ -z "${file}" ]] && continue
		if ! printf '%s\n' "${paths[@]}" | grep -qxF -- "${file}"; then
			echo "FAIL: '${file}' is tracked but missing from the CODEBASE.md tree" >&2
			problems=$((problems + 1))
		fi
	done < <(git -C "${root}" ls-files | grep -v '/' | grep -E '\.(yml|yaml|sh|md|txt|cfg)$|^VERSION$')
else
	echo "WARN: git not available; skipped the reverse check"
fi

if [[ ${problems} -eq 0 ]]; then
	echo "CODEBASE.md in sync (${checked} tree entries verified)"
fi
exit "${problems}"
