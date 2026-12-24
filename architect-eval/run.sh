#!/usr/bin/env bash
# With / without / placebo eval of the personal architect skill. Spends real quota:
# 4 cases x RUNS x 4 agent runs, plus judge calls.
# Usage: bash architect-eval/run.sh [extra `claude plugin eval` flags, e.g. --runs 5 --model sonnet]
# Read: skill WITH vs placebo WITH is what the text adds; the two W/OUT columns
# are both "no skill", so the gap between them is noise.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$(node "$here/build.mjs" "${SKILL_DIR:-$HOME/.claude/skills/architect}")"
for arm in skill placebo; do
  echo "== $arm arm: $out/$arm"
  claude plugin eval "$out/$arm" --ablation with-without --threshold 0 --trust-plugin --no-publish "$@"
done
echo "reports: $out/{skill,placebo}/evals/results/"
