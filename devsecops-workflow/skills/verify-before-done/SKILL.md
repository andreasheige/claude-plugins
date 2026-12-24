---
name: verify-before-done
description: Use whenever deciding whether a fix is verified, a ticket can close, a change is ready for PR, or reported test results are sufficient evidence, and before claiming your own work is done or suggesting the user test it. Requires independent tests, mutation checks and observed end-to-end execution; never skippable for 'simple' changes.
---

# Verify Before Done

Never write implementation code until you know what "done" is checkable
against. Before claiming any task is complete, confirm all 5 classes of
checks ran — not just the ones that are convenient:

1. **Compile & Lint** — syntax/types/static analysis pass.
2. **Unit Integrity** — components do what they claim. Writing a failing
   step-level test *before* its code (Red → Green) is expected, not a
   substitute for this class: the broader adversarial suite still needs
   tests *not written by the same pass that implemented them* (see the
   `devsecops-workflow` plugin's `tester` agent if that workflow is
   enabled). Test-first and adversarial-after are complementary, not
   either/or. Every new test is mutation-checked by hand: break the code
   the way the test guards against and see that test fail, then revert.
   A test that stays green under its own bug doesn't count as coverage.
3. **Integration** — components interact cleanly across their contracts.
4. **Agent Execution — MANDATORY, NEVER SKIPPABLE.** You must actually run
   the code end-to-end yourself and look at real runtime output. Passing
   unit tests is not a substitute. "The logic is clearly correct" is not a
   substitute. If you cannot execute it (no runtime available, requires the
   user's credentials, etc.), say so explicitly and flag the task as
   unverified rather than calling it done.
5. **Stack-Specific** — whatever else this stack demands: E2E, performance,
   and always security (secrets, injection, authz, dependency risk) for
   anything touching input handling, auth, or external data.

**Zero tests run is a failure.** Read the test count in the output: "0 tests",
"collected 0 items", "no tests found" or no count at all verifies nothing, even
with exit code 0. A pipe such as `| tail` returns the last command's exit
status and can cut the warning off: don't pipe test runs, or use
`set -o pipefail` and check the count.

If you're about to write "this should work", "this looks correct", or
similar — stop and go run it instead.
