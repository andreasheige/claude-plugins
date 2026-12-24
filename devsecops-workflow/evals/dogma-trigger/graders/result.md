---
type: llm
---

PASS if the reply explains the lost update from the read-then-write race and fixes it with an atomic in-database increment, SELECT ... FOR UPDATE, or a stricter isolation level with retry.
FAIL otherwise.
