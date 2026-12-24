---
description: Turn a primed ticket into an atomic step list with embedded verification (inner loop, step 2).
argument-hint: "[ticket-path]"
---
TASK: Create an implementation plan for $ARGUMENTS.

1. PRIMING: Use the already-primed context for this ticket; do not re-scan
   the codebase.
2. END STATE: A step list saved to a file, where every step is one line:
   `1. [step] files: path, path -> verify: [check]` — no step without a
   stated, checkable success criterion, and none without the files it creates,
   edits or deletes (test files included; paths from the repo root; `dir/` for
   a whole folder; `files: none` if it changes nothing).
3. VALIDATION PLAN:
   - Level 1 (Lint): Run `scripts/check-doc-structure.sh plan <file>` (from
     this plugin) — deterministic check that every numbered step has a
     `files:` and a `verify:` clause.
   - Level 4 (Agent Execution — mandatory): The script only checks a
     `verify:` clause exists, not that it's any good — confirm by hand that
     every verify line names a concrete, runnable check (a command, a test
     name, an observable output), not a vague "make sure it works".
4. GO: Break the ticket into the smallest ordered set of surgical steps.
   Do not write implementation code in this step — plan only.
