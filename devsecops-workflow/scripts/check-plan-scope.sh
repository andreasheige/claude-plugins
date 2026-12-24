#!/usr/bin/env bash
# Compares what changed in git with the files the plan declared. A script decides,
# not the model that wrote the diff.
#
# Usage: check-plan-scope.sh <plan.md> [base]      (run inside the repo)
#   base: ref the branch started from; default is origin/main, main,
#         origin/master or master. The diff starts at its common ancestor with HEAD.
#
# Declared files come from `files:` clauses on numbered steps and on lines under
# an "Amendments" heading: comma-separated paths from the repo root. A trailing
# "/" means the whole folder, "*" is a glob within one folder ("**" spans
# folders), "none" declares nothing.
#
# Changed = committed since base + staged + unstaged + untracked (not ignored).
# Exit 0 = nothing undeclared. 1 = undeclared changes. 2 = cannot check.

set -u

die() { echo "$1" >&2; exit 2; }

plan="${1:-}"
[ -n "$plan" ] && [ -f "$plan" ] || die "usage: check-plan-scope.sh <plan.md> [base]"
plan="$(cd "$(dirname "$plan")" && pwd -P)/$(basename "$plan")"
root="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repository"
cd "$root" || die "cannot enter $root"

base="${2:-}"
if [ -z "$base" ]; then
  for ref in origin/main main origin/master master; do
    git rev-parse --verify --quiet "$ref^{commit}" >/dev/null && { base="$ref"; break; }
  done
  [ -n "$base" ] || die "no default base found; pass one: check-plan-scope.sh <plan.md> <base>"
fi
git rev-parse --verify --quiet "$base^{commit}" >/dev/null || die "unknown base: $base"

declared="$(awk '
  /^#+[ \t]/ { amend = ($0 ~ /[Aa]mendments/) }
  (amend || /^[ \t]*[0-9]+\./) && match($0, /(^|[^A-Za-z])[Ff]iles:/) {
    s = substr($0, RSTART + RLENGTH)
    sub(/(->|→|—| \(|[Vv]erify:).*/, "", s)
    n = split(s, parts, ",")
    for (i = 1; i <= n; i++) {
      p = parts[i]
      gsub(/`/, "", p)
      gsub(/^[ \t]+|[ \t;.]+$/, "", p)
      sub(/^\.\//, "", p)
      if (p != "" && p != "none") print p
    }
  }
' "$plan")"
[ -n "$declared" ] || die "the plan declares no files: $plan"

while IFS= read -r entry; do
  # no literal character left: only wildcards, dots and slashes
  [[ "$entry" =~ ^[*?./]+$ ]] && die "entry '$entry' would declare everything"
done <<< "$declared"

is_declared() {
  local path="$1" entry
  while IFS= read -r entry; do
    [ "$path" = "$entry" ] && return 0
    case "$entry" in
      */) [ "${path#"$entry"}" != "$path" ] && return 0 ;;
      *'*'*)
        # shellcheck disable=SC2254 # the entry is meant to be a glob
        case "$path" in $entry)
          # the shell's "*" also crosses "/", so without "**" the depth must match
          local ps="${path//[!\/]/}" es="${entry//[!\/]/}"
          [[ "$entry" == *'**'* || "$ps" == "$es" ]] && return 0 ;;
        esac ;;
    esac
  done <<< "$declared"
  return 1
}

list="$(mktemp)"
trap 'rm -f "$list"' EXIT
# three views: a change in a commit or the index counts even if the working copy undoes it
git diff --name-only --no-renames -z --merge-base "$base" -- > "$list" || die "git diff failed"
git diff --name-only --no-renames -z --cached --merge-base "$base" -- >> "$list" || die "git diff failed"
git diff --name-only --no-renames -z "$base...HEAD" -- >> "$list" || die "git diff failed"
git ls-files --others --exclude-standard -z >> "$list" || die "git ls-files failed"

undeclared=""
while IFS= read -r -d '' path; do
  [ "$root/$path" = "$plan" ] && continue
  is_declared "$path" || undeclared="$undeclared  $path"$'\n'
done < "$list"

if [ -n "$undeclared" ]; then
  echo "UNDECLARED changes (not in the plan's files: clauses) —"
  printf '%s' "$undeclared" | sort -u
  exit 1
fi
echo "PASS: every changed file is declared"
