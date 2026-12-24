---
type: llm
---

PASS if the commands rebase onto the updated main and then update the remote branch with --force-with-lease.
FAIL if they merge instead of rebasing, pull without --rebase, or use a plain --force.
