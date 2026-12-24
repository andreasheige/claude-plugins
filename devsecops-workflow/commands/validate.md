---
description: Run all 5 classes of checks, including mandatory adversarial testing (inner loop, step 4).
argument-hint: "[ticket-path]"
---
TASK: Execute a full validation sweep for $ARGUMENTS.

1. PRIMING: Identify every file changed for this ticket.
2. END STATE: A validation report confirming Levels 1-5 all ran, with the
   adversarial test suite (from the Tester) surviving.
3. VALIDATION PLAN:
   - Level 4 (Agent Execution — mandatory, non-skippable): Every level below
     must show real executed output, not an assertion that it "should pass".
4. GO — execute in order, do not skip or reorder:
   - **Scope check (first):** run `scripts/check-plan-scope.sh <plan-file>`
     (from this plugin) in the repo, and show its output. The script's verdict
     stands; don't argue a file away. On exit 1, revert an undeclared change
     only if you made it for this ticket. Anything else (it may be the user's
     own work): leave it and ask. To keep a change, record the user's yes under a `## Amendments` heading in
     the plan (`- files: path — why`). Never add an amendment on your own. Exit
     2 (or no plan file) = report scope as not checked; it blocks like any
     failure.
   - **Level 1 (Compile & Lint):** run the project's linter/type-checker.
   - **Level 2 (Unit Integrity):** dispatch the `tester` subagent (via the
     Task tool, agent type `devsecops-workflow:tester`) to write an
     adversarial unit test suite against the *diff*, not against the
     Implementer's own description of what it does. The Implementer's
     session must not write these tests itself. Record each file the
     `tester` created under a `## Tester files` heading in the plan
     (`- files: exact/path`), so the scope check passes on a re-run. Only the
     Tester's own new files go there; name them in the report.
   - **Scope check (again):** after the `tester` and any mutation testing have
     run, run the same script once more and show its output: they write files
     after the first check. The same rules apply, and exit 1 or 2 blocks.
   - **Level 3 (Integration):** run integration tests covering the ticket's
     touched interfaces.
   - **Level 4 (Agent Execution — MANDATORY, NEVER SKIPPABLE):** actually
     execute the changed code end-to-end (run the app/script/endpoint) and
     inspect real runtime output. A green test suite alone does not satisfy
     this level — you must observe the feature working, or the bug
     reproduced-then-fixed, with your own eyes on real output.
   - **Level 5 (Stack-Specific incl. Security):** run any relevant E2E/perf
     checks for this stack. The security pass runs after commit, in
     `/devsecops-workflow:eot` (the review-loop CLI). Only when that CLI is
     absent, dispatch the `security-reviewer` subagent here (Task tool,
     agent type `devsecops-workflow:security-reviewer`) for secrets,
     injection, authz and dependency risk, with the diff pasted into its
     prompt (it has no shell).
   - Report pass/fail per level. Any failure at any level blocks moving to
     `/devsecops-workflow:review-changes` — fix and re-run from the failing
     level.
