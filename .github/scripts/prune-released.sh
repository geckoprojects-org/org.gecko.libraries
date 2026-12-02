#!/usr/bin/env bash
# Removes from a local Maven repository folder every version that Maven Central already serves.
# Central never replaces a version, and one such component fails the whole Portal deployment.
#
# Usage: prune-released.sh <release-dir>
# Exit:  0 something is left to upload, 3 nothing is left, anything else: failed.
set -euo pipefail

CENTRAL_URL="${CENTRAL_URL:-https://repo.maven.apache.org/maven2}"
RELEASE_DIR="${1:?Usage: $(basename "$0") <release-dir>}"
[[ -d "${RELEASE_DIR}" ]] || { echo "Error: release directory does not exist: ${RELEASE_DIR}" >&2; exit 1; }

while IFS= read -r -d '' pom; do
	rel="${pom#"${RELEASE_DIR%/}"/}"
	code=$(curl -sS -o /dev/null -w '%{http_code}' -I --retry 3 "${CENTRAL_URL}/${rel}")
	case "${code}" in
		200) echo "already on Maven Central, skipped: ${rel%/*}"; rm -rf "$(dirname "${pom}")" ;;
		404) echo "new: ${rel%/*}" ;;
		*)   echo "Error: HTTP ${code} for ${CENTRAL_URL}/${rel}" >&2; exit 1 ;;
	esac
done < <(find "${RELEASE_DIR}" -type f -name '*.pom' -print0 | sort -z)

# Artifact folders without a version left only hold maven-metadata.xml.
find "${RELEASE_DIR}" -type f -name 'maven-metadata.xml*' -print0 | while IFS= read -r -d '' metadata; do
	dir="$(dirname "${metadata}")"
	[[ -n "$(find "${dir}" -mindepth 1 -maxdepth 1 -type d -print -quit)" ]] || rm -rf "${dir}"
done

[[ -n "$(find "${RELEASE_DIR}" -type f -name '*.pom' -print -quit)" ]] || exit 3
