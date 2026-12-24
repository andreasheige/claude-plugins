#!/bin/bash
# check-plan-scope.sh and check-doc-structure.sh against throwaway repos and plans.
# Usage: bash devsecops-workflow/tests/run.sh
set -uo pipefail
S="$(cd "$(dirname "$0")/../scripts" && pwd)"
T="$(cd "$(mktemp -d)" && pwd -P)"
pass=0; fail=0
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

check() {
  if [ "$2" = "$3" ]; then pass=$((pass + 1)); printf '  ok    %s\n' "$1"
  else fail=$((fail + 1)); printf '  FAIL  %s (expected %s, got %s)\n' "$1" "$2" "$3"; fi
}

# repo <name>: a repo on a feature branch with a.txt and old.txt on main
repo() {
  R="$T/$1"; mkdir -p "$R" && cd "$R" || exit 1
  git init -q -b main . && git config user.email t@example.invalid && git config user.name t
  echo a > a.txt; echo old > old.txt; git add . && git commit -qm "chore: base"
  git checkout -qb feat/x
}

plan() { printf '%s\n' "$@" > "$T/plan.md"; }
scope() { bash "$S/check-plan-scope.sh" "$T/plan.md" "$@" >"$T/out" 2>&1; echo $?; }
listed() { grep -qx "  $1" "$T/out" && echo yes || echo no; }

repo declared
# shellcheck disable=SC2016 # the backticks are literal fixture text
plan '1. Edit a files: a.txt, `src/new.txt` -> verify: cat a.txt'
echo b >> a.txt; mkdir src; echo n > src/new.txt
check "declared edit and new file pass" 0 "$(scope)"

repo untracked
plan '1. Edit a files: a.txt -> verify: cat a.txt'
echo x > stray.txt
check "undeclared untracked file fails" 1 "$(scope)"
check "and is named" yes "$(listed stray.txt)"

repo committed
plan '1. Edit a files: a.txt -> verify: cat a.txt'
echo x >> old.txt; git commit -qam "fix: x"
check "undeclared committed change fails" 1 "$(scope)"

repo mainmoved
plan '1. Edit a files: a.txt -> verify: cat a.txt'
git checkout -q main; echo m >> old.txt; git commit -qam "fix: main"; git checkout -q feat/x
echo x >> a.txt
check "later commits on main are not this branch's changes" 0 "$(scope)"

repo renamed
plan '1. Move files: a.txt, b.txt -> verify: ls'
git mv old.txt b.txt
check "rename needs the old path too" 1 "$(scope)"
check "old path is named" yes "$(listed old.txt)"

repo folder
plan '1. Add files: src/, docs/*.md -> verify: ls'
mkdir src docs; echo n > src/x; echo n > docs/y.md
check "folder and glob entries match" 0 "$(scope)"
echo n > docs/y.txt
check "glob does not match other suffix" 1 "$(scope)"

repo staged
plan '1. Edit a files: a.txt -> verify: ls'
echo x >> old.txt; git add old.txt; echo old > old.txt
check "staged change hidden by the working copy still fails" 1 "$(scope)"

repo reverted
plan '1. Edit a files: a.txt -> verify: ls'
echo x >> old.txt; git commit -qam "fix: x"; echo old > old.txt
check "committed change undone only in the working copy still fails" 1 "$(scope)"

repo depth
plan '1. Add files: docs/*.md -> verify: ls'
mkdir -p docs/deep; echo n > docs/deep/z.md
check "a single star stays inside its folder" 1 "$(scope)"
plan '1. Add files: docs/**/*.md -> verify: ls'
check "a double star spans folders" 0 "$(scope)"
for wide in '*/*' '*.*' '**/*.*'; do
  plan "1. Add files: $wide -> verify: ls"
  check "wildcard-only entry $wide is rejected" 2 "$(scope)"
done

repo mixed
plan '1. Add files: src/*/generated/** -> verify: ls'
mkdir -p src/team/generated/deep; echo n > src/team/generated/deep/ok.json
check "mixed stars: declared depth passes" 0 "$(scope)"
mkdir -p src/team/private/generated; echo n > src/team/private/generated/config.json
check "mixed stars: a single star still stays inside its folder" 1 "$(scope)"
check "mixed stars: only the undeclared path is listed" yes "$(listed src/team/private/generated/config.json)"

repo brackets
plan '1. Edit files: [!/]** -> verify: ls'
echo x >> old.txt
check "a bracket expression does not declare everything" 1 "$(scope)"
mkdir -p 'app/[id]'; echo n > 'app/[id]/page.tsx'; echo old > old.txt
plan '1. Add files: app/[id]/*.tsx -> verify: ls'
check "brackets in a path are literal" 0 "$(scope)"
plan '1. Add files: app/[id]/page.tsx -> verify: ls'
check "an exact path with brackets passes" 0 "$(scope)"

repo tester
mkdir tests; echo t > tests/test_adv.py
plan '1. Edit files: a.txt -> verify: ls' '## Tester files' '- files: tests/test_adv.py'
check "a recorded tester file passes" 0 "$(scope)"
echo t > tests/test_other.py
check "an unrecorded test file still fails" 1 "$(scope)"
for wide in 'tests/' 'tests/*.py'; do
  plan '1. Edit files: a.txt -> verify: ls' '## Tester files' "- files: $wide"
  check "tester entry $wide must be an exact path" 2 "$(scope)"
done

repo tester-existing
plan '1. Edit files: a.txt -> verify: ls' '## Tester files' '- files: old.txt'
echo x >> old.txt
check "a tester entry cannot authorise an edit to an existing file" 1 "$(scope)"
git add old.txt; git commit -qm edit
check "a tester entry cannot authorise a committed edit either" 1 "$(scope)"

repo tester-heading
plan '1. Edit files: a.txt -> verify: ls' '## Tester Files' '### unit' '2. files: old.txt'
echo x >> old.txt
check "a capitalised tester heading and its sub-headings stay tester entries" 1 "$(scope)"

repo tester-title
plan '# Plan: cover the tester files rule' '## Steps' '1. Edit files: old.txt -> verify: ls'
echo x >> old.txt
check "a title that only mentions tester files does not open a tester section" 0 "$(scope)"

repo tester-fence
plan '1. Edit files: a.txt -> verify: ls' '## Tester files' '```' '# run' '```' '2. files: old.txt'
echo x >> old.txt
check "a comment in a code fence does not end the tester section" 1 "$(scope)"

repo question
echo n > file1.txt
plan '1. Add files: file?.txt -> verify: ls'
check "a question mark alone is a glob" 0 "$(scope)"
echo n > file12.txt
check "a question mark is exactly one character" 1 "$(scope)"

repo amend
plan '1. Edit files: a.txt -> verify: ls' '## Amendments' '- files: old.txt — user asked 2026-12-24'
echo x >> old.txt
check "amendment declares a file" 0 "$(scope)"

repo prose
plan 'Unrelated files: old.txt' '1. Edit files: a.txt -> verify: ls'
echo x >> old.txt
check "prose outside steps declares nothing" 1 "$(scope)"

repo fenced
plan '1. Edit files: a.txt -> verify: ls' '```' '2. files: old.txt' '```' '## Amendments' '~~~' '- files: old.txt' '~~~'
echo x >> old.txt
check "a files: clause inside a code fence declares nothing" 1 "$(scope)"

repo proposed
plan '1. Edit files: a.txt -> verify: ls' '## Proposed amendments (not approved)' '- files: old.txt'
echo x >> old.txt
check "proposed amendments declare nothing" 1 "$(scope)"

repo indented
plan '1. Edit files: a.txt -> verify: ls' '   ## Amendments' '- files: old.txt'
echo x >> old.txt
check "an indented heading is a heading" 0 "$(scope)"
plan '1. Edit files: a.txt, old.txt -> verify: ls' '## Tester files' '   ## Notes' '- files: new.txt'
echo n > new.txt
check "an indented heading ends the tester section" 1 "$(scope)"

repo nested-fence
plan '1. Edit files: a.txt -> verify: ls' '## Tester files' '````' '```' '# run' '````' '2. files: old.txt'
echo x >> old.txt
check "a shorter inner fence does not close the outer one" 1 "$(scope)"

repo amend-sub
plan '1. Edit files: a.txt -> verify: ls' '## Amendments' '### 2026-12-24' '- files: old.txt'
echo x >> old.txt
check "a sub-heading keeps amendment mode" 0 "$(scope)"
plan '1. Edit files: a.txt -> verify: ls' '## Amendments' '## Notes' '- files: old.txt'
check "a sibling heading ends amendment mode" 1 "$(scope)"

repo nobase-list
plan '1. Edit files: a.txt -> verify: ls' '## Tester files' '- files: old.txt'
echo x >> old.txt; mkdir "$T/bin"; printf '#!/bin/sh\nexit 1\n' > "$T/bin/tr"; chmod +x "$T/bin/tr"
check "an unbuildable base-path list cannot check" 2 "$(PATH="$T/bin:$PATH" scope)"

repo held
echo x >> old.txt
plan '1. Edit files: a.txt -> verify: ls' '## Amendments' '### Pending approval' '- files: old.txt'
check "a pending sub-section of amendments declares nothing" 1 "$(scope)"
plan '1. Edit files: a.txt -> verify: ls' '## Proposed amendments (not approved)' '2. Edit files: old.txt -> verify: ls'
check "a numbered entry under proposed amendments declares nothing" 1 "$(scope)"
plan '1. Edit files: a.txt -> verify: ls' '## Amendments (pending)' '### details' '- files: old.txt'
check "a pending amendments heading holds its sub-sections" 1 "$(scope)"
plan '1. Edit files: a.txt -> verify: ls' '## Amendments' '### Proposed' '- files: none' '### Approved' '- files: old.txt'
check "an approved sibling after a proposed one declares" 0 "$(scope)"
plan '# Plan: show pending approval' '1. Edit files: old.txt -> verify: ls'
check "a title that mentions approval holds nothing" 0 "$(scope)"

repo fence-indent
echo x >> old.txt
plan '1. Edit files: a.txt -> verify: ls' '```' '    ```' '2. files: old.txt' '```'
check "a 4-space-indented line does not close a fence" 1 "$(scope)"
plan '1. Edit files: a.txt -> verify: ls' '    ```' '```' '2. files: old.txt' '```'
check "a top-level fence does not close an indented one" 1 "$(scope)"
plan '- item' '    ```' '    x' '    ```' '1. Edit files: old.txt -> verify: ls'
check "a fence inside a list closes at its own indent" 0 "$(scope)"

repo slashglob
plan '1. Add files: src/**/tests/ -> verify: ls'
mkdir -p src/p/tests; echo n > src/p/tests/x
check "a glob with a trailing slash is a folder glob" 0 "$(scope)"
echo n > src/p/other
check "and covers only that folder" 1 "$(scope)"

repo grep-error
plan '1. Edit files: a.txt -> verify: ls' '## Tester files' '- files: old.txt'
echo x >> old.txt; mkdir "$T/gbin"
# shellcheck disable=SC2016 # expanded by the shim, not here
printf '#!/bin/sh\n[ "$1" = -qxF ] && exit 2\nexec %s "$@"\n' "$(command -v grep)" > "$T/gbin/grep"; chmod +x "$T/gbin/grep"
check "an unreadable base-path list cannot check" 2 "$(PATH="$T/gbin:$PATH" scope)"

repo none
plan '1. Look files: none -> verify: ls'
check "files: none with no changes passes" 0 "$(scope)"
echo x >> old.txt
check "files: none leaves a change undeclared" 1 "$(scope)"

repo crlf
printf '1. Edit files: old.txt\r\n' > "$T/plan.md"
echo x >> old.txt
check "a CRLF plan declares the file" 0 "$(scope)"

repo zerodirs
plan '1. Add files: docs/**/*.md -> verify: ls'
mkdir docs; echo n > docs/x.md
check "a double star also matches no folder" 0 "$(scope)"
mkdir docsx; echo n > docsx/x.md
check "but not a sibling folder" 1 "$(scope)"

repo planinside
printf '1. Edit files: a.txt -> verify: ls\n' > plan.md
echo x >> a.txt
bash "$S/check-plan-scope.sh" plan.md >/dev/null 2>&1
check "the plan file itself is exempt" 0 $?

repo nofiles
plan '1. Edit a -> verify: ls'
check "plan without files: cannot check" 2 "$(scope)"
plan '1. Edit files: * -> verify: ls'
check "bare star is rejected" 2 "$(scope)"
plan '1. Edit files: a.txt -> verify: ls'
check "unknown base cannot check" 2 "$(scope nope)"

doc() { bash "$S/check-doc-structure.sh" plan "$T/plan.md" >/dev/null 2>&1; echo $?; }
plan '1. Edit files: a.txt -> verify: ls' '2. Look files: none -> verify: ls'
check "plan with both clauses passes" 0 "$(doc)"
plan '1. Edit -> verify: ls'
check "plan step without files: fails" 1 "$(doc)"
plan '1. Edit files: a.txt'
check "plan step without verify: fails" 1 "$(doc)"
rm -f "$T/plan.md"
check "a missing plan cannot check" 2 "$(doc)"
plan '1. Edit files: a.txt -> verify: ls'; chmod 000 "$T/plan.md"
check "an unreadable plan cannot check" 2 "$(doc)"
chmod 600 "$T/plan.md"

plan '1. Edit files: a.txt -> verify: ls'; mkdir "$T/ebin"
printf '#!/bin/sh\nexit 2\n' > "$T/ebin/grep"; chmod +x "$T/ebin/grep"
check "a grep error cannot check" 2 "$(PATH="$T/ebin:$PATH" doc)"
printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
