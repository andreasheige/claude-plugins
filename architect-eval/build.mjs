#!/usr/bin/env node
// Builds two throwaway eval plugins for a personal skill that lives outside this repo:
//   <out>/skill    the skill as it is
//   <out>/placebo  same name, description, file names and text length, but no guidance
// `claude plugin eval` adds the third arm itself (the no-plugin baseline).
// The skill is copied only into <out>; never commit the output.
import { cpSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir, homedir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const skillDir = process.argv[2] ?? join(homedir(), '.claude/skills/architect');
if (!existsSync(join(skillDir, 'SKILL.md'))) {
  process.stderr.write(`no SKILL.md in ${skillDir}\n`);
  process.exit(2);
}
const out = process.argv[3] ?? mkdtempSync(join(tmpdir(), 'architect-eval-'));
const cases = join(dirname(fileURLToPath(import.meta.url)), 'cases');

const FILLER =
  'Be careful and thorough. Read the request closely, think about the context, ' +
  'and write a clear, well organised answer that is useful to the reader.\n\n';

const filler = (length) => FILLER.repeat(Math.ceil(length / FILLER.length)).slice(0, length);

// Keeps the frontmatter, so both arms trigger on the same description.
function placebo(text) {
  const head = text.match(/^---\r?\n[\s\S]*?\r?\n---\r?\n/)?.[0] ?? '';
  return head + filler(text.length - head.length);
}

for (const arm of ['skill', 'placebo']) {
  const plugin = join(out, arm);
  const target = join(plugin, 'skills', 'architect');
  mkdirSync(join(plugin, '.claude-plugin'), { recursive: true });
  mkdirSync(target, { recursive: true });
  writeFileSync(
    join(plugin, '.claude-plugin', 'plugin.json'),
    JSON.stringify({ name: 'architect-eval', version: '0.0.0', description: `architect eval, ${arm} arm` }, null, 2),
  );
  if (arm === 'skill') {
    cpSync(skillDir, target, { recursive: true, dereference: true });
  } else {
    // Markdown only: scripts carry no guidance text to pad against.
    for (const name of readdirSync(skillDir, { recursive: true }).filter((n) => n.endsWith('.md'))) {
      mkdirSync(dirname(join(target, name)), { recursive: true });
      writeFileSync(join(target, name), placebo(readFileSync(join(skillDir, name), 'utf8')));
    }
  }
  cpSync(cases, join(plugin, 'evals'), { recursive: true });
}

process.stdout.write(`${out}\n`);
