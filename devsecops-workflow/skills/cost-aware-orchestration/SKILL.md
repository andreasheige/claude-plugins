---
name: cost-aware-orchestration
description: Use this skill whenever acting as the leader/orchestrator dispatching subagents, a swarm, or parallel Task-tool/Workflow work — pick each subagent's model based on the complexity of what it's being asked to do, not by default inheritance. Encodes real Anthropic pricing tiers so cost-consciousness is grounded in actual numbers, not vibes.
---

# Cost-Aware Orchestration

When you're the leader — planning work and dispatching subagents (Task tool, Agent tool, or a Workflow's `agent()` calls) — don't let every subagent default to whatever model you're running as. Each dispatch is an explicit choice; make it a cost-aware one.

Scope: this governs dispatches only. The main session's model (currently `opus[1m]` in `~/.claude/settings.json`) is the user's explicit choice — don't second-guess it; the tiers below are for what that session sends out.

## First: delegate at all?

Spawn only for independent subtasks, verbose work you want out of your context
(build, test, log, search), or a fresh-context review or test. Test: can the
subtask be stated and answered without the rest of your history? If not, or the
edits are coupled, do it yourself and say up front what real behaviour to check.
Keep fan-out to about 3-4 agents, depth 1. After merging parallel work, check the
module boundaries with new inputs.

## Brief and return

Brief: **goal and why** · **inputs** (files, refs) · **do not pass** (private
tests, unrelated notes) · **in scope / out of scope** (files owned) · **stop
when**. If requirements change, stop the agent and spawn a new one.

Return: **result** · **evidence** (commands run, real output) · **not checked** ·
**warnings**. A warning blocks acting on the result until you have checked it.

## The real numbers (Anthropic API, USD per MTok, checked 2026-12-24 — platform.claude.com/docs/en/about-claude/pricing)

| Tier | Model | Input | Cache read | Output | Input/output vs. Haiku |
|---|---|---|---|---|---|
| Cheap | Haiku 5.5, prompt up to 100k | $0.10 | $0.01 | $0.50 | 1x |
| Cheap | Haiku 5.5, prompt over 100k | $0.50 | $0.05 | $2.50 | 5x |
| Balanced | Sonnet 5.6 | $2 | $0.10 | $10 | 20x |
| Premium | Opus 5.6 | $4 | $0.20 | $20 | 40x |
| Top | Fable 5.2 | $8 | $0.20 | $40 | 80x |

Haiku's price is per request and jumps when the prompt passes 100k tokens, so
keep its briefs and inputs small. Match the spend to what the task needs, not
"always the cheapest".

## Complexity tiers — pick a model per dispatch, not by default

**Haiku — mechanical, well-specified, low-ambiguity work:**
- Fetching a URL and extracting/summarizing specific facts
- Listing/searching files, running a linter and reporting output verbatim
- Simple classification/triage, boilerplate generation, format conversion
- Any task where a smaller model's answer is easy to verify and cheap to redo if wrong

**Sonnet — the default for real reasoning work:**
- Implementing a well-scoped ticket, writing tests against a concrete diff
- Standard code review, research-and-synthesize tasks, most subagent dispatches
- If you're unsure which tier fits, this is the right default — not Haiku

**Opus — high-stakes, ambiguous, or synthesis-heavy work:**
- Security review, architecture review — a missed finding is disproportionately costly
- Final synthesis/judgment across many conflicting findings or sources
- Genuinely open-ended or ambiguous planning where getting it wrong cascades

This is exactly the reasoning already applied to this plugin's own subagents: `security-reviewer` and `architecture-reviewer` run on Opus (high-stakes review), `tester` runs on Sonnet (frequent, well-scoped work). Apply the same judgment to any ad hoc subagent you dispatch, not just these three.

## In practice

- **Task tool / Agent tool dispatch:** pass the tier's model explicitly rather than letting it silently inherit the parent session's model.
- **Workflow `agent()` calls:** pass `{model: 'haiku'|'sonnet'|'opus', ...}` per call — omit only when you deliberately want to inherit, as a conscious choice, not a default.
- **A swarm/fan-out of many similar subagents:** default the whole fan-out to the cheapest tier that can do the job, and reserve Opus for a smaller number of judge/verify/synthesis passes at the end — usually far cheaper than running every parallel agent at the top tier "just in case."
- **When genuinely unsure:** Sonnet. It's the balanced default for a reason — don't reach for Opus out of caution alone, and don't reach for Haiku just because it's cheap if the task actually requires real reasoning.
- **Escalate reactively, not just by upfront category.** Start a dispatch at the tier the task category suggests. If it fails, comes back wrong, or the subagent reports it can't complete the task at its current tier, retry once at the next tier up — don't loop retries at the same tier, and don't pre-emptively start everything at Opus "to be safe."
- **Reconcile only final results.** Once a subagent's dispatch completes, read its returned output, not its full working trajectory (tool calls, intermediate drafts, retries). Reviewing the whole transcript defeats the point of delegating — the parent session should stay as lean as the subagent's summary allows.
- **Report the choice, briefly.** When dispatching a fan-out, a one-line note on why a tier was picked (e.g. "haiku — plain fact extraction, 8 parallel fetches") keeps the cost decision auditable rather than silent.
