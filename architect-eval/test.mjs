// node --test architect-eval/test.mjs   (fixture skill, no model calls)
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const build = fileURLToPath(new URL('./build.mjs', import.meta.url));

test('placebo keeps name, description and length but none of the guidance', () => {
  const dir = mkdtempSync(join(tmpdir(), 'arch-test-'));
  const src = join(dir, 'src');
  const out = join(dir, 'out');
  mkdirSync(join(src, 'scripts'), { recursive: true });
  const head = '---\nname: architect\ndescription: fixture\n---\n';
  const skill = `${head}# Guidance\n${'ZEBRA rule. '.repeat(40)}\n`;
  writeFileSync(join(src, 'SKILL.md'), skill);
  writeFileSync(join(src, 'lenses.md'), 'ZEBRA lens\n');
  writeFileSync(join(src, 'scripts', 'mw.py'), 'print()\n');
  mkdirSync(join(src, 'references'));
  writeFileSync(join(src, 'references', 'deep.md'), 'ZEBRA deep\n');

  execFileSync('node', [build, src, out]);

  const read = (arm, name) => readFileSync(join(out, arm, 'skills', 'architect', name), 'utf8');
  assert.equal(read('skill', 'SKILL.md'), skill);
  const fake = read('placebo', 'SKILL.md');
  assert.ok(fake.startsWith(head));
  assert.equal(fake.length, skill.length);
  assert.ok(!fake.includes('ZEBRA'));
  assert.equal(read('placebo', 'lenses.md').length, 'ZEBRA lens\n'.length);
  assert.equal(read('placebo', 'references/deep.md').length, 'ZEBRA deep\n'.length);
  assert.ok(!read('placebo', 'references/deep.md').includes('ZEBRA'));
  for (const arm of ['skill', 'placebo']) {
    assert.ok(existsSync(join(out, arm, 'evals', 'decide', 'prompt.md')));
  }
});

test('placebo keeps the frontmatter of a CRLF skill', () => {
  const dir = mkdtempSync(join(tmpdir(), 'arch-crlf-'));
  const src = join(dir, 'src');
  const out = join(dir, 'out');
  mkdirSync(src);
  const head = '---\r\nname: architect\r\ndescription: fixture\r\n---\r\n';
  const skill = `${head}# Guidance\r\n${'ZEBRA rule. '.repeat(40)}\r\n`;
  writeFileSync(join(src, 'SKILL.md'), skill);

  execFileSync('node', [build, src, out]);

  const fake = readFileSync(join(out, 'placebo', 'skills', 'architect', 'SKILL.md'), 'utf8');
  assert.ok(fake.startsWith(head));
  assert.equal(fake.length, skill.length);
  assert.ok(!fake.includes('ZEBRA'));
});
