---
max_turns: 12
allowed_tools: [Read, Glob, Grep, Skill]
tags: [trigger, dogma]
---

dogma: two workers read the same row, each adds 1 to a counter column and writes it back under READ COMMITTED in PostgreSQL. Why can an increment be lost, and what is the smallest fix?
