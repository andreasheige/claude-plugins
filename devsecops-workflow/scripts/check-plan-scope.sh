#!/usr/bin/env bash
# Compares what changed in git with the files the plan declared. A script decides,
# not the model that wrote the diff.
#
# Usage: check-plan-scope.sh <plan.md> [base]      (run inside the repo)
#   base: ref the branch started from; default is origin/main, main,
#         origin/master or master. The diff starts at its common ancestor with HEAD.
#
# Declared files come from `files:` clauses on numbered steps and on lines under
# a heading that starts with "Amendments" (sub-headings included): comma-separated
# paths from the repo root. A trailing "/" means the whole folder, "*" is a glob
# within one folder ("**" spans folders, "**/" also matches none, "?" is one
# character, brackets are literal), "none" declares nothing. Files the tester
# wrote go under a "Tester files" heading, as exact paths only, and count only
# for files the base does not have. Code fences are ignored, and so is a section
# whose heading says it is not approved (pending, proposed, rejected, ...).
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
  { sub(/\r$/, "") }
  # code fences: only the same character, at least as long and bare, closes one
  {
    t = $0; sub(/^[ \t]+/, "", t)
    lead = substr($0, 1, length($0) - length(t)); gsub(/\t/, "    ", lead); ind = length(lead)
    if (match(t, /^(```+|~~~+)/)) {
      c = substr(t, 1, 1); len = RLENGTH; info = substr(t, len + 1)
      if (fence == "") {
        if (!(c == "`" && index(info, "`"))) { fence = c; flen = len; find = ind; next }
      } else if (c == fence && len >= flen && info ~ /^[ \t]*$/ &&
                 ind <= find + 3 && (find <= 3 || ind >= find - 3)) { fence = ""; next }
    }
    if (fence != "") next
  }
  /^ ? ? ?#+[ \t]/ {
    h = tolower($0); sub(/^ +/, "", h)
    match(h, /^#+/); level = RLENGTH
    # a section lasts until a heading at its own level or above
    if (amend && level <= adepth) amend = 0
    if (tester && level <= tdepth) tester = 0
    if (held && level <= hdepth) held = 0
    # not approved, so nothing in it declares; a level-1 title is not a status
    if (!held && ((level > 1 && h ~ /not (yet )?approved|unapproved|(pending|awaiting) approval/) ||
        ((amend || h ~ /amendment/) && h ~ /pending|propos|draft|awaiting|rejected|declined|denied|not (yet )?approved|unapproved/))) {
      held = 1; hdepth = level
    }
    if (!amend && h ~ /^#+[ \t]+amendments/) { amend = 1; adepth = level }
    if (!tester && h ~ /^#+[ \t]+tester files/) { tester = 1; tdepth = level }
  }
  !held && (amend || tester || /^[ \t]*[0-9]+\./) && match($0, /(^|[^A-Za-z])[Ff]iles:/) {
    s = substr($0, RSTART + RLENGTH)
    sub(/(->|→|—| \(|[Vv]erify:).*/, "", s)
    n = split(s, parts, ",")
    for (i = 1; i <= n; i++) {
      p = parts[i]
      gsub(/`/, "", p)
      gsub(/^[ \t]+|[ \t;.]+$/, "", p)
      sub(/^\.\//, "", p)
      if (tester && (p ~ /\*/ || p ~ /\/$/)) exit 3
      if (tolower(p) == "none") print "none"
      else if (p != "") print (tester ? "new:" : "") p
    }
  }
' "$plan")" || die "cannot read the files: clauses (a tester entry must be an exact path): $plan"
[ -n "$declared" ] || die "the plan declares no files: $plan"
# "files: none" alone is a valid, empty scope
declared="$(printf '%s\n' "$declared" | grep -vxF none)"

while IFS= read -r entry; do
  # no literal character left: only wildcards, dots and slashes
  [[ "$entry" =~ ^[*?./]+$ ]] && die "entry '$entry' would declare everything"
done <<< "$declared"

# to_regex <glob>: sets $re. Only "*", "**" and "?" are special, so a "*" cannot
# cross "/" and a bracket in a path such as app/[id]/ stays literal.
to_regex() {
  local glob="$1" i c
  re='^'
  for ((i = 0; i < ${#glob}; i++)); do
    c="${glob:i:1}"
    case "$c" in
      '*')
        if [ "${glob:i+1:1}" != '*' ]; then re+='[^/]*'
        elif [ "${glob:i+2:1}" = / ] && { [ "$i" = 0 ] || [ "${glob:i-1:1}" = / ]; }; then
          re+='(.*/)?'; i=$((i + 2))  # "**/" is any number of folders, including none
        else re+='.*'; i=$((i + 1)); fi ;;
      '?') re+='[^/]' ;;
      '.' | '[' | '^' | '$' | '+' | '(' | ')' | '{' | '|' | \\) re+="\\$c" ;;
      *) re+="$c" ;;
    esac
  done
  re+='$'
}

is_declared() {
  local path="$1" entry re
  while IFS= read -r entry; do
    [ "$path" = "$entry" ] && return 0
    case "$entry" in
      new:*)
        if [ "$path" = "${entry#new:}" ]; then
          grep -qxF -- "$path" "$existing"
          case $? in
            0) ;;
            1) return 0 ;;
            *) die "cannot read the base's file list" ;;
          esac
        fi ;;
      *[*?]*/) to_regex "$entry"; [[ "$path" =~ ${re%\$} ]] && return 0 ;;
      */) [ "${path#"$entry"}" != "$path" ] && return 0 ;;
      *[*?]*) to_regex "$entry"; [[ "$path" =~ $re ]] && return 0 ;;
    esac
  done <<< "$declared"
  return 1
}

list="" existing=""
trap 'rm -f "$list" "$existing"' EXIT
list="$(mktemp)" || die "mktemp failed"
existing="$(mktemp)" || die "mktemp failed"
# paths the base already had: modified, deleted or retyped, never added
{ git diff --name-only --no-renames -z --diff-filter=a --merge-base "$base" -- &&
  git diff --name-only --no-renames -z --diff-filter=a --cached --merge-base "$base" -- &&
  git diff --name-only --no-renames -z --diff-filter=a "$base...HEAD" --; } > "$list" || die "git diff failed"
tr '\0' '\n' < "$list" > "$existing" || die "cannot list the base's files"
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
