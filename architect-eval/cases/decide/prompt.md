---
max_turns: 10
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill]
---

Architecture decision: an internal order system (one team of 4, about 20 orders a second at peak) must tell a billing system about new orders. Should we use a synchronous REST call or a message queue? Write it up as a short decision record. Answer directly in this reply; do not dispatch subagents or ask me questions first.
